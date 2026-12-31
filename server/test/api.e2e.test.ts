import './setup-env';

import { createHmac } from 'node:crypto';
import type { AddressInfo } from 'node:net';

import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import WebSocket from 'ws';

import { createApp } from '../src/bootstrap';
import { UserRow } from '../src/auth/auth.service';
import { DbService } from '../src/db/db.service';
import { DemoService } from '../src/schedule/demo.service';
import { ScheduleService } from '../src/schedule/schedule.service';

type Json = Record<string, any>;

const LECTURER_EMAIL: Record<string, string> = {
  gv1: 'gv@qrclass.app',
  gv2: 'gv2@qrclass.app',
  gv3: 'gv3@qrclass.app',
};

let app: INestApplication;
let http: any;
let port: number;
let db: DbService;

async function login(email: string, deviceId?: string): Promise<string> {
  const res = await request(http)
    .post('/auth/login')
    .send({ email, password: '123456', deviceId })
    .expect(200);
  return res.body.data.accessToken;
}

/** Vector giả của một người: cố định theo [id], hai người khác nhau thì gần như vuông góc */
function faceOf(id: string, noise = 0): number[] {
  let seed = 0;
  for (const ch of id) seed = (seed * 31 + ch.charCodeAt(0)) >>> 0;
  const rnd = () => {
    seed = (Math.imul(seed ^ (seed >>> 15), 2246822507) + 0x9e3779b9) >>> 0;
    return seed / 2 ** 32 - 0.5;
  };
  const unit = (v: number[]) => {
    const n = Math.hypot(...v);
    return v.map((x) => x / n);
  };
  const base = unit(Array.from({ length: 256 }, rnd));
  if (noise === 0) return base;
  const other = unit(Array.from({ length: 256 }, rnd));
  return unit(base.map((x, i) => x + other[i] * noise));
}

function api(method: 'get' | 'post' | 'put', path: string, token: string, device?: string) {
  const r = request(http)[method](path).set('Authorization', `Bearer ${token}`);
  return device ? r.set('X-Device-Id', device) : r;
}

async function registerFace(id: string, token: string, device: string): Promise<void> {
  await api('post', '/me/face', token, device).send({ face: faceOf(id) }).expect(201);
}

/** Buổi mẫu đang diễn ra và token giảng viên của buổi đó */
async function currentSession(token: string): Promise<{ session: Json; gv: string }> {
  const gv = await login('gv@qrclass.app');
  // Ghi thẳng một buổi mẫu, để test không phụ thuộc giờ chạy có gần giờ lớp thật hay không
  const now = new Date();
  const minute = now.getHours() * 60 + now.getMinutes();
  const key = day(now).replaceAll('-', '');
  if (!(await db.one(`SELECT 1 FROM demo_sessions WHERE day = $1 AND start_minute + minutes > $2`, [key, minute + 5]))) {
    await db.query(`INSERT INTO demo_sessions (day, start_minute, course_code, minutes) VALUES ($1, $2, 'MOB301', 120)`, [key, minute]);
  }
  const list = (await api('get', `/sessions?from=${day(now)}&to=${day(now)}`, token).expect(200)).body.data;
  const session = list.find((s: Json) => s.isDemo && Date.parse(s.start) <= Date.now() && Date.now() < Date.parse(s.end));
  expect(session).toBeDefined();
  return { session, gv };
}

async function qrOf(session: Json, gv: string): Promise<string> {
  return (await api('get', `/sessions/${session.id}/qr`, gv).expect(200)).body.data.token;
}

function day(d: Date): string {
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

/** Mở WebSocket và gom mọi tin nhắn nhận được */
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
  app = await createApp();
  await app.listen(0, '127.0.0.1');
  http = app.getHttpServer();
  port = (http.address() as AddressInfo).port;
  db = app.get(DbService);
});

afterAll(async () => {
  await app.close();
});

describe('Hạ tầng', () => {
  it('health trả ok', async () => {
    const res = await request(http).get('/health').expect(200);
    expect(res.body.data.ok).toBe(true);
  });

  it('dữ liệu mẫu có 15 tài khoản và lịch sử 14 ngày', async () => {
    const users = await db.query<Json>('SELECT count(*) AS n FROM users');
    expect(users[0].n).toBe(15);
    const att = await db.query<Json>('SELECT count(*) AS n FROM attendance');
    expect(att[0].n).toBeGreaterThan(50);
  });

  it('mọi API trả cùng khung status, message, code, data', async () => {
    const good = await request(http).get('/health').expect(200);
    expect(good.body).toMatchObject({ status: true, message: '', code: '', data: { ok: true } });
    const res = await request(http).get('/sessions').expect(401);
    expect(res.body).toEqual({
      status: false,
      message: 'Phiên đăng nhập đã hết, hãy đăng nhập lại.',
      code: 'AUTH_REQUIRED',
      data: null,
    });
    const nf = await request(http).get('/khong-co').expect(404);
    expect(nf.body.code).toBe('NOT_FOUND');
  });
});

