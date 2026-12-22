import './setup-env';

import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { INestApplication } from '@nestjs/common';
import { strToU8, zipSync } from 'fflate';
import readWorkbook from 'read-excel-file/node';
import request from 'supertest';

import { createApp } from '../src/bootstrap';
import { DbService } from '../src/db/db.service';
import { accountsWorkbook } from '../src/import/accounts-file';
import { applyImport, NewAccount, planImport } from '../src/import/importer';
import { readImportFile } from '../src/import/workbook';
import { ScheduleService } from '../src/schedule/schedule.service';

const dir = mkdtempSync(join(tmpdir(), 'nhap-'));
const TEMPLATE = join(__dirname, '..', '..', 'nhap-lop', 'mau-nhap-lop.xlsx');
let seq = 0;

/** Ghi file .xlsx tối thiểu: mỗi trang là một bảng chữ. */
function workbook(sheets: Record<string, (string | number)[][]>): string {
  const names = Object.keys(sheets);
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const col = (i: number) => String.fromCharCode(65 + i);
  const files: Record<string, string> = {
    '_rels/.rels': `<Relationships xmlns="${pkg}"><Relationship Id="r1" Type="${rel}/officeDocument" Target="xl/workbook.xml"/></Relationships>`,
    'xl/workbook.xml': `<workbook xmlns="${main}" xmlns:r="${rel}"><sheets>${names.map((n, i) => `<sheet name="${n}" sheetId="${i + 1}" r:id="r${i + 1}"/>`).join('')}</sheets></workbook>`,
    'xl/_rels/workbook.xml.rels': `<Relationships xmlns="${pkg}">${names.map((_, i) => `<Relationship Id="r${i + 1}" Type="${rel}/worksheet" Target="worksheets/sheet${i + 1}.xml"/>`).join('')}</Relationships>`,
  };
  names.forEach((n, i) => {
    const rows = sheets[n].map(
      (r, y) =>
        `<row r="${y + 1}">${r.map((v, x) => (v === '' ? '' : typeof v === 'number' ? `<c r="${col(x)}${y + 1}"><v>${v}</v></c>` : `<c r="${col(x)}${y + 1}" t="inlineStr"><is><t>${v}</t></is></c>`)).join('')}</row>`,
    );
    files[`xl/worksheets/sheet${i + 1}.xml`] = `<worksheet xmlns="${main}"><sheetData>${rows.join('')}</sheetData></worksheet>`;
  });
  const path = join(dir, `${seq++}.xlsx`);
  writeFileSync(path, zipSync(Object.fromEntries(Object.entries(files).map(([k, v]) => [k, strToU8(v)]))));
  return path;
}

const GV = [['Mã GV', 'Họ tên', 'Email'], ['GV900', 'Đỗ Thị Hạnh', 'hanh@truong.vn']];
const MON = ['Mã môn', 'Tên môn', 'Mã GV', 'Thứ', 'Giờ bắt đầu', 'Giờ kết thúc', 'Phòng', 'Từ ngày', 'Đến ngày'];
const NOW = new Date(2027, 0, 6, 10, 0); // thứ Tư 06/01/2027

let app: INestApplication;
let db: DbService;
let schedule: ScheduleService;

beforeAll(async () => {
  app = await createApp();
  await app.init();
  db = app.get(DbService);
  schedule = app.get(ScheduleService);
});
afterAll(() => app.close());

const apply = async (path: string, options: Parameters<typeof applyImport>[2] = {}) => {
  const data = await readImportFile(path);
  expect(data.errors).toEqual([]);
  const out = await applyImport(db, data, { now: NOW, ...options });
  schedule.invalidateCache();
  return out;
};
const on = async (y: number, m: number, d: number) =>
  (await schedule.forDay(new Date(y, m - 1, d))).filter((s) => s.courseCode.startsWith('CMP177')).map((s) => s.id);
