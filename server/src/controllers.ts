import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { Body, Controller, Get, Header, HttpCode, Param, Post, Put, Query } from '@nestjs/common';

import { AttendanceService } from './attendance/attendance.service';
import { CurrentUser, DeviceId, Public, Roles } from './auth/auth.guard';
import { AuthService, UserRow, userToJson } from './auth/auth.service';
import {
  AppError,
  ErrorCode,
  optionalBool,
  optionalNumber,
  requireString,
} from './common/errors';
import { addDays, parseDay } from './common/time';
import { DisplayService } from './display/display.service';
import { GeoFix } from './geo/geo';
import { ScheduleService, sessionToJson } from './schedule/schedule.service';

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
  constructor(private readonly auth: AuthService) {}

  @Public()
  @Post('auth/login')
  @HttpCode(200)
  login(@Body() body: unknown) {
    const deviceRaw = (body as Record<string, unknown> | undefined)?.deviceId;
    const deviceId = typeof deviceRaw === 'string' && deviceRaw.length > 0 ? deviceRaw : null;
    if (deviceId && deviceId.length > 128) throw new AppError(ErrorCode.VALIDATION_FAILED);
    return this.auth.login(requireString(body, 'email'), requireString(body, 'password'), deviceId);
  }

  @Get('me')
  me(@CurrentUser() user: UserRow) {
    return userToJson(user);
  }

  @Public()
  @Post('auth/device-change')
  @HttpCode(201)
  requestDeviceChange(@Body() body: unknown) {
    return this.auth.requestDeviceChange(
      requireString(body, 'email'),
      requireString(body, 'password'),
      requireString(body, 'deviceId', 128),
    );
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
  constructor(private readonly schedule: ScheduleService) {}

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
    const list = await this.schedule.forUser(user, from, to, new Date());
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
  open(@CurrentUser() user: UserRow, @Param('id') id: string, @Body() body: unknown) {
    return this.attendance.open(id, user, optionalFix(body));
  }

  /** Dời tâm về vị trí giảng viên, đưa về phòng học, hoặc đổi bán kính. */
  @Roles('lecturer')
  @Put('sessions/:id/geofence')
  geofence(@CurrentUser() user: UserRow, @Param('id') id: string, @Body() body: unknown) {
    return this.attendance.updateGeofence(id, user, {
      fix: optionalFix(body),
      useRoom: optionalBool(body, 'useRoom') === true,
      radiusM: optionalNumber(body, 'radiusM'),
    });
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
  @Post('sessions/:id/attendance/:studentId/revoke')
  @HttpCode(200)
  revoke(
    @CurrentUser() user: UserRow,
    @Param('id') id: string,
    @Param('studentId') studentId: string,
  ) {
    return this.attendance.revoke(id, studentId, user);
  }

  @Roles('lecturer')
  @Get('roster')
  roster(@CurrentUser() user: UserRow) {
    return this.attendance.roster(user);
  }

  @Roles('student')
  @Post('checkins')
  @HttpCode(201)
  checkIn(@CurrentUser() user: UserRow, @DeviceId() deviceId: string | null, @Body() body: unknown) {
    return this.attendance.checkIn(user, deviceId, {
      token: requireString(body, 'token', 200),
      lat: optionalNumber(body, 'lat'),
      lng: optionalNumber(body, 'lng'),
      accuracyM: optionalNumber(body, 'accuracyM'),
      isMock: optionalBool(body, 'isMock'),
    });
  }

  @Roles('student')
  @Get('me/attendance')
  history(@CurrentUser() user: UserRow) {
    return this.attendance.history(user);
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

/** Vị trí gửi kèm (lat, lng, accuracyM, isMock). Không gửi lat/lng thì trả null. */
function optionalFix(body: unknown): GeoFix | null {
  const lat = optionalNumber(body, 'lat');
  const lng = optionalNumber(body, 'lng');
  if (lat === null && lng === null) return null;
  if (lat === null || lng === null || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, 'Tọa độ không hợp lệ.');
  }
  return {
    lat,
    lng,
    accuracyM: optionalNumber(body, 'accuracyM'),
    isMock: optionalBool(body, 'isMock'),
  };
}
