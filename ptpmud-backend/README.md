# DevFlow backend

Backend Spring Boot cho ứng dụng desktop quản lý dự án. Java 27, Spring Boot 4.2, PostgreSQL, Flyway, Spring Security JWT và WebSocket.

## Chức năng

- Đăng ký, đăng nhập, refresh token xoay vòng, đăng xuất, cập nhật tên và đổi mật khẩu.
- Workspace; thêm tài khoản đã đăng ký; vai trò OWNER / ADMIN / MEMBER / VIEWER; chuyển chủ sở hữu.
- CRUD dự án, mã dự án duy nhất trong workspace, lưu trữ và mở lại dự án.
- Issue / bug / story, giao việc, mức ưu tiên, deadline, tìm kiếm và phân trang.
- Kanban kéo thả, subtask một cấp, kiểm tra phiên bản khi sửa đồng thời.
- Sprint: lập kế hoạch, bắt đầu, hoàn thành; một sprint ACTIVE trong mỗi dự án.
- Bình luận và quyền sửa/xóa theo tác giả hoặc quản lý.
- Thông báo cá nhân, đánh dấu đã đọc; nhắc hạn lúc 08:00 theo Asia/Bangkok.
- Thống kê trạng thái, mức ưu tiên, người phụ trách, công việc quá hạn và tỷ lệ hoàn thành.
- WebSocket có xác thực; sự kiện chỉ phát sau khi giao dịch commit.

## Chạy trên máy hiện tại

Database `devflow` và kết nối DBeaver **DevFlow Local** đã được chuẩn bị. Thông tin riêng nằm trong `.local/application-local.properties`, không đưa vào Git.

Mở PowerShell tại thư mục `ptpmud-backend`:

```powershell
.\scripts\build.ps1
.\scripts\start.ps1
```

Script build sao chép nguồn sang thư mục tạm không dấu để tránh lỗi đường dẫn Java/Maven trên Windows. Mặc định kiểm tra bằng H2 độc lập. JAR nằm tại `target/ptpmud-backend-0.0.1-SNAPSHOT.jar`, báo cáo test trong `target/surefire-reports`.

Có thể chạy trực tiếp sau khi build:

```powershell
java -jar target/ptpmud-backend-0.0.1-SNAPSHOT.jar
```

Dừng phiên backend cũ bằng `Ctrl+C` trước khi chạy bản mới. Đổi cổng bằng `scripts/start.ps1 -Port 8081`.

## Cấu hình cho máy mới

1. Cài JDK 27 và PostgreSQL, tạo database `devflow` bằng tài khoản có quyền tạo bảng.
2. Đặt `DB_PASSWORD`, có thể bổ sung `DB_URL` và `DB_USERNAME`. Mặc định URL là `jdbc:postgresql://localhost:5432/devflow`, username `postgres`.
3. Chạy `scripts/build.ps1` và `scripts/start.ps1`. Script start tạo khóa ký JWT ngẫu nhiên nếu máy chưa có khóa.

File `config/application-local.example.properties` minh họa cấu hình. Có thể đặt `JWT_SECRET` là Base64 của ít nhất 32 byte ngẫu nhiên khi không dùng khóa trong file local. File local đang có giá trị trực tiếp sẽ được ưu tiên hơn các placeholder `DB_*`/`JWT_SECRET` trong cấu hình chính; để thay cấu hình đó, sửa file local hoặc dùng biến `SPRING_DATASOURCE_*` / `SECURITY_JWT_SECRET`.

Flyway tự chạy các migration trước khi Hibernate xác minh Entity:

| Migration | Nội dung |
|---|---|
| V1 | users |
| V2 | workspaces, workspace_members, projects, sprints, issues, comments, notifications |
| V3 | auth_sessions |

Không sửa migration đã được áp dụng. Thêm phiên bản mới khi thay cấu trúc.

## API và thử nhanh

- Hướng dẫn, quyền và nghiệp vụ: [docs/API.md](docs/API.md).
- OpenAPI 3.1: [docs/openapi.json](docs/openapi.json), có thể import vào Postman hoặc Swagger Editor.
- Kịch bản REST Client: [docs/requests.http](docs/requests.http).

