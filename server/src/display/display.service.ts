import { randomBytes, randomInt, randomUUID } from 'node:crypto';

import { Inject, Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import * as QRCode from 'qrcode';
import type { WebSocket } from 'ws';

import { UserRow } from '../auth/auth.service';
import { AttendanceService } from '../attendance/attendance.service';
import { AppError, ErrorCode } from '../common/errors';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import { RealtimeService } from '../realtime/realtime.service';
import { QrService } from '../attendance/qr.service';

interface PairingRow {
  id: string;
  code: string;
  secret: string;
  session_id: string | null;
  expires_at: Date;
}

/** Tiền tố nội dung QR ghép, để app giảng viên phân biệt với QR điểm danh. */
export const PAIR_PREFIX = 'QRCP';

async function svg(text: string): Promise<string> {
  return QRCode.toString(text, { type: 'svg', margin: 1, errorCorrectionLevel: 'M' });
}

/**
 * Trang chiếu trên laptop: tạo mã ghép, chờ giảng viên quét bằng app,
 * sau đó server tự đẩy mã QR mới mỗi chu kỳ và số người đã điểm danh.
 */
@Injectable()
export class DisplayService implements OnModuleInit, OnModuleDestroy {
  private timer: NodeJS.Timeout | null = null;
  /** Chu kỳ QR gần nhất đã đẩy cho mỗi trang chiếu. */
  private readonly lastSlot = new Map<string, number>();

  constructor(
    private readonly db: DbService,
    private readonly attendance: AttendanceService,
    private readonly realtime: RealtimeService,
    private readonly qr: QrService,
    @Inject(APP_CONFIG) private readonly config: AppConfig,
  ) {
    realtime.onDisplay(async ({ displayId, secret, socket }) => this.connect(displayId, secret, socket));
    attendance.onChange((sessionId, change) => {
      void this.onSessionChange(sessionId, change);
    });
  }

  onModuleInit(): void {
    this.timer = setInterval(() => void this.tick(), 1000);
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async create() {
    const now = Date.now();
    const expiresAt = new Date(now + this.config.pairingTtlSeconds * 1000);
    let code = '';
    for (let i = 0; i < 20; i++) {
      const candidate = String(randomInt(0, 1_000_000)).padStart(6, '0');
      const clash = await this.db.one(
        'SELECT 1 FROM display_pairings WHERE code = $1 AND session_id IS NULL AND expires_at > now()',
        [candidate],
      );
      if (!clash) {
        code = candidate;
        break;
      }
    }
    if (!code) throw new AppError(ErrorCode.SERVER_ERROR, 'Không tạo được mã ghép, thử lại.');
    // Trang chiếu tạo mã mới mỗi lần mở, nên dọn các mã từ 2 ngày trước.
    await this.db.query('DELETE FROM display_pairings WHERE created_at < $1', [
      new Date(now - 2 * 86_400_000),
    ]);
    const id = `dsp_${randomUUID()}`;
    const secret = randomBytes(24).toString('base64url');
    await this.db.query(
      'INSERT INTO display_pairings (id, code, secret, expires_at) VALUES ($1, $2, $3, $4)',
      [id, code, secret, expiresAt],
    );
    return {
      displayId: id,
      secret,
      code,
      pairingSvg: await svg(`${PAIR_PREFIX}|${code}`),
      expiresAt: expiresAt.toISOString(),
      validForMs: this.config.pairingTtlSeconds * 1000,
    };
  }

  /** Giảng viên nhập hoặc quét mã ghép để gắn trang chiếu vào buổi học của mình. */
  async pair(sessionId: string, code: string, user: UserRow) {
    const s = await this.attendance.sessionForLecturer(sessionId, user);
    const clean = code.startsWith(`${PAIR_PREFIX}|`) ? code.slice(PAIR_PREFIX.length + 1) : code;
    if (!/^\d{6}$/.test(clean)) throw new AppError(ErrorCode.PAIRING_INVALID);
    const row = await this.db.one<PairingRow>(
      `UPDATE display_pairings SET session_id = $2, paired_at = now()
        WHERE id = (SELECT id FROM display_pairings
                     WHERE code = $1 AND session_id IS NULL AND expires_at > now()
                     ORDER BY created_at DESC LIMIT 1)
        RETURNING *`,
      [clean, s.id],
    );
    if (!row) throw new AppError(ErrorCode.PAIRING_INVALID);
    this.lastSlot.delete(row.id);
    await this.pushInfo(row.id, s.id);
    return { displayId: row.id, sessionId: s.id };
  }

  private async connect(displayId: string, secret: string, socket: WebSocket): Promise<boolean> {
    const row = await this.db.one<PairingRow>('SELECT * FROM display_pairings WHERE id = $1', [
      displayId,
    ]);
    if (!row || row.secret !== secret) return false;
    if (!row.session_id && row.expires_at <= new Date()) return false;
    this.lastSlot.delete(displayId);
    if (row.session_id) {
      // Gửi sau khi RealtimeService đã ghi nhận socket này là trang chiếu.
      setImmediate(() => void this.pushInfo(displayId, row.session_id!));
    } else {
      this.realtime.send(socket, 'display.waiting', { code: row.code });
    }
    return true;
  }

  private async pushInfo(displayId: string, sessionId: string): Promise<void> {
    const s = await this.attendance.sessionOr404(sessionId);
    const state = await this.attendance.state(sessionId);
    this.realtime.publishDisplay(displayId, 'display.paired', {
      sessionId,
      courseName: s.courseName,
      room: s.room,
      isOpen: state.isOpen,
    });
    await this.pushCount(displayId, sessionId);
    if (state.isOpen) await this.pushQr(displayId, sessionId);
  }

  private async pushCount(displayId: string, sessionId: string): Promise<void> {
    const s = await this.attendance.sessionOr404(sessionId);
    this.realtime.publishDisplay(displayId, 'display.count', {
      attended: await this.attendance.attendedCount(sessionId),
      roster: await this.attendance.rosterSize(s.courseCode),
    });
  }

  private async pushQr(displayId: string, sessionId: string): Promise<void> {
    const ticket = await this.attendance.ticketFor(sessionId);
    this.lastSlot.set(displayId, ticket.slot);
    this.realtime.publishDisplay(displayId, 'display.qr', {
      svg: await svg(ticket.token),
      expiresAt: ticket.expiresAt,
      slotSeconds: ticket.slotSeconds,
      validForMs: ticket.validForMs,
    });
  }

  private async pairedDisplays(sessionId?: string): Promise<PairingRow[]> {
    const ids = [...this.realtime.connectedDisplayIds()];
    if (ids.length === 0) return [];
    const rows = await this.db.query<PairingRow>(
      'SELECT * FROM display_pairings WHERE id IN (SELECT value FROM json_each($1)) AND session_id IS NOT NULL',
      [JSON.stringify(ids)],
    );
    return sessionId ? rows.filter((r) => r.session_id === sessionId) : rows;
  }

  private async onSessionChange(sessionId: string, change: string): Promise<void> {
    for (const d of await this.pairedDisplays(sessionId)) {
      if (change === 'attendance') {
        await this.pushCount(d.id, sessionId);
      } else if (change === 'closed') {
        this.lastSlot.delete(d.id);
        this.realtime.publishDisplay(d.id, 'display.closed', { sessionId });
      } else {
        await this.pushInfo(d.id, sessionId);
      }
    }
  }

  /** Mỗi giây: trang chiếu nào sang chu kỳ mới thì đẩy mã mới. */
  private async tick(): Promise<void> {
    try {
      const slot = this.qr.slotOf(new Date());
      for (const d of await this.pairedDisplays()) {
        if (this.lastSlot.get(d.id) === slot) continue;
        const state = await this.attendance.state(d.session_id!);
        if (!state.isOpen) {
          // Hết giờ học mà giảng viên quên đóng: trang chiếu cũng phải ngừng hiện mã.
          if (this.lastSlot.delete(d.id)) {
            this.realtime.publishDisplay(d.id, 'display.closed', { sessionId: d.session_id });
          }
          continue;
        }
        await this.pushQr(d.id, d.session_id!);
      }
    } catch {
      // Lỗi tạm thời (mất kết nối cơ sở dữ liệu...) thì bỏ qua, giây sau thử lại.
    }
  }
}