describe('Bước 1: đăng nhập và gắn thiết bị', () => {
  it('sai mật khẩu bị từ chối', async () => {
    const res = await request(http)
      .post('/auth/login')
      .send({ email: 'sv@qrclass.app', password: 'sai', deviceId: 'x' })
      .expect(401);
    expect(res.body.code).toBe('AUTH_INVALID_CREDENTIALS');
  });

  it('sinh viên thiếu mã thiết bị thì không đăng nhập được', async () => {
    const res = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456' })
      .expect(400);
    expect(res.body.code).toBe('DEVICE_REQUIRED');
  });

  it('máy thứ hai bị chặn, đổi máy cần giảng viên duyệt', async () => {
    await login('sv2@qrclass.app', 'phone-A');
    // Máy A đăng nhập lại vẫn được
    await login('sv2@qrclass.app', 'phone-A');

    const blocked = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(403);
    expect(blocked.body.code).toBe('DEVICE_MISMATCH');

    const req = await request(http)
      .post('/auth/device-change')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(201);
    expect(req.body.data.status).toBe('pending');

    const pending = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-B' })
      .expect(409);
    expect(pending.body.code).toBe('DEVICE_CHANGE_PENDING');

    // Sinh viên không xem được danh sách yêu cầu
    const sv = await login('sv2@qrclass.app', 'phone-A');
    await request(http).get('/device-changes').set('Authorization', `Bearer ${sv}`).expect(403);

    const gv = await login('gv@qrclass.app');
    const list = await request(http)
      .get('/device-changes')
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    const mine = list.body.data.find((r: Json) => r.id === req.body.data.id);
    expect(mine.studentName).toBe('Trần Minh Anh');

    await request(http)
      .post(`/device-changes/${req.body.data.id}/approve`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);

    await login('sv2@qrclass.app', 'phone-B');
    const old = await request(http)
      .post('/auth/login')
      .send({ email: 'sv2@qrclass.app', password: '123456', deviceId: 'phone-A' })
      .expect(403);
    expect(old.body.code).toBe('DEVICE_MISMATCH');
  });

  it('GET /me trả thông tin người đăng nhập', async () => {
    const t = await login('sv@qrclass.app', 'dev-sv1');
    const res = await request(http).get('/me').set('Authorization', `Bearer ${t}`).expect(200);
    expect(res.body.data).toMatchObject({ id: 'sv1', role: 'student', name: 'Nguyễn Quốc Thái' });
  });
});

