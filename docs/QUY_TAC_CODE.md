# QRClass: quy tắc code của nhóm

App điểm danh bằng mã QR và khuôn mặt: Flutter, server NestJS với SQLite. Code phải tường minh, ở mức đã học, người viết giải thích được từng dòng.

Làm chức năng mới thì theo mẫu ở mục 7. Dùng AI hỗ trợ thì gửi kèm file này và yêu cầu làm đúng theo nó.

## 1. Cấu trúc

`View -> Service -> Repository -> ApiClient (Dio) -> server`. Không gọi tắt qua lớp, không thêm lớp.

| Thư mục trong `lib/` | Chứa gì |
| --- | --- |
| `Views/` | Màn hình, chỉ gọi Service |
| `Components/` | Giao diện dùng lại. Xem `Common/` trước khi tự viết |
| `Services/` | Xử lý và kiểm tra quy tắc |
| `Repository/` | Gọi API, đổi JSON thành model |
| `Models/` | Dữ liệu, có giá trị mặc định, `fromJson` gán từng dòng |
| `Utils/` | `Parameter`, định dạng, theme, mạng, khuôn mặt |

`Views`, `Components`, `Services` chia thư mục con theo chức năng. Tên file viết như `LeaveView.dart`.

## 2. API và lỗi

- Mọi API trả `{ status, message, code, data }`. Server tự bọc khung.
- Lỗi mạng chỉ bắt ở `ApiClient`. View, Service, Repository không `try catch`, chỉ viết `if (response.status)`. Ngoại lệ: camera, thư viện ảnh, đọc file.
- Có lỗi thì hiện đúng `response.message`, giữ nguyên dữ liệu đang hiện.
- API không phụ thuộc nhau thì gọi cùng lúc: `var (a, b) = await (goiA(), goiB()).wait;`. API sau cần kết quả API trước thì `await` lần lượt.
- Hàm không gọi mạng, không đọc file thì không gắn `async`.
- Server báo lỗi bằng `throw new AppError(...)`. Lỗi 500 tự ghi vào bảng `error_logs`.

## 3. Cách viết

- Ghi rõ kiểu của biến: `String? note = ...`, không viết `final note = ...`.
- Hàm viết đủ `{ return ...; }`. Không lồng hai `? :`.
- `??` chỉ dùng khi nói được vì sao giá trị đó có thể thiếu.
- Tên theo việc: `loadData`, `approveClick`, `leaveList`.
- Rất ít ghi chú, chỉ ghi lý do, không kết thúc bằng dấu chấm.
- Hàm quá 50 dòng, `build` quá 100 dòng thì tách.

| Từ khóa | Chỉ dùng cho | Không dùng cho |
| --- | --- | --- |
| `const` | Hằng số có tên, giá trị mặc định của tham số | `SizedBox`, `Text`, `EdgeInsets`, hàm tạo của widget |
| `static` | Thứ cả app dùng chung, như `Parameter` | Dữ liệu riêng của một màn |
| `final` | Biến của Widget nhận từ ngoài vào | Biến trong hàm, State, Service, Repository, Model |

## 4. Giao diện

- Màn thường: `StatefulWidget` có `loadData()` và `setState`. Màn cập nhật liên tục: Service là `ChangeNotifier` với Provider.
- Màn tải dữ liệu có đủ: đang tải, lỗi kèm nút thử lại, trống, kéo xuống tải lại.
- Màu lấy từ `context.colors`, chữ từ `AppText`. Xem được ở cả nền sáng và tối.
- Khung lớn nhân theo `Parameter.width`, phần chữ còn lại dùng `Expanded`.
- Phong cách: nền trung tính, một màu nhấn cam, bo góc mềm, viền mảnh, không đổ bóng. Muốn đổi thì hỏi nhóm.

## 5. Không tự ý đổi

- `lib/Utils/Face` (khuôn mặt) và `RealtimeClient.dart` (WebSocket).
- Khung trả về của API và tên các mã lỗi.
- Nút quét của sinh viên luôn mở camera thật. Không dùng Firebase.
- Không đưa tên, MSSV, mật khẩu thật lên GitHub.

