'use strict';

const { describe, it, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { openDatabase } = require('../src/db');
const { createApp } = require('../src/app');

describe('QRClass Backend API & Security', () => {
  let db;
  let server;
  let baseUrl;
  let fakeNow;

  beforeEach(async () => {
    fakeNow = new Date();
    db = openDatabase(':memory:');
    const app = createApp(db, { nowProvider: () => fakeNow });
    server = http.createServer((req, res) => app(req, res));
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const addr = server.address();
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  afterEach(async () => {
    await new Promise((resolve) => server.close(resolve));
    db.close();
  });

  async function api(path, options = {}) {
    const res = await fetch(`${baseUrl}${path}`, {
      method: options.method || 'GET',
      headers: {
        'Content-Type': 'application/json',
        ...(options.token ? { Authorization: `Bearer ${options.token}` } : {}),
        ...(options.deviceToken ? { 'X-Device-Token': options.deviceToken } : {}),
        ...(options.headers || {}),
      },
      body: options.body ? JSON.stringify(options.body) : undefined,
    });
    const data = await res.json();
    return { status: res.status, data };
  }

  async function loginAs(email, deviceFingerprint = 'fp-test-1') {
    const { status, data } = await api('/api/auth/login', {
      method: 'POST',
      body: { email, password: '123456', deviceFingerprint, platform: 'test' },
    });
    assert.equal(status, 200);
    return data;
  }

  it('1-3: Lecturer opens session, gets QR, QR auto-rotates after 60s and invalidates old QR', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const sessRes = await api('/api/sessions', { token: gv.token });
    assert.equal(sessRes.status, 200);
    assert.ok(sessRes.data.sessions.length > 0);
    const sessionId = sessRes.data.sessions[0].id;

    // Student cannot open attendance
    const sv = await loginAs('sv@qrclass.app', 'fp-sv');
    const forbiddenOpen = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: sv.token,
    });
    assert.equal(forbiddenOpen.status, 403);

    // Lecturer opens attendance
    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    assert.equal(openRes.status, 200);
    assert.equal(openRes.data.status, 'open');
    const qr1 = openRes.data.qr.token;
    assert.ok(qr1.startsWith(`QRC1|${sessionId}|`));

    // Advance clock by 61 seconds -> QR must rotate and old QR must be revoked
    fakeNow = new Date(fakeNow.getTime() + 61 * 1000);
    const qrRes2 = await api(`/api/attendance/sessions/${sessionId}/qr`, { token: gv.token });
    assert.equal(qrRes2.status, 200);
    assert.equal(qrRes2.data.rotated, true);
    const qr2 = qrRes2.data.token;
    assert.notEqual(qr2, qr1);

    // Scanning old QR1 must be rejected as expired
    const oldScan = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: sv.deviceToken,
      body: { token: qr1 },
    });
    assert.equal(oldScan.status, 410);
    assert.equal(oldScan.data.code, 'QR_EXPIRED');
  });

  it('4 & 7: Student scans valid QR successfully, duplicate scan is rejected', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const sv = await loginAs('sv@qrclass.app', 'fp-sv');
    const sessRes = await api('/api/sessions', { token: gv.token });
    const sessionId = sessRes.data.sessions[0].id;

    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    const qr = openRes.data.qr.token;

    // First scan succeeds
    const scan1 = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: sv.deviceToken,
      body: { token: qr },
    });
    assert.equal(scan1.status, 201);
    assert.equal(scan1.data.code, 'ATTENDANCE_SUCCESS');

    // Second scan in same session is rejected
    const scan2 = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: sv.deviceToken,
      body: { token: qr },
    });
    assert.equal(scan2.status, 409);
    assert.equal(scan2.data.code, 'ALREADY_CHECKED_IN');
  });

  it('6: Scan after lecturer closes session is rejected', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const sv = await loginAs('sv@qrclass.app', 'fp-sv');
    const sessRes = await api('/api/sessions', { token: gv.token });
    const sessionId = sessRes.data.sessions[0].id;

    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    const qr = openRes.data.qr.token;

    const closeRes = await api(`/api/attendance/sessions/${sessionId}/close`, {
      method: 'POST',
      token: gv.token,
    });
    assert.equal(closeRes.status, 200);
    assert.equal(closeRes.data.status, 'closed');

    const scanAfterClose = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: sv.deviceToken,
      body: { token: qr },
    });
    assert.equal(scanAfterClose.status, 409);
    assert.equal(scanAfterClose.data.code, 'SESSION_CLOSED');
  });

  it('8 & 9 & device security: Unenrolled student, forged token, and invalid device token are rejected', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const svOther = await loginAs('sv_other@qrclass.app', 'fp-other');
    const sv = await loginAs('sv@qrclass.app', 'fp-sv');
    const sessRes = await api('/api/sessions', { token: gv.token });
    const sessionId = sessRes.data.sessions[0].id;

    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    const qr = openRes.data.qr.token;

    // Unenrolled student
    const unenrolled = await api('/api/attendance/scan', {
      method: 'POST',
      token: svOther.token,
      deviceToken: svOther.deviceToken,
      body: { token: qr },
    });
    assert.equal(unenrolled.status, 403);
    assert.equal(unenrolled.data.code, 'NOT_ENROLLED');

    // Forged QR token
    const forged = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: sv.deviceToken,
      body: { token: `QRC1|${sessionId}|999999|abcdef|deadbeefdeadbeef` },
    });
    assert.equal(forged.status, 400);
    assert.equal(forged.data.code, 'INVALID_QR');

    // Invalid / spoofed device token
    const badDevice = await api('/api/attendance/scan', {
      method: 'POST',
      token: sv.token,
      deviceToken: 'fake-device.invalidsig',
      body: { token: qr },
    });
    assert.equal(badDevice.status, 403);
    assert.equal(badDevice.data.code, 'INVALID_DEVICE');
  });

  it('One physical device cannot check in two students in the same session', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const first = await loginAs('sv@qrclass.app', 'fp-shared');
    const second = await loginAs('sv2@qrclass.app', 'fp-shared');
    const sessionId = (await api('/api/sessions', { token: gv.token })).data.sessions[0].id;
    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    const scan = (sv) =>
      api('/api/attendance/scan', {
        method: 'POST',
        token: sv.token,
        deviceToken: sv.deviceToken,
        body: { token: openRes.data.qr.token },
      });

    assert.equal((await scan(first)).status, 201);
    const blocked = await scan(second);
    assert.equal(blocked.status, 403);
    assert.equal(blocked.data.code, 'INVALID_DEVICE');
  });

  it('Another lecturer cannot view, edit or review a class they do not teach', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const other = await loginAs('gv2@qrclass.app', 'fp-gv2');
    const sessionId = (await api('/api/sessions', { token: gv.token })).data.sessions[0].id;
    const base = `/api/attendance/sessions/${sessionId}`;
    const leave = db.prepare("SELECT id FROM leave_requests WHERE lecturer_id = 'gv1'").get();

    const results = [
      await api(`${base}/attendees`, { token: other.token }),
      await api(`${base}/stream`, { token: other.token }),
      await api(`${base}/manual`, {
        method: 'POST',
        token: other.token,
        body: { studentId: 'sv3', present: true },
      }),
    ];
    if (leave) {
      results.push(
        await api(`/api/leaves/${leave.id}/review`, {
          method: 'POST',
          token: other.token,
          body: { approved: true },
        })
      );
    }
    for (const r of results) {
      assert.equal(r.status, 403);
      assert.equal(r.data.code, 'FORBIDDEN_LECTURER');
    }
    assert.equal((await api(`${base}/attendees`, { token: gv.token })).status, 200);
  });

  it('Demo reset is disabled unless explicitly enabled', async () => {
    const res = await api('/api/auth/reset-demo', { method: 'POST' });
    assert.equal(res.status, 403);
    assert.equal(res.data.code, 'RESET_DISABLED');
  });

  it('Concurrent check-in requests from same student only record once', async () => {
    const gv = await loginAs('gv@qrclass.app', 'fp-gv');
    const sv = await loginAs('sv@qrclass.app', 'fp-sv');
    const sessRes = await api('/api/sessions', { token: gv.token });
    const sessionId = sessRes.data.sessions[0].id;

    const openRes = await api(`/api/attendance/sessions/${sessionId}/open`, {
      method: 'POST',
      token: gv.token,
    });
    const qr = openRes.data.qr.token;

    const results = await Promise.all([
      api('/api/attendance/scan', {
        method: 'POST',
        token: sv.token,
        deviceToken: sv.deviceToken,
        body: { token: qr },
      }),
      api('/api/attendance/scan', {
        method: 'POST',
        token: sv.token,
        deviceToken: sv.deviceToken,
        body: { token: qr },
      }),
      api('/api/attendance/scan', {
        method: 'POST',
        token: sv.token,
        deviceToken: sv.deviceToken,
        body: { token: qr },
      }),
    ]);

    const successes = results.filter((r) => r.status === 201);
    const duplicates = results.filter((r) => r.status === 409 && r.data.code === 'ALREADY_CHECKED_IN');
    assert.equal(successes.length, 1);
    assert.equal(duplicates.length, 2);
  });
});
