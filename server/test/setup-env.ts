process.env.TZ = 'Asia/Ho_Chi_Minh';
process.env.DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? 'postgres://qrclass:qrclass@localhost:5432/qrclass_test';
process.env.JWT_SECRET = 'test-secret-at-least-16-chars';
process.env.QR_SLOT_SECONDS = '20';
process.env.QR_GRACE_SECONDS = '5';
process.env.DEMO_SESSION = 'true';
process.env.SEED_ON_START = 'true';
