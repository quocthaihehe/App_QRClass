/* eslint-disable no-console */
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, extname, join } from 'node:path';
import { createInterface } from 'node:readline/promises';

import { two } from '../common/time';
import { loadConfig } from '../config';
import { DbService } from '../db/db.service';
import { accountsWorkbook } from './accounts-file';
import { applyImport, countSample, Plan, planImport } from './importer';
import { readImportFile } from './workbook';

/** Chạy từ nhap-lop.bat: xem trước, hỏi lại rồi mới ghi. */
async function main(): Promise<number> {
  const args = process.argv.slice(2);
  const flag = (name: string) => args.includes(name);
  const file = args.find((a) => !a.startsWith('--'));
  if (!file) {
    console.log('Hãy kéo file Excel thả vào nhap-lop.bat. File mẫu: nhap-lop\\mau-nhap-lop.xlsx');
    return 1;
  }
  if (extname(file).toLowerCase() !== '.xlsx') {
    console.log('Chỉ đọc được file .xlsx. Mở file trong Excel rồi chọn Lưu thành (Save As), loại "Excel Workbook".');
    return 1;
  }

  let data;
  try {
    data = await readImportFile(file);
  } catch (e) {
    const code = (e as { code?: string }).code;
    console.log(
      code === 'ENOENT' ? `Không thấy file ${file}.`
      : code === 'EBUSY' || code === 'EPERM' ? 'File đang mở trong Excel. Lưu và đóng lại rồi thử lần nữa.'
      : `Không đọc được file này: ${(e as Error).message}`,
    );
    return 1;
  }

  const config = loadConfig();
  const db = new DbService(config);
  try {
    await db.migrate();
    const plan = await planImport(db, data);
    printPlan(plan);
    if (plan.errors.length > 0) return 1;
    if (flag('--xem-truoc')) return 0;

    const sample = await countSample(db);
    let removeSample = flag('--xoa-mau');
    if (!flag('--dong-y')) {
      const rl = createInterface({ input: process.stdin, output: process.stdout });
      const yes = async (q: string) => /^(c|co|có|y|yes)$/i.test((await rl.question(`${q} (c = có, Enter = không): `)).trim());
      if (!(await yes('\nGhi vào hệ thống?'))) {
        rl.close();
        console.log('Chưa ghi gì cả.');
        return 0;
      }
      if (sample > 0 && !removeSample) {
        console.log(`\nĐang có ${sample} tài khoản mẫu dùng chung mật khẩu 123456. Còn thử nghiệm thì nên giữ.`);
        console.log('Xóa thì mất luôn các môn mẫu, lượt điểm danh, đơn nghỉ và khuôn mặt của những tài khoản đó.');
        removeSample = await yes('Xóa dữ liệu mẫu?');
      }
      rl.close();
    }

    const now = new Date();
    const stamp = `${now.getFullYear()}${two(now.getMonth() + 1)}${two(now.getDate())}-${two(now.getHours())}${two(now.getMinutes())}${two(now.getSeconds())}`;
    const backup = join(dirname(config.databasePath), `truoc-khi-nhap-${stamp}.db`);
    await db.query('VACUUM INTO $1', [backup]);

    const outDir = join(__dirname, '..', '..', '..', 'nhap-lop');
    const outFile = join(outDir, `tai-khoan-moi-${stamp}.xlsx`);
    let wrote = false;
    try {
      const { accounts } = await applyImport(db, data, {
        removeSample,
        onProgress: (done, total) => {
          if (done % 25 === 0 || done === total) console.log(`Tạo mật khẩu ${done}/${total}`);
        },
        saveAccounts: (list) => {
          if (list.length === 0) return;
          mkdirSync(outDir, { recursive: true });
          writeFileSync(outFile, accountsWorkbook(list));
          wrote = true;
        },
      });
      console.log('\nĐã nhập xong.');
      if (wrote) {
        console.log(`${accounts.length} tài khoản mới, mật khẩu nằm trong: ${outFile}`);
        console.log('Phát mật khẩu xong thì cất hoặc xóa file này. Hệ thống không lưu mật khẩu dạng đọc được.');
      }
    } catch (e) {
      if (wrote) rmSync(outFile, { force: true });
      throw e;
    }
    console.log(`Bản sao dữ liệu trước khi nhập: ${backup}`);
    console.log('Server đang chạy thì không cần tắt, kéo xuống để tải lại trong app là thấy lịch mới.');
    return 0;
  } finally {
    db.onModuleDestroy();
  }
}

function printPlan(p: Plan): void {
  const list = (names: string[]) => names.slice(0, 5).join(', ') + (names.length > 5 ? `, và ${names.length - 5} người khác` : '');
  if (p.errors.length > 0) {
    console.log(`\nCó ${p.errors.length} lỗi, chưa ghi gì cả:`);
    for (const e of p.errors.slice(0, 30)) console.log(`  - ${e}`);
    if (p.errors.length > 30) console.log(`  ... và ${p.errors.length - 30} lỗi nữa`);
    console.log('\nSửa trong Excel, lưu lại rồi nhập lại.');
    return;
  }
  const count = (role: string) => p.newPeople.filter((x) => x.role === role).length;
  console.log('\nSẽ thay đổi:');
  console.log(`  Giảng viên mới: ${count('lecturer')}`);
  console.log(`  Sinh viên mới: ${count('student')}`);
  console.log(`  Tài khoản đã có, cập nhật: ${p.updatedPeople.length}`);
  console.log(`  Môn mới: ${p.newCourses.map((c) => c.code).join(', ') || 'không'}`);
  console.log(`  Môn đã có, thay tên, giảng viên và lịch theo file: ${p.updatedCourses.map((c) => c.code).join(', ') || 'không'}`);
  for (const a of p.added) console.log(`  ${a.course}: thêm ${a.codes.length} sinh viên vào lớp`);
  for (const r of p.removed) console.log(`  ${r.course}: BỚT ${r.names.length} sinh viên không có trong file (${list(r.names)})`);
  if (p.warnings.length > 0) {
    console.log('\nNên xem lại (vẫn nhập được):');
    for (const w of p.warnings.slice(0, 15)) console.log(`  - ${w}`);
  }
}

main().then(
  (code) => { process.exitCode = code; },
  (e) => {
    console.error(`\nNhập không thành công, dữ liệu cũ giữ nguyên.\n${(e as Error).message}`);
    process.exitCode = 1;
  },
);
