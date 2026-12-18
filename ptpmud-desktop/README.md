# DevFlow Desktop

Ứng dụng Flutter cho Windows, kết nối với Spring Boot trong `../ptpmud-backend`. Giao diện tiếng Việt, tông xanh teal, thanh điều hướng tự thu gọn khi cửa sổ nhỏ.

## Chạy ứng dụng

Khi đã có bản build, bấm đúp **DevFlow.cmd** ở thư mục gốc dự án. File này kiểm tra backend, tự khởi động backend nếu cần rồi mở desktop. PostgreSQL phải đang chạy. Nếu ứng dụng đã mở, script giữ nguyên tiến trình hiện có.

Từ thư mục gốc dự án, khởi động PostgreSQL và chạy backend ở terminal thứ nhất:

```powershell
.\ptpmud-backend\scripts\start.ps1
```

Mở terminal thứ hai tại thư mục gốc:

```powershell
.\ptpmud-desktop\scripts\run.ps1
```

Script tìm Flutter qua PATH, FLUTTER_ROOT hoặc thư mục FlutterSDK của tài khoản Windows. Có thể chỉ định SDK:

```powershell
.\ptpmud-desktop\scripts\run.ps1 -FlutterPath 'C:\duong-dan\flutter\bin\flutter.bat'
```

Ở màn hình đăng nhập, chọn **Kiểm tra kết nối**, sau đó **Tạo tài khoản**. Tài khoản PostgreSQL trong DBeaver khác tài khoản DevFlow; hãy tạo email và mật khẩu ứng dụng (ít nhất 8 ký tự). Sau đó tạo workspace → dự án → thêm thành viên đã đăng ký → sprint và công việc.

API mặc định `http://localhost:8080/api/v1`. Đổi bằng **Kết nối máy chủ** trên màn hình đăng nhập hoặc:

```powershell
.\ptpmud-desktop\scripts\run.ps1 -ApiUrl 'http://localhost:18080/api/v1'
```

Địa chỉ đã lưu trên thiết bị được ưu tiên hơn mặc định khi build. Nếu backend ở máy khác, nhập IP/domain của máy đó. Flutter gọi API; chỉ backend kết nối PostgreSQL.

## Chức năng

| Màn hình | Chức năng |
| --- | --- |
| Đăng nhập / đăng ký | Kiểm tra dữ liệu, hiện/ẩn mật khẩu, ghi nhớ phiên, đổi máy chủ và kiểm tra kết nối |
| Tổng quan | Thống kê từ API, tiến độ theo trạng thái, ưu tiên, hạn công việc, sprint hiện tại |
| Bảng công việc | 6 cột trạng thái, kéo thả đổi cột/vị trí, chế độ danh sách, tìm kiếm, lọc ưu tiên/người phụ trách/sprint |
| Chi tiết công việc | Tạo/sửa/xóa issue, loại, ưu tiên, giao người, hạn, sprint, công việc con, bình luận và sửa/xóa bình luận |
| Công việc của tôi | Công việc được giao trong các dự án của workspace hiện tại, lọc công việc còn mở |
| Sprint | Tạo/sửa/xóa sprint dự kiến, bắt đầu/kết thúc, tiến độ và danh sách công việc |
| Thành viên | Thêm tài khoản đã đăng ký bằng email, đổi vai trò, xóa thành viên, rời workspace |
| Hộp thư | Thông báo realtime, lọc chưa đọc, phân trang, đánh dấu đã đọc, mở công việc liên quan |
| Cài đặt | Hồ sơ, mật khẩu, workspace/dự án, lưu trữ dự án, chuyển chủ sở hữu, rời/xóa workspace, đăng xuất |

Quyền OWNER/ADMIN/MEMBER/VIEWER điều khiển các nút; backend kiểm tra quyền từng yêu cầu. VIEWER chỉ đọc. Dự án lưu trữ không cho sửa công việc. Xóa dữ liệu và chuyển chủ sở hữu có xác nhận.

Phím tắt: **Ctrl+K** tìm kiếm, **Ctrl+N** tạo công việc, **Ctrl+R** tải lại. Kanban cuộn ngang để xem đủ 6 cột; thả lên thẻ để đặt phía trước, thả cuối cột để đưa xuống cuối.

## Cách mã nguồn hoạt động

```text
lib/
  main.dart                 Khởi tạo và điều hướng theo phiên
  core/
    models.dart             Model và tên hiển thị tiếng Việt
    api_client.dart         HTTP, lỗi API, đăng nhập, refresh token
    storage.dart            Địa chỉ máy chủ và refresh token
    app_controller.dart     Trạng thái, tải dữ liệu, quyền, realtime
  ui/
    design.dart             Theme và thành phần dùng chung
    forms.dart              Biểu mẫu workspace/project/issue/sprint
    auth_page.dart          Đăng nhập, đăng ký, kết nối
    shell.dart              Khung desktop, điều hướng, tìm kiếm
    overview_page.dart      Dashboard
    board_page.dart         Kanban, danh sách, bộ lọc
    issue_panel.dart        Chi tiết, subtask, bình luận
    sprints_page.dart       Sprint
    members_page.dart       Thành viên
    inbox_page.dart         Thông báo
    settings_page.dart      Hồ sơ và workspace/project
```