describe('Bước 2: QR do server ký, điểm danh, bảng trực tiếp, trang chiếu', () => {
  let session: Json;
  let gv: string;
  let sv1: string;

  beforeAll(async () => {
    sv1 = await login('sv@qrclass.app', 'dev-sv1');
    ({ session, gv } = await currentSession(sv1));
  });

  it('chưa mở thì không lấy được mã và không điểm danh được', async () => {
    const qr = await request(http)
      .get(`/sessions/${session.id}/qr`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(409);
    expect(qr.body.code).toBe('SESSION_NOT_OPEN');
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
    expect(res.body.code).toBe('AUTH_FORBIDDEN');
  });

  it('luồng đầy đủ: trang chiếu, mở phiên, quét, bảng trực tiếp, đóng phiên', async () => {
    // Trang chiếu tạo mã ghép và chờ
    const pairing = await request(http).post('/displays').expect(201);
    expect(pairing.body.data.code).toMatch(/^\d{6}$/);
    expect(pairing.body.data.pairingSvg).toContain('<svg');
    const display = await openSocket();
    display.ws.send(
      JSON.stringify({
        event: 'display',
        data: { displayId: pairing.body.data.displayId, secret: pairing.body.data.secret },
      }),
    );
    expect((await display.next('display.waiting')).code).toBe(pairing.body.data.code);

    // Giảng viên theo dõi bảng trực tiếp
    const board = await openSocket();
    board.ws.send(JSON.stringify({ event: 'auth', data: { token: gv } }));
    await board.next('auth.ok');
    board.ws.send(JSON.stringify({ event: 'watch', data: { sessionId: session.id } }));
    expect((await board.next('session.state')).isOpen).toBe(false);
    await board.next('attendance');

    // Mã ghép sai thì bị từ chối, mã đúng thì ghép được (kể cả dạng QR "QRCP|...")
    const bad = await request(http)
      .post(`/sessions/${session.id}/displays`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ code: '000000' === pairing.body.data.code ? '111111' : '000000' })
      .expect(404);
    expect(bad.body.code).toBe('PAIRING_INVALID');
    await request(http)
      .post(`/sessions/${session.id}/displays`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ code: `QRCP|${pairing.body.data.code}` })
      .expect(200);
    const paired = await display.next('display.paired');
    expect(paired.isOpen).toBe(false);
    expect((await display.next('display.count')).roster).toBe(12);

    // Mở điểm danh: bảng và trang chiếu đều nhận
    await request(http)
      .post(`/sessions/${session.id}/open`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect((await board.next('session.state', (d) => d.isOpen)).isOpen).toBe(true);
    const shown = await display.next('display.qr');
    expect(shown.svg).toContain('<svg');
    expect(shown.slotSeconds).toBe(20);

    // Mã do server ký, app không giữ khóa
    const ticket = (
      await request(http)
        .get(`/sessions/${session.id}/qr`)
        .set('Authorization', `Bearer ${gv}`)
        .expect(200)
    ).body.data;
    expect(ticket.token).toMatch(/^QRC2\|/);
    expect(Date.parse(ticket.expiresAt)).toBeGreaterThan(Date.now());
    expect(ticket.validForMs).toBeGreaterThan(0);
    expect(ticket.validForMs).toBeLessThanOrEqual(20_000);

    // Chưa đăng ký khuôn mặt thì chưa điểm danh được
    const noFace = await api('post', '/checkins/scan', sv1, 'dev-sv1')
      .send({ token: ticket.token })
      .expect(409);
    expect(noFace.body.code).toBe('FACE_NOT_REGISTERED');
    await registerFace('sv1', sv1, 'dev-sv1');

    // Quét đúng thì được giữ chỗ, chưa ghi nhận
    const scan = await api('post', '/checkins/scan', sv1, 'dev-sv1')
      .send({ token: ticket.token })
      .expect(200);
    expect(scan.body.data.seconds).toBe(60);
    expect(scan.body.data.session.id).toBe(session.id);
    const before = await api('get', `/sessions/${session.id}/attendance`, gv).expect(200);
    expect(before.body.data).toHaveLength(0);

    // Mặt người khác bị từ chối, đúng mặt mới ghi nhận
    const wrong = await api('post', '/checkins', sv1, 'dev-sv1')
      .send({ ticket: scan.body.data.ticket, face: faceOf('nguoi-khac') })
      .expect(403);
    expect(wrong.body.code).toBe('FACE_MISMATCH');
    const ok = await api('post', '/checkins', sv1, 'dev-sv1')
      .send({ ticket: scan.body.data.ticket, face: faceOf('sv1', 0.6) })
      .expect(201);
    expect(['present', 'late']).toContain(ok.body.data.status);
    expect(ok.body.data.studentName).toBe('Nguyễn Quốc Thái');

    const update = await board.next('attendance', (d) =>
      d.records.some((r: Json) => r.studentId === 'sv1'),
    );
    expect(update.sessionId).toBe(session.id);
    expect((await display.next('display.count', (d) => d.attended >= 1)).attended).toBe(1);

    // Gửi lại lượt cũ hoặc quét lại: đã điểm danh
    const again = await api('post', '/checkins', sv1, 'dev-sv1')
      .send({ ticket: scan.body.data.ticket, face: faceOf('sv1') })
      .expect(409);
    expect(again.body.code).toBe('ALREADY_CHECKED_IN');
    const dup = await api('post', '/checkins/scan', sv1, 'dev-sv1')
      .send({ token: ticket.token })
      .expect(409);
    expect(dup.body.code).toBe('ALREADY_CHECKED_IN');

    // Sinh viên khác: chữ ký sai, mã hết hạn, sai máy
    const sv3 = await login('sv3@qrclass.app', 'dev-sv3');
    await registerFace('sv3', sv3, 'dev-sv3');
    const parts = ticket.token.split('|');
    const forged = `${parts[0]}|${parts[1]}|${parts[2]}|${'A'.repeat(22)}`;
    const r1 = await request(http)
      .post('/checkins/scan')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: forged })
      .expect(400);
    expect(r1.body.code).toBe('QR_INVALID');

    const secret = (
      await db.query<Json>('SELECT secret FROM session_state WHERE session_id = $1', [session.id])
    )[0].secret as string;
    const oldSlot = Number(parts[2]) - 3;
    const oldSig = createHmac('sha256', secret)
      .update(`${session.id}:${oldSlot}`)
      .digest('base64url')
      .slice(0, 22);
    const r2 = await request(http)
      .post('/checkins/scan')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: `QRC2|${session.id}|${oldSlot}|${oldSig}` })
      .expect(410);
    expect(r2.body.code).toBe('QR_EXPIRED');

    const fresh = (
      await request(http)
        .get(`/sessions/${session.id}/qr`)
        .set('Authorization', `Bearer ${gv}`)
        .expect(200)
    ).body.data.token;
    const r3 = await request(http)
      .post('/checkins/scan')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'may-khac')
      .send({ token: fresh })
      .expect(403);
    expect(r3.body.code).toBe('DEVICE_MISMATCH');

    const r4 = await request(http)
      .post('/checkins/scan')
      .set('Authorization', `Bearer ${sv3}`)
      .send({ token: 'chu-khong-phai-ma' })
      .expect(400);
    expect(r4.body.code).toBe('QR_INVALID');

    // Giảng viên sửa tay: lưu người sửa
    const edited = await request(http)
      .put(`/sessions/${session.id}/attendance/sv3`)
      .set('Authorization', `Bearer ${gv}`)
      .send({ status: 'excused' })
      .expect(200);
    expect(edited.body.data).toMatchObject({ status: 'excused', manual: true });
    expect(edited.body.data.editedByName).toBeTruthy();

    const list = await request(http)
      .get(`/sessions/${session.id}/attendance`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect(list.body.data.map((r: Json) => r.studentId).sort()).toEqual(['sv1', 'sv3']);

    // Đóng: trang chiếu báo đóng, quét bị từ chối
    await request(http)
      .post(`/sessions/${session.id}/close`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    await display.next('display.closed');
    const r5 = await request(http)
      .post('/checkins/scan')
      .set('Authorization', `Bearer ${sv3}`)
      .set('X-Device-Id', 'dev-sv3')
      .send({ token: fresh })
      .expect(409);
    expect(r5.body.code).toBe('SESSION_NOT_OPEN');

    display.ws.close();
    board.ws.close();
  });

  it('bảng trực tiếp: gửi "auth" và "watch" liền nhau như app vẫn nhận được dữ liệu', async () => {
    const board = await openSocket();
    board.ws.send(JSON.stringify({ event: 'auth', data: { token: gv } }));
    board.ws.send(JSON.stringify({ event: 'watch', data: { sessionId: session.id } }));
    const first = await board.next('attendance');
    expect(first.records).toHaveLength(2);
    expect(board.messages.some((m) => m.event === 'error')).toBe(false);
    board.ws.close();
  });

  it('sinh viên xem được lịch sử của mình, giảng viên xem được danh sách lớp', async () => {
    const hist = await request(http)
      .get('/me/attendance')
      .set('Authorization', `Bearer ${sv1}`)
      .expect(200);
    expect(hist.body.data.length).toBeGreaterThan(1);
    expect(hist.body.data.every((r: Json) => r.studentId === 'sv1')).toBe(true);

    const roster = await request(http)
      .get('/roster')
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    expect(roster.body.data).toHaveLength(12);
    expect(roster.body.data[0].id).toBe('sv1');
  });

  it('lấy buổi theo id và kiểm tra khoảng ngày', async () => {
    const one = await request(http)
      .get(`/sessions/${session.id}`)
      .set('Authorization', `Bearer ${sv1}`)
      .expect(200);
    expect(one.body.data.id).toBe(session.id);
    const bad = await request(http)
      .get('/sessions?from=2026-01-01&to=2026-12-31')
      .set('Authorization', `Bearer ${sv1}`)
      .expect(400);
    expect(bad.body.code).toBe('VALIDATION_FAILED');
  });

  it('trang chiếu được phục vụ tại /present', async () => {
    const res = await request(http).get('/present').expect(200);
    expect(res.text).toContain('QRClass · Màn chiếu');
  });
});

