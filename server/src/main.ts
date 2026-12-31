import { networkInterfaces } from 'node:os';

import { createApp } from './bootstrap';
import { APP_CONFIG, AppConfig } from './config';
import { startDiscovery } from './discovery/discovery';

async function main(): Promise<void> {
  const app = await createApp();
  const config = app.get<AppConfig>(APP_CONFIG);
  await app.listen(config.port, '0.0.0.0');
  // Bật phần trả lời để app tự tìm thấy server, không phải nhập IP
  startDiscovery(config.port);
  const addresses = lanAddresses();
  const lines = [
    '',
    'QRClass server đang chạy.',
    `  Trang chiếu trên máy này:  http://localhost:${config.port}/present`,
    '  App trên máy ảo và điện thoại cùng WiFi tự tìm địa chỉ này, không cần nhập.',
    '  Nếu WiFi chặn việc tự tìm thì nhập bằng tay:',
    `  Máy ảo Android:            10.0.2.2:${config.port}`,
    ...addresses.map(
      ({ name, address }) => `  Điện thoại:                ${address}:${config.port}   (${name})`,
    ),
    addresses.length === 0 ? '  Máy này chưa vào mạng nào nên điện thoại chưa kết nối được.' : '',
  ];
  // eslint-disable-next-line no-console
  console.log(lines.join('\n'));
}

/** Địa chỉ của máy này trong mạng nội bộ, bỏ card mạng ảo của WSL, Hyper-V, VirtualBox, VMware */
function lanAddresses(): { name: string; address: string }[] {
  return Object.entries(networkInterfaces())
    .filter(([name]) => !/vethernet|wsl|hyper-v|virtualbox|vmware|vbox|docker|loopback/i.test(name))
    .flatMap(([name, list]) =>
      (list ?? [])
        .filter((a) => a.family === 'IPv4' && !a.internal && !a.address.startsWith('169.254.'))
        .map((a) => ({ name, address: a.address })),
    );
}

void main();
