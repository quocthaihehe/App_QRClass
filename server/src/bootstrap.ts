import 'reflect-metadata';

import type { Server } from 'node:http';

import { INestApplication } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';

import { AppModule } from './app.module';
import { DbService } from './db/db.service';
import { seedIfEmpty } from './db/seed';
import { APP_CONFIG, AppConfig } from './config';
import { RealtimeService } from './realtime/realtime.service';
import { ScheduleService } from './schedule/schedule.service';

/** Dựng ứng dụng: chạy migration, tạo dữ liệu mẫu nếu cần, gắn WebSocket. */
export async function createApp(): Promise<INestApplication> {
  const quiet = process.env.NODE_ENV === 'test';
  const app = await NestFactory.create(AppModule, {
    logger: quiet ? ['error', 'warn'] : ['error', 'warn', 'log'],
  });
  app.enableCors();
  app.enableShutdownHooks();

  const db = app.get(DbService);
  await db.migrate();
  const config = app.get<AppConfig>(APP_CONFIG);
  if (config.seedOnStart) await seedIfEmpty(db, app.get(ScheduleService));

  app.get(RealtimeService).attach(app.getHttpServer() as Server);
  return app;
}
