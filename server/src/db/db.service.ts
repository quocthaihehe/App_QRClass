import { AsyncLocalStorage } from 'node:async_hooks';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import type { DatabaseSync, SQLInputValue, StatementSync } from 'node:sqlite';

import { Inject, Injectable, OnModuleDestroy } from '@nestjs/common';

import { APP_CONFIG, AppConfig } from '../config';
import { MIGRATIONS } from './schema';

type Row = object;

/** Dùng trong [DbService.tx]: các câu lệnh chạy chung một giao dịch. */
export interface DbClient {
  query<T extends Row = Row>(sql: string, params?: unknown[]): Promise<{ rows: T[] }>;
}

/** SQLite không có kiểu đúng/sai và ngày giờ: lưu 0/1 và chuỗi ISO 8601 UTC, đọc ra thì đổi lại. */
const BOOLEAN_COLUMNS = new Set(['is_open', 'manual']);
const isDateColumn = (name: string) => name.endsWith('_at') || name === 'session_start';

function toSqlite(v: unknown): SQLInputValue {
  if (v === undefined || v === null) return null;
  if (typeof v === 'boolean') return v ? 1 : 0;
  if (v instanceof Date) return v.toISOString();
  return v as SQLInputValue;
}

function fromSqlite(row: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [name, v] of Object.entries(row)) {
    if (v === null) out[name] = null;
    else if (BOOLEAN_COLUMNS.has(name)) out[name] = v === 1;
    else if (isDateColumn(name)) out[name] = new Date(v as string);
    else out[name] = v;
  }
  return out;
}

/**
 * Cơ sở dữ liệu SQLite có sẵn trong Node (node:sqlite), lưu trong một file.
 * Tham số viết $1, $2... Hàm now() trả giờ hiện tại dạng ISO 8601.
 *
 * Cả server dùng chung một kết nối, nên khi một giao dịch đang chạy thì câu lệnh của request
 * khác phải đợi. Không đợi thì chúng lọt vào giao dịch đó và mất theo nếu nó bị hủy.
 */
@Injectable()
export class DbService implements OnModuleDestroy {
  private readonly db: DatabaseSync;
  private readonly statements = new Map<string, StatementSync>();
  private readonly txContext = new AsyncLocalStorage<{ active: boolean }>();
  /** Giao dịch xếp cuối hàng đợi, null khi không có giao dịch nào. */
  private tail: Promise<void> | null = null;

  constructor(@Inject(APP_CONFIG) config: AppConfig) {
    // Jest chưa nhận ra node:sqlite khi import thường, nên lấy qua getBuiltinModule.
    const sqlite = process.getBuiltinModule?.('node:sqlite');
    if (!sqlite) throw new Error('Cần Node.js 22.13 trở lên để dùng SQLite có sẵn.');
    if (config.databasePath !== ':memory:') {
      mkdirSync(dirname(config.databasePath), { recursive: true });
    }
    this.db = new sqlite.DatabaseSync(config.databasePath);
    this.db.exec(`
      PRAGMA journal_mode = WAL;
      PRAGMA foreign_keys = ON;
      PRAGMA busy_timeout = 5000;
    `);
    this.db.function('now', () => new Date().toISOString());
  }

  private run<T extends Row>(sql: string, params: unknown[]): T[] {
    let stmt = this.statements.get(sql);
    if (!stmt) {
      stmt = this.db.prepare(sql);
      this.statements.set(sql, stmt);
    }
    const named: Record<string, SQLInputValue> = {};
    params.forEach((v, i) => (named[`$${i + 1}`] = toSqlite(v)));
    return (stmt.all(named) as Record<string, unknown>[]).map(fromSqlite) as T[];
  }

  async query<T extends Row = Row>(sql: string, params: unknown[] = []): Promise<T[]> {
    if (!this.txContext.getStore()?.active) {
      while (this.tail) await this.tail;
    }
    return this.run<T>(sql, params);
  }

  async one<T extends Row = Row>(sql: string, params: unknown[] = []): Promise<T | null> {
    const rows = await this.query<T>(sql, params);
    return rows[0] ?? null;
  }

  async tx<T>(fn: (client: DbClient) => Promise<T>): Promise<T> {
    const client: DbClient = {
      query: async <R extends Row>(sql: string, params: unknown[] = []) => ({
        rows: this.run<R>(sql, params),
      }),
    };
    if (this.txContext.getStore()?.active) return fn(client);

    const previous = this.tail;
    let release!: () => void;
    const mine = new Promise<void>((resolve) => (release = resolve));
    this.tail = mine;
    await previous;

    const context = { active: true };
    try {
      this.db.exec('BEGIN IMMEDIATE');
      try {
        const out = await this.txContext.run(context, () => fn(client));
        this.db.exec('COMMIT');
        return out;
      } catch (e) {
        if (this.db.isTransaction !== false) this.db.exec('ROLLBACK');
        throw e;
      }
    } finally {
      context.active = false;
      if (this.tail === mine) this.tail = null;
      release();
    }
  }

  /** Chạy các thay đổi lược đồ chưa chạy. Gọi một lần lúc khởi động. */
  async migrate(): Promise<void> {
    this.db.exec(
      'CREATE TABLE IF NOT EXISTS schema_migrations (version INTEGER PRIMARY KEY, applied_at TEXT NOT NULL)',
    );
    const done = new Set(
      (await this.query<{ version: number }>('SELECT version FROM schema_migrations')).map(
        (r) => r.version,
      ),
    );
    for (let i = 0; i < MIGRATIONS.length; i++) {
      const version = i + 1;
      if (done.has(version)) continue;
      await this.tx(async (c) => {
        this.db.exec(MIGRATIONS[i]);
        await c.query('INSERT INTO schema_migrations (version, applied_at) VALUES ($1, now())', [
          version,
        ]);
      });
    }
  }

  onModuleDestroy(): void {
    this.statements.clear();
    if (this.db.isOpen !== false) this.db.close();
  }
}