describe('Xác thực khuôn mặt khi điểm danh', () => {
  let session: Json;
  let gv: string;
  let sv2: string;

  beforeAll(async () => {
    sv2 = await login('sv2@qrclass.app', 'phone-B');
    ({ session, gv } = await currentSession(sv2));
    await registerFace('sv2', sv2, 'phone-B');
    await api('post', `/sessions/${session.id}/open`, gv).expect(200);
  });

  const scan = async () =>
    (
      await api('post', '/checkins/scan', sv2, 'phone-B')
        .send({ token: await qrOf(session, gv) })
        .expect(200)
    ).body.data.ticket as string;

  it('thử sai quá 5 lần thì phải quét lại mã, kể cả khi gửi dồn cùng lúc', async () => {
    const ticket = await scan();
    const tries = await Promise.all(
      Array.from({ length: 8 }, () =>
        api('post', '/checkins', sv2, 'phone-B').send({ ticket, face: faceOf('la') }),
      ),
    );
    const codes = tries.map((r) => r.body.code);
    expect(codes.filter((c) => c === 'FACE_MISMATCH')).toHaveLength(5);
    expect(codes.filter((c) => c === 'FACE_TOO_MANY_TRIES')).toHaveLength(3);
    const locked = await api('post', '/checkins', sv2, 'phone-B')
      .send({ ticket, face: faceOf('sv2') })
      .expect(429);
    expect(locked.body.code).toBe('FACE_TOO_MANY_TRIES');
  });

  it('lượt quét chỉ dùng được cho đúng người, đúng máy và trong 60 giây', async () => {
    const ticket = await scan();
    const sv3 = await login('sv3@qrclass.app', 'dev-sv3');
    const stolen = await api('post', '/checkins', sv3, 'dev-sv3')
      .send({ ticket, face: faceOf('sv3') })
      .expect(410);
    expect(stolen.body.code).toBe('CHECKIN_EXPIRED');
    const device = await api('post', '/checkins', sv2, 'may-la')
      .send({ ticket, face: faceOf('sv2') })
      .expect(403);
    expect(device.body.code).toBe('DEVICE_MISMATCH');
    await db.query('UPDATE checkin_tickets SET expires_at = $2 WHERE id = $1', [
      ticket,
      new Date(Date.now() - 1),
    ]);
    const late = await api('post', '/checkins', sv2, 'phone-B')
      .send({ ticket, face: faceOf('sv2') })
      .expect(410);
    expect(late.body.code).toBe('CHECKIN_EXPIRED');
  });

  it('mã QR đổi trong lúc chụp mặt vẫn điểm danh được, tính theo giờ quét', async () => {
    const ticket = await scan();
    const scannedAt = new Date(Date.now() - 40_000);
    await db.query('UPDATE checkin_tickets SET scanned_at = $2 WHERE id = $1', [ticket, scannedAt]);
    const ok = await api('post', '/checkins', sv2, 'phone-B')
      .send({ ticket, face: faceOf('sv2', 0.5) })
      .expect(201);
    expect(ok.body.data.checkedAt).toBe(scannedAt.toISOString());
  });

  it('dữ liệu khuôn mặt gửi sai dạng bị từ chối', async () => {
    for (const face of [undefined, [1, 2], Array(256).fill(0), Array(256).fill('x'), Array(256).fill(9)]) {
      const r = await api('post', '/me/face', sv2, 'phone-B').send({ face }).expect(400);
      expect(r.body.code).toBe('VALIDATION_FAILED');
    }
  });
});

describe('Đăng ký và đổi khuôn mặt', () => {
  it('đổi khuôn mặt chỉ có hiệu lực khi giảng viên duyệt', async () => {
    const sv4 = await login('sv4@qrclass.app', 'dev-sv4');
    const gv = await login('gv@qrclass.app');
    const status = async () => (await api('get', '/me/face', sv4).expect(200)).body.data;
    const matched = async (face: number[]) =>
      (await api('post', '/me/face/verify', sv4).send({ face }).expect(200)).body.data.matched;
    const mine = async () =>
      (await api('get', '/face-changes', gv).expect(200)).body.data.filter((r: Json) => r.studentId === 'sv4');

    expect(await status()).toEqual({ registered: false, changePending: false });
    const other = await api('post', '/me/face', sv4, 'may-la').send({ face: faceOf('sv4') }).expect(403);
    expect(other.body.code).toBe('DEVICE_MISMATCH');
    await registerFace('sv4', sv4, 'dev-sv4');
    expect(await status()).toEqual({ registered: true, changePending: false });

    // Đăng ký lại hai lần: vẫn dùng mặt cũ, chỉ có một yêu cầu chờ duyệt
    for (let i = 0; i < 2; i++) {
      await api('post', '/me/face', sv4, 'dev-sv4').send({ face: faceOf('sv4-moi') }).expect(201);
    }
    expect(await status()).toEqual({ registered: true, changePending: true });
    expect(await matched(faceOf('sv4-moi'))).toBe(false);
    expect(await matched(faceOf('sv4', 0.5))).toBe(true);
    expect(await mine()).toHaveLength(1);

    // Sinh viên không tự duyệt được. Từ chối thì giữ mặt cũ
    const id = (await mine())[0].id;
    await api('post', `/face-changes/${id}/approve`, sv4).expect(403);
    await api('post', `/face-changes/${id}/reject`, gv).expect(200);
    expect(await matched(faceOf('sv4'))).toBe(true);

    await api('post', '/me/face', sv4, 'dev-sv4').send({ face: faceOf('sv4-moi') }).expect(201);
    await api('post', `/face-changes/${(await mine())[0].id}/approve`, gv).expect(200);
    expect(await matched(faceOf('sv4-moi'))).toBe(true);
    expect(await matched(faceOf('sv4'))).toBe(false);
    const gone = await api('post', `/face-changes/${id}/approve`, gv).expect(404);
    expect(gone.body.code).toBe('FACE_CHANGE_NOT_FOUND');
  });

  it('cơ sở dữ liệu chỉ chứa bản mã hóa và không dùng chung được giữa hai tài khoản', async () => {
    const [row] = await db.query<Json>(`SELECT embedding FROM faces WHERE user_id = 'sv4'`);
    const stored = Buffer.from(row.embedding);
    expect(stored).toHaveLength(12 + 256 * 4 + 16);
    const plain = Buffer.from(Float32Array.from(faceOf('sv4-moi')).buffer);
    expect(stored.includes(plain.subarray(0, 16))).toBe(false);

    // Chép dữ liệu của sv4 sang sv5: không giải mã được, phải đăng ký lại
    const sv5 = await login('sv5@qrclass.app', 'dev-sv5');
    await registerFace('sv5', sv5, 'dev-sv5');
    await db.query(`UPDATE faces SET embedding = $1 WHERE user_id = 'sv5'`, [stored]);
    const r = await api('post', '/me/face/verify', sv5).send({ face: faceOf('sv4-moi') }).expect(409);
    expect(r.body.code).toBe('FACE_NOT_REGISTERED');
  });
});

