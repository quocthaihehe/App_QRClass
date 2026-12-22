import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import type { AppConfig } from '../src/config';
import { MIGRATIONS } from '../src/db/schema';
import { DbService } from '../src/db/db.service';

const open = (databasePath: string) => new DbService({ databasePath } as AppConfig);
const pause = (ms: number) => new Promise((r) => setTimeout(r, ms));

describe('DbService (SQLite)', () => {
  it('giao dịch bị hủy không kéo theo câu lệnh của request khác', async () => {
    const db = open(':memory:');
    await db.query('CREATE TABLE t (id TEXT PRIMARY KEY)');
    const failed = db.tx(async (c) => {
      await c.query('INSERT INTO t VALUES ($1)', ['trong']);
      await pause(20);
      // Gọi qua db trong lúc đang ở giao dịch: chạy chung giao dịch, không tự khóa chính mình.
      await db.query('INSERT INTO t VALUES ($1)', ['trong-2']);
      throw new Error('hủy');
    });
    await pause(5);
    const outside = db.query('INSERT INTO t VALUES ($1)', ['ngoài']);
    await expect(failed).rejects.toThrow('hủy');
    await outside;
    expect(await db.query('SELECT id FROM t')).toEqual([{ id: 'ngoài' }]);
    db.onModuleDestroy();
  });

  it('các giao dịch chạy lần lượt, không mất lượt ghi', async () => {
    const db = open(':memory:');
    await db.query('CREATE TABLE c (n INTEGER)');
    await db.query('INSERT INTO c VALUES (0)');
    await Promise.all(
      Array.from({ length: 50 }, () =>
        db.tx(async (c) => {
          const { rows } = await c.query<{ n: number }>('SELECT n FROM c');
          await pause(1);
          await c.query('UPDATE c SET n = $1', [rows[0].n + 1]);
        }),
      ),
    );
    expect(await db.one('SELECT n FROM c')).toEqual({ n: 50 });
    db.onModuleDestroy();
  });

  it('dữ liệu còn nguyên sau khi mở lại file, migration không chạy lại', async () => {
    const dir = mkdtempSync(join(tmpdir(), 'qrclass-'));
    const file = join(dir, 'con', 'qrclass.db');
    let db = open(file);
    await db.migrate();
    await db.query("INSERT INTO rooms (code) VALUES ('A1')");
    db.onModuleDestroy();
    db = open(file);
    await db.migrate();
    expect(await db.query('SELECT code FROM rooms')).toEqual([{ code: 'A1' }]);
    expect(await db.query('SELECT version FROM schema_migrations')).toHaveLength(MIGRATIONS.length);
    db.onModuleDestroy();
    rmSync(dir, { recursive: true });
  });
});
