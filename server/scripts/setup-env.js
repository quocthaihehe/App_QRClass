// Tạo server/.env ở lần chạy đầu, với các khóa ngẫu nhiên. Đã có .env thì chỉ thêm khóa còn thiếu.
const { randomBytes } = require('node:crypto');
const { existsSync, readFileSync, writeFileSync } = require('node:fs');
const { join } = require('node:path');

const root = join(__dirname, '..');
const target = join(root, '.env');
const secret = () => randomBytes(32).toString('base64url');

if (!existsSync(target)) {
  const text = readFileSync(join(root, '.env.example'), 'utf8')
    .replace(/^JWT_SECRET=.*$/m, `JWT_SECRET=${secret()}`)
    .replace(/^FACE_KEY=.*$/m, `FACE_KEY=${secret()}`);
  writeFileSync(target, text);
  console.log('Đã tạo server/.env');
} else {
  const text = readFileSync(target, 'utf8');
  if (!/^FACE_KEY=\S+/m.test(text)) {
    const kept = text.replace(/^FACE_KEY=.*\r?\n?/m, '').replace(/\s*$/, '\n');
    writeFileSync(target, `${kept}FACE_KEY=${secret()}\n`);
    console.log('Đã thêm FACE_KEY vào server/.env');
  }
}