const classOf = async (course: string) =>
  (
    await db.query<{ code: string }>(
      'SELECT u.code FROM enrollments e JOIN users u ON u.id = e.student_id WHERE e.course_code = $1 ORDER BY u.code',
      [course],
    )
  ).map((r) => r.code);

describe('Đọc file Excel', () => {
  it('đọc được file mẫu', async () => {
    const d = await readImportFile(TEMPLATE);
    expect(d.errors).toEqual([]);
    expect(d.people).toHaveLength(3);
    expect(d.courses[0].slots).toEqual([
      { weekday: 1, start: 420, minutes: 150, room: 'E1-02.05', fromDay: '2027-01-04', toDay: '2027-04-24' },
      { weekday: 4, start: 750, minutes: 150, room: 'E1-02.05', fromDay: '2027-01-04', toDay: '2027-04-24' },
    ]);
  });

  it('nhận danh sách kiểu của trường: có dòng tiêu đề ở trên, họ lót và tên tách cột, mã số là số', async () => {
    const d = await readImportFile(
      workbook({
        'Sinh Viên': [
          ['TRƯỜNG ĐẠI HỌC CÔNG NGHỆ TP.HCM'],
          ['Danh sách lớp 23DTHB3'],
          ['STT', 'Mã số', 'Họ lót', 'Tên', 'Mã môn học'],
          [1, 2280609001, 'Nguyễn  Quốc', 'Thái', 'cmp177-01; NET302'],
          ['', '', '', '', ''],
          [2, 2280609002, 'Phạm', 'Văn Phúc', 'CMP177-01'],
          ['', '', '', '', 'CMP177-01'],
        ],
      }),
    );
    expect(d.errors).toEqual([]);
    expect(d.people.map((p) => [p.code, p.name])).toEqual([
      ['2280609001', 'Nguyễn Quốc Thái'],
      ['2280609002', 'Phạm Văn Phúc'],
    ]);
    expect([...d.enrollments.keys()]).toEqual(['CMP177-01', 'NET302']);
  });

  it('mọi lỗi đều chỉ đúng trang, đúng dòng', async () => {
    const d = await readImportFile(
      workbook({
        GiangVien: [...GV, ['GV901', 'Lê A', 'hanh@truong.vn']],
        MonHoc: [
          MON,
          ['A1', 'Môn A', 'GV900', '9', '7:00', '6:00', 'P1', '31/02/2027', ''],
          ['A2', 'Môn B', 'GV900', 'CN', '25:00', '9h', 'P1', '', ''],
        ],
        SinhVien: [['MSSV', 'Họ tên', 'Mã môn'], ['1', 'Một', 'A1'], ['1', 'Người khác', 'A1'], ['2', 'Hai', '']],
      }),
    );
    const all = d.errors.join('\n');
    for (const part of [
      'Trang "GiangVien" dòng 3: email hanh@truong.vn trùng',
      'Trang "MonHoc" dòng 2: thứ "9"',
      'Trang "MonHoc" dòng 2: giờ kết thúc phải sau',
      'Trang "MonHoc" dòng 2: "Từ ngày"',
      'Trang "MonHoc" dòng 3: giờ bắt đầu',
      'Trang "SinhVien" dòng 3: mã số 1 đã dùng cho "Một"',
      'Trang "SinhVien" dòng 4: chưa ghi mã môn',
    ]) {
      expect(all).toContain(part);
    }
    expect((await readImportFile(workbook({ Sheet1: [['x']] }))).errors[0]).toContain('GiangVien');
    expect((await readImportFile(workbook({ SinhVien: [['MSSV'], ['1']] }))).errors[0]).toContain('thiếu cột "Họ tên", "Mã môn"');
  });
});