## 6. Trước khi đẩy code

1. Làm trên nhánh của mình, lấy bản mới nhất trước khi sửa.
2. Chạy `flutter analyze` và `flutter test`. Sửa server thì chạy thêm `npm test` trong `server/`, rồi mở lại server.
3. Thử cả hai vai. Camera và khuôn mặt phải thử trên điện thoại thật.
4. Đổi tên file thì kiểm tra mọi `import`, kể cả dòng có `if (dart.library.io)`.
5. Tự giải thích được phần mình viết.

Nếu dùng AI: không để AI tự commit hay push, bắt nó nói rõ phần nào chưa chạy thử. Đọc hiểu rồi mới đưa code vào, thầy hỏi thì nói thật.

## 7. Mẫu thêm một chức năng: Thông báo lớp

Giảng viên đăng thông báo, sinh viên xem. Đây là ví dụ, app chưa có chức năng này. Đổi `Notice` thành tên chức năng của mình. Chức năng có thật để đọc thêm: đơn nghỉ (`LeaveView`, `LeaveService`, `LeaveRepository`, `LeaveModel`).

### Bước 1. Server

Thêm bảng: nối một phần tử mới vào **cuối** mảng `MIGRATIONS` trong `server/src/db/schema.ts`. Không sửa phần đã có, vì máy người khác đã chạy rồi.

```ts
  `
  CREATE TABLE notices (
    id         TEXT PRIMARY KEY,
    title      TEXT NOT NULL,
    created_at TEXT NOT NULL
  );
  `,
```

`server/src/notice/notice.service.ts`

```ts
import { randomUUID } from 'node:crypto';

import { Injectable } from '@nestjs/common';

import { DbService } from '../db/db.service';

@Injectable()
export class NoticeService {
  constructor(private readonly db: DbService) {}

  list() {
    return this.db.query('SELECT id, title FROM notices ORDER BY created_at DESC');
  }

  async create(title: string) {
    const id = randomUUID();
    await this.db.query('INSERT INTO notices (id, title, created_at) VALUES ($1, $2, now())', [id, title]);
    return { id, title };
  }
}
```

Thêm vào `server/src/controllers.ts`. Chỉ trả dữ liệu, khung `status`, `message`, `data` được bọc tự động.

```ts
@Controller()
export class NoticeController {
  constructor(private readonly notices: NoticeService) {}

  @Get('notices')
  list() {
    return this.notices.list();
  }

  @Roles('lecturer')
  @Post('notices')
  create(@Body() body: unknown) {
    return this.notices.create(requireString(body, 'title', 200));
  }
}
```

Khai báo `NoticeController` và `NoticeService` trong `server/src/app.module.ts`.

### Bước 2. Model

`lib/Models/NoticeModel.dart`

```dart
class NoticeModel {
  String id = '';
  String title = '';

  NoticeModel();

  factory NoticeModel.fromJson(Map<String, dynamic> json) {
    NoticeModel notice = NoticeModel();
    notice.id = json['id'];
    notice.title = json['title'];
    return notice;
  }
}
```

Trường nào server có thể không trả thì kiểm tra `if (json['note'] != null)`.

### Bước 3. Repository

Thêm đường dẫn vào `lib/Utils/Parameter.dart`:

```dart
  static const String notices = '/notices';
```

`lib/Repository/NoticeRepository.dart`

```dart
import '../Models/ApiResponse.dart';
import '../Models/NoticeModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

class NoticeRepository {
  ApiClient _apiClient;
  Changes changes = Changes();

  NoticeRepository(this._apiClient);

  Future<ApiResponse<List<NoticeModel>>> getNotices() async {
    ApiResponse response = await _apiClient.get(Parameter.notices);
    List<NoticeModel> notices = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        notices.add(NoticeModel.fromJson(item));
      }
    }
    return response.withData(notices);
  }

  Future<ApiResponse> createNotice(String title) async {
    ApiResponse response = await _apiClient.post(Parameter.notices, body: {'title': title});
    if (response.status) changes.ping();
    return response;
  }
}
```

