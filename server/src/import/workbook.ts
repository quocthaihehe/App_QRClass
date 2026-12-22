import readWorkbook from 'read-excel-file/node';

/** Đọc file Excel nhập lớp thành dữ liệu đã kiểm tra. Không đụng tới cơ sở dữ liệu. */

export interface PersonRow {
  role: 'student' | 'lecturer';
  code: string;
  name: string;
  email: string | null;
  department: string | null;
  password: string | null;
  where: string;
}

export interface SlotRow {
  /** 1 = thứ Hai ... 7 = Chủ nhật. */
  weekday: number;
  start: number;
  minutes: number;
  room: string;
  fromDay: string | null;
  toDay: string | null;
}

export interface CourseRow {
  code: string;
  name: string;
  lecturer: string;
  slots: SlotRow[];
  where: string;
}

export interface ImportData {
  people: PersonRow[];
  courses: CourseRow[];
  /** Mã môn -> mã số sinh viên. Chỉ có các môn xuất hiện ở trang sinh viên. */
  enrollments: Map<string, Set<string>>;
  /** Nơi nhắc tới mã môn lần đầu, để báo lỗi. */
  enrolledAt: Map<string, string>;
  errors: string[];
}

type Cell = string | number | boolean | Date | null | undefined;
type Field =
  | 'code' | 'name' | 'surname' | 'given' | 'email' | 'department' | 'password' | 'courses'
  | 'course' | 'courseName' | 'lecturer' | 'weekday' | 'start' | 'end' | 'room' | 'from' | 'to';

/** Bỏ dấu, chữ hoa, khoảng trắng và ký hiệu: "Họ & Tên" -> "hoten". */
const plain = (v: unknown): string =>
  String(v ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '');

const PERSON_FIELDS: Partial<Record<Field, string[]>> = {
  code: ['mssv', 'maso', 'masosinhvien', 'masv', 'masinhvien', 'magv', 'magiangvien', 'msgv'],
  name: ['hoten', 'hovaten', 'tensinhvien', 'tengiangvien', 'hotensinhvien', 'hotengiangvien'],
  surname: ['holot', 'hodem', 'hovatendem', 'ho'],
  given: ['ten'],
  email: ['email', 'thudientu'],
  department: ['khoa', 'donvi', 'nganh'],
  password: ['matkhau'],
  courses: ['mamon', 'mamonhoc', 'cacmon', 'mahocphan', 'malophocphan', 'monhoc'],
};

const COURSE_FIELDS: Partial<Record<Field, string[]>> = {
  course: ['mamon', 'mamonhoc', 'mahocphan', 'malophocphan'],
  courseName: ['tenmon', 'tenmonhoc', 'tenhocphan'],
  lecturer: ['magv', 'magiangvien', 'msgv'],
  weekday: ['thu', 'ngayhoc'],
  start: ['giobatdau', 'batdau', 'giovao'],
  end: ['gioketthuc', 'ketthuc', 'giora'],
  room: ['phong', 'phonghoc'],
  from: ['tungay', 'ngaybatdau'],
  to: ['denngay', 'ngayketthuc'],
};

const LABEL: Record<Field, string> = {
  code: 'Mã số', name: 'Họ tên', surname: 'Họ lót', given: 'Tên', email: 'Email', department: 'Khoa',
  password: 'Mật khẩu', courses: 'Mã môn', course: 'Mã môn', courseName: 'Tên môn', lecturer: 'Mã GV',
  weekday: 'Thứ', start: 'Giờ bắt đầu', end: 'Giờ kết thúc', room: 'Phòng', from: 'Từ ngày', to: 'Đến ngày',
};

interface Row {
  where: string;
  get: (f: Field) => Cell;
  text: (f: Field) => string;
}

/** Tìm dòng tiêu đề trong 15 dòng đầu, vì file của trường thường có vài dòng tên trường, tên lớp ở trên. */
function readRows(
  sheet: string,
  data: Cell[][],
  fields: Partial<Record<Field, string[]>>,
  required: Field[][],
  errors: string[],
): Row[] {
  let best = new Map<Field, number>();
  let header = -1;
  for (let i = 0; i < Math.min(15, data.length); i++) {
    const found = new Map<Field, number>();
    data[i].forEach((cell, col) => {
      const key = plain(cell);
      for (const [f, names] of Object.entries(fields) as [Field, string[]][]) {
        if (!found.has(f) && names.includes(key)) found.set(f, col);
      }
    });
    if (found.size > best.size) [best, header] = [found, i];
  }
  const missing = required.filter((any) => !any.some((f) => best.has(f)));
  if (missing.length > 0) {
    errors.push(`Trang "${sheet}": thiếu cột ${missing.map((m) => `"${LABEL[m[0]]}"`).join(', ')}.`);
    return [];
  }
  const rows: Row[] = [];
  for (let i = header + 1; i < data.length; i++) {
    const line = data[i];
    const get = (f: Field): Cell => (best.has(f) ? line[best.get(f)!] : null);
    const text = (f: Field) => String(get(f) ?? '').replace(/\s+/g, ' ').trim();
    if ([...best.keys()].every((f) => text(f) === '')) continue;
    rows.push({ where: `Trang "${sheet}" dòng ${i + 1}`, get, text });
  }
  return rows;
}

