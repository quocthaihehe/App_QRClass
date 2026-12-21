import type { Server as HttpServer } from 'node:http';

import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { WebSocket, WebSocketServer } from 'ws';

import { AuthService, UserRow } from '../auth/auth.service';

interface ClientState {
  user: UserRow | null;
  sessions: Set<string>;
  displayId: string | null;
}

type Handler<T> = (data: T, user: UserRow) => Promise<void>;

/**
 * Kênh WebSocket tại /ws. Mọi tin nhắn có dạng {"event": "...", "data": {...}}.
 *
 * App giảng viên: gửi "auth" kèm JWT, rồi "watch" kèm sessionId để nhận
 * "attendance" (danh sách đầy đủ) và "session.state" mỗi khi có thay đổi.
 * Trang chiếu: gửi "display" kèm displayId và secret để nhận "display.*".
 */
@Injectable()
export class RealtimeService implements OnModuleDestroy {
  private wss: WebSocketServer | null = null;
  private readonly clients = new Map<WebSocket, ClientState>();
  private watchHandler: Handler<{ sessionId: string; socket: WebSocket }> | null = null;
  private displayHandler:
    | ((data: { displayId: string; secret: string; socket: WebSocket }) => Promise<boolean>)
    | null = null;

  constructor(private readonly auth: AuthService) {}

  attach(server: HttpServer): void {
    this.wss = new WebSocketServer({ server, path: '/ws', maxPayload: 16 * 1024 });
    this.wss.on('connection', (socket) => {
      this.clients.set(socket, { user: null, sessions: new Set(), displayId: null });
      socket.on('message', (raw) => {
        void this.onMessage(socket, raw.toString());
      });
      socket.on('close', () => this.clients.delete(socket));
      socket.on('error', () => this.clients.delete(socket));
    });
  }

  /** AttendanceService đăng ký: kiểm tra quyền và gửi ảnh chụp ban đầu khi có người "watch". */
  onWatch(handler: Handler<{ sessionId: string; socket: WebSocket }>): void {
    this.watchHandler = handler;
  }

  /** DisplayService đăng ký: xác minh trang chiếu và gửi trạng thái ban đầu. */
  onDisplay(
    handler: (data: { displayId: string; secret: string; socket: WebSocket }) => Promise<boolean>,
  ): void {
    this.displayHandler = handler;
  }

  send(socket: WebSocket, event: string, data: unknown): void {
    if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify({ event, data }));
  }

  private error(socket: WebSocket, code: string, message: string): void {
    this.send(socket, 'error', { code, message });
  }

  private async onMessage(socket: WebSocket, raw: string): Promise<void> {
    const state = this.clients.get(socket);
    if (!state) return;
    let msg: { event?: unknown; data?: Record<string, unknown> };
    try {
      msg = JSON.parse(raw);
    } catch {
      return this.error(socket, 'VALIDATION_FAILED', 'Tin nhắn không phải JSON.');
    }
    const data = msg.data ?? {};
    try {
      switch (msg.event) {
        case 'auth': {
          state.user = await this.auth.userFromToken(String(data.token ?? ''));
          this.send(socket, 'auth.ok', { userId: state.user.id });
          return;
        }
        case 'watch': {
          if (!state.user) return this.error(socket, 'AUTH_REQUIRED', 'Cần gửi "auth" trước.');
          const sessionId = String(data.sessionId ?? '');
          if (!this.watchHandler) return;
          await this.watchHandler({ sessionId, socket }, state.user);
          state.sessions.add(sessionId);
          return;
        }
        case 'unwatch': {
          state.sessions.delete(String(data.sessionId ?? ''));
          return;
        }
        case 'display': {
          const displayId = String(data.displayId ?? '');
          const secret = String(data.secret ?? '');
          if (!this.displayHandler) return;
          if (await this.displayHandler({ displayId, secret, socket })) {
            state.displayId = displayId;
          } else {
            this.error(socket, 'PAIRING_INVALID', 'Trang chiếu không hợp lệ hoặc đã hết hạn.');
          }
          return;
        }
        default:
          return this.error(socket, 'VALIDATION_FAILED', 'Sự kiện không được hỗ trợ.');
      }
    } catch (e) {
      const err = e as { code?: string; message?: string };
      this.error(socket, err.code ?? 'SERVER_ERROR', err.message ?? 'Lỗi máy chủ.');
    }
  }

  publishSession(sessionId: string, event: string, data: unknown): void {
    for (const [socket, st] of this.clients) {
      if (st.sessions.has(sessionId)) this.send(socket, event, data);
    }
  }

  publishDisplay(displayId: string, event: string, data: unknown): void {
    for (const [socket, st] of this.clients) {
      if (st.displayId === displayId) this.send(socket, event, data);
    }
  }

  connectedDisplayIds(): Set<string> {
    const out = new Set<string>();
    for (const st of this.clients.values()) if (st.displayId) out.add(st.displayId);
    return out;
  }

  onModuleDestroy(): void {
    for (const socket of this.clients.keys()) socket.terminate();
    this.wss?.close();
  }
}