describe('Buổi mẫu', () => {
  const at = (d: number, h: number, m: number) => new Date(2027, 0, d, h, m);
  const row = async (id: string) => (await db.one<UserRow>('SELECT * FROM users WHERE id = $1', [id]))!;
  const demos = async (now: Date) => (await app.get(ScheduleService).forDay(now)).filter((s) => s.isDemo);

  it('có khi không có lớp, dài 2 tiếng, không tạo trùng, chỉ cho giảng viên đã chọn', async () => {
    const demo = app.get(DemoService);
    const gv1 = await row('gv1');
    // Chủ nhật 03/01/2027 không có buổi nào trong thời khóa biểu
    await demo.ensure(await row('gv2'), at(3, 14, 54));
    await demo.ensure(await row('sv2'), at(3, 14, 54));
    expect(await demos(at(3, 14, 54))).toEqual([]);

    await Promise.all([1, 2, 3, 4].map(() => demo.ensure(gv1, at(3, 14, 54))));
    await demo.ensure(gv1, at(3, 16, 53));
    const [first, ...rest] = await demos(at(3, 15, 0));
    expect(rest).toEqual([]);
    expect(first).toMatchObject({ id: 'MOB301-20270103-1454', start: at(3, 14, 54), end: at(3, 16, 54) });
    expect(first.courseName).toMatch(/^Buổi mẫu: /);
    await demo.ensure(gv1, at(3, 16, 54));
    expect((await demos(at(3, 17, 0))).map((s) => s.id)).toEqual(['MOB301-20270103-1454', 'MOB301-20270103-1654']);
  });

  it('nhường giờ cho lớp thật: đang học thì không có, sắp học thì kết thúc đúng giờ vào lớp', async () => {
    const schedule = app.get(ScheduleService);
    const gv1 = await row('gv1');
    const real = (await schedule.forUser(gv1, at(4, 0, 0), at(10, 0, 0))).find((s) => !s.isDemo && s.start.getHours() >= 1)!;
    const before = new Date(real.start.getTime() - 40 * 60_000);
    await app.get(DemoService).ensure(gv1, new Date(real.start.getTime() + 60_000));
    expect(await demos(real.start)).toEqual([]);
    await app.get(DemoService).ensure(gv1, before);
    expect((await demos(before)).map((s) => [s.start, s.end])).toEqual([[before, real.start]]);
  });

  it('không quét thì không bị tính vắng, quét rồi thì ghi rõ là buổi mẫu, sang ngày khác thì xóa sạch', async () => {
    const sv3 = await login('sv3@qrclass.app', 'dev-sv3');
    const gv = await login('gv@qrclass.app');
    const id = 'MOB301-20201201-1000';
    await db.query(`INSERT INTO demo_sessions (day, start_minute, course_code, minutes) VALUES ('20201201', 600, 'MOB301', 60)`);
    await db.query(`INSERT INTO session_state (session_id, is_open, secret, opened_at) VALUES ($1, true, 'x', now())`, [id]);
    const mine = async () =>
      (await api('get', '/me/attendance', sv3).expect(200)).body.data.filter((r: Json) => r.sessionId === id);
    expect(await mine()).toEqual([]);
    await api('put', `/sessions/${id}/attendance/sv3`, gv).send({ status: 'present' }).expect(200);
    expect(await mine()).toMatchObject([{ status: 'present', isDemo: true }]);

    await app.get(DemoService).ensure(await row('gv1'), at(17, 9, 0));
    expect(await mine()).toEqual([]);
    await api('get', `/sessions/${id}`, sv3).expect(404);
    expect(await db.query('PRAGMA foreign_key_check')).toEqual([]);
  });

  it('giảng viên mở app thì điện thoại sinh viên hiện buổi mẫu ngay', async () => {
    const sv2 = await login('sv2@qrclass.app', 'phone-B');
    const phone = await openSocket();
    phone.ws.send(JSON.stringify({ event: 'auth', data: { token: sv2 } }));
    await phone.next('auth.ok');
    await app.get(DemoService).ensure(await row('gv1'), at(24, 9, 0));
    await phone.next('changed', (d) => d.topic === 'schedule');
    phone.ws.close();
  });
});