Luồng dữ liệu: widget → AppController/biểu mẫu → ApiClient → Spring Boot → PostgreSQL. Phản hồi chuyển thành model; `notifyListeners()` cập nhật màn hình. WebSocket báo thay đổi; ứng dụng tải lại dữ liệu chuẩn từ API.

- HTTP JSON UTF-8, Bearer JWT, tự refresh và thử lại một lần khi nhận 401.
- Access token chỉ ở bộ nhớ. Refresh token lưu bằng flutter_secure_storage khi bật ghi nhớ; không lưu mật khẩu.
- WebSocket `/ws` xác thực bằng header, tự kết nối lại. Thanh bên hiển thị trạng thái kết nối; vẫn có thể tải lại thủ công khi realtime gián đoạn.
- Cập nhật gửi kèm `version`; khi nhận 409, báo xung đột và tải dữ liệu mới để người dùng kiểm tra.
- `lib/` không chứa dữ liệu giả. Fixture trong `test/support/` chỉ dùng kiểm thử và ảnh render.

Xem [tài liệu API backend](../ptpmud-backend/docs/API.md).

## Kiểm thử

Từ thư mục ptpmud-desktop:

```powershell
flutter pub get
flutter analyze
flutter test
```

23 bài kiểm thử bao phủ HTTP/token, phân trang, phân quyền, bộ lọc, xung đột, thông báo, bố cục, tạo issue, kéo thả và bình luận. Bài live integration được bỏ qua mặc định vì cần backend thật:

```powershell
flutter test test/live_backend_test.dart --dart-define=DEVFLOW_LIVE_API=http://localhost:18080/api/v1
```

Bài live tạo hai tài khoản và workspace thử, kiểm tra HTTP/WebSocket thật rồi xóa workspace. Backend chưa có API xóa tài khoản nên quản trị viên cần dọn hai tài khoản thử qua database; ID ghi trong `.local/live-fixture.json`. Lần kiểm chứng khi triển khai đã thành công và đã dọn cả hai tài khoản.

Xuất ảnh kiểm tra vào `.local/previews/`:

```powershell
flutter test test/desktop_ui_test.dart --dart-define=CAPTURE_PREVIEWS=true
```

## Đóng gói Windows

Cần Flutter và Visual Studio 2022 / Build Tools với **Desktop development with C++**, MSVC, Windows SDK, CMake và **C++ ATL for x64/x86** (plugin lưu token cần `atlstr.h`). Xem [danh mục thành phần Microsoft](https://learn.microsoft.com/en-us/visualstudio/install/workload-component-id-vs-build-tools?view=vs-2022). Chạy `flutter doctor -v` để kiểm tra. Nếu Flutter báo cần quyền tạo symlink, chạy bước build trong PowerShell **Run as administrator**, hoặc tự bật Developer Mode theo hướng dẫn Flutter. Việc mở bản exe đã build không cần quyền quản trị.

Tình trạng kiểm chứng trên máy hiện tại: analyzer sạch, 23 bài tự động đạt, bài HTTP/WebSocket với PostgreSQL thật đạt. Đã cài Build Tools + ATL, build Release thành công và kiểm tra ZIP đủ runtime. Sau khi người dùng tự điều chỉnh Smart App Control, bản exe cuối đã mở thành công, cửa sổ **DevFlow — Quản lý dự án** phản hồi bình thường và backend sẵn sàng ở cổng 8080. Bước build dùng quyền quản trị để tạo symlink. Các ảnh giao diện được render bằng widget test; công cụ chụp cửa sổ native không kết nối được trong phiên triển khai nên chưa kiểm tra trực quan cửa sổ native bằng công cụ đó.

```powershell
.\scripts\build.ps1
```

Đóng cửa sổ DevFlow trước khi build lại để các file runtime không còn bị khóa.

Sau khi build thành công:

- `build/windows/x64/runner/Release/devflow_desktop.exe`
- `.local/DevFlow-windows.zip` chứa toàn bộ thư mục Release. Giải nén đầy đủ rồi chạy exe; backend phải đang hoạt động.

Script tự staging nguồn vào đường dẫn ngắn không dấu trong `%LOCALAPPDATA%/DFB` khi tên thư mục dự án có dấu, tránh lỗi mã hóa và giới hạn đường dẫn của MSBuild; kết quả được chép lại vào dự án. `run.ps1` dùng bản Release trong trường hợp này. Muốn hot reload/debug bằng cấu hình VS Code **DevFlow Desktop (Windows)**, dùng checkout tại đường dẫn ngắn không dấu; cần extension Dart và Flutter. Hiện cấu hình runner cho Windows; chưa cấu hình macOS/Linux hoặc Flutter Web.
