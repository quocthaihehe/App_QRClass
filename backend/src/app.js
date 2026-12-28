'use strict';

const crypto = require('node:crypto');
const { URL } = require('node:url');
const {
  QR_SLOT_SECONDS,
  verifyPassword,
  issueAuthToken,
  verifyAuthToken,
  issueDeviceToken,
  verifyDeviceToken,
  generateQrToken,
  parseAndVerifyQrToken,
} = require('./security');
const { ensureSessionsForDate, resetDatabase, dateOnly, addDays } = require('./db');

const LATE_AFTER_MS = 15 * 60 * 1000;

function sendJson(res, statusCode, data) {
  const body = JSON.stringify(data);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Device-Token, X-Device-Id',
    'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
  });
  res.end(body);
}

function sendError(res, statusCode, code, message, extra = {}) {
  return sendJson(res, statusCode, { ok: false, code, message, ...extra });
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > 1024 * 1024) {
        reject(new Error('PAYLOAD_TOO_LARGE'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      if (chunks.length === 0) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(new Error('INVALID_JSON'));
      }
    });
    req.on('error', reject);
  });
}

function toUserDto(row) {
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    code: row.code,
    role: row.role,
    department: row.department,
  };
}

function toSessionDto(row, attSession) {
  return {
    id: row.id,
    courseCode: row.course_code,
    courseName: row.course_name,
    room: row.room,
    lecturerId: row.lecturer_id,
    lecturerName: row.lecturer_name,
    start: row.start_time,
    end: row.end_time,
    attendanceStatus: attSession ? attSession.status : 'not_open',
  };
}

function toAttendanceDto(row) {
  return {
    id: row.id,
    sessionId: row.session_id,
    studentId: row.student_id,
    studentName: row.student_name,
    courseCode: row.course_code,
    courseName: row.course_name,
    room: row.room,
    sessionStart: row.session_start,
    checkedAt: row.checked_at,
    status: row.status,
    manual: Boolean(row.manual),
    deviceId: row.device_id || null,
    lat: row.lat,
    lng: row.lng,
  };
}

function toLeaveDto(row) {
  let attachments = [];
  try {
    attachments = JSON.parse(row.attachments_json || '[]');
  } catch {
    attachments = [];
  }
  return {
    id: row.id,
    studentId: row.student_id,
    studentName: row.student_name,
    lecturerId: row.lecturer_id,
    sessionId: row.session_id,
    courseName: row.course_name,
    sessionStart: row.session_start,
    reason: row.reason,
    status: row.status,
    createdAt: row.created_at,
    reviewedAt: row.reviewed_at,
    note: row.note,
    attachments,
  };
}

