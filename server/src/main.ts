import { createApp } from './bootstrap';
import { APP_CONFIG, AppConfig } from './config';

async function main(): Promise<void> {
  const app = await createApp();
  const config = app.get<AppConfig>(APP_CONFIG);
  await app.listen(config.port, '0.0.0.0');
  // eslint-disable-next-line no-console
  console.log(`QRClass API chạy tại http://0.0.0.0:${config.port} (trang chiếu: /present)`);
}

void main();
