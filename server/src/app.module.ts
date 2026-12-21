import { Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';

import { AttendanceService } from './attendance/attendance.service';
import { QrService } from './attendance/qr.service';
import { AuthGuard } from './auth/auth.guard';
import { AuthService } from './auth/auth.service';
import { AppErrorFilter } from './common/errors';
import { APP_CONFIG, AppConfig, loadConfig } from './config';
import {
  AttendanceController,
  AuthController,
  DisplayController,
  HealthController,
  ScheduleController,
} from './controllers';
import { DbService } from './db/db.service';
import { DisplayService } from './display/display.service';
import { RealtimeService } from './realtime/realtime.service';
import { ScheduleService } from './schedule/schedule.service';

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
    DisplayController,
  ],
  providers: [
    { provide: APP_CONFIG, useValue: config },
    { provide: APP_GUARD, useClass: AuthGuard },
    { provide: APP_FILTER, useClass: AppErrorFilter },
    DbService,
    AuthService,
    ScheduleService,
    QrService,
    RealtimeService,
    AttendanceService,
    DisplayService,
  ],
})
export class AppModule {}