`changes.ping()` báo cho các màn đang mở tải lại dữ liệu.

### Bước 4. Service

`lib/Services/Notice/NoticeService.dart`

```dart
import '../../Models/ApiResponse.dart';
import '../../Models/NoticeModel.dart';
import '../../Repository/NoticeRepository.dart';
import '../../Utils/Changes.dart';

class NoticeService {
  NoticeRepository noticeRepository;

  NoticeService(this.noticeRepository);

  Changes get changes {
    return noticeRepository.changes;
  }

  Future<ApiResponse<List<NoticeModel>>> getNotices() {
    return noticeRepository.getNotices();
  }

  Future<ApiResponse> createNotice(String title) async {
    if (title.trim().length < 5) {
      return ApiResponse(status: false, message: 'Tiêu đề cần ít nhất 5 ký tự.');
    }
    return noticeRepository.createNotice(title.trim());
  }
}
```

### Bước 5. Khai báo

- `lib/Repository/AppRepositories.dart`: thêm `NoticeRepository notice;`, thêm vào hàm tạo và vào `create()`: `notice: NoticeRepository(apiClient)`.
- `lib/App.dart`, trong `providers`: `Provider.value(value: NoticeService(repositories.notice))`.
- `lib/Router.dart`, phần màn phụ:

```dart
      GoRoute(
        path: '/notices',
        parentNavigatorKey: rootKey,
        builder: (context, state) => NoticeView(),
      ),
```

Mở màn bằng `context.push('/notices')`. Cần gửi mã thì để trong đường dẫn như `/session/:id/attendees`.

### Bước 6. View

`lib/Views/Notice/NoticeView.dart`

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppCard.dart';
import '../../Components/Common/BackButtonRow.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/NoticeModel.dart';
import '../../Services/Notice/NoticeService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class NoticeView extends StatefulWidget {
  NoticeView({super.key});

  @override
  State<NoticeView> createState() {
    return _NoticeView();
  }
}

class _NoticeView extends State<NoticeView> {
  late NoticeService noticeService = context.read<NoticeService>();
  List<NoticeModel> noticeList = [];
  bool loading = true;
  bool hasData = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    noticeService.changes.addListener(loadData);
    loadData();
  }

  @override
  void dispose() {
    noticeService.changes.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    ApiResponse<List<NoticeModel>> response = await noticeService.getNotices();
    if (!mounted) return;
    setState(() {
      loading = false;
      if (response.status) {
        hasData = true;
        noticeList = response.data!;
        error = '';
      } else {
        error = response.message;
      }
    });
  }

  Widget noticeCard(NoticeModel notice) {
    AppColors c = context.colors;
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Row(
          children: [
            Icon(Icons.campaign_outlined, color: c.accent),
            SizedBox(width: 12),
            Expanded(child: Text(notice.title, style: AppText.body(15, c.text))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadData,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              BackButtonRow(),
              SizedBox(height: 18),
              Text('Thông báo lớp', style: AppText.display(28, c.text)),
              SizedBox(height: 18),
              if (loading) LoadingView(),
              if (!loading && !hasData) LoadErrorView(message: error, onRetry: loadData),
              if (hasData && error != '') StaleNotice(message: error, onRetry: loadData),
              if (hasData && noticeList.isEmpty)
                EmptyState(icon: Icons.campaign_outlined, title: 'Chưa có thông báo nào'),
              for (int i = 0; i < noticeList.length; i++) noticeCard(noticeList[i]),
            ],
          ),
        ),
      ),
    );
  }
}
```

Bấm nút gửi dữ liệu thì gọi Service, xong hiện `showToast(context, ...)` với câu thành công hoặc `response.message`.

### Bước 7. Test

- Thêm `MockNoticeRepository` vào `test/support/mock_repositories.dart` và khai báo trong `AppRepositories(...)` ở đó, nếu không các test cũ sẽ không biên dịch được.
- Viết test cho phần dễ sai: có dữ liệu, trống, lỗi, mất mạng.
- Server: thêm test vào `server/test/api.e2e.test.ts`.
- Có API mới thì ghi vào `docs/api/openapi.yaml`.