describe('Nhiều sinh viên quét cùng lúc', () => {
  it('9 sinh viên, mỗi người gửi 2 lần cùng lúc: mỗi người đúng một lượt', async () => {
    const students = Array.from({ length: 9 }, (_, i) => `sv${i + 4}`);
    const tokens = await Promise.all(students.map((s) => login(`${s}@qrclass.app`, `dev-${s}`)));
    const { session, gv } = await currentSession(tokens[0]);
    await Promise.all(
      students.map((id) => db.query('DELETE FROM faces WHERE user_id = $1', [id])),
    );
    await Promise.all(students.map((id, i) => registerFace(id, tokens[i], `dev-${id}`)));
    await api('post', `/sessions/${session.id}/open`, gv).expect(200);
    const token = await qrOf(session, gv);
    const tickets = await Promise.all(
      students.map(
        async (id, i) =>
          (await api('post', '/checkins/scan', tokens[i], `dev-${id}`).send({ token }).expect(200)).body.data
            .ticket,
      ),
    );

    const results = await Promise.all(
      [...students, ...students].map((id, i) => {
        const k = i % students.length;
        return api('post', '/checkins', tokens[k], `dev-${id}`).send({
          ticket: tickets[k],
          face: faceOf(id, 0.4),
        });
      }),
    );
    expect(results.filter((r) => r.status === 201)).toHaveLength(9);
    const rejected = results.filter((r) => r.status !== 201);
    expect(rejected.map((r) => r.body.code)).toEqual(Array(9).fill('ALREADY_CHECKED_IN'));

    const list = await request(http)
      .get(`/sessions/${session.id}/attendance`)
      .set('Authorization', `Bearer ${gv}`)
      .expect(200);
    const ids = list.body.data.map((r: Json) => r.studentId);
    expect(students.every((s) => ids.filter((x: string) => x === s).length === 1)).toBe(true);
  });
});

const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(200_000, 7)]);

/** Buổi sắp tới gần nhất của giảng viên [gvId], tìm trong 8 ngày */
async function upcoming(token: string, gvId: string): Promise<Json> {
  const to = new Date(Date.now() + 8 * 86_400_000);
  const list = (await api('get', `/sessions?from=${day(new Date())}&to=${day(to)}`, token).expect(200)).body.data;
  const s = list.find((x: Json) => x.lecturerId === gvId && Date.parse(x.start) > Date.now());
  expect(s).toBeDefined();
  return s;
}

describe('Đơn nghỉ', () => {
  it('gửi, xem ảnh, duyệt thì ghi có phép; từ chối phải có lý do và gửi lại được', async () => {
    const sv6 = await login('sv6@qrclass.app', 'dev-sv6');
    const sv7 = await login('sv7@qrclass.app', 'dev-sv7');
    const gv = await login('gv@qrclass.app');
    const gv2 = await login('gv2@qrclass.app');
    const s = await upcoming(sv6, 'gv1');
    const live = await openSocket();
    live.ws.send(JSON.stringify({ event: 'auth', data: { token: gv } }));
    await live.next('auth.ok');

    const send = (token: string, body: Json) => api('post', '/leaves', token).send(body);
    const made = await send(sv6, {
      sessionId: s.id,
      reason: 'Em đi khám bệnh',
      images: [JPEG.toString('base64')],
    }).expect(201);
    expect(made.body.data.status).toBe('pending');
    // Đủ thông tin để in đơn; phần tự điền không gửi thì để trống
    expect(made.body.data).toMatchObject({
      studentCode: '2280601305',
      department: 'Khoa Công nghệ thông tin',
      lecturerName: s.lecturerName,
      courseCode: s.courseCode,
      className: '',
      phone: '',
      place: '',
    });
    expect((await live.next('changed')).topic).toBe('leave');
    const twice = await send(sv6, { sessionId: s.id, reason: 'Gửi lại lần nữa' }).expect(409);
    expect(twice.body.code).toBe('LEAVE_EXISTS');

    // Ảnh chỉ người gửi và giảng viên của buổi xem được
    const path = made.body.data.attachments[0];
    const img = await api('get', path, gv).expect(200);
    expect(img.headers['content-type']).toContain('image/jpeg');
    expect(Buffer.compare(img.body, JPEG)).toBe(0);
    await api('get', path, sv7).expect(404);
    await api('get', path, gv2).expect(404);
    expect((await api('get', '/leaves', gv2).expect(200)).body.data).toHaveLength(0);

    await api('post', `/leaves/${made.body.data.id}/approve`, sv6).expect(403);
    await api('post', `/leaves/${made.body.data.id}/approve`, gv2).expect(404);
    await api('post', `/leaves/${made.body.data.id}/reject`, gv).send({}).expect(400);
    const no = await api('post', `/leaves/${made.body.data.id}/reject`, gv).send({ note: 'Thiếu giấy khám' }).expect(200);
    expect(no.body.data.note).toBe('Thiếu giấy khám');
    await api('post', `/leaves/${made.body.data.id}/approve`, gv).expect(404);

    const again = await send(sv6, { sessionId: s.id, reason: 'Em bổ sung giấy khám' }).expect(201);
    await api('post', `/leaves/${again.body.data.id}/approve`, gv).expect(200);
    const records = (await api('get', `/sessions/${s.id}/attendance`, gv).expect(200)).body.data;
    expect(records.find((r: Json) => r.studentId === 'sv6')).toMatchObject({
      status: 'excused',
      editedById: 'gv1',
    });

    // Rút đơn: chỉ khi còn chờ, và chỉ đơn của mình
    const info = { className: '22DTHA1', phone: '0900000000', place: 'TP. Hồ Chí Minh' };
    const mine = await send(sv7, { sessionId: s.id, reason: 'Nhầm buổi rồi', ...info }).expect(201);
    expect(mine.body.data).toMatchObject(info);
    await send(sv7, { sessionId: s.id, reason: 'Lớp quá dài', className: 'x'.repeat(31) }).expect(400);
    await request(http).delete(`/leaves/${mine.body.data.id}`).set('Authorization', `Bearer ${sv6}`).expect(404);
    await request(http).delete(`/leaves/${mine.body.data.id}`).set('Authorization', `Bearer ${sv7}`).expect(200);
    await request(http).delete(`/leaves/${again.body.data.id}`).set('Authorization', `Bearer ${sv6}`).expect(404);
    live.ws.close();
  });

  it('từ chối tệp không phải ảnh, quá nhiều ảnh, và nội dung quá lớn ở đường khác', async () => {
    const sv7 = await login('sv7@qrclass.app', 'dev-sv7');
    const s = await upcoming(sv7, 'gv1');
    const send = (images: unknown) =>
      api('post', '/leaves', sv7).send({ sessionId: s.id, reason: 'Lý do hợp lệ', images });
    await send([Buffer.from('<html>').toString('base64')]).expect(400);
    await send(Array(4).fill(JPEG.toString('base64'))).expect(400);
    const big = await request(http).post('/auth/login').send({ email: 'x'.repeat(200_000) }).expect(413);
    expect(big.body.code).toBe('VALIDATION_FAILED');
  });

  it('không gửi được cho buổi đã qua', async () => {
    const sv7 = await login('sv7@qrclass.app', 'dev-sv7');
    const from = new Date(Date.now() - 8 * 86_400_000);
    const list = (await api('get', `/sessions?from=${day(from)}&to=${day(new Date())}`, sv7)).body.data;
    const ended = list.find((x: Json) => Date.parse(x.end) < Date.now());
    const r = await api('post', '/leaves', sv7).send({ sessionId: ended.id, reason: 'Xin nghỉ bù' }).expect(409);
    expect(r.body.code).toBe('SESSION_ENDED');
  });
});

