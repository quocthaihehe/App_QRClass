import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Ip,
  Param,
  ParseIntPipe,
  Post,
  Put,
  Query,
  StreamableFile,
} from '@nestjs/common';

import { AttendanceService } from './attendance/attendance.service';
import { CurrentUser, DeviceId, Public, Roles } from './auth/auth.guard';
import { AuthService, UserRow, userToJson } from './auth/auth.service';
import {
  AppError,
  ErrorCode,
  requireString,
} from './common/errors';
import { addDays, parseDay } from './common/time';
import { DisplayService } from './display/display.service';
import { FaceService, parseFace } from './face/face.service';
import { LeaveService, parseImages, parsePaperInfo } from './leave/leave.service';
import { TeachingLeaveService, parseTeachingLeave } from './leave/teaching-leave.service';
import { RealtimeService } from './realtime/realtime.service';
import { ScheduleService, sessionToJson } from './schedule/schedule.service';
import { DemoService } from './schedule/demo.service';
import { SurpriseService } from './surprise/surprise.service';

@Controller()
export class HealthController {
  @Public()
  @Get('health')
  health() {
    return { ok: true, time: new Date().toISOString() };
  }
}

@Controller()
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly realtime: RealtimeService,
  ) {}

  @Public()
  @Post('auth/login')
  @HttpCode(200)
  login(@Body() body: unknown, @Ip() ip: string) {
    const deviceRaw = (body as Record<string, unknown> | undefined)?.deviceId;
    const deviceId = typeof deviceRaw === 'string' && deviceRaw.length > 0 ? deviceRaw : null;
    if (deviceId && deviceId.length > 128) throw new AppError(ErrorCode.VALIDATION_FAILED);
    return this.auth.login(
      requireString(body, 'email'),
      requireString(body, 'password'),
      deviceId,
      ip,
    );
  }

  @Get('me')
  me(@CurrentUser() user: UserRow) {
    return userToJson(user);
  }

  @Public()
  @Post('auth/device-change')
  @HttpCode(201)
  async requestDeviceChange(@Body() body: unknown, @Ip() ip: string) {
    const email = requireString(body, 'email');
    const made = await this.auth.requestDeviceChange(
      email,
      requireString(body, 'password'),
      requireString(body, 'deviceId', 128),
      ip,
    );
    this.realtime.notifyUsers(await this.auth.lecturersOf(email), 'requests');
    return made;
  }

  @Roles('lecturer')
  @Get('device-changes')
  listDeviceChanges(@CurrentUser() user: UserRow, @Query('status') status?: string) {
    const s = status ?? 'pending';
    if (!['pending', 'approved', 'rejected'].includes(s)) {
      throw new AppError(ErrorCode.VALIDATION_FAILED);
    }
    return this.auth.deviceChangesFor(user.id, s);
  }

  @Roles('lecturer')
  @Post('device-changes/:id/approve')
  @HttpCode(200)
  approve(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.auth.reviewDeviceChange(user.id, id, true);
  }

  @Roles('lecturer')
  @Post('device-changes/:id/reject')
  @HttpCode(200)
  reject(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.auth.reviewDeviceChange(user.id, id, false);
  }
}

@Controller()
export class ScheduleController {
  constructor(
    private readonly schedule: ScheduleService,
    private readonly demo: DemoService,
  ) {}

  @Get('sessions')
  async list(
    @CurrentUser() user: UserRow,
    @Query('from') fromRaw?: string,
    @Query('to') toRaw?: string,
  ) {
    const from = parseDay(fromRaw ?? '');
    const to = parseDay(toRaw ?? '');
    if (!from || !to || to < from || to > addDays(from, 62)) {
      throw new AppError(
        ErrorCode.VALIDATION_FAILED,
        'Cần from và to dạng yyyy-MM-dd, cách nhau không quá 62 ngày.',
      );
    }
    const now = new Date();
    if (from <= now && now < addDays(to, 1)) await this.demo.ensure(user, now);
    const list = await this.schedule.forUser(user, from, to);
    return list.map(sessionToJson);
  }

  @Get('sessions/:id')
  async one(@CurrentUser() user: UserRow, @Param('id') id: string) {
    const s = await this.schedule.byId(id);
    if (!s || !(await this.schedule.coursesOf(user)).has(s.courseCode)) {
      throw new AppError(ErrorCode.SESSION_NOT_FOUND);
    }
    return sessionToJson(s);
  }
}

