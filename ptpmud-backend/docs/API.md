# DevFlow API

Base URL: `http://localhost:8080/api/v1`. Body và response là JSON; timestamp dùng ISO-8601, UUID dùng chuỗi, ngày hạn/sprint dùng `YYYY-MM-DD`. Tên enum viết hoa. Chi tiết schema và toàn bộ endpoint trong [openapi.json](openapi.json).

## Xác thực và tài khoản

| Method | Path | Body |
|---|---|---|
| POST | `/auth/register` | `email, displayName, password` |
| POST | `/auth/login` | `email, password` |
| POST | `/auth/refresh` | `refreshToken` |
| POST | `/auth/logout` | Không có |
| GET | `/auth/me` | Không có |
| PUT | `/auth/me` | `displayName` |
| POST | `/auth/change-password` | `currentPassword, newPassword` |

Đăng ký, đăng nhập, refresh và `GET /system/info` không yêu cầu token. Những endpoint khác cần:

```http
Authorization: Bearer <accessToken>
```

Login/refresh trả `accessToken`, `tokenType: Bearer`, `expiresIn` (giây), `user`, `refreshToken`, `refreshExpiresIn` (giây còn lại của phiên). Client phải thay refresh token cũ bằng token mới sau mỗi refresh. Refresh không kéo dài mốc hết hạn 30 ngày của phiên gốc. Không gửi access token đã hết hạn kèm theo yêu cầu refresh.

Sai thông tin đăng nhập hoặc tài khoản bị khóa đều trả `401` với cùng thông báo. Mật khẩu từ 8 ký tự, tối đa 72 byte UTF-8; không cắt khoảng trắng của mật khẩu. Email được chuẩn hóa chữ thường. Logout khiến access/refresh token trong phiên không còn dùng được. Đổi mật khẩu yêu cầu đăng nhập lại trên tất cả thiết bị.

## Phân quyền workspace

| Hành động | OWNER | ADMIN | MEMBER | VIEWER |
|---|---|---|---|---|
| Đọc dữ liệu workspace/dự án | Có | Có | Có | Có |
| Tạo/sửa/xóa issue, kéo thả, bình luận | Có | Có | Có | Không |
| Quản lý dự án và sprint | Có | Có | Không | Không |
| Thêm/xóa MEMBER, VIEWER | Có | Có | Không | Không |
| Bổ nhiệm/quản lý ADMIN | Có | Không | Không | Không |
| Chuyển chủ sở hữu, xóa workspace | Có | Không | Không | Không |

Thành viên được tự rời workspace; OWNER phải chuyển quyền trước. Mỗi workspace có đúng một OWNER. VIEWER không được nhận giao việc. Khi thành viên bị xóa hoặc hạ xuống VIEWER, công việc đang giao cho họ trong workspace được bỏ người phụ trách. Mọi dự án trong workspace được chia sẻ cho thành viên workspace; không có nhóm quyền riêng trong từng dự án.

## Workspace và dự án

| Method | Path | Ghi chú |
|---|---|---|
| GET/POST | `/workspaces` | Danh sách của tôi / tạo `{name,description?}` |
| GET/PUT/DELETE | `/workspaces/{id}` | PUT: `{name,description?,version}` |
| GET/POST | `/workspaces/{id}/members` | Thêm: `{email,role}`; user phải đăng ký trước |
| PUT/DELETE | `/workspaces/{id}/members/{userId}` | PUT: `{role}` |
| PUT | `/workspaces/{id}/owner` | `{userId}` là thành viên đang hoạt động |
| GET/POST | `/workspaces/{workspaceId}/projects` | Tạo: `{key,name,description?}` |
| GET/PUT/DELETE | `/projects/{id}` | PUT: `{name,description?,archived,version}` |

Project key gồm 2–10 ký tự `[A-Z][A-Z0-9]{1,9}`, duy nhất trong workspace và không đổi sau khi tạo. Issue key có dạng `APP-1`. Dự án archived vẫn đọc được nhưng chặn ghi vào issue, comment, sprint. Quản lý có thể đặt `archived:false` để mở lại. DELETE workspace/project xóa dữ liệu con theo quan hệ; thao tác xóa không phải archive.