const WEEKDAYS: Record<string, number> = {
  hai: 1, ba: 2, tu: 3, bon: 3, nam: 4, sau: 5, bay: 6, cn: 7, chunhat: 7,
  '2': 1, '3': 2, '4': 3, '5': 4, '6': 5, '7': 6, '8': 7,
};
const readWeekday = (v: Cell): number | null => WEEKDAYS[plain(v).replace(/^(thu|t)(?=.)/, '')] ?? null;

/** "7:00", "7h30", "07h", ô giờ của Excel, hoặc phần lẻ của ngày. Trả số phút từ 0 giờ. */
function readTime(v: Cell): number | null {
  if (v instanceof Date) return v.getUTCHours() * 60 + v.getUTCMinutes();
  if (typeof v === 'number') return v > 0 && v < 1 ? Math.round(v * 1440) : null;
  const m = /^(\d{1,2})\s*[:hg.]\s*(\d{2})?(?::\d{2})?$/i.exec(String(v ?? '').trim());
  if (!m) return null;
  const [h, min] = [Number(m[1]), Number(m[2] ?? 0)];
  return h < 24 && min < 60 ? h * 60 + min : null;
}

/** Ô ngày của Excel hoặc chữ dạng ngày/tháng/năm. Trả yyyy-MM-dd, undefined nếu sai. */
function readDay(v: Cell): string | null | undefined {
  if (v === null || v === undefined || String(v).trim() === '') return null;
  if (v instanceof Date) return v.toISOString().slice(0, 10);
  const m = /^(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})$/.exec(String(v).trim());
  if (!m) return undefined;
  const iso = `${m[3]}-${m[2].padStart(2, '0')}-${m[1].padStart(2, '0')}`;
  const d = new Date(`${iso}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(iso) ? iso : undefined;
}

const CODE = /^[A-Z0-9][A-Z0-9_.-]{0,29}$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function readImportFile(path: string): Promise<ImportData> {
  const out: ImportData = {
    people: [],
    courses: [],
    enrollments: new Map(),
    enrolledAt: new Map(),
    errors: [],
  };
  const { errors } = out;
  const sheets = (await readWorkbook(path)) as unknown as { sheet: string; data: Cell[][] }[];
  const find = (...names: string[]) => sheets.find((s) => names.includes(plain(s.sheet)));

  const lecturers = find('giangvien', 'gv');
  const courses = find('monhoc', 'mon', 'thoikhoabieu', 'tkb');
  const students = find('sinhvien', 'sv');
  if (!lecturers && !courses && !students) {
    errors.push('File phải có ít nhất một trang tên "GiangVien", "MonHoc" hoặc "SinhVien". Xem file mẫu.');
    return out;
  }

  const byKey = new Map<string, PersonRow>();
  const addPerson = (role: PersonRow['role'], row: Row): PersonRow | null => {
    const code = row.text('code').toUpperCase();
    const name = row.text('name') || `${row.text('surname')} ${row.text('given')}`.trim();
    const email = row.text('email').toLowerCase() || null;
    if (!CODE.test(code)) {
      errors.push(`${row.where}: mã số "${code}" chưa hợp lệ.`);
      return null;
    }
    const person: PersonRow = {
      role, code, name, email,
      department: row.text('department') || null,
      password: row.text('password') || null,
      where: row.where,
    };
    const same = byKey.get(`${role}:${code}`);
    if (same) {
      // Một sinh viên học nhiều môn có thể nằm ở nhiều dòng, miễn là cùng một người.
      if (name && plain(name) !== plain(same.name)) {
        errors.push(`${row.where}: mã số ${code} đã dùng cho "${same.name}" ở ${same.where}.`);
      }
      same.email ??= email;
      same.password ??= person.password;
      return same;
    }
    if (!name) errors.push(`${row.where}: thiếu họ tên của ${code}.`);
    if (email && !EMAIL.test(email)) errors.push(`${row.where}: email "${email}" chưa đúng.`);
    if (person.password && person.password.length < 6) {
      errors.push(`${row.where}: mật khẩu cần ít nhất 6 ký tự.`);
    }
    byKey.set(`${role}:${code}`, person);
    out.people.push(person);
    return person;
  };

  if (lecturers) {
    const rows = readRows(lecturers.sheet, lecturers.data, PERSON_FIELDS, [['code'], ['name', 'given']], errors);
    for (const row of rows) addPerson('lecturer', row);
  }

  if (courses) {
    const need: Field[][] = [['course'], ['courseName'], ['lecturer'], ['weekday'], ['start'], ['end'], ['room']];
    const byCode = new Map<string, CourseRow>();
    for (const row of readRows(courses.sheet, courses.data, COURSE_FIELDS, need, errors)) {
      const code = row.text('course').toUpperCase();
      const problem = (text: string) => errors.push(`${row.where}: ${text}`);
      if (!CODE.test(code)) {
        problem(`mã môn "${code}" chưa hợp lệ, chỉ dùng chữ không dấu, số và dấu gạch.`);
        continue;
      }
      let course = byCode.get(code);
      const name = row.text('courseName');
      const lecturer = row.text('lecturer').toUpperCase();
      if (!course) {
        if (!name) problem(`thiếu tên môn ${code}.`);
        if (!lecturer) problem(`thiếu mã giảng viên của môn ${code}.`);
        course = { code, name, lecturer, slots: [], where: row.where };
        byCode.set(code, course);
        out.courses.push(course);
      } else if (lecturer && lecturer !== course.lecturer) {
        problem(`môn ${code} có hai giảng viên (${course.lecturer} và ${lecturer}). Hãy tách thành hai mã, ví dụ ${code}-01 và ${code}-02.`);
      }
      const weekday = readWeekday(row.get('weekday'));
      const start = readTime(row.get('start'));
      const end = readTime(row.get('end'));
      const room = row.text('room');
      const fromDay = readDay(row.get('from'));
      const toDay = readDay(row.get('to'));
      if (!weekday) problem(`thứ "${row.text('weekday')}" chưa đúng, ghi 2 đến 7 hoặc CN.`);
      if (start === null) problem('giờ bắt đầu chưa đúng, ghi dạng 7:00.');
      if (end === null) problem('giờ kết thúc chưa đúng, ghi dạng 9:30.');
      if (start !== null && end !== null && end <= start) problem('giờ kết thúc phải sau giờ bắt đầu.');
      if (!room) problem('thiếu phòng học.');
      if (fromDay === undefined) problem('"Từ ngày" chưa đúng, ghi dạng 04/01/2027.');
      if (toDay === undefined) problem('"Đến ngày" chưa đúng, ghi dạng 25/04/2027.');
      if (fromDay && toDay && toDay < fromDay) problem('"Đến ngày" phải sau "Từ ngày".');
      if (!weekday || start === null || end === null || !room) continue;
      if (course.slots.some((s) => s.weekday === weekday && s.start === start && s.fromDay === (fromDay ?? null))) {
        problem(`buổi này của môn ${code} bị ghi hai lần.`);
        continue;
      }
      course.slots.push({
        weekday, start, minutes: end - start, room,
        fromDay: fromDay ?? null, toDay: toDay ?? null,
      });
    }
  }

  if (students) {
    const need: Field[][] = [['code'], ['name', 'given'], ['courses']];
    for (const row of readRows(students.sheet, students.data, PERSON_FIELDS, need, errors)) {
      // Dòng điền sẵn mã môn, khoa cho tiện mà chưa có sinh viên thì bỏ qua.
      if (!row.text('code') && !row.text('name') && !row.text('given')) continue;
      const person = addPerson('student', row);
      if (!person) continue;
      const list = row.text('courses').toUpperCase().split(/[,;\n]+/).map((x) => x.trim()).filter(Boolean);
      if (list.length === 0) errors.push(`${row.where}: chưa ghi mã môn của ${person.code}.`);
      for (const code of list) {
        if (!out.enrollments.has(code)) {
          out.enrollments.set(code, new Set());
          out.enrolledAt.set(code, row.where);
        }
        out.enrollments.get(code)!.add(person.code);
      }
    }
  }

  const emails = new Map<string, PersonRow>();
  for (const p of out.people) {
    if (!p.email) continue;
    const other = emails.get(p.email);
    if (other) errors.push(`${p.where}: email ${p.email} trùng với ${other.where}.`);
    emails.set(p.email, p);
  }
  return out;
}