@Controller()
export class AttendanceController {
  constructor(private readonly attendance: AttendanceService) {}

  @Roles('lecturer')
  @Get('sessions/:id/state')
  async state(@CurrentUser() user: UserRow, @Param('id') id: string) {
    const s = await this.attendance.sessionForLecturer(id, user);
    return this.attendance.state(s.id);
  }

  @Roles('lecturer')
  @Post('sessions/:id/open')
  @HttpCode(200)
  open(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.attendance.open(id, user);
  }

  @Roles('lecturer')
  @Post('sessions/:id/close')
  @HttpCode(200)
  close(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.attendance.close(id, user);
  }

  @Roles('lecturer')
  @Get('sessions/:id/qr')
  qr(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.attendance.qrForLecturer(id, user);
  }

  @Roles('lecturer')
  @Get('sessions/:id/attendance')
  list(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.attendance.listForLecturer(id, user);
  }

  @Roles('lecturer')
  @Put('sessions/:id/attendance/:studentId')
  mark(
    @CurrentUser() user: UserRow,
    @Param('id') id: string,
    @Param('studentId') studentId: string,
    @Body() body: unknown,
  ) {
    return this.attendance.markManual(id, studentId, requireString(body, 'status', 16), user);
  }

  @Roles('lecturer')
  @Get('sessions/:id/roster')
  rosterOf(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.attendance.rosterOf(id, user);
  }

  /** ids: các mã buổi cách nhau bằng dấu phẩy */
  @Roles('lecturer')
  @Get('attendance/counts')
  counts(@CurrentUser() user: UserRow, @Query('ids') ids?: string) {
    const list = (ids ?? '').split(',').filter((x) => x !== '');
    if (list.length > 100) throw new AppError(ErrorCode.VALIDATION_FAILED);
    return this.attendance.counts(list, user);
  }

  @Roles('lecturer')
  @Get('roster')
  roster(@CurrentUser() user: UserRow) {
    return this.attendance.roster(user);
  }

  /** Bước 1: gửi mã vừa quét. Mã đúng thì được giữ chỗ trong ít giây để xác thực khuôn mặt */
  @Roles('student')
  @Post('checkins/scan')
  @HttpCode(200)
  scan(@CurrentUser() user: UserRow, @DeviceId() deviceId: string | null, @Body() body: unknown) {
    return this.attendance.scan(user, deviceId, requireString(body, 'token', 200));
  }

  /** Bước 2: gửi khuôn mặt. Khớp thì mới ghi nhận điểm danh */
  @Roles('student')
  @Post('checkins')
  @HttpCode(201)
  checkIn(@CurrentUser() user: UserRow, @DeviceId() deviceId: string | null, @Body() body: unknown) {
    return this.attendance.checkIn(user, deviceId, requireString(body, 'ticket', 64), parseFace(body));
  }

  @Roles('student')
  @Get('me/attendance')
  history(@CurrentUser() user: UserRow) {
    return this.attendance.history(user);
  }
}

@Controller()
export class FaceController {
  constructor(private readonly faces: FaceService) {}

  @Roles('student')
  @Get('me/face')
  status(@CurrentUser() user: UserRow) {
    return this.faces.status(user.id);
  }

  @Roles('student')
  @Post('me/face')
  @HttpCode(201)
  register(@CurrentUser() user: UserRow, @DeviceId() deviceId: string | null, @Body() body: unknown) {
    return this.faces.register(user, deviceId, parseFace(body));
  }

  @Roles('student')
  @Post('me/face/verify')
  @HttpCode(200)
  async verify(@CurrentUser() user: UserRow, @Body() body: unknown) {
    return { matched: await this.faces.matches(user.id, parseFace(body)) };
  }

  @Roles('lecturer')
  @Get('face-changes')
  pending(@CurrentUser() user: UserRow) {
    return this.faces.pendingFor(user.id);
  }

  @Roles('lecturer')
  @Post('face-changes/:id/approve')
  @HttpCode(200)
  approve(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.faces.review(user.id, id, true);
  }

  @Roles('lecturer')
  @Post('face-changes/:id/reject')
  @HttpCode(200)
  reject(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.faces.review(user.id, id, false);
  }
}

@Controller()
export class LeaveController {
  constructor(private readonly leaves: LeaveService) {}

