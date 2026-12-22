import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

import { Inject, Injectable } from '@nestjs/common';

import { APP_CONFIG, AppConfig } from '../config';

export interface QrTicket {
  token: string;
  slot: number;
  slotSeconds: number;
  expiresAt: string;
  /** Mã còn dùng được bao lâu. App đếm theo số này nên giờ điện thoại lệch cũng không sao. */
  validForMs: number;
}

export interface ParsedQr {
  sessionId: string;
  slot: number;
  sig: string;
}

const PREFIX = 'QRC2';

/**
 * Mã QR điểm danh: QRC2|sessionId|slot|chữ ký.
 * slot = số giây epoch / độ dài chu kỳ. Chữ ký là HMAC-SHA256 bằng khóa riêng của buổi học,
 * khóa này chỉ nằm trong cơ sở dữ liệu, không bao giờ gửi xuống app.
 */
@Injectable()
export class QrService {
  constructor(@Inject(APP_CONFIG) private readonly config: AppConfig) {}

  newSecret(): string {
    return randomBytes(32).toString('base64url');
  }

  slotOf(now: Date): number {
    return Math.floor(now.getTime() / 1000 / this.config.qrSlotSeconds);
  }

  private sign(secret: string, sessionId: string, slot: number): string {
    return createHmac('sha256', secret)
      .update(`${sessionId}:${slot}`)
      .digest('base64url')
      .slice(0, 22);
  }

  issue(secret: string, sessionId: string, now: Date): QrTicket {
    const slot = this.slotOf(now);
    const expiresAt = (slot + 1) * this.config.qrSlotSeconds * 1000;
    return {
      token: `${PREFIX}|${sessionId}|${slot}|${this.sign(secret, sessionId, slot)}`,
      slot,
      slotSeconds: this.config.qrSlotSeconds,
      expiresAt: new Date(expiresAt).toISOString(),
      validForMs: expiresAt - now.getTime(),
    };
  }

  parse(token: string): ParsedQr | null {
    if (typeof token !== 'string' || token.length > 200) return null;
    const parts = token.split('|');
    if (parts.length !== 4 || parts[0] !== PREFIX) return null;
    const slot = Number(parts[2]);
    if (!Number.isSafeInteger(slot) || slot < 0) return null;
    if (!/^[A-Za-z0-9_-]{22}$/.test(parts[3])) return null;
    return { sessionId: parts[1], slot, sig: parts[3] };
  }

  signatureValid(secret: string, qr: ParsedQr): boolean {
    const expected = Buffer.from(this.sign(secret, qr.sessionId, qr.slot));
    const got = Buffer.from(qr.sig);
    return expected.length === got.length && timingSafeEqual(expected, got);
  }

  /** Mã của chu kỳ hiện tại, hoặc chu kỳ ngay trước nếu vẫn trong vài giây ân hạn. */
  isFresh(slot: number, now: Date): boolean {
    const current = this.slotOf(now);
    if (slot === current) return true;
    const intoSlot = (now.getTime() / 1000) % this.config.qrSlotSeconds;
    return slot === current - 1 && intoSlot < this.config.qrGraceSeconds;
  }
}
