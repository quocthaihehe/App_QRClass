'use strict';

const crypto = require('node:crypto');

const AUTH_SECRET = process.env.QRCLASS_AUTH_SECRET || 'qrclass-server-auth-secret-2026-prod';
const QR_SECRET = process.env.QRCLASS_QR_SECRET || 'qrclass-server-qr-hmac-secret-2026-prod';
const DEVICE_SECRET = process.env.QRCLASS_DEVICE_SECRET || 'qrclass-server-device-secret-2026-prod';

const QR_SLOT_SECONDS = 60;
const AUTH_TTL_SECONDS = 60 * 60 * 24 * 7; // 7 days

function hashPassword(password, salt = crypto.randomBytes(16).toString('hex')) {
  const derived = crypto.scryptSync(password, salt, 32).toString('hex');
  return `${salt}:${derived}`;
}

function verifyPassword(password, storedHash) {
  const parts = String(storedHash || '').split(':');
  if (parts.length !== 2) return false;
  const [salt, expectedHex] = parts;
  const derived = crypto.scryptSync(password, salt, 32);
  const expected = Buffer.from(expectedHex, 'hex');
  if (derived.length !== expected.length) return false;
  return crypto.timingSafeEqual(derived, expected);
}

function base64UrlEncode(input) {
  return Buffer.from(input).toString('base64url');
}

function base64UrlDecode(input) {
  return Buffer.from(input, 'base64url').toString('utf8');
}

function signHmac(secret, payload) {
  return crypto.createHmac('sha256', secret).update(payload).digest('base64url');
}

function timingSafeEqualStr(a, b) {
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function issueAuthToken(user, nowMs = Date.now()) {
  const iat = Math.floor(nowMs / 1000);
  const exp = iat + AUTH_TTL_SECONDS;
  const header = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const payload = base64UrlEncode(
    JSON.stringify({ sub: user.id, role: user.role, email: user.email, iat, exp })
  );
  const sig = signHmac(AUTH_SECRET, `${header}.${payload}`);
  return `${header}.${payload}.${sig}`;
}

function verifyAuthToken(token, nowMs = Date.now()) {
  if (!token || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [header, payload, sig] = parts;
  const expected = signHmac(AUTH_SECRET, `${header}.${payload}`);
  if (!timingSafeEqualStr(sig, expected)) return null;
  try {
    const claims = JSON.parse(base64UrlDecode(payload));
    const nowSec = Math.floor(nowMs / 1000);
    if (!claims.sub || !claims.exp || nowSec > claims.exp) return null;
    return claims;
  } catch {
    return null;
  }
}

function issueDeviceToken(userId, deviceId) {
  const payload = `${userId}:${deviceId}`;
  const sig = crypto.createHmac('sha256', DEVICE_SECRET).update(payload).digest('hex').slice(0, 24);
  return `${deviceId}.${sig}`;
}

function verifyDeviceToken(userId, deviceToken) {
  if (!deviceToken || typeof deviceToken !== 'string') return null;
  const dot = deviceToken.indexOf('.');
  if (dot <= 0) return null;
  const deviceId = deviceToken.slice(0, dot);
  const expected = issueDeviceToken(userId, deviceId);
  if (!timingSafeEqualStr(deviceToken, expected)) return null;
  return deviceId;
}

function signQrPayload(sessionId, slot, nonce) {
  return crypto
    .createHmac('sha256', QR_SECRET)
    .update(`${sessionId}:${slot}:${nonce}`)
    .digest('hex')
    .slice(0, 16);
}

function generateQrToken(sessionId, slot, nonce = crypto.randomBytes(6).toString('hex')) {
  const sig = signQrPayload(sessionId, slot, nonce);
  return {
    nonce,
    token: `QRC1|${sessionId}|${slot}|${nonce}|${sig}`,
  };
}

function parseAndVerifyQrToken(token) {
  if (!token || typeof token !== 'string') {
    return { valid: false, reason: 'INVALID_FORMAT' };
  }
  const parts = token.trim().split('|');
  if (parts.length !== 5 || parts[0] !== 'QRC1') {
    return { valid: false, reason: 'INVALID_FORMAT' };
  }
  const [, sessionId, slotStr, nonce, sig] = parts;
  const slot = Number.parseInt(slotStr, 10);
  if (!sessionId || !Number.isInteger(slot) || slot < 0 || !nonce || !sig) {
    return { valid: false, reason: 'INVALID_FORMAT' };
  }
  const expectedSig = signQrPayload(sessionId, slot, nonce);
  if (!timingSafeEqualStr(sig, expectedSig)) {
    return { valid: false, reason: 'INVALID_SIGNATURE' };
  }
  return { valid: true, sessionId, slot, nonce };
}

module.exports = {
  QR_SLOT_SECONDS,
  hashPassword,
  verifyPassword,
  issueAuthToken,
  verifyAuthToken,
  issueDeviceToken,
  verifyDeviceToken,
  generateQrToken,
  parseAndVerifyQrToken,
};
