import { createSocket, Socket } from 'node:dgram';
import { once } from 'node:events';
import { AddressInfo } from 'node:net';

import { FIND_QUESTION, startDiscovery } from '../src/discovery/discovery';

describe('Tự dò địa chỉ server', () => {
  let server: Socket;
  let phone: Socket;
  let findPort: number;

  beforeEach(async () => {
    // Cổng 0 là lấy cổng trống bất kỳ, test không đụng server đang chạy
    server = startDiscovery(3000, 0);
    await once(server, 'listening');
    findPort = (server.address() as AddressInfo).port;
    phone = createSocket('udp4');
  });

  afterEach(() => {
    server.close();
    phone.close();
  });

  it('hỏi đúng câu thì trả về cổng của server', async () => {
    phone.send(FIND_QUESTION, findPort, '127.0.0.1');
    const [message] = await once(phone, 'message');
    expect(message.toString()).toBe('QRCLASS_SERVER:3000');
  });

  it('câu hỏi lạ thì không trả lời', async () => {
    const answers: string[] = [];
    phone.on('message', (message) => answers.push(message.toString()));
    phone.send('XIN_CHAO', findPort, '127.0.0.1');
    await new Promise((done) => setTimeout(done, 200));
    expect(answers).toEqual([]);
  });
});