  /** Sinh viên thấy đơn của mình, giảng viên thấy đơn của các môn mình dạy */
  @Get('leaves')
  list(@CurrentUser() user: UserRow) {
    return this.leaves.listFor(user);
  }

  @Roles('student')
  @Post('leaves')
  @HttpCode(201)
  create(@CurrentUser() user: UserRow, @Body() body: unknown) {
    return this.leaves.create(
      user,
      requireString(body, 'sessionId', 64),
      requireString(body, 'reason', 500),
      parseImages(body),
      parsePaperInfo(body),
    );
  }

  @Roles('student')
  @Delete('leaves/:id')
  @HttpCode(200)
  cancel(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.leaves.cancel(user, id);
  }

  @Get('leaves/:id/files/:position')
  @Header('Cache-Control', 'private, max-age=86400')
  async file(
    @CurrentUser() user: UserRow,
    @Param('id') id: string,
    @Param('position', ParseIntPipe) position: number,
  ) {
    const f = await this.leaves.file(user, id, position);
    return new StreamableFile(f.data, { type: f.mime });
  }

  @Roles('lecturer')
  @Post('leaves/:id/approve')
  @HttpCode(200)
  approve(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.leaves.review(user, id, true, null);
  }

  @Roles('lecturer')
  @Post('leaves/:id/reject')
  @HttpCode(200)
  reject(@CurrentUser() user: UserRow, @Param('id') id: string, @Body() body: unknown) {
    return this.leaves.review(user, id, false, requireString(body, 'note', 300));
  }
}

/** Đơn xin nghỉ dạy và dạy bù, mỗi giảng viên chỉ thấy đơn của mình */
@Controller()
export class TeachingLeaveController {
  constructor(private readonly teachingLeaves: TeachingLeaveService) {}

  @Roles('lecturer')
  @Get('teaching-leaves')
  list(@CurrentUser() user: UserRow) {
    return this.teachingLeaves.listFor(user);
  }

  @Roles('lecturer')
  @Post('teaching-leaves')
  @HttpCode(201)
  create(@CurrentUser() user: UserRow, @Body() body: unknown) {
    return this.teachingLeaves.create(user, parseTeachingLeave(body));
  }

  @Roles('lecturer')
  @Delete('teaching-leaves/:id')
  @HttpCode(200)
  remove(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.teachingLeaves.remove(user, id);
  }
}

@Controller()
export class SurpriseController {
  constructor(private readonly surprise: SurpriseService) {}

  @Roles('lecturer')
  @Post('sessions/:id/surprise')
  @HttpCode(201)
  trigger(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.surprise.trigger(user, id);
  }

  /** Các lượt gần đây của buổi này, mới nhất trước */
  @Roles('lecturer')
  @Get('sessions/:id/surprise')
  ofSession(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.surprise.ofSession(user, id);
  }

  /** Sinh viên: lượt đang chờ mình xác thực. Giảng viên: các lượt mình đã gửi gần đây */
  @Get('surprise')
  mine(@CurrentUser() user: UserRow) {
    return user.role === 'student'
      ? this.surprise.activeFor(user)
      : this.surprise.recentOf(user);
  }

  @Get('surprise/:id')
  one(@CurrentUser() user: UserRow, @Param('id') id: string) {
    return this.surprise.one(user, id);
  }

  @Roles('student')
  @Post('surprise/:id/verify')
  @HttpCode(200)
  verify(
    @CurrentUser() user: UserRow,
    @DeviceId() deviceId: string | null,
    @Param('id') id: string,
    @Body() body: unknown,
  ) {
    return this.surprise.verify(user, deviceId, id, parseFace(body));
  }
}

let presentHtml: string | null = null;

@Controller()
export class DisplayController {
  constructor(private readonly displays: DisplayService) {}

  @Public()
  @Get('present')
  @Header('Content-Type', 'text/html; charset=utf-8')
  @Header('Cache-Control', 'no-store')
  page() {
    presentHtml ??= readFileSync(join(__dirname, '..', 'public', 'present.html'), 'utf8');
    return presentHtml;
  }

  @Public()
  @Post('displays')
  @HttpCode(201)
  create() {
    return this.displays.create();
  }

  @Roles('lecturer')
  @Post('sessions/:id/displays')
  @HttpCode(200)
  pair(@CurrentUser() user: UserRow, @Param('id') id: string, @Body() body: unknown) {
    return this.displays.pair(id, requireString(body, 'code', 32), user);
  }
}
