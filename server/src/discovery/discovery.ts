import { createSocket, Socket } from 'node:dgram';

/** Cổng UDP nhận câu hỏi dò server, phải giống Parameter.findPort trong app */
export const FIND_PORT = 3001;

/** Câu hỏi của app và câu trả lời của server, phải giống ServerFinder.dart trong app */
export const FIND_QUESTION = 'QRCLASS_FIND';
export const FIND_ANSWER = 'QRCLASS_SERVER';

/**
 * Trả lời app khi app hỏi "server QRClass ở đâu" trong mạng WiFi.
 * Chỉ gửi cổng, app lấy địa chỉ IP từ chính gói tin nhận được nên laptop đổi IP vẫn đúng
 */
export function startDiscovery(httpPort: number, findPort: number = FIND_PORT): Socket {
  // Mở cổng UDP, udp4 là dùng địa chỉ IPv4
  const socket = createSocket('udp4');

  // Có gói tin tới: đúng câu hỏi thì trả lời lại máy vừa gửi, sai thì bỏ qua
  socket.on('message', (message, sender) => {
    if (message.toString() !== FIND_QUESTION) return;
    socket.send(`${FIND_ANSWER}:${httpPort}`, sender.port, sender.address);
  });

  // Cổng bị chương trình khác chiếm thì server vẫn chạy, chỉ mất phần tự dò qua WiFi
  socket.on('error', (error) => {
    // eslint-disable-next-line no-console
    console.warn(`Không bật được phần tự dò địa chỉ: ${error.message}`);
    socket.close();
  });

  socket.bind(findPort, '0.0.0.0');
  // Không để cổng này giữ chương trình chạy mãi khi server đã tắt
  socket.unref();
  return socket;
}