## Sprint

- `GET/POST /projects/{projectId}/sprints`; tạo `{name,goal?,startDate,endDate}`.
- `GET/PUT/DELETE /sprints/{id}`; PUT thêm trường `version`.
- `POST /sprints/{id}/start` và `/complete`, body `{version}`.

Luồng trạng thái: `PLANNED → ACTIVE → COMPLETED`. Chỉ một ACTIVE trong mỗi dự án. Ngày kết thúc không được trước ngày bắt đầu. Chỉ xóa sprint PLANNED; các issue trong sprint đó được đưa về backlog sprint (`sprintId:null`), giữ nguyên trạng thái Kanban. Hoàn thành sprint giữ các issue liên kết để xem thống kê; có thể chủ động chuyển việc chưa xong sang sprint khác bằng API cập nhật issue. Sprint COMPLETED không nhận thêm issue và không được chỉnh sửa metadata.

## Issue, subtask và Kanban

Tạo bằng `POST /projects/{projectId}/issues`:

```json
{
  "title": "Build login screen",
  "description": "Desktop login form",
  "type": "TASK",
  "priority": "HIGH",
  "assigneeId": null,
  "sprintId": null,
  "parentId": null,
  "dueDate": "2026-12-31"
}
```

`type`: TASK / BUG / STORY. `priority`: LOW / MEDIUM / HIGH / URGENT. Issue mới có trạng thái TODO. Đặt `parentId` để tạo subtask; chỉ hỗ trợ một cấp, cùng project và kế thừa sprint của cha. Không thể thêm subtask vào cha DONE. Thay sprint của cha sẽ cập nhật các subtask.

| Method | Path | Ghi chú |
|---|---|---|
| GET | `/projects/{projectId}/issues` | Phân trang, lọc `status,priority,assigneeId,sprintId,search` |
| GET | `/projects/{projectId}/board` | Các cột Kanban; có thể lọc `sprintId` |
| GET/PUT/DELETE | `/issues/{id}` | PUT giống body tạo, bỏ `parentId`, thêm `version`; DELETE cần query `version` |
| GET | `/issues/{id}/subtasks` | Danh sách subtask trực tiếp |
| POST | `/issues/{id}/move` | Đổi trạng thái và thứ tự |

PUT thay toàn bộ các trường có thể chỉnh sửa; dùng `null` hoặc bỏ trường nullable để xóa assignee/sprint/deadline/description. Không thay parent sau khi tạo. Nếu chỉ đổi trạng thái/thứ tự, dùng move:

```json
{"status":"IN_PROGRESS","beforeIssueId":null,"version":0}
```

Các cột: BACKLOG, TODO, IN_PROGRESS, IN_REVIEW, DONE, CANCELED. `beforeIssueId:null` đưa xuống cuối cột; có ID thì đặt ngay trước issue đó trong cùng project/cột. Anchor vẫn dùng được khi UI đang lọc sprint. Sau move, tải lại board hoặc xử lý sự kiện để lấy phiên bản mới của những issue được đổi thứ tự.

Cha chỉ được DONE khi mọi subtask đều DONE. Muốn mở lại subtask của cha DONE, phải mở lại cha trước. Xóa cha xóa cả subtask và bình luận liên quan.

## Bình luận

- `GET/POST /issues/{issueId}/comments`, tạo `{body}`.
- `PUT /comments/{id}`, body `{body,version}`.
- `DELETE /comments/{id}?version=...`.

Người tạo comment hoặc OWNER/ADMIN được sửa/xóa. VIEWER chỉ đọc. Bình luận giới hạn 10.000 ký tự. Người tạo issue và assignee hiện tại nhận thông báo khi có người khác bình luận, nếu còn là thành viên workspace.

## Thông báo và thống kê

- `GET /notifications?unreadOnly=false&page=0&size=20` chỉ trả thông báo của tài khoản hiện tại.
- `GET /notifications/unread-count` trả `{count}`.
- `PATCH /notifications/{id}/read`; `PATCH /notifications/read-all`.
- `GET /projects/{projectId}/statistics?sprintId=...` trả tổng issue, số DONE/CANCELED/quá hạn, tỷ lệ DONE và phân bố theo trạng thái, ưu tiên, assignee.