describe('Đơn xin nghỉ dạy', () => {
  const makeup = (days: number, hour: number) => {
    const d = new Date();
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + days, hour).toISOString();
  };

  it('giảng viên tạo, xem và xóa đơn của mình', async () => {
    const gv = await login('gv@qrclass.app');
    const gv2 = await login('gv2@qrclass.app');
    const sv7 = await login('sv7@qrclass.app', 'dev-sv7');
    const s = await upcoming(gv, 'gv1');
    const body = {
      sessionId: s.id,
      reason: 'Đi công tác',
      makeupStart: makeup(20, 22),
      makeupRoom: 'A1-02.01',
      place: 'TP. Hồ Chí Minh',
    };
    const send = (token: string, change: Json = {}) =>
      api('post', '/teaching-leaves', token).send({ ...body, ...change });

    await send(sv7).expect(403);
    await send(gv2).expect(404);
    await send(gv, { reason: 'Ốm' }).expect(400);
    await send(gv, { makeupStart: 'hôm nào đó' }).expect(400);
    await send(gv, { makeupStart: makeup(-1, 8) }).expect(400);
    await send(gv, { makeupRoom: '' }).expect(400);

    const made = await send(gv).expect(201);
    expect(made.body.data).toMatchObject({
      lecturerCode: 'GV0123',
      courseCode: s.courseCode,
      sessionStart: s.start,
      sessionEnd: s.end,
      makeupStart: body.makeupStart,
      phone: '',
    });
    expect((await send(gv).expect(409)).body.code).toBe('LEAVE_EXISTS');

    expect((await api('get', '/teaching-leaves', gv).expect(200)).body.data).toHaveLength(1);
    expect((await api('get', '/teaching-leaves', gv2).expect(200)).body.data).toHaveLength(0);
    await api('get', '/teaching-leaves', sv7).expect(403);

    const remove = (token: string) =>
      request(http).delete(`/teaching-leaves/${made.body.data.id}`).set('Authorization', `Bearer ${token}`);
    await remove(gv2).expect(404);
    await remove(gv).expect(200);
    await remove(gv).expect(404);
  });

  it('không cho dạy bù trùng giờ lớp khác', async () => {
    const gv = await login('gv@qrclass.app');
    const to = new Date(Date.now() + 10 * 86_400_000);
    const list = (await api('get', `/sessions?from=${day(new Date())}&to=${day(to)}`, gv).expect(200)).body.data;
    const next = list.filter((x: Json) => Date.parse(x.start) > Date.now());
    const r = await api('post', '/teaching-leaves', gv)
      .send({ sessionId: next[0].id, reason: 'Đi công tác', makeupStart: next[1].start, makeupRoom: 'A1' })
      .expect(400);
    expect(r.body.message).toContain('trùng');
  });
});

describe('Điểm danh bất ngờ', () => {
  it('sinh viên nhận ngay, server tự so khuôn mặt, chỉ thấy kết quả của mình', async () => {
    const sv8 = await login('sv8@qrclass.app', 'dev-sv8');
    const sv9 = await login('sv9@qrclass.app', 'dev-sv9');
    const { session, gv } = await currentSession(sv8);
    const phone = await openSocket();
    phone.ws.send(JSON.stringify({ event: 'auth', data: { token: sv8 } }));
    await phone.next('auth.ok');

    await api('post', `/sessions/${session.id}/surprise`, sv8).expect(403);
    const [a, b] = await Promise.all([
      api('post', `/sessions/${session.id}/surprise`, gv).expect(201),
      api('post', `/sessions/${session.id}/surprise`, gv).expect(201),
    ]);
    expect(a.body.data.id).toBe(b.body.data.id);
    expect(a.body.data.remainingMs).toBeGreaterThan(55_000);
    await phone.next('changed', (d) => d.topic === 'surprise');

    const id = a.body.data.id;
    expect((await api('get', '/surprise', sv8).expect(200)).body.data.map((x: Json) => x.id)).toEqual([id]);
    const verify = (token: string, device: string, face: number[]) =>
      api('post', `/surprise/${id}/verify`, token, device).send({ face });
    expect((await verify(sv8, 'dev-sv8', faceOf('la')).expect(403)).body.code).toBe('FACE_MISMATCH');
    expect((await verify(sv8, 'may-khac', faceOf('sv8')).expect(403)).body.code).toBe('DEVICE_MISMATCH');
    const ok = await verify(sv8, 'dev-sv8', faceOf('sv8', 0.4)).expect(200);
    expect(ok.body.data.responses).toHaveLength(1);
    expect((await api('get', '/surprise', sv8).expect(200)).body.data).toEqual([]);

    // sv9 không thấy ai đã xác thực; giảng viên thấy
    expect((await api('get', `/surprise/${id}`, sv9).expect(200)).body.data.responses).toEqual([]);
    const seen = (await api('get', `/sessions/${session.id}/surprise`, gv).expect(200)).body.data[0];
    expect(seen.responses.map((r: Json) => r.studentId)).toEqual(['sv8']);

    await db.query('UPDATE surprise_checks SET expires_at = $2 WHERE id = $1', [id, new Date(Date.now() - 1)]);
    expect((await verify(sv9, 'dev-sv9', faceOf('sv9')).expect(410)).body.code).toBe('SURPRISE_EXPIRED');
    phone.ws.close();
  });
});

