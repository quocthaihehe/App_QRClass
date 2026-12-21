import './setup-env';

import { createHmac } from 'node:crypto';
import type { AddressInfo } from 'node:net';

import { INestApplication } from '@nestjs/common';
import { Pool } from 'pg';
import request from 'supertest';
import WebSocket from 'ws';

import { createApp } from '../src/bootstrap';

type Json = Record<string, any>;

const LECTURER_EMAIL: Record<string, string> = {
  gv1: 'gv@qrclass.app',
  gv2: 'gv2@qrclass.app',
  gv3: 'gv3@qrclass.app',
};

let app: INestApplication;
let http: any;
let port: number;
let pool: Pool;

async function resetDatabase(): Promise<void> {
  const p = new Pool({ connectionString: process.env.DATABASE_URL });
  await p.query('DROP SCHEMA public CASCADE; CREATE SCHEMA public;');
  await p.end();
}

async function login(email: string, deviceId?: string): Promise<string> {
  const res = await request(http)
    .post('/auth/login')
    .send({ email, password: '123456', deviceId })
    .expect(200);
  return res.body.accessToken;
}

function day(d: Date): string {
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

/** Mở WebSocket và gom mọi tin nhắn nhận được. */
async function openSocket(): Promise<{ ws: WebSocket; messages: Json[]; next: (event: string, pred?: (d: Json) => boolean) => Promise<Json> }> {
  const ws = new WebSocket(`ws://127.0.0.1:${port}/ws`);
  const messages: Json[] = [];
  const waiters: { event: string; pred?: (d: Json) => boolean; resolve: (d: Json) => void }[] = [];
  ws.on('message', (raw) => {
    const msg = JSON.parse(raw.toString());
    messages.push(msg);
    for (const w of [...waiters]) {
      if (w.event === msg.event && (!w.pred || w.pred(msg.data))) {
        waiters.splice(waiters.indexOf(w), 1);
        w.resolve(msg.data);
      }
    }
  });
  await new Promise((r) => ws.once('open', r));
  const next = (event: string, pred?: (d: Json) => boolean) =>
    new Promise<Json>((resolve, reject) => {
      const seen = messages.find((m) => m.event === event && (!pred || pred(m.data)));
      if (seen) {
        messages.splice(messages.indexOf(seen), 1);
        return resolve(seen.data);
      }
      const timer = setTimeout(() => reject(new Error(`Không nhận được "${event}"`)), 8000);
      waiters.push({
        event,
        pred,
        resolve: (d) => {
          clearTimeout(timer);
          resolve(d);
        },
      });
    });
  return { ws, messages, next };
}

beforeAll(async () => {
  await resetDatabase();
  app = await createApp();
  await app.listen(0, '127.0.0.1');
  http = app.getHttpServer();
  port = (http.address() as AddressInfo).port;
  pool = new Pool({ connectionString: process.env.DATABASE_URL });
});

afterAll(async () => {
  await pool.end();
  await app.close();
});

describe('Hạ tầng', () => {
  it('health trả ok', async () => {
    const res = await request(http).get('/health').expect(200);
    expect(res.body.ok).toBe(true);
  });

  it('dữ liệu mẫu có 15 tài khoản và lịch sử 14 ngày', async () => {
    const users = await pool.query('SELECT count(*)::int AS n FROM users');
    expect(users.rows[0].n).toBe(15);
    const att = await pool.query('SELECT count(*)::int AS n FROM attendance');
    expect(att.rows[0].n).toBeGreaterThan(50);
  });

  it('lỗi luôn có dạng { error: { code, message } }', async () => {
    const res = await request(http).get('/sessions').expect(401);
    expect(res.body.error.code).toBe('AUTH_REQUIRED');
    expect(typeof res.body.error.message).toBe('string');
    const nf = await request(http).get('/khong-co').expect(404);
    expect(nf.body.error.code).toBe('NOT_FOUND');
  });
});

describe('Bước 1: đăng nhập và gắn thiết bị', () => {
  it('sai mật khẩu bị từ chối', async () => {
    const res = await request(http)
      .post('/auth/login')
      .send({ email: 'sv@qrclass.app', password: 'sai', deviceId: 'x' })
      .expect(401);
    expect(res.body.error.code).toBe('AUTH_INVALID_CREDENTIALS');
  });

  it('sinh viên thiếu mã thiết bị thì không đăng nhập được', async () => {
    const res = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456' })
      .expect(400);
    expect(res.body.error.code).toBe('DEVICE_REQUIRED');
  });

  it('máy thứ hai bị chặn, đổi máy cần giảng viên duyệt', async () => {
    await login('sv2@qrclass.app', 'phone-A');
    // Máy A đăng nhập lại vẫn được.
    await login('sv2@qrclass.app', 'phone-A');

    const blocked = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(403);
    expect(blocked.body.error.code).toBe('DEVICE_MISMATCH');

    const req = await request(http)
      .post('/auth/device-change')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(201);
    expect(req.body.status).toBe('pending');

    const pending = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(409);
    expect(pending.body.error.code).toBe('DEVICE_CHANGE_PENDING');

    // Sinh viên không xem được danh sách yêu cầu.
    const sv = await login('sv2@qrclass.app', 'phone-A');
    await request(http).get('/device-changes').set('Authorization', `Bearer ${sv}`).expect(403);

    const gv = await login('gv@qrclass.app');
    const list = await request(http)
      .get('/device-changes')
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    const mine = list.body.find((r: Json) => r.id === req.body.id);
    expect(mine.studentName).toBe('Trần Minh Anh');

    await request(http)
      .post(`/device-changes/${req.body.id}/approve`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);

    await login('sv2@qrclass.app', 'phone-B');
    const old = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-A' })
      .expect(403);
    expect(old.body.error.code).toBe('DEVICE_MISMATCH');
  });

  it('GET /me trả thông tin người đăng nhập', async () => {
    const t = await login('sv@qrclass.app', 'dev-sv1');
    const res = await request(http).get('/me').set('Authorization', `Bearer ${t}`).expect(200);
    expect(res.body).toMatchObject({ id: 'sv1', role: 'student', name: 'Nguyễn Quốc Thái' });
  });
});

describe('Bước 2: QR do server ký, điểm danh, bảng trực tiếp, trang chiếu', () => {
  let session: Json;
  let gv: string;
  let sv1: string;

  beforeAll(async () => {
    sv1 = await login('sv@qrclass.app', 'dev-sv1');
    const today = day(new Date());
    const res = await request(http)
      .get(`/sessions?from=${today}&to=${today}`)
      .set('Authorization', `Bearer ${sv1}`)
      .expect(200);
    const now = Date.now();
    session = res.body.find(
      (s: Json) => Date.parse(s.start) <= now && now < Date.parse(s.end),
    );
    expect(session).toBeDefined();
    gv = await login(LECTURER_EMAIL[session.lecturerId]);
  });

  it('chưa mở thì không lấy được mã và không điểm danh được', async () => {
    const qr = await request(http)
      .get(`/sessions/${session.id}/qr`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(409);
    expect(qr.body.error.code).toBe('SESSION_NOT_OPEN');
  });

  it('chỉ giảng viên của buổi mới mở được', async () => {
    await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${sv1}`)
      .expect(403);
    const other = session.lecturerId === 'gv1' ? 'gv2@qrclass.app' : 'gv@qrclass.app';
    const t = await login(other);
    const res = await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${t}`)
      .expect(403);
    expect(res.body.error.code).toBe('AUTH_FORBIDDEN');
  });

  it('luồng đầy đủ: trang chiếu, mở phiên, quét, bảng trực tiếp, đóng phiên', async () => {
    // Trang chiếu tạo mã ghép và chờ.
    const pairing = await request(http).post('/displays').expect(201);
    expect(pairing.body.code).toMatch(/^\d{6}$/);
    expect(pairing.body.pairingSvg).toContain('<svg');
    const display = await openSocket();
    display.ws.send(
      JSON.stringify({
        event: 'display',
        data: { displayId: pairing.body.displayId, secret: pairing.body.secret },
      }),
    );
    expect((await display.next('display.waiting')).code).toBe(pairing.body.code);

    // Giảng viên theo dõi bảng trực tiếp.
    const board = await openSocket();
    board.ws.send(JSON.stringify({ event: 'auth', data: { token: gv } }));
    await board.next('auth.ok');
    board.ws.send(JSON.stringify({ event: 'watch', data: { sessionId: session.id } }));
    expect((await board.next('session.state')).isOpen).toBe(false);
    await board.next('attendance');

    // Mã ghép sai thì bị từ chối, mã đúng thì ghép được (kể cả dạng QR "QRCP|...").
    const bad = await request(http)
      .post(`/sessions/${session.id}/displays`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ code: '000000' === pairing.body.code ? '111111' : '000000' })
      .expect(404);
    expect(bad.body.error.code).toBe('PAIRING_INVALID');
    await request(http)
      .post(`/sessions/${session.id}/displays`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ code: `QRCP|${pairing.body.code}` })
      .expect(200);
    const paired = await display.next('display.paired');
    expect(paired.isOpen).toBe(false);
    expect((await display.next('display.count')).roster).toBe(12);

    // Mở điểm danh: bảng và trang chiếu đều nhận.
    await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect((await board.next('session.state', (d) => d.isOpen)).isOpen).toBe(true);
    const shown = await display.next('display.qr');
    expect(shown.svg).toContain('<svg');
    expect(shown.slotSeconds).toBe(20);

    // Mã do server ký, app không giữ khóa.
    const ticket = (
      await request(http)
        .get(`/sessions/${session.id}/qr`)
        .set('Authorization', `Bearer ${gv}`)
        .expect(200)
    ).body;
    expect(ticket.token).toMatch(/^QRC2\|/);
    expect(Date.parse(ticket.expiresAt)).toBeGreaterThan(Date.now());

    // Quét đúng: có mặt hoặc trễ.
    const ok = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv1}`)
      .set('X-Device-Id', 'dev-sv1')
      .send({ token: ticket.token, lat: 10.8016, lng: 106.7147, accuracyM: 12, isMock: false })
      .expect(201);
    expect(['present', 'late']).toContain(ok.body.status);
    expect(ok.body.studentName).toBe('Nguyễn Quốc Thái');

    const update = await board.next('attendance', (d) =>
      d.records.some((r: Json) => r.studentId === 'sv1'),
    );
    expect(update.sessionId).toBe(session.id);
    expect((await display.next('display.count', (d) => d.attended >= 1)).attended).toBe(1);

    // Quét lại: đã điểm danh.
    const dup = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv1}`)
      .set('X-Device-Id', 'dev-sv1')
      .send({ token: ticket.token })
      .expect(409);
    expect(dup.body.error.code).toBe('ALREADY_CHECKED_IN');

    // Sinh viên khác: chữ ký sai, mã hết hạn, sai máy.
    const sv3 = await login('sv3@qrclass.app', 'dev-sv3');
    const parts = ticket.token.split('|');
    const forged = `${parts[0]}|${parts[1]}|${parts[2]}|${'A'.repeat(22)}`;
    const r1 = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: forged })
      .expect(400);
    expect(r1.body.error.code).toBe('QR_INVALID');

    const secret = (
      await pool.query('SELECT secret FROM session_state WHERE session_id = $1', [session.id])
    ).rows[0].secret as string;
    const oldSlot = Number(parts[2]) - 3;
    const oldSig = createHmac('sha256', secret)
      .update(`${session.id}:${oldSlot}`)
      .digest('base64url')
      .slice(0, 22);
    const r2 = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: `QRC2|${session.id}|${oldSlot}|${oldSig}` })
      .expect(410);
    expect(r2.body.error.code).toBe('QR_EXPIRED');

    const fresh = (
      await request(http)
        .get(`/sessions/${session.id}/qr`)
        .set('Authorization', `Bearer ${gv}`)
        .expect(200)
    ).body.token;
    const r3 = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'may-khac')
      .send({ token: fresh })
      .expect(403);
    expect(r3.body.error.code).toBe('DEVICE_MISMATCH');

    const r4 = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv3}`)
      .send({ token: 'chu-khong-phai-ma' })
      .expect(400);
    expect(r4.body.error.code).toBe('QR_INVALID');

    // Giảng viên sửa tay: lưu người sửa.
    const edited = await request(http)
      .put(`/sessions/${session.id}/attendance/sv3`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ status: 'excused' })
      .expect(200);
    expect(edited.body).toMatchObject({ status: 'excused', manual: true });
    expect(edited.body.editedByName).toBeTruthy();

    const list = await request(http)
      .get(`/sessions/${session.id}/attendance`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect(list.body.map((r: Json) => r.studentId).sort()).toEqual(['sv1', 'sv3']);

    // Đóng: trang chiếu báo đóng, quét bị từ chối.
    await request(http)
      .post(`/sessions/${session.id}/close`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    await display.next('display.closed');
    const r5 = await request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: fresh })
      .expect(409);
    expect(r5.body.error.code).toBe('SESSION_NOT_OPEN');

    display.ws.close();
    board.ws.close();
  });

  it('sinh viên xem được lịch sử của mình, giảng viên xem được danh sách lớp', async () => {
    const hist = await request(http)
      .get('/me/attendance')
      .set('Authorization', `Bearer ${sv1}`)
      .expect(200);
    expect(hist.body.length).toBeGreaterThan(1);
    expect(hist.body.every((r: Json) => r.studentId === 'sv1')).toBe(true);

    const roster = await request(http)
      .get('/roster')
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect(roster.body).toHaveLength(12);
    expect(roster.body[0].id).toBe('sv1');
  });

  it('lấy buổi theo id và kiểm tra khoảng ngày', async () => {
    const one = await request(http)
      .get(`/sessions/${session.id}`)
      .set('Authorization', `Bearer ${sv1}`)
      .expect(200);
    expect(one.body.id).toBe(session.id);
    const bad = await request(http)
      .get('/sessions?from=2026-01-01&to=2026-12-31')
      .set('Authorization', `Bearer ${sv1}`)
      .expect(400);
    expect(bad.body.error.code).toBe('VALIDATION_FAILED');
  });

  it('trang chiếu được phục vụ tại /present', async () => {
    const res = await request(http).get('/present').expect(200);
    expect(res.text).toContain('QRClass · Màn chiếu');
  });
});

describe('Bước 3: vị trí GPS, tâm của buổi, gắn cờ và gỡ điểm danh', () => {
  // Tâm do giảng viên gửi khi mở. 0.00018 độ vĩ ≈ 20 m, 0.002 độ vĩ ≈ 222 m.
  const CENTER = { lat: 10.802, lng: 106.715 };
  let session: Json;
  let gv: string;

  async function ticket(): Promise<string> {
    return (
      await request(http)
        .get(`/sessions/${session.id}/qr`)
        .set('Authorization', `Bearer ${gv}`)
        .expect(200)
    ).body.token;
  }

  async function checkIn(email: string, device: string, body: Json) {
    const t = await login(email, device);
    return request(http)
      .post('/checkins')
      .set('Authorization', `Bearer ${t}`)
      .set('X-Device-Id', device)
      .send({ token: await ticket(), ...body });
  }

  beforeAll(async () => {
    const sv = await login('sv@qrclass.app', 'dev-sv1');
    const today = day(new Date());
    const res = await request(http)
      .get(`/sessions?from=${today}&to=${today}`)
      .set('Authorization', `Bearer ${sv}`)
      .expect(200);
    const now = Date.now();
    session = res.body.find((s: Json) => Date.parse(s.start) <= now && now < Date.parse(s.end));
    gv = await login(LECTURER_EMAIL[session.lecturerId]);
  });

  it('vị trí giảng viên sai số lớn thì giữ tâm cũ hoặc dùng phòng học', async () => {
    const res = await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ ...CENTER, accuracyM: 400, isMock: false })
      .expect(200);
    expect(res.body.isOpen).toBe(true);
    expect(res.body.geofence.source).toBe('room');
    expect(res.body.geofence.radiusM).toBe(80);
  });

  it('mở bằng vị trí giảng viên đủ chính xác thì tâm là giảng viên', async () => {
    const res = await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ ...CENTER, accuracyM: 12, isMock: false })
      .expect(200);
    expect(res.body.geofence).toMatchObject({ ...CENTER, source: 'lecturer', accuracyM: 12 });
  });

  it('thiếu vị trí thì không điểm danh được', async () => {
    const res = await checkIn('sv4@qrclass.app', 'dev-sv4', {});
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('LOCATION_REQUIRED');
  });

  it('trong vòng: xanh; ngoài vòng: vẫn ghi nhận nhưng gắn cờ; giả lập: gắn cờ', async () => {
    const inside = await checkIn('sv4@qrclass.app', 'dev-sv4', {
      lat: CENTER.lat + 0.00018,
      lng: CENTER.lng,
      accuracyM: 15,
      isMock: false,
    });
    expect(inside.status).toBe(201);
    expect(inside.body.zone).toBe('inside');
    expect(inside.body.distanceM).toBeGreaterThanOrEqual(18);
    expect(inside.body.distanceM).toBeLessThanOrEqual(22);

    const outside = await checkIn('sv5@qrclass.app', 'dev-sv5', {
      lat: CENTER.lat + 0.002,
      lng: CENTER.lng,
      accuracyM: 10,
      isMock: false,
    });
    expect(outside.status).toBe(201);
    expect(['present', 'late']).toContain(outside.body.status);
    expect(outside.body.zone).toBe('outside');
    expect(outside.body.distanceM).toBeGreaterThan(200);

    const mock = await checkIn('sv6@qrclass.app', 'dev-sv6', {
      ...CENTER,
      accuracyM: 3,
      isMock: true,
    });
    expect(mock.status).toBe(201);
    expect(mock.body.zone).toBe('mock');
  });

  it('gỡ điểm danh: thành vắng, sinh viên không tự quét lại được, sửa tay thì mở lại', async () => {
    const revoked = await request(http)
      .post(`/sessions/${session.id}/attendance/sv5/revoke`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect(revoked.body).toMatchObject({ status: 'absent', revoked: true, zone: 'outside' });

    const again = await checkIn('sv5@qrclass.app', 'dev-sv5', { ...CENTER, accuracyM: 10 });
    expect(again.status).toBe(409);
    expect(again.body.error.code).toBe('CHECKIN_REVOKED');

    const none = await request(http)
      .post(`/sessions/${session.id}/attendance/sv7/revoke`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(404);
    expect(none.body.error.code).toBe('NOT_FOUND');

    const restored = await request(http)
      .put(`/sessions/${session.id}/attendance/sv5`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ status: 'present' })
      .expect(200);
    expect(restored.body.revoked).toBe(false);
  });

  it('dời tâm và đổi bán kính: khoảng cách tính lại theo tâm mới', async () => {
    const bad = await request(http)
      .put(`/sessions/${session.id}/geofence`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ ...CENTER, accuracyM: 120 })
      .expect(400);
    expect(bad.body.error.code).toBe('VALIDATION_FAILED');

    const moved = await request(http)
      .put(`/sessions/${session.id}/geofence`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ lat: CENTER.lat + 0.002, lng: CENTER.lng, accuracyM: 8, radiusM: 1000 })
      .expect(200);
    expect(moved.body.geofence).toMatchObject({ source: 'lecturer', radiusM: 300 });

    const list = await request(http)
      .get(`/sessions/${session.id}/attendance`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    const sv5 = list.body.find((r: Json) => r.studentId === 'sv5');
    expect(sv5.distanceM).toBeLessThan(5);
    expect(sv5.zone).toBe('inside');

    const room = await request(http)
      .put(`/sessions/${session.id}/geofence`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ useRoom: true })
      .expect(200);
    expect(room.body.geofence.source).toBe('room');

    await request(http)
      .post(`/sessions/${session.id}/close`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
  });
});