Ví dụ sau khi đã đăng ký tài khoản:

```powershell
$body = @{ email = 'developer@example.com'; password = 'Learning123!' } | ConvertTo-Json
$login = Invoke-RestMethod 'http://localhost:8080/api/v1/auth/login' -Method Post -ContentType 'application/json' -Body $body
$headers = @{ Authorization = "Bearer $($login.accessToken)" }
$workspace = Invoke-RestMethod 'http://localhost:8080/api/v1/workspaces' -Method Post -Headers $headers -ContentType 'application/json' -Body '{"name":"My team"}'
Invoke-RestMethod "http://localhost:8080/api/v1/workspaces/$($workspace.id)/projects" -Method Post -Headers $headers -ContentType 'application/json' -Body '{"key":"APP","name":"Desktop App"}'
```

Access token có thời hạn 15 phút. Refresh token dùng tối đa 30 ngày tính từ lúc đăng nhập và được thay thế sau mỗi lần refresh. Đăng xuất thu hồi phiên; đổi mật khẩu thu hồi tất cả phiên. Các token cũ trước khi thêm session `sid` cần đăng nhập lại.

## Kiểm tra

```powershell
# H2, không tác động database PostgreSQL
.\scripts\build.ps1

# PostgreSQL thật: đặt thông tin database trước, rồi chạy
$env:DB_PASSWORD = 'your-local-password'
.\scripts\build.ps1 -Postgres
Remove-Item Env:DB_PASSWORD
```

Kiểm tra API thông thường chạy trong transaction rollback. Kiểm tra HTTP/WebSocket thật tạo dữ liệu với UUID/email riêng, rồi dọn đúng workspace và tài khoản fixture đó. Migration và cấu trúc bảng vẫn được giữ lại. Bộ kiểm tra bao gồm giới hạn quyền, cách ly workspace, JWT, thu hồi phiên, Kanban, sprint, thông báo và tạo issue đồng thời.

Sinh lại OpenAPI sau khi cập nhật mô tả API:

```powershell
node scripts/generate-openapi.cjs
```

## Cấu trúc và review thiết kế

`auth/` xử lý tài khoản, JWT và session; `user/` lưu người dùng; `work/` chứa model, repository, service và controller của các chức năng dự án; `common/` xử lý lỗi chung.

Controller nhận DTO và xác thực đầu vào. Service kiểm tra quyền, giữ transaction và thực hiện nghiệp vụ. Repository truy cập database. API trả DTO, tránh lộ password hash hoặc phụ thuộc Entity trực tiếp.

Các bản ghi nghiệp vụ dùng `@Version`: client gửi phiên bản hiện tại khi cập nhật. Lỗi `409` yêu cầu tải lại dữ liệu trước khi thử lại. Cấp số issue và thay đổi thứ tự Kanban được tuần tự hóa bằng khóa project trong transaction. Khóa workspace bảo vệ cập nhật thành viên và chủ sở hữu.

Mật khẩu lưu bằng BCrypt; refresh token chỉ lưu SHA-256 trong database. JWT được xác minh bằng HS256, issuer, audience và thời hạn. Mỗi yêu cầu còn kiểm tra user đang hoạt động và session chưa bị thu hồi.

## Phạm vi vận hành

Bản này phục vụ đầy đủ các chức năng quản lý dự án nêu trên cho desktop. Thành viên được thêm bằng email của tài khoản đã đăng ký; chưa có dịch vụ gửi email mời hoặc khôi phục mật khẩu qua email. Realtime và việc nhắc hạn hiện thiết kế cho **một instance backend**; khi chạy nhiều instance cần broker chung và cơ chế khóa/dedup cho scheduler. REST và thông báo lưu trong PostgreSQL giúp client đồng bộ lại sau khi reconnect.

PostgreSQL 19 đã được kiểm tra thực tế. Phiên bản Flyway đi kèm vẫn có thể ghi cảnh báo về phiên bản PostgreSQL mới hơn danh sách đã được thư viện xác minh.