describe('Chống gian lận và số liệu', () => {
  it('đăng ký mặt giống tài khoản khác thì phải chờ duyệt', async () => {
    await db.query(`DELETE FROM faces WHERE user_id IN ('sv10', 'sv11')`);
    const sv10 = await login('sv10@qrclass.app', 'dev-sv10');
    const sv11 = await login('sv11@qrclass.app', 'dev-sv11');
    const gv = await login('gv@qrclass.app');
    await registerFace('sv10', sv10, 'dev-sv10');
    const r = await api('post', '/me/face', sv11, 'dev-sv11').send({ face: faceOf('sv10', 0.3) }).expect(201);
    expect(r.body.data).toEqual({ registered: false, changePending: true });
    const req = (await api('get', '/face-changes', gv).expect(200)).body.data.find((x: Json) => x.studentId === 'sv11');
    const [twin] = await db.query<Json>(`SELECT name, code FROM users WHERE id = 'sv10'`);
    expect(req.duplicateOf).toBe(`${twin.name} (${twin.code})`);
    await api('post', `/face-changes/${req.id}/approve`, gv).expect(200);
    expect((await api('get', '/me/face', sv11).expect(200)).body.data).toEqual({ registered: true, changePending: false });
  });

  it('giảng viên ghi vắng thì quét lại không đổi được', async () => {
    const sv12 = await login('sv12@qrclass.app', 'dev-sv12');
    await db.query(`DELETE FROM faces WHERE user_id = 'sv12'`);
    await registerFace('sv12', sv12, 'dev-sv12');
    const { session, gv } = await currentSession(sv12);
    await api('post', `/sessions/${session.id}/open`, gv).expect(200);
    await api('put', `/sessions/${session.id}/attendance/sv12`, gv).send({ status: 'absent' }).expect(200);
    const r = await api('post', '/checkins/scan', sv12, 'dev-sv12')
      .send({ token: await qrOf(session, gv) })
      .expect(409);
    expect(r.body.code).toBe('MARKED_ABSENT');
  });

  it('buổi đã mở mà không có lượt nào thì lịch sử ghi vắng, buổi không mở thì không', async () => {
    const sv3 = await login('sv3@qrclass.app', 'dev-sv3');
    const from = new Date(Date.now() - 40 * 86_400_000);
    const to = new Date(Date.now() - 30 * 86_400_000);
    const old = (await api('get', `/sessions?from=${day(from)}&to=${day(to)}`, sv3).expect(200)).body.data;
    const [opened, never] = old;
    await db.query(
      `INSERT INTO session_state (session_id, is_open, secret, opened_at) VALUES ($1, true, 'x', now())`,
      [opened.id],
    );
    const history = (await api('get', '/me/attendance', sv3).expect(200)).body.data;
    expect(history.find((r: Json) => r.sessionId === opened.id)?.status).toBe('absent');
    expect(history.find((r: Json) => r.sessionId === never.id)).toBeUndefined();
    // Quên đóng thì hết giờ cũng tự coi là đã đóng
    const gv = await login(LECTURER_EMAIL[opened.lecturerId]);
    expect((await api('get', `/sessions/${opened.id}/state`, gv).expect(200)).body.data.isOpen).toBe(false);
    await api('get', `/sessions/${opened.id}/qr`, gv).expect(409);
  });

  it('sĩ số tính theo đúng môn của buổi', async () => {
    const gv = await login('gv@qrclass.app');
    const s = await upcoming(gv, 'gv1');
    const before = (await api('get', `/sessions/${s.id}/roster`, gv).expect(200)).body.data.length;
    await db.query('DELETE FROM enrollments WHERE course_code = $1 AND student_id = $2', [s.courseCode, 'sv5']);
    expect((await api('get', `/sessions/${s.id}/roster`, gv).expect(200)).body.data).toHaveLength(before - 1);
    const counts = (await api('get', `/attendance/counts?ids=${s.id},LA-20260101-0700`, gv).expect(200)).body.data;
    expect(counts).toHaveLength(1);
    expect(counts[0].roster).toBe(before - 1);
  });

  it('dò mật khẩu bị chặn sau 8 lần, kể cả gửi dồn', async () => {
    const tries = await Promise.all(
      Array.from({ length: 12 }, () =>
        request(http).post('/auth/login').send({ email: 'gv3@qrclass.app', password: 'sai' }),
      ),
    );
    expect(tries.filter((r) => r.status === 401)).toHaveLength(8);
    expect(tries.filter((r) => r.status === 429)).toHaveLength(4);
    // Tài khoản khác cùng mạng không bị ảnh hưởng
    await login('gv2@qrclass.app');
  });

  it('lỗi 500 được ghi vào bảng error_logs, lỗi thường thì không', async () => {
    const gv = await login('gv@qrclass.app');
    await api('get', '/sessions/KHONG-CO/roster', gv).expect(404);
    expect(await db.query('SELECT id FROM error_logs')).toHaveLength(0);

    const spy = jest.spyOn(app.get(ScheduleService), 'byId').mockRejectedValueOnce(new Error('hỏng thử'));
    const quiet = jest.spyOn(console, 'error').mockImplementation(() => undefined);
    const res = await api('get', '/sessions/KHONG-CO/roster', gv).expect(500);
    spy.mockRestore();
    quiet.mockRestore();
    expect(res.body).toEqual({
      status: false,
      message: 'Máy chủ gặp lỗi, thử lại sau.',
      code: 'SERVER_ERROR',
      data: null,
    });

    const log = await db.one<Json>('SELECT * FROM error_logs');
    expect(log).toMatchObject({ method: 'GET', path: '/sessions/KHONG-CO/roster', user_id: 'gv1', message: 'hỏng thử' });
  });
});