Thống kê bao gồm cả subtask. Công việc quá hạn là hạn trước hôm nay, trạng thái chưa DONE/CANCELED. Nhắc hạn chạy 08:00 hằng ngày; mỗi issue/recipient/loại nhắc tối đa một thông báo trong ngày trên một instance. Không gửi nhắc cho dự án archived hoặc assignee đã rời workspace/bị khóa.

## WebSocket cho Flutter desktop

Kết nối `ws://localhost:8080/ws`, truyền header `Authorization: Bearer <accessToken>` trong HTTP handshake. Endpoint không nhận token qua query string. Ví dụ Dart với `dart:io`:

```dart
final socket = await WebSocket.connect(
  'ws://localhost:8080/ws',
  headers: {'Authorization': 'Bearer $accessToken'},
);
socket.listen((message) {
  final event = jsonDecode(message);
  // Reload affected board/list, or add notification to the inbox.
});
```

Cần import `dart:io` và `dart:convert`. Chỉ tài khoản còn hoạt động và phiên hợp lệ mới kết nối được. Khi token hết hạn, client refresh và kết nối lại. Phiên bị logout sẽ bị đóng khi có lần gửi tiếp theo hoặc heartbeat (tối đa khoảng 30 giây).

Sự kiện thay đổi workspace có dạng:

```json
{"workspaceId":"uuid","projectId":"uuid","issueId":"uuid","type":"issue.moved"}
```

Các loại: `workspace.updated`, `workspace.members.changed`, `workspace.deleted`, `project.created/updated/deleted`, `sprint.created/updated/started/completed/deleted`, `issue.created/updated/moved/deleted`, `comment.created/updated/deleted`. ID không liên quan có thể là null.

Thông báo riêng:

```json
{"type":"notification.created","notification":{"id":"uuid","workspaceId":"uuid","issueId":"uuid","type":"ISSUE_ASSIGNED","message":"You were assigned APP-1.","read":false,"createdAt":"2026-12-02T00:00:00Z"}}
```

`connected` và `heartbeat` là sự kiện kết nối; client có thể gửi chuỗi `ping` và nhận `{"type":"pong"}`. Các thông điệp client khác không được hỗ trợ. Sự kiện nghiệp vụ được gửi sau commit, chỉ tới thành viên hiện có; sự kiện xóa workspace gửi tới các thành viên trước khi xóa. Khi mất kết nối, tải lại REST/inbox vì WebSocket không lưu lịch sử phát lại.

## Phân trang, phiên bản và lỗi

Các danh sách có phân trang dùng `page` từ 0, `size` từ 1 đến 100 (mặc định 20). Response: `{content,page,size,totalElements,totalPages}`. Board, danh sách thành viên, sprint và subtask trả dữ liệu theo phạm vi tương ứng, không phân trang.

Khi cập nhật metadata/issue/comment hoặc chuyển trạng thái sprint, gửi `version` từ response gần nhất. `409` nghĩa là phiên bản cũ hoặc nghiệp vụ xung đột; client tải lại và cho người dùng quyết định sửa tiếp. Các thao tác quản lý membership được tuần tự hóa ở workspace, không yêu cầu version của membership.

| HTTP | Ý nghĩa |
|---|---|
| 201 | Tạo thành công |
| 204 | Xóa, logout hoặc đổi mật khẩu thành công |
| 400 | Dữ liệu, enum, UUID, ngày hoặc tham số không hợp lệ |
| 401 | Chưa xác thực, token/session hết hạn hoặc bị thu hồi |
| 403 | Không có quyền hoặc không thuộc workspace |
| 404 | Tài nguyên không tồn tại trong phạm vi cho phép |
| 409 | Email/project key trùng, phiên bản cũ hoặc xung đột nghiệp vụ |

Lỗi nghiệp vụ/validation dùng ProblemDetail (`status,title,detail`, có thể có `errors` theo tên trường). Lỗi ở lớp xác thực Bearer có thể chỉ có status/header `WWW-Authenticate`; client không nên giả định mọi lỗi đều có JSON body.