describe('Nhập vào hệ thống', () => {
  const SV = ['MSSV', 'Họ tên', 'Mã môn', 'Email', 'Mật khẩu'];
  const first = () =>
    workbook({
      GiangVien: GV,
      MonHoc: [MON, ['CMP177-01', 'Di động', 'GV900', '4', '9:00', '11:30', 'E1', '', '30/01/2027']],
      SinhVien: [SV, ['2280609001', 'Nguyễn A', 'CMP177-01', '', ''], ['2280609002', 'Trần B', 'CMP177-01', 'b@truong.vn', 'matkhau9']],
    });

  it('tạo tài khoản đăng nhập được, lịch đúng ngày, giảng viên mở điểm danh được', async () => {
    let saved: NewAccount[] = [];
    await apply(first(), { saveAccounts: (a) => (saved = a) });
    expect(saved).toHaveLength(3);
    const a = saved.find((x) => x.code === '2280609001')!;
    expect(a.password).toMatch(/^[a-z2-9]{8}$/);

    const http = app.getHttpServer();
    const login = (email: string, password: string, deviceId?: string) =>
      request(http).post('/auth/login').send({ email, password, deviceId });
    await login('2280609001', a.password, 'may-1').expect(200);
    await login('2280609002', 'matkhau9', 'may-2').expect(200);
    await login('b@truong.vn', 'matkhau9', 'may-2').expect(200);
    await login('2280609002', 'sai', 'may-2').expect(401);
    await login('gv900', saved.find((x) => x.role === 'lecturer')!.password).expect(200);

    // Không ghi "Từ ngày" thì tính từ hôm nhập, không dựng ra các buổi trong quá khứ.
    expect(await on(2026, 12, 30)).toEqual([]);
    expect(await on(2027, 1, 6)).toEqual(['CMP177-01-20270106-0900']);
    expect(await on(2027, 1, 27)).toEqual(['CMP177-01-20270127-0900']);
    expect(await on(2027, 2, 3)).toEqual([]);
    expect(await schedule.byId('CMP177-01-20270203-0900')).toBeNull();
    expect((await schedule.byId('CMP177-01-20270127-0900'))?.lecturerName).toBe('Đỗ Thị Hạnh');
  });

  it('nhập lại cùng file thì không đổi gì', async () => {
    const plan = await planImport(db, await readImportFile(first()));
    expect(plan.newPeople).toEqual([]);
    expect(plan.added).toEqual([]);
    expect(plan.removed).toEqual([]);
    await apply(first());
    expect(await on(2027, 1, 13)).toEqual(['CMP177-01-20270113-0900']);
  });

  it('đổi lịch giữa kỳ: buổi đã học vẫn còn, buổi sau theo lịch mới; lớp theo đúng file', async () => {
    const later = new Date(2027, 0, 11, 8, 0);
    const path = workbook({
      MonHoc: [MON, ['CMP177-01', 'Di động', 'GV900', '6', '13:00', '15:30', 'E2', '', '']],
      SinhVien: [SV, ['2280609002', 'Trần Văn B', 'CMP177-01', '', ''], ['2280609003', 'Lê C', 'CMP177-01', '', '']],
    });
    const { plan } = await apply(path, { now: later });
    expect(plan.removed).toEqual([{ course: 'CMP177-01', names: ['Nguyễn A'] }]);
    expect(await on(2027, 1, 6)).toEqual(['CMP177-01-20270106-0900']);
    expect(await on(2027, 1, 13)).toEqual([]);
    expect(await on(2027, 1, 15)).toEqual(['CMP177-01-20270115-1300']);
    expect(await classOf('CMP177-01')).toEqual(['2280609002', '2280609003']);
    const [b] = await db.query<{ name: string; email: string }>(`SELECT name, email FROM users WHERE code = '2280609002'`);
    expect(b).toEqual({ name: 'Trần Văn B', email: 'b@truong.vn' });
  });

  it('môn đã kết thúc: nhập lại nhiều lần không bị trùng buổi', async () => {
    const path = workbook({ MonHoc: [MON, ['CU1', 'Môn cũ', 'GV900', 'CN', '7:30', '11:35', 'E1', '25/05/2026', '31/05/2026']] });
    for (let i = 0; i < 3; i++) await apply(path);
    const ids = (await schedule.forDay(new Date(2026, 4, 31))).filter((s) => s.courseCode === 'CU1');
    expect(ids).toHaveLength(1);
    expect((await schedule.forDay(new Date(2026, 5, 7))).filter((s) => s.courseCode === 'CU1')).toEqual([]);
  });

  it('môn, giảng viên không có hoặc email của người khác thì báo lỗi, không ghi gì', async () => {
    const before = await db.query('SELECT count(*) AS n FROM users');
    const data = await readImportFile(
      workbook({
        MonHoc: [MON, ['X1', 'X', 'GV999', '2', '7:00', '9:00', 'P', '', '']],
        SinhVien: [SV, ['99', 'Người Lạ', 'KHONGCO', 'b@truong.vn', '']],
      }),
    );
    const plan = await planImport(db, data);
    expect(plan.errors.join('\n')).toMatch(/GV999[\s\S]*KHONGCO|KHONGCO[\s\S]*GV999/);
    expect(plan.errors.join('\n')).toContain('b@truong.vn đang thuộc');
    await expect(applyImport(db, data)).rejects.toThrow('GV999');
    expect(await db.query('SELECT count(*) AS n FROM users')).toEqual(before);
  });

  it('không ghi được file mật khẩu thì hủy cả lượt nhập', async () => {
    const data = await readImportFile(workbook({ SinhVien: [SV, ['77', 'Mới', 'NET302', '', '']] }));
    await expect(
      applyImport(db, data, { saveAccounts: () => { throw new Error('đĩa đầy'); } }),
    ).rejects.toThrow('đĩa đầy');
    expect(await db.query(`SELECT 1 FROM users WHERE code = '77'`)).toEqual([]);
    expect((await classOf('NET302')).length).toBe(12);
  });

  it('trùng phòng, trùng giờ thì nhắc chứ không chặn', async () => {
    const plan = await planImport(
      db,
      await readImportFile(
        workbook({
          MonHoc: [MON, ['M1', 'M1', 'GV900', '2', '7:00', '9:00', 'P1', '', ''], ['M2', 'M2', 'GV0123', 'Thứ hai', '8:30', '10:00', 'P1', '', '']],
        }),
      ),
    );
    expect(plan.errors).toEqual([]);
    expect(plan.warnings).toEqual(['M1 và M2 cùng dùng phòng P1 lúc 08:30 Thứ 2.']);
  });

  it('xóa dữ liệu mẫu: chỉ còn dữ liệu thật, không để lại rác', async () => {
    await apply(first(), { removeSample: true });
    expect(await db.query(`SELECT 1 FROM users WHERE email LIKE '%@qrclass.app'`)).toEqual([]);
    expect((await db.query<{ code: string }>('SELECT code FROM courses')).map((c) => c.code)).toEqual(['CMP177-01', 'CU1']);
    expect(await db.query('SELECT 1 FROM attendance')).toEqual([]);
    expect(await db.query('PRAGMA foreign_key_check')).toEqual([]);
    expect(await classOf('CMP177-01')).toEqual(['2280609001', '2280609002']);
  });
});

it('file mật khẩu mở lại được, giữ số 0 ở đầu và ký tự đặc biệt', async () => {
  const path = join(dir, 'tk.xlsx');
  writeFileSync(
    path,
    accountsWorkbook([{ role: 'student', name: 'Lê <A> & B', code: '0123', login: '0123', password: 'x&y', courses: ['M1', 'M2'] }]),
  );
  const [sheet] = await readWorkbook(path);
  expect(sheet.data[1]).toEqual(['Sinh viên', 'Lê <A> & B', '0123', '0123', 'x&y', 'M1, M2']);
});
