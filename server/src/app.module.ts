import { Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';

import { AttendanceService } from './attendance/attendance.service';
import { QrService } from './attendance/qr.service';
import { AuthGuard } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { AppErrorFilter } from './common/errors';
import { ResponseInterceptor } from './common/response';
import { APP_CONFIG, AppConfig, loadConfig } from './config';
import {
  AttendanceController,
  AuthController,
  DisplayController,
  FaceController,
  HealthController,
  LeaveController,
  ScheduleController,
  SurpriseController,
  TeachingLeaveController,
} from './controllers';
import { DbService } from './db/db.service';
import { DisplayService } from './display/display.service';
import { FaceService } from './face/face.service';
import { LeaveService } from './leave/leave.service';
import { TeachingLeaveService } from './leave/teaching-leave.service';
import { RealtimeService } from './realtime/realtime.service';
import { ScheduleService } from './schedule/schedule.service';
import { DemoService } from './schedule/demo.service';
import { SurpriseService } from './surprise/surprise.service';

const config: AppConfig = loadConfig();

@Module({
  imports: [
    JwtModule.register({
      secret: config.jwtSecret,
      signOptions: { expiresIn: config.jwtExpiresIn as never },
    }),
  ],
  controllers: [
    HealthController,
    AuthController,
    ScheduleController,
    AttendanceController,
    FaceController,
    LeaveController,
    TeachingLeaveController,
    SurpriseController,
    DisplayController,
  ],
  providers: [
    { provide: APP_CONFIG, useValue: config },
    { provide: APP_GUARD, useClass: AuthGuard },
    { provide: APP_FILTER, useClass: AppErrorFilter },
    { provide: APP_INTERCEPTOR, useClass: ResponseInterceptor },
    DbService,
    AuthService,
    ScheduleService,
    QrService,
    RealtimeService,
    FaceService,
    AttendanceService,
    DemoService,
    LeaveService,
    TeachingLeaveService,
    SurpriseService,
    DisplayService,
  ],
})
export class AppModule {}