function createApp(db, options = {}) {
  const nowProvider = options.nowProvider || (() => new Date());
  const allowReset = options.allowReset ?? process.env.QRCLASS_ALLOW_RESET === '1';
  // Map<sessionId, Set<res>> for SSE live updates
  const sseClients = new Map();

  function broadcastSessionEvent(sessionId, eventName, payload) {
    const clients = sseClients.get(sessionId);
    if (!clients || clients.size === 0) return;
    const msg = `event: ${eventName}\ndata: ${JSON.stringify(payload)}\n\n`;
    for (const clientRes of clients) {
      try {
        clientRes.write(msg);
      } catch {
        clients.delete(clientRes);
      }
    }
  }

  function authenticate(req) {
    const authHeader = req.headers.authorization || '';
    const match = authHeader.match(/^Bearer\s+(.+)$/i);
    if (!match) return null;
    const claims = verifyAuthToken(match[1], nowProvider().getTime());
    if (!claims) return null;
    const user = db.prepare('SELECT * FROM users WHERE id = ?').get(claims.sub);
    return user || null;
  }

  function getSessionRosterCount(courseCode) {
    return db
      .prepare('SELECT COUNT(*) AS cnt FROM enrollments WHERE course_code = ?')
      .get(courseCode).cnt;
  }

  function getSessionAttendedCount(sessionId) {
    return db
      .prepare('SELECT COUNT(*) AS cnt FROM attendance_records WHERE session_id = ?')
      .get(sessionId).cnt;
  }

  function issueOrGetActiveQr(sessionId, now, forceNew = false) {
    const nowMs = now.getTime();
    const nowIso = now.toISOString();
    const currentSlot = Math.floor(nowMs / 1000 / QR_SLOT_SECONDS);

    if (!forceNew) {
      const existing = db
        .prepare(
          `SELECT * FROM qr_tokens
           WHERE session_id = ? AND revoked = 0 AND expires_at > ?
           ORDER BY id DESC LIMIT 1`
        )
        .get(sessionId, nowIso);

      if (existing && existing.slot === currentSlot) {
        const expMs = new Date(existing.expires_at).getTime();
        const secondsLeft = Math.max(1, Math.ceil((expMs - nowMs) / 1000));
        return {
          token: existing.token,
          slot: existing.slot,
          issuedAt: existing.issued_at,
          expiresAt: existing.expires_at,
          secondsLeft,
          rotated: false,
          serverTime: nowIso,
          serverEpochMs: nowMs,
        };
      }
    }

    // Revoke all previous QR tokens for this session immediately
    db.exec('BEGIN IMMEDIATE');
    try {
      db.prepare('UPDATE qr_tokens SET revoked = 1 WHERE session_id = ? AND revoked = 0').run(
        sessionId
      );

      const { nonce, token } = generateQrToken(sessionId, currentSlot);
      const slotEndMs = (currentSlot + 1) * QR_SLOT_SECONDS * 1000;
      const expMs = forceNew ? Math.max(slotEndMs, nowMs + QR_SLOT_SECONDS * 1000) : slotEndMs;
      const expiresAt = new Date(expMs).toISOString();

      db.prepare(
        `INSERT INTO qr_tokens (session_id, slot, nonce, token, issued_at, expires_at, revoked)
         VALUES (?, ?, ?, ?, ?, ?, 0)`
      ).run(sessionId, currentSlot, nonce, token, nowIso, expiresAt);

      db.prepare(
        `UPDATE attendance_sessions SET current_slot = ?, updated_at = ? WHERE session_id = ?`
      ).run(currentSlot, nowIso, sessionId);

      db.exec('COMMIT');

      const secondsLeft = Math.max(1, Math.ceil((expMs - nowMs) / 1000));
      return {
        token,
        slot: currentSlot,
        issuedAt: nowIso,
        expiresAt,
        secondsLeft,
        rotated: true,
        serverTime: nowIso,
        serverEpochMs: nowMs,
      };
    } catch (err) {
      db.exec('ROLLBACK');
      throw err;
    }
  }

  return async function handleRequest(req, res) {
    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Device-Token, X-Device-Id',
        'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
      });
      res.end();
      return;
    }

    const url = new URL(req.url, 'http://localhost');
    const pathname = url.pathname;
    const now = nowProvider();

    try {
      // 1. Health & server time sync
      if (req.method === 'GET' && pathname === '/api/health') {
        return sendJson(res, 200, {
          ok: true,
          service: 'qrclass-backend',
          serverTime: now.toISOString(),
          serverEpochMs: now.getTime(),
          slotSeconds: QR_SLOT_SECONDS,
        });
      }

      // 2. Auth: Login
      if (req.method === 'POST' && pathname === '/api/auth/login') {
        const body = await readJsonBody(req);
        const email = String(body.email || '').trim().toLowerCase();
        const password = String(body.password || '');
        const deviceFingerprint = String(body.deviceFingerprint || 'default-device').trim();
        const platform = String(body.platform || 'unknown').trim();

        if (!email || !password) {
          return sendError(res, 400, 'MISSING_CREDENTIALS', 'Vui lòng nhập email và mật khẩu.');
        }

        const user = db.prepare('SELECT * FROM users WHERE email = ?').get(email);
        if (!user || !verifyPassword(password, user.password_hash)) {
          return sendError(res, 401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu chưa đúng.');
        }

        // Register or update device bound to this user
        const nowIso = now.toISOString();
        let device = db
          .prepare('SELECT * FROM devices WHERE user_id = ? AND device_fingerprint = ?')
          .get(user.id, deviceFingerprint);

        if (!device) {
          const deviceId = `dev_${crypto.randomBytes(8).toString('hex')}`;
          db.prepare(
            `INSERT INTO devices (id, user_id, device_fingerprint, platform, registered_at, last_seen_at, is_active)
             VALUES (?, ?, ?, ?, ?, ?, 1)`
          ).run(deviceId, user.id, deviceFingerprint, platform, nowIso, nowIso);
          device = { id: deviceId, is_active: 1 };
        } else {
          db.prepare('UPDATE devices SET last_seen_at = ?, platform = ? WHERE id = ?').run(
            nowIso,
            platform,
            device.id
          );
        }

        const token = issueAuthToken(user, now.getTime());
        const deviceToken = issueDeviceToken(user.id, device.id);

        return sendJson(res, 200, {
          ok: true,
          user: toUserDto(user),
          token,
          deviceId: device.id,
          deviceToken,
          serverTime: nowIso,
          serverEpochMs: now.getTime(),
        });
      }

      // 3. Auth: Reset demo data
      if (req.method === 'POST' && pathname === '/api/auth/reset-demo') {
        if (!allowReset) {
          return sendError(res, 403, 'RESET_DISABLED', 'Server đang tắt chức năng đặt lại dữ liệu mẫu.');
        }
        resetDatabase(db);
        return sendJson(res, 200, { ok: true, message: 'Đã khôi phục dữ liệu demo.' });
      }

      // All endpoints below require authentication
      const user = authenticate(req);
      if (!user) {
        return sendError(res, 401, 'UNAUTHORIZED', 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn.');
      }

      if (req.method === 'GET' && pathname === '/api/auth/me') {
        return sendJson(res, 200, {
          ok: true,
          user: toUserDto(user),
          serverTime: now.toISOString(),
          serverEpochMs: now.getTime(),
        });
      }

      // 4. Sessions / Schedule
      if (req.method === 'GET' && pathname === '/api/sessions') {
        const dateParam = url.searchParams.get('date');
        const upcoming = url.searchParams.get('upcoming') === '1';

        if (upcoming) {
          const today = dateOnly(now);
          for (let i = 0; i <= 7; i++) {
            ensureSessionsForDate(db, addDays(today, i), now);
          }
          const rows =
            user.role === 'lecturer'
              ? db
                  .prepare(
                    `SELECT cs.*, ats.status AS att_status
                     FROM class_sessions cs
                     LEFT JOIN attendance_sessions ats ON ats.session_id = cs.id
                     WHERE cs.lecturer_id = ? AND cs.end_time > ?
                     ORDER BY cs.start_time ASC`
                  )
                  .all(user.id, now.toISOString())
              : db
                  .prepare(
                    `SELECT cs.*, ats.status AS att_status
                     FROM class_sessions cs
                     INNER JOIN enrollments e ON e.course_code = cs.course_code AND e.student_id = ?
                     LEFT JOIN attendance_sessions ats ON ats.session_id = cs.id
                     WHERE cs.end_time > ?
                     ORDER BY cs.start_time ASC`
                  )
                  .all(user.id, now.toISOString());

          return sendJson(res, 200, {
            ok: true,
            sessions: rows.map((r) => toSessionDto(r, { status: r.att_status || 'not_open' })),
            serverTime: now.toISOString(),
          });
        }

        const targetDate = dateParam ? new Date(`${dateParam}T00:00:00`) : now;
        const dayStart = dateOnly(targetDate);
        const dayEnd = addDays(dayStart, 1);
        ensureSessionsForDate(db, dayStart, now);

        const rows =
          user.role === 'lecturer'
            ? db
                .prepare(
                  `SELECT cs.*, ats.status AS att_status
                   FROM class_sessions cs
                   LEFT JOIN attendance_sessions ats ON ats.session_id = cs.id
                   WHERE cs.lecturer_id = ? AND cs.start_time >= ? AND cs.start_time < ?
                   ORDER BY cs.start_time ASC`
                )
                .all(user.id, dayStart.toISOString(), dayEnd.toISOString())
            : db
                .prepare(
                  `SELECT cs.*, ats.status AS att_status
                   FROM class_sessions cs
                   INNER JOIN enrollments e ON e.course_code = cs.course_code AND e.student_id = ?
                   LEFT JOIN attendance_sessions ats ON ats.session_id = cs.id
                   WHERE cs.start_time >= ? AND cs.start_time < ?
                   ORDER BY cs.start_time ASC`
                )
                .all(user.id, dayStart.toISOString(), dayEnd.toISOString());

        return sendJson(res, 200, {
          ok: true,
          sessions: rows.map((r) => toSessionDto(r, { status: r.att_status || 'not_open' })),
          serverTime: now.toISOString(),
        });
      }

      // Single session details
      const sessionDetailMatch = pathname.match(/^\/api\/sessions\/([^/]+)$/);
      if (req.method === 'GET' && sessionDetailMatch) {
        const sessionId = decodeURIComponent(sessionDetailMatch[1]);
        const row = db
          .prepare(
            `SELECT cs.*, ats.status AS att_status
             FROM class_sessions cs
             LEFT JOIN attendance_sessions ats ON ats.session_id = cs.id
             WHERE cs.id = ?`
          )
          .get(sessionId);
        if (!row) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        return sendJson(res, 200, {
          ok: true,
          session: toSessionDto(row, { status: row.att_status || 'not_open' }),
          serverTime: now.toISOString(),
        });
      }

      // 5. Attendance session status
      const statusMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/status$/);
      if (req.method === 'GET' && statusMatch) {
        const sessionId = decodeURIComponent(statusMatch[1]);
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        const attSession = db
          .prepare('SELECT * FROM attendance_sessions WHERE session_id = ?')
          .get(sessionId);
        const rosterSize = getSessionRosterCount(session.course_code);
        const attendedCount = getSessionAttendedCount(sessionId);
        return sendJson(res, 200, {
          ok: true,
          sessionId,
          status: attSession ? attSession.status : 'not_open',
          openedAt: attSession ? attSession.opened_at : null,
          closedAt: attSession ? attSession.closed_at : null,
          attendedCount,
          rosterSize,
          serverTime: now.toISOString(),
          serverEpochMs: now.getTime(),
        });
      }

      // 6. Lecturer: Open attendance session
      const openMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/open$/);
      if (req.method === 'POST' && openMatch) {
        const sessionId = decodeURIComponent(openMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới có quyền mở điểm danh.');
        }
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }

        const nowIso = now.toISOString();
        db.prepare(
          `INSERT INTO attendance_sessions (session_id, status, opened_by, opened_at, closed_at, updated_at)
           VALUES (?, 'open', ?, ?, NULL, ?)
           ON CONFLICT(session_id) DO UPDATE SET
             status = 'open',
             opened_by = excluded.opened_by,
             opened_at = COALESCE(attendance_sessions.opened_at, excluded.opened_at),
             closed_at = NULL,
             updated_at = excluded.updated_at`
        ).run(sessionId, user.id, nowIso, nowIso);

        const qr = issueOrGetActiveQr(sessionId, now, true);
        const rosterSize = getSessionRosterCount(session.course_code);
        const attendedCount = getSessionAttendedCount(sessionId);

        broadcastSessionEvent(sessionId, 'session_status', {
          sessionId,
          status: 'open',
          attendedCount,
          rosterSize,
        });

        return sendJson(res, 200, {
          ok: true,
          sessionId,
          status: 'open',
          qr,
          attendedCount,
          rosterSize,
        });
      }

      // 7. Lecturer: Close attendance session
      const closeMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/close$/);
      if (req.method === 'POST' && closeMatch) {
        const sessionId = decodeURIComponent(closeMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới có quyền đóng điểm danh.');
        }
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }

        const nowIso = now.toISOString();
        db.exec('BEGIN IMMEDIATE');
        try {
          db.prepare(
            `INSERT INTO attendance_sessions (session_id, status, closed_at, updated_at)
             VALUES (?, 'closed', ?, ?)
             ON CONFLICT(session_id) DO UPDATE SET
               status = 'closed',
               closed_at = excluded.closed_at,
               updated_at = excluded.updated_at`
          ).run(sessionId, nowIso, nowIso);
          db.prepare('UPDATE qr_tokens SET revoked = 1 WHERE session_id = ? AND revoked = 0').run(
            sessionId
          );
          db.exec('COMMIT');
        } catch (err) {
          db.exec('ROLLBACK');
          throw err;
        }

        const rosterSize = getSessionRosterCount(session.course_code);
        const attendedCount = getSessionAttendedCount(sessionId);
        broadcastSessionEvent(sessionId, 'session_status', {
          sessionId,
          status: 'closed',
          attendedCount,
          rosterSize,
        });

        return sendJson(res, 200, {
          ok: true,
          sessionId,
          status: 'closed',
          closedAt: nowIso,
          attendedCount,
          rosterSize,
        });
      }

      // 8. Lecturer: Get current QR (auto-rotates every 60s)
      const qrGetMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/qr$/);
      if (req.method === 'GET' && qrGetMatch) {
        const sessionId = decodeURIComponent(qrGetMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới được xem mã QR phát hành.');
        }
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        const attSession = db
          .prepare('SELECT * FROM attendance_sessions WHERE session_id = ?')
          .get(sessionId);
        if (!attSession || attSession.status !== 'open') {
          return sendError(
            res,
            409,
            attSession && attSession.status === 'closed' ? 'SESSION_CLOSED' : 'SESSION_NOT_OPEN',
            attSession && attSession.status === 'closed'
              ? 'Buổi điểm danh đã kết thúc.'
              : 'Buổi học chưa mở điểm danh.'
          );
        }

        const qr = issueOrGetActiveQr(sessionId, now, false);
        return sendJson(res, 200, { ok: true, sessionId, status: 'open', ...qr });
      }

      // 9. Lecturer: Force refresh QR
      const qrRefreshMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/qr\/refresh$/);
      if (req.method === 'POST' && qrRefreshMatch) {
        const sessionId = decodeURIComponent(qrRefreshMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới được làm mới mã QR.');
        }
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        const attSession = db
          .prepare('SELECT * FROM attendance_sessions WHERE session_id = ?')
          .get(sessionId);
        if (!attSession || attSession.status !== 'open') {
          return sendError(res, 409, 'SESSION_NOT_OPEN', 'Buổi học chưa mở điểm danh.');
        }

        const qr = issueOrGetActiveQr(sessionId, now, true);
        return sendJson(res, 200, { ok: true, sessionId, status: 'open', ...qr });
      }

      // 10. Lecturer: Attendees list & roster
      const attendeesMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/attendees$/);
      if (req.method === 'GET' && attendeesMatch) {
        const sessionId = decodeURIComponent(attendeesMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới được xem danh sách.');
        }
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        const roster = db
          .prepare(
            `SELECT u.id, u.name, u.email, u.code, u.role, u.department
             FROM users u
             INNER JOIN enrollments e ON e.student_id = u.id
             WHERE e.course_code = ?
             ORDER BY u.code ASC`
          )
          .all(session.course_code);

        const records = db
          .prepare(
            `SELECT * FROM attendance_records
             WHERE session_id = ?
             ORDER BY checked_at ASC`
          )
          .all(sessionId);

        const attSession = db
          .prepare('SELECT * FROM attendance_sessions WHERE session_id = ?')
          .get(sessionId);

        return sendJson(res, 200, {
          ok: true,
          session: toSessionDto(session, attSession),
          roster: roster.map(toUserDto),
          records: records.map(toAttendanceDto),
          attendedCount: records.length,
          rosterSize: roster.length,
          serverTime: now.toISOString(),
        });
      }

      // 11. SSE stream for real-time attendance updates
      const streamMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/stream$/);
      if (req.method === 'GET' && streamMatch) {
        const sessionId = decodeURIComponent(streamMatch[1]);
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới được theo dõi buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        res.writeHead(200, {
          'Content-Type': 'text/event-stream; charset=utf-8',
          'Cache-Control': 'no-cache',
          Connection: 'keep-alive',
          'Access-Control-Allow-Origin': '*',
        });
        res.write(`event: connected\ndata: ${JSON.stringify({ sessionId })}\n\n`);
        if (!sseClients.has(sessionId)) sseClients.set(sessionId, new Set());
        sseClients.get(sessionId).add(res);
        req.on('close', () => {
          const set = sseClients.get(sessionId);
          if (set) {
            set.delete(res);
            if (set.size === 0) sseClients.delete(sessionId);
          }
        });
        return;
      }

      // 12. Lecturer: Manual attendance toggle
      const manualMatch = pathname.match(/^\/api\/attendance\/sessions\/([^/]+)\/manual$/);
      if (req.method === 'POST' && manualMatch) {
        const sessionId = decodeURIComponent(manualMatch[1]);
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới được điểm danh thủ công.');
        }
        const body = await readJsonBody(req);
        const studentId = String(body.studentId || '').trim();
        const present = Boolean(body.present);
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        if (session.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        const student = db
          .prepare("SELECT * FROM users WHERE id = ? AND role = 'student'")
          .get(studentId);
        if (!student) {
          return sendError(res, 404, 'STUDENT_NOT_FOUND', 'Không tìm thấy sinh viên.');
        }

        if (present) {
          const existing = db
            .prepare('SELECT id FROM attendance_records WHERE session_id = ? AND student_id = ?')
            .get(sessionId, studentId);
          if (!existing) {
            const startMs = new Date(session.start_time).getTime();
            const isLate = now.getTime() > startMs + LATE_AFTER_MS;
            const id = `att_${crypto.randomBytes(6).toString('hex')}`;
            db.prepare(
              `INSERT INTO attendance_records
                (id, session_id, student_id, student_name, course_code, course_name, room, session_start, checked_at, status, manual)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)`
            ).run(
              id,
              sessionId,
              student.id,
              student.name,
              session.course_code,
              session.course_name,
              session.room,
              session.start_time,
              now.toISOString(),
              isLate ? 'late' : 'present'
            );
          }
        } else {
          db.prepare('DELETE FROM attendance_records WHERE session_id = ? AND student_id = ?').run(
            sessionId,
            studentId
          );
        }

        const attendedCount = getSessionAttendedCount(sessionId);
        const rosterSize = getSessionRosterCount(session.course_code);
        broadcastSessionEvent(sessionId, 'attendance_updated', {
          sessionId,
          attendedCount,
          rosterSize,
        });

        return sendJson(res, 200, { ok: true, attendedCount, rosterSize });
      }

      // 13. Student: Scan & Verify QR attendance
      if (req.method === 'POST' && pathname === '/api/attendance/scan') {
        if (user.role !== 'student') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ tài khoản sinh viên mới có thể quét điểm danh.');
        }

        // Verify server-signed device token
        const deviceToken = req.headers['x-device-token'] || '';
        const verifiedDeviceId = verifyDeviceToken(user.id, deviceToken);
        if (!verifiedDeviceId) {
          return sendError(
            res,
            403,
            'INVALID_DEVICE',
            'Thiết bị không hợp lệ hoặc chưa được xác thực.'
          );
        }
        const deviceRow = db
          .prepare('SELECT * FROM devices WHERE id = ? AND user_id = ? AND is_active = 1')
          .get(verifiedDeviceId, user.id);
        if (!deviceRow) {
          return sendError(res, 403, 'INVALID_DEVICE', 'Thiết bị không hợp lệ hoặc đã bị khóa.');
        }

        const body = await readJsonBody(req);
        const rawToken = String(body.token || '').trim();
        const expectedSessionId = body.sessionId ? String(body.sessionId).trim() : null;

        // Parse & verify QR HMAC signature
        const parsed = parseAndVerifyQrToken(rawToken);
        if (!parsed.valid) {
          return sendError(res, 400, 'INVALID_QR', 'Mã QR không hợp lệ.');
        }
        if (expectedSessionId && parsed.sessionId !== expectedSessionId) {
          return sendError(res, 400, 'INVALID_QR', 'Mã QR không thuộc buổi học đang chọn.');
        }

        const session = db
          .prepare('SELECT * FROM class_sessions WHERE id = ?')
          .get(parsed.sessionId);
        if (!session) {
          return sendError(res, 400, 'INVALID_QR', 'Mã QR không thuộc buổi học hợp lệ.');
        }

        // Check session open/closed state
        const attSession = db
          .prepare('SELECT * FROM attendance_sessions WHERE session_id = ?')
          .get(session.id);
        if (!attSession || attSession.status === 'not_open') {
          return sendError(res, 409, 'SESSION_NOT_OPEN', 'Buổi học chưa mở điểm danh.');
        }
        if (attSession.status === 'closed') {
          return sendError(res, 409, 'SESSION_CLOSED', 'Buổi điểm danh đã kết thúc.');
        }

        // Check QR token record in DB (revocation + expiry)
        const qrRow = db.prepare('SELECT * FROM qr_tokens WHERE token = ?').get(rawToken);
        if (!qrRow || qrRow.session_id !== session.id) {
          return sendError(res, 400, 'INVALID_QR', 'Mã QR không hợp lệ.');
        }
        if (qrRow.revoked === 1 || now.getTime() > new Date(qrRow.expires_at).getTime()) {
          return sendError(
            res,
            410,
            'QR_EXPIRED',
            'Mã QR đã hết hạn. Vui lòng quét mã mới.'
          );
        }

        // Check student enrollment in course
        const enrolled = db
          .prepare('SELECT 1 FROM enrollments WHERE course_code = ? AND student_id = ?')
          .get(session.course_code, user.id);
        if (!enrolled) {
          return sendError(
            res,
            403,
            'NOT_ENROLLED',
            'Sinh viên không thuộc lớp học này.'
          );
        }

        // Check device not shared by another student in the same session
        const deviceUsed = db
          .prepare(
            `SELECT ar.student_id FROM attendance_records ar
             INNER JOIN devices d ON d.id = ar.device_id
             WHERE ar.session_id = ? AND d.device_fingerprint = ? AND ar.student_id != ?`
          )
          .get(session.id, deviceRow.device_fingerprint, user.id);
        if (deviceUsed) {
          return sendError(
            res,
            403,
            'INVALID_DEVICE',
            'Thiết bị này đã được dùng để điểm danh cho sinh viên khác trong buổi học.'
          );
        }

        // Atomic check-in transaction to prevent concurrent duplicates
        db.exec('BEGIN IMMEDIATE');
        let insertedRecord;
        try {
          const dup = db
            .prepare('SELECT id FROM attendance_records WHERE session_id = ? AND student_id = ?')
            .get(session.id, user.id);
          if (dup) {
            db.exec('ROLLBACK');
            return sendError(
              res,
              409,
              'ALREADY_CHECKED_IN',
              'Bạn đã điểm danh trong buổi học này rồi.'
            );
          }

          const startMs = new Date(session.start_time).getTime();
          const isLate = now.getTime() > startMs + LATE_AFTER_MS;
          const status = isLate ? 'late' : 'present';
          const id = `att_${crypto.randomBytes(6).toString('hex')}`;
          const nowIso = now.toISOString();

          db.prepare(
            `INSERT INTO attendance_records
              (id, session_id, student_id, student_name, course_code, course_name, room, session_start, checked_at, status, manual, device_id, qr_token_id, lat, lng)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, 10.8016, 106.7147)`
          ).run(
            id,
            session.id,
            user.id,
            user.name,
            session.course_code,
            session.course_name,
            session.room,
            session.start_time,
            nowIso,
            status,
            verifiedDeviceId,
            qrRow.id
          );

          insertedRecord = db.prepare('SELECT * FROM attendance_records WHERE id = ?').get(id);
          db.exec('COMMIT');
        } catch (err) {
          db.exec('ROLLBACK');
          if (String(err.message || '').includes('UNIQUE')) {
            return sendError(
              res,
              409,
              'ALREADY_CHECKED_IN',
              'Bạn đã điểm danh trong buổi học này rồi.'
            );
          }
          throw err;
        }

        const attendedCount = getSessionAttendedCount(session.id);
        const rosterSize = getSessionRosterCount(session.course_code);
        broadcastSessionEvent(session.id, 'attendance_updated', {
          sessionId: session.id,
          attendedCount,
          rosterSize,
          latestStudent: {
            id: user.id,
            name: user.name,
            code: user.code,
            checkedAt: insertedRecord.checked_at,
            status: insertedRecord.status,
          },
        });

        return sendJson(res, 201, {
          ok: true,
          code: 'ATTENDANCE_SUCCESS',
          message: 'Điểm danh thành công! Chúc bạn có một buổi học tốt.',
          record: toAttendanceDto(insertedRecord),
        });
      }

      // 14. Student: My attendance history
      if (req.method === 'GET' && pathname === '/api/attendance/my') {
        const rows = db
          .prepare(
            `SELECT * FROM attendance_records
             WHERE student_id = ?
             ORDER BY session_start DESC`
          )
          .all(user.id);
        return sendJson(res, 200, {
          ok: true,
          records: rows.map(toAttendanceDto),
        });
      }

      // 15. Leave requests
      if (req.method === 'GET' && pathname === '/api/leaves') {
        const rows =
          user.role === 'lecturer'
            ? db
                .prepare(
                  'SELECT * FROM leave_requests WHERE lecturer_id = ? ORDER BY created_at DESC'
                )
                .all(user.id)
            : db
                .prepare(
                  'SELECT * FROM leave_requests WHERE student_id = ? ORDER BY created_at DESC'
                )
                .all(user.id);
        return sendJson(res, 200, {
          ok: true,
          leaves: rows.map(toLeaveDto),
        });
      }

      if (req.method === 'POST' && pathname === '/api/leaves') {
        if (user.role !== 'student') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ sinh viên mới gửi đơn xin nghỉ.');
        }
        const body = await readJsonBody(req);
        const sessionId = String(body.sessionId || '').trim();
        const reason = String(body.reason || '').trim();
        const attachments = Array.isArray(body.attachments) ? body.attachments : [];
        const session = db.prepare('SELECT * FROM class_sessions WHERE id = ?').get(sessionId);
        if (!session) {
          return sendError(res, 404, 'SESSION_NOT_FOUND', 'Không tìm thấy buổi học.');
        }
        const id = `leave_${crypto.randomBytes(6).toString('hex')}`;
        const nowIso = now.toISOString();
        db.prepare(
          `INSERT INTO leave_requests
            (id, student_id, student_name, lecturer_id, session_id, course_name, session_start, reason, status, created_at, attachments_json)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?, ?)`
        ).run(
          id,
          user.id,
          user.name,
          session.lecturer_id,
          session.id,
          session.course_name,
          session.start_time,
          reason,
          nowIso,
          JSON.stringify(attachments)
        );
        const created = db.prepare('SELECT * FROM leave_requests WHERE id = ?').get(id);
        return sendJson(res, 201, { ok: true, leave: toLeaveDto(created) });
      }

      const reviewMatch = pathname.match(/^\/api\/leaves\/([^/]+)\/review$/);
      if (req.method === 'POST' && reviewMatch) {
        if (user.role !== 'lecturer') {
          return sendError(res, 403, 'FORBIDDEN', 'Chỉ giảng viên mới duyệt đơn.');
        }
        const leaveId = decodeURIComponent(reviewMatch[1]);
        const body = await readJsonBody(req);
        const approved = Boolean(body.approved);
        const note = body.note ? String(body.note).trim() : null;
        const leave = db.prepare('SELECT * FROM leave_requests WHERE id = ?').get(leaveId);
        if (!leave) {
          return sendError(res, 404, 'LEAVE_NOT_FOUND', 'Không tìm thấy đơn xin nghỉ.');
        }
        if (leave.lecturer_id !== user.id) {
          return sendError(
            res,
            403,
            'FORBIDDEN_LECTURER',
            'Bạn không phải giảng viên phụ trách buổi học này.'
          );
        }
        db.prepare(
          `UPDATE leave_requests SET status = ?, reviewed_at = ?, note = ? WHERE id = ?`
        ).run(approved ? 'approved' : 'rejected', now.toISOString(), note, leaveId);
        const updated = db.prepare('SELECT * FROM leave_requests WHERE id = ?').get(leaveId);
        return sendJson(res, 200, { ok: true, leave: toLeaveDto(updated) });
      }

      // 16. Face registration endpoints
      if (req.method === 'GET' && pathname === '/api/face/status') {
        const row = db
          .prepare('SELECT * FROM face_registrations WHERE user_id = ?')
          .get(user.id);
        return sendJson(res, 200, { ok: true, registered: Boolean(row) });
      }

      if (req.method === 'POST' && pathname === '/api/face/register') {
        db.prepare(
          `INSERT OR REPLACE INTO face_registrations (user_id, registered_at) VALUES (?, ?)`
        ).run(user.id, now.toISOString());
        return sendJson(res, 200, { ok: true, registered: true });
      }

      if (req.method === 'POST' && pathname === '/api/face/verify') {
        const row = db
          .prepare('SELECT * FROM face_registrations WHERE user_id = ?')
          .get(user.id);
        return sendJson(res, 200, { ok: true, verified: Boolean(row) });
      }

      if (req.method === 'DELETE' && pathname === '/api/face') {
        db.prepare('DELETE FROM face_registrations WHERE user_id = ?').run(user.id);
        return sendJson(res, 200, { ok: true, registered: false });
      }

      return sendError(res, 404, 'NOT_FOUND', 'Endpoint không tồn tại.');
    } catch (err) {
      if (err.message === 'INVALID_JSON') {
        return sendError(res, 400, 'INVALID_JSON', 'Dữ liệu JSON không hợp lệ.');
      }
      if (err.message === 'PAYLOAD_TOO_LARGE') {
        return sendError(res, 413, 'PAYLOAD_TOO_LARGE', 'Dữ liệu gửi lên quá lớn.');
      }
      console.error('[QRClass API Error]', err);
      return sendError(res, 500, 'INTERNAL_ERROR', 'Lỗi hệ thống. Vui lòng thử lại.');
    }
  };
}

module.exports = { createApp };
