from pathlib import Path
import re, json, hashlib, zipfile, textwrap
from datetime import date
from docx import Document
from docx.shared import Inches, Pt, RGBColor
from docx.oxml import OxmlElement
from docx.oxml.ns import qn

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs' / 'hoc-backend'
OUT.mkdir(parents=True, exist_ok=True)
JAVA = ROOT / 'src/main/java/com/vn/ptpmud_backend'
LESSONS = []

def ref(file, *methods):
    return (file, list(methods))

def add(number, slug, title, goal, flow, rules, example, sources, exercise, answer):
    LESSONS.append(dict(number=number, slug=slug, title=title, goal=goal, flow=flow,
                        rules=rules, example=example, sources=sources,
                        exercise=exercise, answer=answer))

add(5,'refresh-token','Làm mới token',
    'Hiểu cách giữ đăng nhập mà không gửi lại mật khẩu và vì sao refresh token cũ chỉ được dùng một lần.',
    'POST /api/v1/auth/refresh → kiểm tra Refresh DTO → băm token → khóa phiên → kiểm tra hết hạn/thu hồi/tài khoản → thay hash → cấp phản hồi mới.',
    ['Refresh token không phải JWT. Token gốc do SecureRandom tạo; database chỉ giữ SHA-256 hash.',
     'lockByHash dùng khóa ghi trên phiên để hai yêu cầu không cùng thay thành công một token cũ. Khi transaction kết thúc, yêu cầu dùng hash cũ không còn tìm thấy phiên.',
     'expiresAt của phiên không được kéo dài khi refresh. Phiên vẫn kết thúc theo mốc 30 ngày tính từ lúc đăng nhập.',
     'API refresh không cần access token. Flutter phải lưu token thay thế và gửi refresh request không kèm Bearer cũ đã hết hạn.',
     'Code hiện từ chối token cũ; chưa triển khai cơ chế phát hiện replay rồi thu hồi toàn bộ chuỗi token.'],
    'POST /api/v1/auth/refresh\nContent-Type: application/json\n\n{"refreshToken":"<refresh-token-nhan-duoc-khi-login>"}\n\nThành công: 200 với accessToken và refreshToken mới. Dùng lại token cũ: 401.',
    [ref('auth/TokenService.java','refresh','opaqueToken','hash','unauthorized'),ref('auth/AuthSessionRepository.java'),ref('auth/AccountRequests.java','Refresh'),ref('auth/AuthController.java','refresh')],
    'Sau khi refresh hai lần, expiresAt của phiên có tăng thêm 30 ngày không?',
    'Không. refresh chỉ thay refreshTokenHash; response tính thời gian còn lại từ expiresAt đã có.')

add(6,'logout','Đăng xuất và thu hồi phiên',
    'Hiểu khác biệt giữa xóa token trên Flutter và thu hồi phiên thực sự ở backend.',
    'POST /api/v1/auth/logout + Bearer → lấy sid và sub → UPDATE revokedAt → request kế tiếp bị ActiveSessionFilter từ chối.',
    ['logout chỉ thu hồi phiên đang gọi, không tự thu hồi mọi thiết bị của tài khoản.',
     'Bản ghi phiên được giữ lại; revoked_at khác NULL đánh dấu phiên đã bị thu hồi.',
     'Access token có chữ ký đúng nhưng gắn với phiên revoked vẫn bị từ chối. Vì vậy backend không chỉ kiểm tra JWT độc lập.',
     'Flutter vẫn cần xóa thông tin phiên cục bộ. Nếu chỉ xóa token ở Flutter, bản token đã sao chép ở nơi khác có thể còn hoạt động.'],
    'POST /api/v1/auth/logout\nAuthorization: Bearer <access-token>\n\nThành công: 204, không có JSON body. Dùng lại access hoặc refresh token của phiên này: 401.',
    [ref('auth/AuthController.java','logout'),ref('auth/TokenService.java','logout'),ref('auth/AuthSessionRepository.java','revoke'),ref('auth/ActiveSessionFilter.java'),ref('auth/SessionAuthenticationService.java')],
    'Đăng xuất máy A có làm máy B tự đăng xuất không?',
    'Không nếu A và B có hai AuthSession khác nhau. Đổi mật khẩu mới gọi revokeAll cho toàn bộ phiên.')

add(7,'ho-so','Đọc và sửa hồ sơ cá nhân',
    'Theo dõi cách API lấy đúng tài khoản từ JWT, thay vì nhận userId tùy ý trong request.',
    'GET /auth/me → sub → tìm User active → UserResponse. PUT /auth/me → kiểm tra Profile → đổi tên → flush → UserResponse.',
    ['Chỉ tên hiển thị được đổi trong Profile. API này không đổi email hoặc vai trò workspace.',
     'UserResponse cố ý không có passwordHash. @JsonIgnore trên User là lớp bảo vệ thêm.',
     'User được đọc trong transaction nên đang được Hibernate quản lý. changeDisplayName + flush dùng dirty checking, không cần gọi save lần nữa.',
     'Profile DTO kiểm tra NotBlank và Size; changeDisplayName tiếp tục strip đầu/cuối. Không thể tự chọn ID người khác qua JSON.'],
    'PUT /api/v1/auth/me\nAuthorization: Bearer <token>\nContent-Type: application/json\n\n{"displayName":"Nguyễn An"}\n\nGET /api/v1/auth/me trả hồ sơ hiện tại.',
    [ref('auth/AuthController.java','currentUser','profile'),ref('auth/AuthService.java','currentUser','updateProfile'),ref('auth/AccountRequests.java','Profile'),ref('auth/UserResponse.java')],
    'Thêm userId của người khác vào JSON có làm API sửa tài khoản đó không?',
    'Không. Controller lấy UUID từ jwt.getSubject(); Profile chỉ mô tả displayName.')

add(8,'doi-mat-khau','Đổi mật khẩu và kết thúc mọi phiên',
    'Hiểu các bước xác minh mật khẩu cũ, ghi hash mới và thu hồi toàn bộ phiên trong cùng transaction.',
    'POST /auth/change-password → tìm User active → kiểm tra UTF-8 và BCrypt mật khẩu cũ → kiểm tra mật khẩu mới → đổi hash → revokeAll.',
    ['Mật khẩu cũ phải khớp. Người đang giữ token không được tự đổi mật khẩu nếu không biết mật khẩu hiện tại.',
     'Size kiểm tra độ dài chuỗi Java; Service kiểm tra thêm giới hạn 72 byte UTF-8 của BCrypt.',
     'Sau khi đổi mật khẩu, mọi phiên của user có revoked_at, kể cả phiên đang gửi yêu cầu. Flutter quay về đăng nhập.',
     'Đây là đổi mật khẩu khi đã đăng nhập; chưa có chức năng quên mật khẩu qua email.',
     'Hash mới và thu hồi phiên nằm trong transaction; lỗi trước commit làm các thay đổi tương ứng rollback.'],
    'POST /api/v1/auth/change-password\nAuthorization: Bearer <token>\n\n{"currentPassword":"Learning123!","newPassword":"NewLearning456!"}\n\nThành công: 204. Sau đó đăng nhập lại bằng mật khẩu mới.',
    [ref('auth/AuthController.java','password'),ref('auth/AuthService.java','changePassword','invalidCredentials'),ref('auth/AccountRequests.java','Password'),ref('auth/AuthSessionRepository.java','revokeAll')],
    'Vì sao không chỉ xóa phiên đang dùng sau khi đổi mật khẩu?',
    'Thu hồi toàn bộ phiên làm các thiết bị/token cũ mất hiệu lực, phù hợp việc bảo vệ tài khoản khi mật khẩu thay đổi.')

add(9,'phan-quyen','Phân quyền và cách ly workspace',
    'Phân biệt đã đăng nhập với có quyền truy cập đối tượng, hiểu vai trò của AccessControl.',
    'JWT xác định actor → tìm đối tượng → lấy workspace của đối tượng → kiểm tra membership → kiểm tra role → kiểm tra archived nếu ghi.',
    ['member yêu cầu có dòng workspace_members của đúng user và workspace. Không lấy role từ JSON do client gửi.',
     'manager chỉ chấp nhận OWNER hoặc ADMIN; writer chấp nhận mọi thành viên trừ VIEWER.',
     'MEMBER có thể sửa công việc trong workspace, không bị giới hạn chỉ công việc giao cho họ.',
     'writableProject vừa kiểm tra quyền ghi vừa chặn dự án archived. Chỉ biết UUID của issue không đủ để đọc issue của nhóm khác.',
     'Một số quy tắc OWNER/ADMIN chi tiết nằm trong WorkspaceService, không chỉ trong AccessControl.'],
    'Tình huống: user A là MEMBER workspace X. A gọi GET /issues/<issue-cua-workspace-Y> → 403 nếu A không thuộc Y. VIEWER gọi POST tạo issue → 403.',
    [ref('work/AccessControl.java'),ref('work/Types.java'),ref('work/ApiModels.java','actor')],
    'Có access token đúng chữ ký thì có được đọc mọi project không?',
    'Không. JWT xác thực danh tính; AccessControl tiếp tục kiểm tra tư cách thành viên của workspace chứa project.')

add(10,'workspace','Tạo, đọc, sửa và xóa workspace',
    'Hiểu workspace là ranh giới dữ liệu và vì sao tạo workspace cần thêm một dòng membership OWNER.',
    'Controller → actor từ JWT → WorkspaceService → Repository → workspace + membership → WorkspaceView.',
    ['create lưu workspace trước để có UUID, rồi lưu membership của người tạo với role OWNER. Cả hai thuộc một transaction.',
     'list dùng truy vấn findForUser, chỉ liệt kê workspace mà actor có membership; không trả toàn bộ database.',
     'update yêu cầu manager và version hiện tại. delete chỉ cho owner, không phải mọi admin.',
     'Xóa workspace xóa dây chuyền project, sprint, issue, comment và notification theo khóa ngoại SQL; không xóa tài khoản users.',
     'Trước khi xóa, Service chụp danh sách người nhận để phát sự kiện workspace.deleted sau commit.'],
    'POST /api/v1/workspaces\n{"name":"Nhóm đồ án","description":"Nhóm phát triển DevFlow"}\n\nPUT /api/v1/workspaces/<id>\n{"name":"Nhóm đồ án A","description":"Mô tả mới","version":0}\n\nGET /api/v1/workspaces?page=0&size=20',
    [ref('work/WorkspaceController.java','create','list','get','update','delete'),ref('work/WorkspaceService.java','create','list','get','update','delete','lock','owner','view'),ref('work/WorkspaceRepository.java'),ref('work/Workspace.java')],
    'Tạo workspace thành công nhưng lưu membership thất bại thì có giữ workspace rỗng không?',
    'Các lệnh nằm trong transaction của WorkspaceService; lỗi runtime làm rollback, tránh workspace không có membership owner.')

add(11,'them-thanh-vien','Xem và thêm thành viên',
    'Hiểu sự khác biệt giữa thêm tài khoản đã tồn tại và gửi email mời người chưa đăng ký.',
    'GET members → kiểm tra membership → tải các User theo lô → MemberView. POST members → khóa workspace → manager → kiểm tra role/email → lưu → thông báo.',
    ['Người được thêm phải có tài khoản đang active. Backend chưa gửi email mời và chưa có bước chấp nhận lời mời.',
     'OWNER có thể thêm ADMIN; ADMIN chỉ được thêm MEMBER/VIEWER. Không thêm OWNER qua endpoint này.',
     'Một user không được có hai membership trong cùng workspace; database còn có UNIQUE(workspace_id,user_id).',
     'members() dùng findAllById và map UUID → User, tránh gọi một truy vấn hồ sơ riêng cho mỗi dòng thành viên.'],
    'POST /api/v1/workspaces/<workspaceId>/members\n{"email":"an@example.com","role":"MEMBER"}\n\nEmail phải được đăng ký trước. Trùng thành viên: 409; chưa có tài khoản active: 404.',
    [ref('work/WorkspaceController.java','members','add'),ref('work/WorkspaceService.java','members','add','validateRole','memberView'),ref('work/WorkspaceMemberRepository.java'),ref('work/WorkspaceMember.java'),ref('work/ApiModels.java','MemberRequest','MemberView')],
    'ADMIN có thể thêm người mới với role OWNER không?',
    'Không. validateRole từ chối OWNER; quyền sở hữu chỉ đổi qua chức năng chuyển chủ sở hữu.')

add(12,'doi-vai-tro','Đổi vai trò thành viên',
    'Đọc cách backend ngăn tự nâng quyền và xử lý công việc khi hạ thành viên xuống VIEWER.',
    'PUT member role → khóa workspace → manager → kiểm tra role actor và target → validateRole → bỏ giao việc nếu VIEWER → đổi role → thông báo.',
    ['Không đổi role OWNER bằng API role. Phải dùng ownership transfer.',
     'ADMIN không sửa ADMIN khác và không bổ nhiệm ADMIN. OWNER quản lý việc này.',
     'Hạ thành VIEWER sẽ bỏ assignee của người đó trong mọi project của workspace; công việc không bị xóa.',
     'Bulk update unassign tăng version và cập nhật updatedAt thủ công vì không chạy callback từng Entity như cập nhật thông thường.'],
    'PUT /api/v1/workspaces/<workspaceId>/members/<userId>\n{"role":"VIEWER"}\n\nSau thành công, refresh bảng issues để thấy assignee_id của người đó về NULL trong workspace.',
    [ref('work/WorkspaceController.java','role'),ref('work/WorkspaceService.java','role','validateRole'),ref('work/IssueRepository.java','unassignFromWorkspace'),ref('work/ApiModels.java','RoleRequest')],
    'Công việc đang giao cho An có mất khi An thành VIEWER không?',
    'Không. Chỉ assignee_id bị gỡ; nội dung, trạng thái và lịch sử bình luận vẫn còn.')

add(13,'roi-workspace','Xóa thành viên và tự rời nhóm',
    'Hiểu hai trường hợp xóa người khác và tự rời workspace dùng chung một endpoint.',
    'DELETE member → khóa workspace → kiểm tra actor/target → bảo vệ OWNER → kiểm tra manager nếu xóa người khác → unassign → xóa membership.',
    ['Thành viên thường được tự rời nhóm; không phải manager mới được tự rời.',
     'OWNER không được rời hoặc bị xóa trước khi chuyển chủ sở hữu.',
     'ADMIN không xóa ADMIN khác. OWNER có thể xóa ADMIN.',
     'Xóa membership làm mất quyền workspace và gỡ giao việc trong workspace. Không xóa tài khoản users hoặc comment do người đó đã viết.'],
    'DELETE /api/v1/workspaces/<workspaceId>/members/<userId>\nAuthorization: Bearer <token>\n\nuserId bằng sub: tự rời. userId khác sub: cần quyền quản lý phù hợp. Thành công: 204.',
    [ref('work/WorkspaceController.java','remove'),ref('work/WorkspaceService.java','remove'),ref('work/IssueRepository.java','unassignFromWorkspace')],
    'Vì sao không xóa users khi người dùng rời nhóm?',
    'Tài khoản có thể tham gia nhiều workspace. Membership mới là quan hệ cần xóa; users là danh tính dùng chung.')

add(14,'chuyen-owner','Chuyển chủ sở hữu workspace',
    'Theo dõi ba thay đổi cần đồng bộ khi trao quyền OWNER cho thành viên khác.',
    'PUT owner → khóa workspace → xác nhận owner hiện tại → kiểm tra người nhận là thành viên active khác actor → đổi hai role và ownerId → flush.',
    ['Chỉ OWNER hiện tại được chuyển quyền; ADMIN không được thực hiện.',
     'Người nhận phải là thành viên có tài khoản active và không phải chính actor.',
     'OWNER cũ trở thành ADMIN; thành viên nhận trở thành OWNER; workspaces.owner_id cùng thay đổi.',
     'Các thay đổi phải commit cùng nhau để dữ liệu ownerId và role không lệch nhau.'],
    'PUT /api/v1/workspaces/<workspaceId>/owner\n{"userId":"<id-thanh-vien-nhan-quyen>"}\n\nSau đó người chuyển quyền là ADMIN và có thể tự rời workspace.',
    [ref('work/WorkspaceController.java','owner'),ref('work/WorkspaceService.java','transfer','owner'),ref('work/ApiModels.java','OwnerRequest')],
    'Chỉ đổi workspace.ownerId mà quên đổi membership role có vấn đề gì?',
    'Hai nguồn thông tin quyền sở hữu sẽ mâu thuẫn. Service hiện đổi cả ownerId và hai membership trong một transaction.')

add(15,'du-an','Quản lý và lưu trữ dự án',
    'Hiểu mã dự án, phạm vi duy nhất, lưu trữ và khóa project trước thao tác ghi.',
    'ProjectController → kiểm tra workspace membership/manager → ProjectService → ProjectRepository → ProjectView.',
    ['Mã dự án từ 2 đến 10 ký tự theo [A-Z][A-Z0-9]{1,9}; duy nhất trong workspace, không phải duy nhất toàn hệ thống.',
     'create/update/delete cần manager. Các thành viên workspace được xem project theo quyền hiện tại.',
     'Lưu trữ chỉ đặt archived=true, không xóa dữ liệu. AccessControl chặn ghi issue/comment/sprint trong project archived.',
     'Project key không có trong ProjectUpdate nên API sửa không đổi key. issue_counter cấp số công việc tiếp theo.',
     'lock() lấy khóa ghi và refresh Entity từ database, tránh dùng bản project cached trước lúc có khóa.'],
    'POST /api/v1/workspaces/<id>/projects\n{"key":"SHOP","name":"Website bán hàng","description":"Đồ án"}\n\nPUT /api/v1/projects/<id>\n{"name":"Website bán hàng","description":"Đồ án","archived":true,"version":0}',
    [ref('work/ProjectController.java'),ref('work/ProjectService.java'),ref('work/ProjectRepository.java'),ref('work/Project.java'),ref('work/ApiModels.java','ProjectRequest','ProjectUpdate','ProjectView')],
    'Lưu trữ dự án có xóa issues không?',
    'Không. archived chỉ khóa các thao tác ghi nghiệp vụ; xóa project mới kích hoạt xóa dây chuyền.')

add(16,'tao-cong-viec','Tạo công việc và giao người',
    'Theo dõi cách tạo số SHOP-1, kiểm tra assignee/sprint và lưu issue mới.',
    'POST issues → khóa project → writableProject → kiểm tra assignee → xử lý parent/sprint → tăng issue_counter → lưu issue → thông báo.',
    ['Assignee phải là tài khoản active, thuộc workspace và không phải VIEWER. Assignee có thể NULL để chưa giao việc.',
     'Sprint phải thuộc cùng project; không thêm công việc mới vào sprint COMPLETED.',
     'Issue mới luôn có trạng thái TODO. Request tạo không nhận status; muốn BACKLOG dùng API move sau đó.',
     'Khóa project giúp hai yêu cầu tạo đồng thời không cấp cùng issue_number. UNIQUE(project_id,issue_number) bảo vệ thêm ở DB.',
     'position ban đầu bằng issueNumber * 1024. Mã hiển thị được ghép từ projectKey và issueNumber, không phải cột key riêng trong issues.'],
    'POST /api/v1/projects/<projectId>/issues\n{"title":"Viết API đăng nhập","description":"Kiểm tra email và mật khẩu","type":"TASK","priority":"HIGH","assigneeId":null,"sprintId":null,"parentId":null,"dueDate":"2026-12-15"}',
    [ref('work/IssueController.java','create'),ref('work/IssueService.java','create','assignee','sameSprint','sprint','assigned'),ref('work/ApiModels.java','IssueRequest','IssueView')],
    'Có thể gửi status=DONE trong IssueRequest để tạo việc hoàn thành ngay không?',
    'Không có field status trong DTO tạo; Service gán TODO. Cần gọi move theo quyền và điều kiện tương ứng.')

add(17,'tim-cong-viec','Đọc, lọc và phân trang công việc',
    'Hiểu cách Specification kết hợp điều kiện tìm kiếm và cách trả danh sách phân trang.',
    'GET issues → xác thực project → kiểm tra sprint/search → tạo Predicate → findAll(spec,pageable) → IssueView → PageResult.',
    ['Mọi truy vấn đều có điều kiện projectId; filter không được làm lộ công việc project khác.',
     'Các filter có giá trị được nối AND: status, priority, assigneeId, sprintId và title chứa search không phân biệt hoa thường.',
     'Search hiện tìm title, không phải toàn văn mô tả. Search quá 200 ký tự bị từ chối.',
     'Trang bắt đầu từ 0, size từ 1 đến 100; sắp xếp position, createdAt rồi id để ổn định.',
     'Trang Công việc của tôi trong Flutter tổng hợp theo assignee ở các project của workspace; không có endpoint /my-work riêng.'],
    'GET /api/v1/projects/<id>/issues?status=TODO&priority=HIGH&search=đăng&page=0&size=20\n\nGET /api/v1/issues/<issueId>\n\nPageResult: content, page, size, totalElements, totalPages.',
    [ref('work/IssueController.java','get','list'),ref('work/IssueService.java','get','list'),ref('work/ApiModels.java','PageResult','page'),ref('work/IssueRepository.java')],
    'priority=HIGH và status=TODO có trả cả việc HIGH đang DONE không?',
    'Không. Các điều kiện được nối AND; công việc phải đồng thời có priority HIGH và status TODO.')

add(18,'sua-cong-viec','Cập nhật công việc và xử lý xung đột',
    'Đọc cách kiểm tra version trước khi cập nhật và đồng bộ sprint xuống công việc con.',
    'PUT issue → tìm issue → khóa project → refresh issue → writableProject → version → kiểm tra liên kết → cập nhật → flush → sự kiện.',
    ['PUT sử dụng DTO đầy đủ. Các field nullable như assigneeId, sprintId, dueDate nhận NULL để xóa giá trị cũ.',
     'Version gửi lên phải trùng Entity hiện tại. Không tự ghi đè khi user đang sửa bản cũ.',
     'Không thay parentId qua IssueUpdate. Subtask không tự chọn sprint khác cha.',
     'Khi cha đổi sprint, Service đổi sprint của các con. Các thay đổi cùng transaction.',
     'Status không có trong IssueUpdate; chuyển trạng thái dùng move. Giao người khác có thể tạo notification cho người nhận mới.'],
    'PUT /api/v1/issues/<id>\n{"title":"Đăng nhập bằng email","description":null,"type":"TASK","priority":"HIGH","assigneeId":null,"sprintId":null,"dueDate":null,"version":<version-moi-nhat>}\n\n409: tải lại bản mới rồi xem xét áp dụng thay đổi.',
    [ref('work/IssueController.java','update'),ref('work/IssueService.java','update'),ref('work/ApiModels.java','IssueUpdate','version'),ref('work/BaseEntity.java')],
    'Vì sao phải refresh issue sau khi khóa project?',
    'Issue có thể đã nằm trong persistence context trước khi chờ khóa. refresh đọc lại dữ liệu mới để so version và cập nhật đúng bản hiện tại.')

add(19,'xoa-cong-viec','Xóa công việc và dữ liệu liên quan',
    'Hiểu xóa cứng, version và tác động của các khóa ngoại khi issue bị xóa.',
    'DELETE issue?version → tìm issue → khóa/refresh → quyền ghi → version → delete/flush → sự kiện issue.deleted.',
    ['Đây là xóa cứng, chưa có thùng rác hoặc khôi phục qua API.',
     'Xóa cha làm xóa các subtask do parent_id ON DELETE CASCADE. comments của các issue bị xóa cũng bị xóa.',
     'Notification tham chiếu issue dùng ON DELETE SET NULL: thông báo có thể còn nhưng không còn liên kết mở issue.',
     'Project issue_counter không giảm khi xóa issue; mã đã xóa không được tái sử dụng bằng việc giảm bộ đếm.'],
    'DELETE /api/v1/issues/<issueId>?version=<version-moi-nhat>\nAuthorization: Bearer <token>\n\nThành công: 204. Version cũ: 409.',
    [ref('work/IssueController.java','delete'),ref('work/IssueService.java','delete')],
    'Xóa SHOP-2 có làm SHOP-3 đổi tên thành SHOP-2 không?',
    'Không. issue_number của các công việc còn lại không đổi; số cấp mới lấy từ issue_counter của project.')

add(20,'kanban','Kanban và thứ tự kéo thả',
    'Hiểu beforeIssueId, cách chèn thẻ vào cột và đánh số lại vị trí.',
    'GET board nhóm theo status. POST move → khóa/refresh/quyền/version → kiểm tra parent → lấy cột đích → bỏ thẻ hiện tại → chèn → đánh position → flush.',
    ['beforeIssueId là ID thẻ đứng ngay sau thẻ cần di chuyển, không phải vị trí dạng số. NULL nghĩa là đưa xuống cuối.',
     'Anchor phải ở đúng project và cột đích, không phải chính issue đang di chuyển.',
     'Code đánh lại position của cột đích theo (index+1)*1024; cần tải lại board vì version của nhiều thẻ có thể thay đổi.',
     'Workflow linh hoạt: không bắt buộc đi tuần tự từng cột hoặc có một reviewer riêng. Riêng ràng buộc cha/con vẫn được kiểm tra.',
     'Board trả đủ 6 khóa trạng thái, kể cả cột rỗng. Board có thể lọc sprint.'],
    'POST /api/v1/issues/<id>/move\n{"status":"IN_PROGRESS","beforeIssueId":null,"version":<version-hien-tai>}\n\nGET /api/v1/projects/<id>/board',
    [ref('work/IssueController.java','board','move'),ref('work/IssueService.java','board','move'),ref('work/ApiModels.java','MoveRequest')],
    'Muốn thả thẻ A trước thẻ B trong cột TODO thì gửi gì?',
    'Gọi move cho A với status TODO, beforeIssueId bằng id của B và version hiện tại của A.')

add(21,'cong-viec-con','Công việc con và kế thừa sprint',
    'Hiểu cùng bảng issues được dùng cho cả cha và con, cùng các điều kiện giữ trạng thái nhất quán.',
    'Tạo issue có parentId → kiểm tra cha cùng project, không phải subtask, chưa DONE → kế thừa sprint. GET subtasks → findByParentId → sort position.',
    ['Chỉ một cấp subtask: công việc con không có con tiếp.',
     'Không thêm subtask dưới cha DONE; phải mở lại cha. Cha CANCELED chưa bị chặn bởi điều kiện DONE này.',
     'Không hoàn thành cha nếu bất kỳ con nào khác DONE, kể cả con CANCELED. Muốn hoàn thành cha, phải xử lý các con theo điều kiện hiện tại.',
     'Không chuyển con từ DONE sang trạng thái khác khi cha vẫn DONE; mở lại cha trước.',
     'Con hoàn thành không tự hoàn thành cha. parentId không đổi qua IssueUpdate; sprint của con theo cha.'],
    'POST /api/v1/projects/<projectId>/issues\n{"title":"Kiểm thử đăng nhập","type":"TASK","priority":"MEDIUM","parentId":"<id-cha>","sprintId":null}\n\nGET /api/v1/issues/<id-cha>/subtasks',
    [ref('work/IssueService.java','create','subtasks','update','move'),ref('work/IssueController.java','subtasks')],
    'Một con DONE và một con CANCELED thì cha có chuyển DONE được không?',
    'Không. existsByParentIdAndStatusNot(id,DONE) vẫn tìm thấy con CANCELED, nên Service trả 409.')

add(22,'quan-ly-sprint','Tạo, sửa, đọc và xóa sprint',
    'Đọc nghiệp vụ kế hoạch sprint trước khi bắt đầu một đợt làm việc.',
    'SprintController → kiểm tra manager + project chưa archived → kiểm tra ngày → SprintService → Repository → SprintView.',
    ['Sprint mới luôn PLANNED. startDate và endDate bắt buộc, endDate không được trước startDate.',
     'Đọc sprint cần thuộc workspace. Tạo/sửa/xóa cần manager và project writable.',
     'Sprint COMPLETED không sửa metadata. Chỉ PLANNED được xóa.',
     'Xóa sprint dự kiến gỡ sprintId của công việc, không xóa công việc và không chuyển status Kanban về BACKLOG.',
     'Sửa sprint cần version; xóa sprint hiện không nhận version qua endpoint.'],
    'POST /api/v1/projects/<id>/sprints\n{"name":"Sprint 1","goal":"Đăng nhập và hồ sơ","startDate":"2026-12-07","endDate":"2026-12-20"}\n\nGET /api/v1/projects/<id>/sprints\nDELETE /api/v1/sprints/<id> (chỉ PLANNED)',
    [ref('work/SprintController.java','create','list','get','update','delete'),ref('work/SprintService.java','create','list','get','update','delete','find','dates','manage'),ref('work/SprintRepository.java'),ref('work/Sprint.java'),ref('work/ApiModels.java','SprintRequest','SprintUpdate','SprintView')],
    'Xóa sprint PLANNED có làm mất toàn bộ công việc của sprint không?',
    'Không. Service gán sprintId=NULL cho các issue trước khi xóa sprint; trạng thái công việc giữ nguyên.')

add(23,'bat-dau-sprint','Bắt đầu sprint',
    'Hiểu cách giữ quy tắc chỉ một sprint ACTIVE trong mỗi project.',
    'POST start → tìm sprint → khóa project → manage → version → PLANNED và chưa có ACTIVE → ACTIVE + startedAt → flush.',
    ['Chỉ sprint PLANNED được bắt đầu. Không bắt đầu lại ACTIVE hoặc COMPLETED.',
     'Kiểm tra tồn tại ACTIVE được thực hiện dưới khóa project để tuần tự hóa các yêu cầu ghi liên quan.',
     'Code không bắt buộc ngày hôm nay bằng startDate và không tự bắt đầu theo lịch. Người dùng bấm Bắt đầu.',
     'Bắt đầu sprint không tự chuyển các issue sang IN_PROGRESS. Trạng thái sprint và issue là hai khái niệm khác nhau.'],
    'POST /api/v1/sprints/<id>/start\n{"version":<version-sprint>}\n\nNếu project đã có sprint ACTIVE khác: 409.',
    [ref('work/SprintController.java','start'),ref('work/SprintService.java','start','manage'),ref('work/SprintRepository.java')],
    'Sprint bắt đầu có đồng nghĩa mọi công việc đều đang thực hiện không?',
    'Không. Service đổi status của Sprint, không cập nhật status của Issue.')

add(24,'ket-thuc-sprint','Kết thúc sprint',
    'Hiểu kết thúc đợt làm việc không đồng nghĩa tự hoàn thành hay tự chuyển các công việc còn dở.',
    'POST complete → tìm sprint → khóa project → manage/version → yêu cầu ACTIVE → COMPLETED + completedAt → flush → sự kiện.',
    ['Chỉ ACTIVE được kết thúc. Không hoàn thành trực tiếp PLANNED.',
     'Không kiểm tra mọi issue phải DONE trước khi kết thúc. Các công việc còn dở vẫn giữ trạng thái và sprint liên kết.',
     'Muốn chuyển việc dở sang sprint khác, cập nhật issue cha bằng IssueUpdate. Các subtask theo sprint cha.',
     'COMPLETED không nhận việc mới và không sửa metadata, nhưng code không đóng băng mọi thao tác issue đã thuộc sprint đó.',
     'Không tự kết thúc theo endDate; đây là thao tác thủ công qua API.'],
    'POST /api/v1/sprints/<id>/complete\n{"version":<version-sprint>}\n\nSau đó GET board/statistics với sprintId để xem kết quả đợt làm việc.',
    [ref('work/SprintController.java','complete'),ref('work/SprintService.java','complete'),ref('work/IssueService.java','sprint')],
    'Kết thúc sprint với 3 việc TODO có tự chuyển chúng sang sprint sau không?',
    'Không. Hàm complete chỉ đổi dữ liệu Sprint. Việc chuyển issue là thao tác cập nhật riêng của người dùng.')

add(25,'binh-luan','Bình luận trong công việc',
    'Hiểu quyền đọc/viết/sửa bình luận và cách xác định người nhận thông báo.',
    'CommentController → access.issue → writableProject khi ghi → lưu hoặc kiểm tra tác giả/manager → NotificationService → CommentView.',
    ['VIEWER chỉ đọc. Tạo bình luận cần quyền ghi và project chưa archived.',
     'Chỉ tác giả hoặc OWNER/ADMIN sửa/xóa comment. MEMBER không được sửa comment người khác.',
     'Comment body bắt buộc, tối đa 10.000 ký tự theo validation, được strip khi lưu. Sửa/xóa dùng version.',
     'Tạo comment thông báo cho người tạo issue và assignee hiện tại nếu còn membership; Set loại bỏ người nhận trùng.',
     'NotificationService bỏ qua thông báo cho chính actor; không tự gửi hộp thư cho toàn bộ workspace.'],
    'POST /api/v1/issues/<issueId>/comments\n{"body":"API đã xong, nhờ bạn kiểm tra giúp."}\n\nPUT /api/v1/comments/<id>\n{"body":"Nội dung đã chỉnh","version":<version-comment>}\n\nDELETE /api/v1/comments/<id>?version=<version-comment>',
    [ref('work/CommentController.java'),ref('work/CommentService.java'),ref('work/IssueComment.java'),ref('work/IssueCommentRepository.java'),ref('work/ApiModels.java','CommentRequest','CommentUpdate','CommentView')],
    'Tác giả issue cũng là assignee thì mỗi comment gửi mấy notification cho người đó?',
    'Tối đa một vì recipients là Set; nếu chính người đó là actor thì NotificationService bỏ qua việc tự thông báo.')

add(26,'thong-bao','Hộp thư và đánh dấu đã đọc',
    'Phân biệt notification lưu bền trong DB với sự kiện realtime chỉ phục vụ cập nhật nhanh.',
    'notify → bỏ recipient NULL/self → lưu Notification → phát Notice. GET chỉ lấy userId từ JWT. PATCH read/read-all cập nhật của chính user.',
    ['Thông báo được lưu PostgreSQL nên tắt/mở app vẫn xem lại được; WebSocket chỉ là kênh phát nhanh.',
     'Mỗi API lấy actor từ JWT. read tìm notification rồi lọc đúng userId; không được đánh dấu hộ người khác.',
     'Danh sách có page/size và unreadOnly. unread-count trả count; read-all trả số dòng updated.',
     'markAllRead là bulk JPQL, tự tăng version và updatedAt. Sự kiện sau commit tránh báo dữ liệu đã rollback.',
     'Không có dịch vụ email/push hệ điều hành trong chức năng này.'],
    'GET /api/v1/notifications?unreadOnly=true&page=0&size=20\nGET /api/v1/notifications/unread-count\nPATCH /api/v1/notifications/<id>/read\nPATCH /api/v1/notifications/read-all',
    [ref('work/NotificationController.java'),ref('work/NotificationService.java'),ref('work/NotificationRepository.java'),ref('work/Notification.java'),ref('work/DomainEvents.java')],
    'Nếu WebSocket bị ngắt thì thông báo đã lưu có mất không?',
    'Không. Client có thể gọi GET notifications để lấy lại dữ liệu từ DB sau khi kết nối trở lại.')

add(27,'nhac-deadline','Nhắc hạn và công việc quá hạn',
    'Đọc scheduler chạy 08:00 và các điều kiện chống nhắc trùng trong một ngày.',
    'Scheduler → tính hôm nay theo múi giờ → tìm issue đến hạn/quá hạn chưa DONE/CANCELED, có assignee → bỏ project archived/user không hợp lệ → kiểm tra trùng → notify.',
    ['Cron 0 0 8 * * * chạy 08:00 mỗi ngày theo app.time-zone, mặc định Asia/Bangkok.',
     'Chỉ nhắc issue có assignee. Due date bằng hôm nay là ISSUE_DUE_TODAY; trước hôm nay là ISSUE_OVERDUE.',
     'Không nhắc việc DONE/CANCELED, project archived, user inactive hoặc đã rời workspace.',
     'Chống trùng theo user, issue, loại thông báo và mốc đầu ngày. Thiết kế hiện cho một backend instance.',
     'Backend phải chạy vào thời điểm scheduler hoạt động. Chưa có cơ chế bù lịch nếu máy tắt lúc 08:00.'],
    'Quan sát notifications trong DBeaver bằng SELECT notification_type, message, created_at FROM notifications ORDER BY created_at DESC;\nKhông đổi đồng hồ hệ thống để thử. Test ProjectManagementTests gọi remind() có kiểm soát.',
    [ref('work/DeadlineReminderService.java'),ref('work/IssueRepository.java'),ref('work/NotificationRepository.java','existsByUserIdAndIssueIdAndTypeAndCreatedAtAfter')],
    'Issue đến hạn hôm nay nhưng chưa giao ai có được nhắc không?',
    'Không. Truy vấn yêu cầu assigneeId khác NULL vì backend cần biết người nhận.')

add(28,'thong-ke','Thống kê tiến độ dự án',
    'Hiểu dashboard tính gì, mẫu số phần trăm là gì và subtask có được tính không.',
    'GET statistics → kiểm tra project/sprint → tải issue → khởi tạo bộ đếm → nhóm status/priority/assignee → tính overdue và phần trăm → Statistics DTO.',
    ['Thống kê bao gồm cả subtask, không chỉ issue cha.',
     'completionPercent = DONE / tổng số issue * 100, làm tròn hai chữ số; CANCELED vẫn trong mẫu số hiện tại.',
     'Overdue: dueDate trước hôm nay và trạng thái không DONE/CANCELED. Hôm nay chưa bị tính là quá hạn.',
     'Bộ đếm theo người chỉ chứa assignee khác NULL. Cột trạng thái/ưu tiên không có việc vẫn trả số 0.',
     'Múi giờ overdue trong hàm hiện dùng Asia/Bangkok trực tiếp; scheduler đọc app.time-zone. Nếu muốn đổi múi giờ, cần đồng bộ hai nơi.'],
    'GET /api/v1/projects/<id>/statistics\nGET /api/v1/projects/<id>/statistics?sprintId=<id>\n\nVí dụ 10 issue, 3 DONE, 2 CANCELED: completionPercent hiện là 30%, không phải 37,5%.',
    [ref('work/IssueController.java','statistics'),ref('work/IssueService.java','statistics'),ref('work/ApiModels.java','Statistics')],
    'Cha và 3 subtask đều tồn tại thì total tăng bao nhiêu?',
    'Bốn. Hàm không lọc parentId khi tính tổng.')

add(29,'websocket','WebSocket và cập nhật realtime',
    'Theo dõi vòng đời kết nối, phát sự kiện sau commit và giới hạn phạm vi người nhận.',
    'HTTP handshake /ws + Bearer → kiểm tra JWT/session → Connection → ConcurrentHashMap → nhận domain event sau commit → kiểm tra người nhận → gửi JSON.',
    ['Dùng raw WebSocket /ws, không phải STOMP/SockJS. Client hiện chỉ được gửi text ping; nội dung khác làm đóng kết nối.',
     'afterConnectionEstablished kiểm tra principal và phiên lần nữa. Bộ decorator bảo vệ gửi đồng thời, timeout 10 giây, buffer 512 KiB.',
     '@TransactionalEventListener mặc định phát sau commit. Rollback không phát sự kiện như một thay đổi đã thành công.',
     'Change gửi đến thành viên workspace; Notice chỉ đến user đích; Removed dùng danh sách người nhận chụp trước khi xóa.',
     'Mỗi send kiểm tra lại phiên. Heartbeat mỗi 30 giây giúp đóng kết nối hết hạn/thu hồi ngay cả lúc không có nghiệp vụ mới.',
     'connections chỉ ở bộ nhớ một instance. Sự kiện không phải kho lịch sử; client phải đồng bộ lại qua REST khi reconnect.'],
    'Kết nối: ws://localhost:8080/ws\nHeader: Authorization: Bearer <accessToken>\nClient gửi: ping\nServer trả: {"type":"pong"}\n\nKhi hết hạn token: client refresh rồi tạo kết nối mới.',
    [ref('work/WebSocketConfiguration.java'),ref('work/RealtimeGateway.java'),ref('work/DomainEvents.java')],
    'Vì sao không gửi sự kiện ngay trước khi database commit?',
    'Client có thể nhận dữ liệu chưa tồn tại hoặc dữ liệu sau đó rollback. Listener sau commit chỉ báo thay đổi đã được xác nhận.')

add(30,'dto-phan-trang-version','DTO, phân trang và version',
    'Hiểu các record Request/View và các helper dùng chung cho API quản lý dự án.',
    'JSON → Request DTO + validation → Service/Entity → View DTO → JSON; Pageable điều khiển truy vấn và PageResult mô tả kết quả.',
    ['Request mô tả dữ liệu được phép nhận, View mô tả dữ liệu được phép trả. Entity không thay thế hai vai trò đó.',
     'Long version có @NotNull để phân biệt thiếu version với giá trị 0 hợp lệ. expected phải trùng version Entity.',
     'page bắt đầu 0; size từ 1 đến 100. Không trả toàn bộ bản ghi chỉ vì client gửi size quá lớn.',
     'Các field UUID nullable là liên kết tùy chọn, không đồng nghĩa bỏ kiểm tra project hoặc quyền.',
     'Enum được nhận theo tên như TODO, HIGH, TASK. Các .of() chỉ chuyển dữ liệu sang DTO; không tự cấp quyền.'],
    'PageResult ví dụ: {"content":[],"page":0,"size":20,"totalElements":0,"totalPages":0}\n\nVersion: đọc Entity version 2 → gửi PUT version 2 → sau lưu đọc lại version mới; không tự đoán +1 ở client.',
    [ref('work/ApiModels.java'),ref('work/Types.java'),ref('work/BaseEntity.java')],
    'Vì sao dùng Long version thay vì long trong Request?',
    'Long có thể NULL, giúp @NotNull phát hiện client không gửi version; long mặc định 0 sẽ không phân biệt rõ trường hợp thiếu.')

add(31,'xu-ly-loi','Validation và phản hồi lỗi',
    'Phân biệt lỗi JSON, validation, quyền và xung đột; đọc cách ProblemDetail được tạo.',
    'Lỗi khi bind/validate hoặc Service ném exception → handler phù hợp → ProblemDetail + HTTP status → Flutter hiển thị.',
    ['400: dữ liệu/JSON/tham số không hợp lệ; 401: phiên/token sai; 403: thiếu quyền; 404: không có tài nguyên; 409: xung đột dữ liệu.',
     'ApiExceptionHandler xử lý ngoại lệ MVC; lỗi từ security filter có thể được Spring Security hoặc ActiveSessionFilter xử lý riêng.',
     'handleValidation đưa lỗi vào errors theo tên field, không trả rejectedValue chứa mật khẩu.',
     'Lỗi integrity và concurrency được chuyển thành thông báo khái quát; không trả raw SQL hoặc stack trace cho client.',
     'ControllerAdvice không thay thế transaction rollback. Handler chuyển lỗi thành HTTP sau khi luồng nghiệp vụ phát sinh lỗi.'],
    'POST /api/v1/projects/<id>/issues với title rỗng → 400 và errors.title.\nPUT với version cũ → 409.\nVIEWER ghi dữ liệu → 403.\nĐọc notification người khác → 404 theo cách che phạm vi của Service.',
    [ref('common/ApiExceptionHandler.java')],
    'Có phải mọi lỗi đều được bắt bởi ApiExceptionHandler không?',
    'Không. Security filter nằm trước MVC; lỗi xác thực có thể được xử lý tại filter hoặc entry point của Spring Security.')

add(32,'entity-database','Entity và cấu trúc database nghiệp vụ',
    'Ánh xạ các bảng còn lại, đọc khóa ngoại, version và các hành vi xóa dây chuyền.',
    'Migration tạo schema → Hibernate validate mapping → Entity/Repository thao tác dữ liệu trong transaction.',
    ['BaseEntity là @MappedSuperclass, không có bảng riêng; id/version/timestamps được đưa vào các Entity kế thừa.',
     'Các quan hệ chủ yếu lưu UUID trực tiếp, không có @ManyToOne tự nạp toàn bộ cây đối tượng. Service kiểm tra chéo project/workspace.',
     'Khóa ngoại bảo đảm ID tồn tại, nhưng không tự bảo đảm sprint và parent cùng project với issue; Service chịu trách nhiệm quy tắc này.',
     'ON DELETE CASCADE khác ON DELETE SET NULL. Xóa workspace kéo theo dữ liệu con; xóa sprint chỉ gỡ sprint_id ở DB, còn API còn kiểm tra chỉ PLANNED.',
     'User không kế thừa BaseEntity và không có @Version trong mã hiện tại. Không suy rằng mọi bảng đều dùng version giống nhau.'],
    'SELECT table_name FROM information_schema.tables WHERE table_schema=\'public\';\nSELECT project_id, issue_number, parent_id, sprint_id, version FROM issues;\n\nChỉ dùng SELECT để quan sát; SQL ghi trực tiếp không chạy validation, callbacks JPA hoặc realtime của Service.',
    [ref('work/BaseEntity.java'),ref('work/Workspace.java'),ref('work/WorkspaceMember.java'),ref('work/Project.java'),ref('work/Sprint.java'),ref('work/Issue.java'),ref('work/IssueComment.java'),ref('work/Notification.java'),ref('auth/AuthSession.java')],
    'FK sprint_id tồn tại có đủ bảo đảm sprint cùng project với issue không?',
    'Không. FK chỉ xác nhận ID tham chiếu tồn tại. sameSprint() trong IssueService mới kiểm tra projectId phù hợp.')

add(33,'khoi-dong-cau-hinh','Khởi động, cấu hình và migration',
    'Hiểu main(), thứ tự khởi động, nguồn cấu hình và cách chạy backend trên máy.',
    'main → SpringApplication.run → đọc cấu hình/bean → kết nối DB → Flyway migration → Hibernate validate → HTTP server và scheduler sẵn sàng.',
    ['@SpringBootApplication bật cấu hình Spring Boot và quét component trong package gốc; @EnableScheduling cho phép @Scheduled hoạt động.',
     'File .local/application-local.properties chứa cấu hình riêng của máy và được import tùy chọn. Không đưa mật khẩu/khóa thật vào tài liệu hoặc Git.',
     'Flyway theo dõi migration đã chạy. Không sửa migration đã áp dụng để đổi schema; thêm V4, V5... cho thay đổi tiếp theo.',
     'ddl-auto=validate không tự tạo/sửa bảng. open-in-view=false yêu cầu tải dữ liệu cần thiết trong phạm vi Service/transaction.',
     'scripts/build.ps1 mặc định dùng H2 test, có staging tránh đường dẫn có dấu; -Postgres chạy kiểm tra với DB PostgreSQL đã chỉ định.',
     'SystemController /system/info chỉ báo backend HTTP đang chạy, không phải kiểm tra chuyên sâu mọi phụ thuộc.'],
    'Từ thư mục ptpmud-backend:\n.\\scripts\\build.ps1\n.\\scripts\\start.ps1 -Port 8080\n\nGET http://localhost:8080/api/v1/system/info\nKhi đổi schema: tạo migration mới, kiểm tra trên DB thử nghiệm trước.',
    [ref('PtpmudBackendApplication.java'),ref('system/SystemController.java')],
    'Đổi @Column mà không tạo migration thì Hibernate có tự sửa DB không?',
    'Không với ddl-auto=validate. Nếu cấu trúc không phù hợp, ứng dụng có thể lỗi khởi động; cần migration tương ứng.')

add(34,'kiem-thu','Đọc kiểm thử backend',
    'Hiểu cấu trúc kiểm thử hiện tại để tự kiểm tra chức năng trước khi sửa code.',
    'Arrange dữ liệu → Act gọi API/method → Assert HTTP và DB → rollback hoặc dọn fixture thực sự tạo.',
    ['RegistrationTests/LoginTests kiểm tra validation, mật khẩu, JWT lỗi và user inactive; SessionLifecycleTests kiểm tra rotation/logout/password.',
     'ProjectManagementTests kiểm tra quyền, cách ly workspace, Kanban, subtask, sprint, thông báo, thống kê và xóa dây chuyền.',
     'RealtimeIntegrationTests sử dụng HTTP/WebSocket thật và kiểm tra cấp số issue đồng thời; không thể coi socket đã gửi là dữ liệu rollback.',
     '@Transactional trên test thông thường giúp rollback fixture; test HTTP server chạy thread khác phải tự dọn dữ liệu đã commit.',
     'Báo cáo hiện có 50 test đạt, không chứng minh không còn lỗi. Đây là dữ liệu kiểm thử đã có, tài liệu không chạy lại hay thay đổi DB.',
     'Không chạy test PostgreSQL trên database quan trọng nếu chưa hiểu fixture và cách dọn. H2 mặc định giúp thử cục bộ tách biệt.'],
    '.\\scripts\\build.ps1\n\nXem target/surefire-reports/TEST-*.xml để đọc tests, failures, errors, skipped.\nTrong IDE, đặt breakpoint ở Service rồi chạy test tương ứng để quan sát biến từng bước.',
    [],
    'Tại sao test HTTP/WebSocket thật không chỉ dựa vào @Transactional của test để dọn dữ liệu?',
    'Yêu cầu được xử lý ở transaction/thread của server, khác transaction của test; dữ liệu đã commit phải được dọn chủ động.')

# The lexical scanner preserves line offsets while ignoring braces inside Java strings/comments.
def clean_java(s):
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|//[^\n]*|/\*[\s\S]*?\*/',
                  lambda m: ''.join('\n' if c == '\n' else ' ' for c in m.group()), s)

def chunks(file, names):
    path = JAVA / file
    text = path.read_text(encoding='utf-8')
    lines = text.splitlines()
    if not names:
        return [(1, lines, file)]
    clean = clean_java(text)
    blocks = []
    for name in names:
        pattern = rf'^\s*(?:(?:public|private|protected|static|final|synchronized)\s+)*(?:[\w<>,?.\[\]]+\s+)+{re.escape(name)}\s*\('
        matches = list(re.finditer(pattern, clean, re.M))
        # record declarations are named after the record, rather than a method return type.
        if not matches:
            matches = list(re.finditer(rf'^\s*public\s+record\s+{re.escape(name)}(?:<[^>]+>)?\s*\(', clean, re.M))
        if not matches:
            raise ValueError(f'Cannot locate {file}:{name}')
        m = matches[0]
        start = text.count('\n', 0, m.start())
        while start < len(lines) and not lines[start].strip(): start += 1
        while start > 0 and lines[start-1].strip().startswith('@'):
            start -= 1
        # Include multiline @Query/@Modifying annotations immediately before declarations.
        back=start
        while back>0 and lines[back-1].strip(): back-=1
        if any(lines[k].strip().startswith('@') for k in range(back,start)):
            start=back
        # declarations ending with semicolon have no method body (repository methods).
        pos = m.end()-1; depth = 1
        while depth:
            pos += 1
            if clean[pos] == '(': depth += 1
            elif clean[pos] == ')': depth -= 1
        cursor = pos + 1
        while cursor < len(clean) and clean[cursor].isspace(): cursor += 1
        if cursor < len(clean) and clean[cursor] == ';':
            end = text.count('\n', 0, cursor)
        else:
            brace = clean.find('{', cursor)
            if brace < 0: raise ValueError(f'No body: {file}:{name}')
            depth = 1; pos = brace
            while depth:
                pos += 1
                if clean[pos] == '{': depth += 1
                elif clean[pos] == '}': depth -= 1
            end = text.count('\n', 0, pos)
        blocks.append((start+1, lines[start:end+1], file+' → '+name))
    return blocks

GLOSSARY = {
 'actor':'ID người gọi lấy từ JWT', 'userId':'ID tài khoản', 'workspaceId':'ID workspace',
 'projectId':'ID dự án', 'assigneeId':'ID người được giao việc', 'sprintId':'ID sprint',
 'parentId':'ID công việc cha', 'beforeIssueId':'ID thẻ mốc trong cột đích',
 'createdBy':'ID người tạo công việc', 'ownerId':'ID chủ workspace',
 'version':'phiên bản để phát hiện cập nhật cũ', 'position':'thứ tự thẻ Kanban',
 'issueNumber':'số công việc trong dự án', 'issueCounter':'bộ đếm số công việc của dự án',
 'description':'mô tả', 'title':'tiêu đề công việc', 'name':'tên đối tượng', 'goal':'mục tiêu sprint',
 'status':'trạng thái', 'priority':'mức ưu tiên', 'type':'loại công việc/thông báo theo ngữ cảnh',
 'dueDate':'hạn công việc', 'startDate':'ngày bắt đầu', 'endDate':'ngày kết thúc',
 'startedAt':'thời điểm bắt đầu thực tế', 'completedAt':'thời điểm kết thúc thực tế',
 'createdAt':'thời điểm tạo', 'updatedAt':'thời điểm cập nhật', 'expiresAt':'thời điểm hết hạn phiên',
 'revokedAt':'thời điểm thu hồi phiên, NULL nghĩa là chưa thu hồi',
 'refreshTokenHash':'SHA-256 hash của refresh token', 'body':'nội dung bình luận',
 'archived':'cờ lưu trữ dự án', 'email':'email tài khoản', 'displayName':'tên hiển thị',
 'role':'vai trò trong workspace', 'read':'cờ đã đọc thông báo', 'id':'khóa định danh UUID',
 'page':'chỉ số trang bắt đầu từ 0', 'size':'số dòng mỗi trang', 'search':'từ khóa tìm trong tiêu đề',
 'jwt':'JWT đã được xác thực', 'request':'DTO dữ liệu đầu vào', 'user':'Entity tài khoản',
 'session':'Entity phiên đăng nhập', 'p':'Entity project', 'i':'Entity issue', 's':'Entity sprint',
 'w':'Entity workspace', 'c':'Entity comment', 'n':'Entity notification',
 'target':'membership được thay đổi', 'next':'membership nhận quyền owner',
 'actorRole':'vai trò của người thực hiện', 'recipients':'tập người nhận sự kiện/thông báo',
 'now':'thời điểm hiện tại', 'today':'ngày hiện tại theo múi giờ sử dụng', 'since':'mốc đầu ngày chống nhắc trùng',
 'column':'danh sách thẻ của cột Kanban đích', 'index':'vị trí chèn thẻ', 'rows':'các Entity đọc từ DB',
 'sort':'thứ tự sắp xếp', 'expected':'version mà client đang giữ', 'entity':'Entity cần kiểm tra',
 'socket':'kết nối WebSocket', 'connection':'kết nối kèm danh tính và JWT',
 'connections':'bản đồ kết nối đang mở trong bộ nhớ instance', 'event':'sự kiện nghiệp vụ',
 'payload':'đối tượng sẽ được mã hóa thành JSON', 'total':'tổng số công việc',
 'completed':'số công việc DONE', 'canceled':'số công việc CANCELED', 'overdue':'số công việc quá hạn',
 'completionPercent':'tỷ lệ DONE trên tổng công việc', 'byStatus':'số lượng theo trạng thái',
 'byPriority':'số lượng theo ưu tiên', 'byAssignee':'số lượng theo người phụ trách',
 'content':'danh sách dữ liệu trang', 'totalElements':'tổng dòng phù hợp', 'totalPages':'tổng số trang',
 'active':'cờ tài khoản hoạt động', 'passwordHash':'BCrypt hash mật khẩu',
 'currentPassword':'mật khẩu hiện tại cần xác minh', 'newPassword':'mật khẩu mới cần băm',
 'refreshToken':'token ngẫu nhiên dùng xin access token mới', 'message':'nội dung thông báo',
 'projectKey':'mã dự án dùng ghép mã hiển thị issue', 'profiles':'bản đồ ID → hồ sơ người dùng',
 'oldAssignee':'người phụ trách trước khi sửa', 'replacement':'refresh token mới thay thế token cũ',
 'refresh':'refresh token gốc trả cho client', 'timeZone':'múi giờ cấu hình cho lịch nhắc hạn',
 'zone':'đối tượng ZoneId dùng xác định ngày', 'joinedAt':'thời điểm tham gia workspace'
}

UNEXPLAINED = []
def words(identifier):
    return GLOSSARY.get(identifier, identifier)

def expr(s):
    s=s.strip().rstrip(';,')
    if s in GLOSSARY: return words(s)
    if s == 'null': return 'NULL, tức không có liên kết/giá trị'
    if s in ('true','false'): return 'giá trị boolean '+s
    if s == 'Instant.now()': return 'thời điểm hiện tại'
    if s.startswith('request.'):
        field=re.match(r'request\.(\w+)\(\)',s)
        if field: return words(field[1])+' từ DTO'+ (' sau khi bỏ khoảng trắng đầu/cuối' if '.strip()' in s else '')
    if s.startswith('new '): return 'đối tượng mới kiểu '+s[4:].split('(')[0]
    if s.endswith('.toString()'): return 'chuỗi biểu diễn của '+expr(s[:-11])
    if 'UUID.randomUUID()' in s: return 'UUID ngẫu nhiên mới'
    if 'UserResponse.from(' in s: return 'DTO hồ sơ không chứa mật khẩu'
    if 'View.of(' in s: return 'View DTO tạo từ Entity'
    if 'findById' in s: return 'kết quả truy vấn Entity bằng khóa chính'
    if 'findBy' in s or 'findAll' in s: return 'kết quả truy vấn Repository theo các điều kiện trong tên phương thức'
    if 'existsBy' in s: return 'kết quả có/không của truy vấn kiểm tra điều kiện'
    if '.getId()' in s: return 'UUID của tài khoản '+s.split('.')[0]
    if '.getSubject()' in s: return 'claim sub, tức ID tài khoản trong JWT'
    if '.getClaimAsString("sid")' in s: return 'claim sid, tức ID phiên trong JWT'
    if 'hash(' in s: return 'SHA-256 hash của token, không phải token gốc'
    if 'passwordEncoder.encode' in s: return 'BCrypt hash của mật khẩu mới'
    if 'passwordEncoder.matches' in s: return 'kết quả so mật khẩu nhập với BCrypt hash đã lưu'
    if 'opaqueToken()' in s: return 'refresh token ngẫu nhiên mới'
    if re.match(r'\w+\.\w+$',s):
        a,b=s.split('.'); return words(b)+' của '+words(a)
    return s

SPECIAL = [
 ('@RestController', 'Đăng ký controller REST; giá trị trả về được chuyển thành JSON cho client.'),
 ('@Query', 'Khai báo JPQL ở các dòng tiếp theo; truy vấn dùng tên Entity và thuộc tính Java.'),
 ('@Param(', 'Gắn tham số Java với placeholder có tên trong JPQL, ví dụ :userId hoặc :now.'),
 ('@Transactional(readOnly = true)', 'Chạy phương thức trong transaction chỉ đọc; không phải cơ chế phân quyền.'),
 ('@TransactionalEventListener', 'Nhận sự kiện sau khi transaction commit theo phase mặc định; không phát thay đổi đã rollback.'),
 ('@Transactional', 'Đặt ranh giới transaction; lỗi runtime có thể rollback các thay đổi DB chưa commit.'),
 ('@Scheduled(cron', 'Đặt lịch 08:00 hằng ngày theo app.time-zone; scheduler cần backend đang chạy.'),
 ('@Scheduled(fixedDelay', 'Chạy heartbeat cách lần hoàn tất trước 30 giây; kiểm tra lại phiên khi gửi.'),
 ('@Lock(', 'Yêu cầu khóa ghi pessimistic trong transaction trước khi cập nhật dữ liệu cạnh tranh.'),
 ('@Version', 'Hibernate tự quản lý version cho optimistic locking khi cập nhật Entity thông thường.'),
 ('@Modifying', 'Đánh dấu JPQL UPDATE/DELETE; bulk update không chạy callback JPA từng Entity.'),
 ('@MappedSuperclass', 'Chia sẻ ánh xạ các field cho lớp con; không tạo bảng BaseEntity riêng.'),
 ('@PrePersist', 'Callback chạy khi persist Entity mới để gán các mốc thời gian.'),
 ('@PreUpdate', 'Callback trước cập nhật Entity thông thường; không tự chạy khi sửa bằng SQL trực tiếp.'),
 ('@GeneratedValue', 'Yêu cầu JPA sinh UUID cho bản ghi mới trước khi gửi INSERT.'),
 ('@Enumerated', 'Lưu tên enum dạng chuỗi, ví dụ TODO; không lưu thứ tự số của enum.'),
 ('@RestControllerAdvice', 'Đăng ký bộ chuyển ngoại lệ MVC thành phản hồi lỗi dùng chung.'),
 ('@ExceptionHandler', 'Chọn loại ngoại lệ mà phương thức handler tiếp theo sẽ xử lý.'),
 ('@ResponseStatus', 'Ấn định HTTP 201 khi tạo hoặc 204 khi xóa; chỉ áp dụng nếu xử lý thành công.'),
 ('@AuthenticationPrincipal', 'Nhận JWT do Spring Security xác thực; không tin actor ID do JSON tự khai.'),
 ('@PathVariable', 'Đọc ID từ đường dẫn URL và chuyển sang UUID trước khi vào Service.'),
 ('@RequestParam', 'Đọc query parameter; giá trị default/required trong annotation quyết định khi thiếu tham số.'),
 ('@Valid', 'Kích hoạt Bean Validation cho DTO trước khi gọi nghiệp vụ.'),
 ('@RequestMapping', 'Khai báo tiền tố URL cho controller; ghép với mapping trên từng phương thức.'),
 ('@PostMapping', 'Nhận HTTP POST tại đường dẫn này; thường tạo dữ liệu hoặc thực hiện một hành động.'),
 ('@PutMapping', 'Nhận HTTP PUT để cập nhật tài nguyên được chỉ định.'),
 ('@GetMapping', 'Nhận HTTP GET để đọc dữ liệu, không phải thao tác ghi.'),
 ('@DeleteMapping', 'Nhận HTTP DELETE; quyền và điều kiện xóa vẫn do Service kiểm tra.'),
 ('@PatchMapping', 'Nhận HTTP PATCH để cập nhật một phần trạng thái, như đánh dấu đã đọc.'),
 ('@RequestBody', 'Chuyển JSON body thành DTO. Các field của DTO giới hạn dữ liệu API nhận.'),
 ('@NotBlank', 'Không chấp nhận NULL, chuỗi rỗng hoặc toàn khoảng trắng; các annotation cùng dòng bổ sung giới hạn.'),
 ('@NotNull', 'Bắt buộc có giá trị; PositiveOrZero nếu đi kèm cho phép 0 nhưng không chấp nhận số âm.'),
 ('@Size', 'Giới hạn độ dài chuỗi theo validation; không tự giới hạn số byte UTF-8 của mật khẩu.'),
 ('@Pattern', 'Kiểm tra định dạng mã dự án: chữ hoa đầu tiên, 2–10 ký tự chữ hoa/số.'),
 ('@Column', 'Ánh xạ cột và thuộc tính nullable/length/updatable; bảng thật do migration tạo.'),
 ('@Table', 'Chọn bảng PostgreSQL tương ứng với Entity này.'),
 ('@Entity', 'Đánh dấu lớp là Entity để Hibernate quản lý trạng thái và ánh xạ DB.'),
 ('@Id', 'Đánh dấu khóa chính. AuthSession tự gán UUID trong Service; các Entity BaseEntity dùng GeneratedValue.'),
 ('@Override', 'Phương thức ghi đè hành vi của lớp/interface cha hoặc record.'),
 ('@Service', 'Đăng ký lớp nghiệp vụ làm Spring bean để được truyền qua constructor.'),
 ('@Component', 'Đăng ký gateway làm Spring bean, dùng chung trong cấu hình WebSocket.'),
 ('@Configuration', 'Khai báo lớp cấu hình Spring.'),
 ('@EnableWebSocket', 'Bật cơ chế đăng ký WebSocket handler của Spring.'),
 ('@EnableScheduling', 'Cho phép Spring thực thi các phương thức @Scheduled.'),
 ('@SpringBootApplication', 'Bật cấu hình Boot và quét component từ package gốc của ứng dụng.'),
 ('@Value', 'Đọc giá trị cấu hình, có giá trị mặc định nếu không được cung cấp.'),
 ('ApiModels.version(', 'So version client gửi với Entity hiện tại; khác nhau trả 409 thay vì ghi đè bản mới.'),
 ('entityManager.refresh(', 'Đọc lại Entity từ DB sau khi đã có khóa để tránh dữ liệu cached trước lúc chờ khóa.'),
 ('access.writableProject(', 'Xác nhận membership, quyền ghi và project chưa archived; thiếu quyền/lưu trữ làm yêu cầu thất bại.'),
 ('access.manager(', 'Chỉ chấp nhận OWNER hoặc ADMIN của workspace.'),
 ('access.writer(', 'Từ chối VIEWER; các contributor khác có quyền ghi theo workspace.'),
 ('access.member(', 'Yêu cầu membership đúng user/workspace; không có membership trả 403.'),
 ('access.issue(', 'Tìm issue rồi kiểm tra quyền đọc project/workspace chứa issue.'),
 ('access.project(', 'Tìm project và yêu cầu actor là thành viên workspace chứa project.'),
 ('projects.lock(', 'Lấy project với khóa ghi để tuần tự hóa thao tác cạnh tranh; lock helper refresh bản project mới.'),
 ('workspaces.lockById(', 'Truy vấn workspace với khóa ghi; khóa được giữ trong transaction.'),
 ('sessions.lockByHash(', 'Băm token và khóa phiên có hash tương ứng; không tìm thấy thì từ chối refresh.'),
 ('issues.unassignFromWorkspace(', 'Bulk UPDATE gỡ người phụ trách trong toàn workspace và tăng version/updatedAt.'),
 ('notices.change(', 'Đăng sự kiện thay đổi; gateway xử lý sau commit để các client tải lại dữ liệu.'),
 ('notices.workspaceDeleted(', 'Đăng sự kiện xóa workspace kèm người nhận đã chụp trước khi dữ liệu bị xóa.'),
 ('notices.notify(', 'Tạo thông báo bền trong DB cho user đích, bỏ qua NULL hoặc chính actor.'),
 ('events.publishEvent(', 'Đăng domain event trong transaction; listener giao dịch chỉ phát tới socket sau commit.'),
 ('saveAndFlush(', 'Lưu Entity rồi thực thi SQL đang chờ; flush chưa phải commit transaction.'),
 ('.flush()', 'Đồng bộ các Entity đang được quản lý xuống SQL, phát hiện lỗi ràng buộc/version trước commit.'),
 ('sessions.revokeAll(', 'Đánh revokedAt cho mọi phiên chưa bị thu hồi của user để các token cũ bị từ chối.'),
 ('sessions.revoke(', 'Đánh revokedAt cho đúng sessionId/userId; không xóa phiên của mọi thiết bị.'),
 ('findByParentId', 'Tìm công việc con bằng parent_id; cùng bảng issues với công việc cha.'),
 ('existsByParentIdAndStatusNot', 'Kiểm tra còn con nào chưa DONE; nếu có thì không được hoàn thành cha.'),
 ('sprints.existsByProjectIdAndStatus', 'Kiểm tra project đã có sprint ACTIVE hay chưa, trước khi bắt đầu sprint khác.'),
 ('sameSprint(', 'Tìm sprint và kiểm tra sprint thuộc đúng project; không chỉ kiểm tra ID có tồn tại.'),
 ('assignee(p,', 'Kiểm tra người được giao active, thuộc workspace và không có role VIEWER; NULL nghĩa là chưa giao.'),
 ('sprint(p,', 'Kiểm tra sprint cùng project và không thêm mới vào sprint đã COMPLETED.'),
 ('assigned(p,', 'Tạo thông báo giao việc cho assignee nếu người nhận khác actor.'),
 ('validateRole(', 'Ngăn gán OWNER trực tiếp và ngăn ADMIN bổ nhiệm ADMIN.'),
 ('owner(w,', 'Yêu cầu actor đúng workspaces.owner_id; manager thông thường chưa đủ quyền.'),
 ('manage(p,', 'Yêu cầu project writable và actor có quyền manager trong workspace.'),
 ('dates(', 'Kiểm tra endDate không trước startDate; DTO đã yêu cầu cả hai ngày có giá trị.'),
 ('registry.addHandler', 'Đăng ký gateway tại /ws; đây là raw WebSocket, không phải STOMP endpoint.'),
 ('sessions.active(', 'Kiểm tra token chưa hết hạn, user active và phiên chưa thu hồi/hết hạn trong DB.'),
 ('ConcurrentWebSocketSessionDecorator', 'Bọc socket để gửi an toàn khi có nhiều luồng, với giới hạn timeout và buffer.'),
 ('connections.put(', 'Ghi kết nối vào bộ nhớ của instance, khóa là ID socket.'),
 ('connections.remove(', 'Loại kết nối đã đóng/lỗi/hết phiên khỏi bộ nhớ gateway.'),
 ('socket.close(', 'Đóng WebSocket với mã lý do; không có thao tác sửa quyền hoặc xóa tài khoản.'),
 ('setTextMessageSizeLimit', 'Giới hạn kích thước text nhận từ client là 1024 byte theo API socket.'),
 ('json.writeValueAsString', 'Chuyển payload thành JSON rồi gửi TextMessage qua socket.'),
 ('SecurityContextHolder.clearContext', 'Xóa danh tính của request hiện tại vì phiên không còn hợp lệ.'),
 ('chain.doFilter(', 'Chuyển request đến filter/controller tiếp theo sau khi vượt các kiểm tra hiện tại.'),
 ('response.setStatus(401)', 'Trả HTTP 401: yêu cầu không còn phiên hợp lệ.'),
 ('response.setHeader', 'Khai báo cơ chế Bearer cho phản hồi lỗi xác thực.'),
 ('response.setContentType', 'Đặt kiểu phản hồi application/problem+json để client đọc thông báo lỗi.'),
 ('response.getWriter()', 'Ghi nội dung lỗi trực tiếp tại filter; không đi qua ControllerAdvice.'),
 ('getAuthentication()', 'Lấy danh tính mà Spring Security đã thiết lập sau khi kiểm tra JWT.'),
 ('SecurityContextHolder.getContext()', 'Truy cập ngữ cảnh xác thực gắn với request đang xử lý.'),
 ('ProblemDetail.forStatusAndDetail', 'Tạo cấu trúc lỗi với status và mô tả, không đưa stack trace/SQL thô cho client.'),
 ('problem.setProperty("errors"', 'Đưa bản đồ lỗi theo tên field vào JSON, giúp Flutter đặt lỗi cạnh ô nhập.'),
 ('getFieldErrors()', 'Lấy danh sách trường DTO vi phạm các annotation validation.'),
 ('putIfAbsent(error.getField()', 'Giữ thông báo đầu tiên cho mỗi field; không đưa rejectedValue chứa dữ liệu nhạy cảm.'),
 ('SpringApplication.run(', 'Khởi động Spring container, cấu hình DB, web server và các bean.'),
 ('request.currentPassword().getBytes', 'Kiểm tra giới hạn byte của mật khẩu cũ trước khi thực hiện BCrypt.'),
 ('request.newPassword().getBytes', 'Kiểm tra giới hạn 72 byte UTF-8 của mật khẩu mới.'),
 ('!passwordEncoder.matches', 'Từ chối nếu mật khẩu hiện tại không khớp hash đang lưu.'),
 ('throw invalidCredentials()', 'Dừng xử lý bằng lỗi HTTP 401, không tiết lộ chi tiết mật khẩu.'),
 ('throw unauthorized()', 'Từ chối refresh với HTTP 401 khi phiên/token không còn hợp lệ.'),
 ('passwordEncoder.encode', 'Băm mật khẩu mới bằng BCrypt trước khi ghi vào User.'),
 ('users.existsByIdAndActiveTrue', 'Kiểm tra tài khoản vẫn tồn tại và active; không chỉ tin danh tính trong token.'),
 ('userRepository', 'Thao tác Repository tài khoản; ý nghĩa truy vấn cụ thể theo tên phương thức trong code.'),
 ('ApiModels.page(', 'Kiểm tra page/size và tạo Pageable, kết hợp thứ tự sắp xếp cho truy vấn.'),
 ('PageResult.of(', 'Chuyển Page của Spring thành cấu trúc JSON phân trang riêng của ứng dụng.'),
 ('Sort.by(', 'Chỉ định thứ tự sắp xếp; kết hợp createdAt/id để kết quả phân trang ổn định.'),
 ('PageRequest.of(', 'Tạo yêu cầu phân trang sau khi đã xác nhận page >= 0 và size 1–100.'),
 ('cb.equal(', 'Thêm điều kiện bằng vào truy vấn Criteria; chỉ đọc issue thuộc project/field đã chỉ định.'),
 ('cb.like(', 'Tìm tiêu đề chứa từ khóa với LIKE; đây không phải tìm toàn văn mô tả.'),
 ('cb.lower(', 'Chuyển tiêu đề về chữ thường để so khớp từ khóa không phân biệt hoa thường.'),
 ('return cb.and(', 'Ghép tất cả Predicate bằng AND; một issue phải đáp ứng mọi filter đã truyền.'),
 ('existsByUserIdAndIssueIdAndTypeAndCreatedAtAfter', 'Kiểm tra thông báo cùng người/issue/loại đã được tạo sau mốc đầu ngày để chống nhắc trùng.'),
 ('findByDueDateLessThanEqualAndStatusNotInAndAssigneeIdIsNotNull', 'Chọn công việc đến hạn/quá hạn, loại trạng thái đã đóng và yêu cầu có người nhận.'),
 ('Collectors.groupingBy', 'Nhóm công việc theo assigneeId rồi đếm; không đưa assignee NULL vào bản đồ này.'),
 ('Collectors.toMap', 'Tạo bản đồ UUID người dùng → hồ sơ để ghép membership mà không truy vấn từng người.'),
 ('Math.round(done * 10000.0', 'Tính DONE/tổng issue theo phần trăm, làm tròn hai chữ số; tổng có bao gồm CANCELED và subtask.'),
 ('ZoneId.of("Asia/Bangkok")', 'Tính ngày theo múi giờ Asia/Bangkok; hàm statistics đang dùng giá trị trực tiếp này.'),
 ('today.atStartOfDay', 'Xác định đầu ngày theo múi giờ để tìm notification đã nhắc trong ngày.'),
 ('Duration.ofDays(30)', 'Thiết lập hạn phiên sau 30 ngày từ lúc đăng nhập, không tự kéo dài khi refresh.'),
 ('random.nextBytes', 'Điền dữ liệu ngẫu nhiên bảo mật vào mảng 32 byte để tạo refresh token khó đoán.'),
 ('Base64.getUrlEncoder', 'Biểu diễn các byte thành chuỗi URL-safe, bỏ padding; Base64 không phải mã hóa bảo mật.'),
 ('MessageDigest.getInstance("SHA-256")', 'Tạo bộ băm SHA-256 để database không lưu refresh token gốc.'),
 ('HexFormat.of()', 'Biểu diễn hash thành chuỗi hexadecimal để lưu vào cột refresh_token_hash.'),
 ('token.getBytes(StandardCharsets.UTF_8)', 'Chuyển chuỗi refresh token thành các byte UTF-8 trước khi băm.'),
 ('new IllegalStateException(exception)', 'Chuyển lỗi thuật toán băm không sẵn có thành lỗi runtime, không trả token giả.'),
]

def explain(line, label):
    s=line.strip()
    if not s: return ''
    if s.startswith('package '): return 'Khai báo package '+s[8:].rstrip(';')+' để tổ chức mã nguồn.'
    if s.startswith('import static '): return 'Cho phép dùng trực tiếp các kiểu/phương thức static từ '+s[14:].rstrip(';')+'.'
    if s.startswith('import '): return 'Đưa '+s[7:].rstrip(';')+' vào phạm vi sử dụng; không thực thi nghiệp vụ.'
    if s.startswith('//'): return 'Chú thích của tác giả: '+s[2:].strip()
    if s == 'lock(id);': return 'Khóa workspace bằng ID trong transaction trước khi sửa membership hoặc quyền.'
    if s == 'editable(c, p, actor);': return 'Yêu cầu actor là tác giả comment hoặc manager của workspace; MEMBER khác không được sửa/xóa.'
    if s == 'member(p.workspaceId, userId);': return 'Kiểm tra user có membership trong workspace chứa project trước khi cho đọc.'
    if s == 'writer(p.workspaceId, userId);': return 'Kiểm tra quyền ghi theo workspace, từ chối role VIEWER.'
    if s == 'project(i.projectId, userId);': return 'Kiểm tra user được đọc project chứa issue; ID issue không tự cấp quyền.'
    if s.startswith('p.projectKey + "-" + i.issueNumber'): return 'Ghép mã dự án và số công việc để tạo mã hiển thị, ví dụ SHOP-12.'
    if s.startswith('tokens.logout('): return 'Gọi thu hồi đúng phiên hiện tại; các dòng tiếp theo truyền sid và userId đọc từ JWT.'
    if s.startswith('Map.of('): return 'Tạo Map làm payload JSON hoặc phản hồi; các đối số theo cặp khóa rồi giá trị.'
    if s.startswith('error('): return 'Tạo ResponseStatusException; các dòng tiếp theo chỉ định mã HTTP và lý do.'
    if s == '(unread': return 'Mở toán tử điều kiện chọn truy vấn: unread=true chỉ lấy thông báo chưa đọc.'
    if s.startswith('? notifications.'): return 'Nhánh unread=true: chỉ lấy thông báo của user có read=false và áp dụng phân trang.'
    if s.startswith(': notifications.'): return 'Nhánh unread=false: lấy mọi thông báo của user, vẫn áp dụng phân trang.'
    if s.startswith('? " is overdue.'): return 'Nếu dueDate trước hôm nay, nối thông báo rằng công việc đã quá hạn.'
    if s.startswith(': " is due today.'): return 'Nếu hạn bằng hôm nay, nối thông báo đến hạn trong ngày.'
    if s.startswith('+ (issue.dueDate.isBefore(today)'): return 'Chọn câu nhắc theo điều kiện hạn trước hôm nay hay đúng hôm nay.'
    if s == '+ issue.issueNumber': return 'Nối số công việc vào mã dự án để người nhận nhận biết issue được nhắc.'
    if s == 'i.dueDate != null': return 'Chỉ xét công việc có hạn; hạn NULL không được tính quá hạn.'
    if s.endswith('.class,') or s.endswith('.class'): return 'Loại ngoại lệ trong danh sách handler; khi MVC ném loại này, phương thức handler tương ứng xử lý.'
    if s == '})': return 'Kết thúc danh sách cấu hình annotation hoặc lời gọi bao ngoài.'
    if re.match(r'^final\s+\w+\s+\w+;',s):
        parts=s.rstrip(';').split();return 'Dependency '+parts[2]+' kiểu '+parts[1]+', được truyền qua constructor; final không cho đổi tham chiếu sau khởi tạo.'
    if re.match(r'^[A-Z]\w*\($',s): return 'Bắt đầu constructor của '+s[:-1]+'; Spring truyền các dependency ở những dòng tiếp theo.'
    if re.match(r'^(?:public |protected )?void \w+\([^)]*\)$',s): return 'Khai báo phương thức xử lý sự kiện socket; phần throws và thân phương thức nằm ở các dòng tiếp theo.'
    if re.match(r'^\w+\s+\w+\)\s*\{$',s) or (s.endswith(') {') and ',' in s and not s.startswith('if')):
        return 'Tham số cuối của constructor/phương thức; dấu { bắt đầu thân xử lý.'
    if re.match(r'^(List|Page|Optional)<.*>\s+\w+\(',s):
        return 'Khai báo truy vấn Repository trả '+s.split(' ',1)[0]+'. findBy lọc theo field, And kết hợp điều kiện, OrderBy đặt thứ tự; Optional có thể rỗng.'
    if re.match(r'^\w+\.find\w*\($',s): return 'Gọi Repository để truy vấn; các dòng kế tiếp truyền điều kiện và Pageable/Specification nếu có.'
    if s.startswith('double completionPercent'): return 'Trường số thực biểu diễn phần trăm hoàn thành, không phải phần trăm do client gửi lên.'
    if s.startswith('Map<UUID, Long> byAssignee'): return 'Trường DTO ánh xạ ID người phụ trách đến số công việc; bỏ assignee NULL khi tính.'
    if s.startswith('List<T> content,'): return 'Các field của PageResult generic: danh sách phần tử T, chỉ số trang, kích thước, tổng dòng và tổng trang.'
    if 'java.time.LocalDate date, java.util.Collection<IssueStatus> statuses' in s: return 'Tham số truy vấn nhắc hạn: ngày tối đa và nhóm trạng thái cần loại, đồng thời yêu cầu assignee không NULL.'
    if s.startswith('HttpServletRequest request,'): return 'Ba tham số của filter: request vào, response ra và chuỗi xử lý tiếp theo.'
    if s.startswith('EntityManager entityManager)'): return 'Dependency quản lý persistence context, dùng refresh Entity sau khi có khóa.'
    if s.startswith('p.id, request.status()'): return 'Truyền project đích và status đích để lấy đúng danh sách thẻ cần sắp xếp.'
    if s.startswith('projectId, actor(jwt), status,'): return 'Chuyển ID project, actor đã xác thực, toàn bộ filter và page/size sang Service; không bỏ điều kiện project.'
    if s.startswith('sessionId, userId, Instant.now()'): return 'Truyền ID phiên, ID tài khoản và thời điểm hiện tại để xác nhận phiên thuộc user và chưa hết hạn.'
    if s.startswith('issue.assigneeId, issue.id, type, since'): return 'Chống nhắc trùng theo người nhận, issue, loại nhắc và mốc đầu ngày.'
    if re.match(r'^[cn]\.id,',s): return 'Truyền các field Entity vào View DTO theo đúng thứ tự khai báo; không tự truy vấn hay thay đổi quyền.'
    if s in ('}', '};', '});', ');', ')', '))', '))):'): return 'Kết thúc khối hoặc lời gọi đang mở; đối chiếu phần thụt đầu dòng để biết phạm vi.'
    for needle, explanation in SPECIAL:
        if needle in s: return explanation
    if s == 'return;': return 'Dừng phương thức tại đây; không chạy các lệnh tiếp theo.'
    if s == 'return false;': return 'Báo kiểm tra thất bại; không cho thao tác tiếp tục với dữ liệu/phiên này.'
    if s == 'return true;': return 'Báo điều kiện kiểm tra đã thỏa mãn.'
    if s.startswith('return '): return 'Trả '+expr(s[7:])+ ' cho nơi gọi phương thức.'
    if s.startswith('throw error(') or s.startswith('throw new ResponseStatusException'): return 'Dừng nghiệp vụ bằng lỗi HTTP; status và thông báo ở dòng này hoặc các dòng tiếp theo.'
    if 'HttpStatus.' in s:
        code=re.search(r'HttpStatus\.(\w+)',s)
        meaning={'BAD_REQUEST':'400, đầu vào không hợp lệ','FORBIDDEN':'403, thiếu quyền','NOT_FOUND':'404, không tìm thấy','CONFLICT':'409, dữ liệu/trạng thái xung đột','UNAUTHORIZED':'401, chưa xác thực hợp lệ'}
        return 'Chọn trạng thái '+meaning.get(code[1],code[1])+'. Chuỗi cùng lời gọi là thông báo giải thích lỗi.'
    if s.startswith('"') or s.startswith('+ "'):
        if any(x in s for x in ('select ','update ',' where ',' i.',' p.',' s.',' n.')): return 'Phần JPQL của truy vấn: '+s.strip('";+ ')+'; JPQL dùng tên Entity/field Java, không phải tên cột SQL.'
        return 'Chuỗi thông báo hoặc giá trị cố định trong lời gọi đang mở: '+s.rstrip(');,')+'.'
    if s.startswith('try'): return 'Bắt đầu khối có thể phát sinh lỗi; catch bên dưới quyết định từ chối hoặc dọn tài nguyên.'
    if 'catch (' in s: return 'Bắt loại ngoại lệ được ghi trong ngoặc; xử lý tại đây thay vì để luồng thành công tiếp tục.'
    if s == 'else': return 'Nhánh chạy khi điều kiện if ngay trước không thỏa mãn.'
    if s.startswith('if (') or s.startswith('&& ') or s.startswith('|| '):
        return 'Điều kiện nghiệp vụ: '+s.rstrip('{')+'. && là cùng đúng, || là ít nhất một đúng, ! là phủ định; nhánh bên dưới xử lý kết quả.'
    if s.startswith('for ('): return 'Lặp qua các phần tử/giá trị trong biểu thức: '+s[4:].rstrip('{')+'.'
    if 'forEach(' in s: return 'Thực hiện hành động trong lambda cho từng phần tử; -> ngăn tham số và phần xử lý.'
    if '.filter(' in s: return 'Chỉ giữ các phần tử thỏa điều kiện lambda; nếu dùng Optional thì kết quả rỗng khi điều kiện sai.'
    if '.map(' in s or '.map(' == s: return 'Chuyển mỗi kết quả thành dạng mới (thường Entity → View DTO), không tự ghi vào database.'
    if '.orElseThrow(' in s: return 'Không có kết quả thì ném lỗi theo supplier; không tiếp tục dùng Entity không tồn tại.'
    if '.isPresent()' in s: return 'Kiểm tra Optional có giá trị; dùng để phát hiện quan hệ đã tồn tại trước khi thêm mới.'
    if '.toList()' in s: return 'Thu kết quả Stream thành List để trả API hoặc xử lý tiếp.'
    if '.stream()' in s: return 'Bắt đầu pipeline xử lý tập hợp trong Java; bản thân Stream không phải một truy vấn SQL mới.'
    if '.sorted(' in s: return 'Sắp xếp tập kết quả theo biểu thức comparator, ví dụ position của subtask.'
    if '.count()' in s: return 'Đếm các phần tử còn lại sau khi đã áp dụng filter.'
    if '.collect(' in s: return 'Gom pipeline Stream thành cấu trúc kết quả như Map hoặc danh sách.'
    if '.merge(' in s: return 'Tăng bộ đếm theo khóa; nếu chưa có khóa thì dùng giá trị ban đầu.'
    if '.put(' in s: return 'Gán giá trị cho một khóa trong Map; dùng khởi tạo cột/bộ đếm hoặc đăng ký dữ liệu.'
    if '.add(' in s: return 'Thêm phần tử vào List/Set; Set tự loại phần tử trùng.'
    if 'column.removeIf' in s: return 'Bỏ issue đang kéo khỏi cột đích trước khi chèn lại để không tạo bản sao.'
    if 'column.get(n).id.equals' in s: return 'Tìm vị trí của beforeIssueId trong đúng danh sách cột đích.'
    if '.delete(' in s: return 'Đánh dấu Entity để xóa; khi flush, SQL DELETE và các khóa ngoại liên quan được thực thi.'
    if s.startswith('send('): return 'Gửi sự kiện JSON tới kết nối đã chọn; send() kiểm tra lại phiên trước khi gửi.'
    if s.startswith('String refresh = opaqueToken'): return 'Tạo refresh token gốc ngẫu nhiên, chỉ trả cho client, không lưu nguyên văn vào DB.'
    if s.startswith('public record ') or s.startswith('private record '): return 'Khai báo record chứa dữ liệu; Java sinh accessor, constructor và các phương thức giá trị.'
    if re.match(r'(public |private )?(final )?(class|interface|enum) ',s) or ' class ' in s: return 'Khai báo kiểu '+s.rstrip('{').strip()+'. extends là kế thừa; implements là thực hiện hợp đồng interface.'
    if re.search(r'\b\w+\s*\([^;]*\)\s*(?:throws [^{]+)?\{',s): return 'Bắt đầu phương thức/constructor '+label.split(' → ')[-1]+'. Tham số là dữ liệu nơi gọi phải cung cấp; kiểu trước tên là kết quả trả về.'
    if s.endswith('(') and re.match(r'(public |private |protected |static )?\w+[\w<>?, ]*\s+\w+\($',s): return 'Bắt đầu khai báo phương thức/constructor; các dòng tiếp theo liệt kê tham số hoặc nội dung lời gọi.'
    if '=' in s and not any(x in s for x in ('==','!=','>=','<=','=>')):
        left,right=s.split('=',1)
        dest=left.strip().split()[-1]
        return 'Gán '+expr(right)+' vào '+expr(dest)+'. Phép gán Entity trong transaction được Hibernate theo dõi khi flush.'
    if s in ('break;', 'continue;'): return 'Thoát vòng lặp hiện tại.' if s=='break;' else 'Bỏ phần còn lại của lần lặp này, chuyển sang phần tử tiếp theo.'
    m=re.match(r'(?:private |protected |public |final |static )*(UUID|String|long|Long|int|boolean|Instant|LocalDate|Role|Priority|IssueType|IssueStatus|SprintStatus)\s+(\w+)[,;)]*',s)
    if m: return 'Khai báo '+words(m[2])+' với kiểu '+m[1]+'. Dấu phẩy tiếp tục danh sách field/tham số; dấu ; kết thúc khai báo.'
    if s.rstrip(',') in ('OWNER','ADMIN','MEMBER','VIEWER','BACKLOG','TODO','IN_PROGRESS','IN_REVIEW','DONE','CANCELED','LOW','MEDIUM','HIGH','URGENT','TASK','BUG','STORY','PLANNED','ACTIVE','COMPLETED'):
        return 'Giá trị enum '+s.rstrip(',')+'; API/DB dùng đúng tên này, giao diện có thể dịch sang tiếng Việt.'
    if re.match(r'(?:List|Map|Page|Optional|Set|Pageable|Sort|UserRepository|\w+Repository|AccessControl|NotificationService|JsonMapper|RealtimeGateway|SessionAuthenticationService|EntityManager|\w+Service)[<\w, ?<>]*\s+\w+[;,)]*$',s):
        return 'Khai báo dependency hoặc dữ liệu kiểu '+s.rstrip(';,')+'. Generic <...> chỉ kiểu phần tử/kết quả.'
    if s.startswith('this.'): return 'Gán tham số constructor cho thuộc tính của bean hiện tại để các phương thức dùng lại.'
    if s.startswith('new '): return 'Tạo đối tượng '+s[4:].split('(')[0]+'. Các dòng tiếp theo truyền lần lượt giá trị constructor.'
    if s.startswith('return new '): return 'Tạo DTO mới theo thứ tự field khai báo rồi trả cho client.'
    if '->' in s: return 'Lambda biểu diễn bước xử lý/điều kiện: '+s+'. Giá trị bên trái là tham số, bên phải là kết quả hoặc hành động.'
    if s.startswith('log') or '.warn(' in s or 'LoggerFactory' in s: return 'Ghi cảnh báo kỹ thuật phía server; client có thể tải dữ liệu chuẩn lại bằng REST.'
    if s.startswith('.'):
        return 'Tiếp tục chuỗi gọi '+s.rstrip(';')+'. Kết quả của lời gọi trước làm đối tượng cho bước này; đọc cùng đoạn code phía trên.'
    if re.match(r'\w+\.\w+\([^;]*\)[,;)]*$',s):
        return 'Gọi '+s.rstrip(';,')+'. Xem tên phương thức/DTO ở phần nguồn và luồng nghiệp vụ để theo dõi kết quả.'
    if re.match(r'\w+\.\w+[,);]*$',s) or re.match(r'\w+[,);]*$',s):
        return 'Truyền '+expr(s.rstrip('),;'))+' vào tham số/field tương ứng trong lời gọi đang mở.'
    if 'throws ' in s: return 'Khai báo phương thức có thể ném ngoại lệ được liệt kê; các dòng sau là thân xử lý.'
    UNEXPLAINED.append((label,s))
    return 'Đọc tiếp biểu thức của đoạn '+label.split(' → ')[-1]+': '+s+'. Ý nghĩa nghiệp vụ và điều kiện đầy đủ được giải thích ở phần quy tắc phía trên.'

def setfont(style,size=12,bold=False):
    style.font.name='Times New Roman'; style.font.size=Pt(size); style.font.bold=bold
    style.font.color.rgb=RGBColor(0,0,0)
    rpr=style.element.get_or_add_rPr()
    for fonts in rpr.findall(qn('w:rFonts')):
        for a in ('asciiTheme','hAnsiTheme','eastAsiaTheme','cstheme'):
            fonts.attrib.pop(qn('w:'+a),None)
    rf=rpr.find(qn('w:rFonts'))
    if rf is None: rf=OxmlElement('w:rFonts');rpr.append(rf)
    for a in ('ascii','hAnsi','eastAsia','cs'): rf.set(qn('w:'+a),'Times New Roman')

def newdoc(title,subtitle):
    doc=Document(); sec=doc.sections[0]
    sec.page_width=Inches(8.5);sec.page_height=Inches(11)
    sec.top_margin=sec.bottom_margin=sec.left_margin=sec.right_margin=Inches(1)
    for name in ('Normal','Body Text','List Bullet','List Number','Caption','Header','Footer'):
        setfont(doc.styles[name],12 if name not in ('Caption','Header','Footer') else 10)
    for name,size in [('Title',18),('Heading 1',15),('Heading 2',13)]:
        setfont(doc.styles[name],size,True)
        doc.styles[name].paragraph_format.keep_with_next=True
    normal=doc.styles['Normal'].paragraph_format
    normal.line_spacing=1.1; normal.space_after=Pt(6)
    for name in ('Heading 1','Heading 2'):
        doc.styles[name].paragraph_format.space_before=Pt(12)
        doc.styles[name].paragraph_format.space_after=Pt(6)
    for border in doc.styles['Title'].element.xpath('./w:pPr/w:pBdr/w:bottom'):border.set(qn('w:val'),'nil')
    if 'SourceCode' not in doc.styles:
        st=doc.styles.add_style('SourceCode',1);setfont(st,10.5)
        st.paragraph_format.space_after=Pt(0);st.paragraph_format.line_spacing=1
    doc.core_properties.title=title;doc.core_properties.author='DevFlow'
    doc.add_paragraph(title,'Title');doc.add_paragraph(subtitle)
    p=sec.footer.paragraphs[0];p.alignment=1
    p.add_run('DevFlow Backend — Trang ')
    fld=OxmlElement('w:fldSimple');fld.set(qn('w:instr'),'PAGE');p._p.append(fld)
    return doc

def para(doc,text,style=None):
    p=doc.add_paragraph(text,style)
    p.paragraph_format.widow_control=True
    return p

def source_table(doc,start,lines,label):
    # Code is verbatim. Each nonempty source line has a matching explanation cell.
    table=doc.add_table(rows=1,cols=2);table.autofit=False
    table.columns[0].width=Inches(3.15);table.columns[1].width=Inches(3.35)
    for cell,title in zip(table.rows[0].cells,['Dòng và code gốc','Giải thích']):
        cell.text=title
        for run in cell.paragraphs[0].runs:run.bold=True
        shade=OxmlElement('w:shd');shade.set(qn('w:fill'),'EDEDED');cell._tc.get_or_add_tcPr().append(shade)
    repeat=OxmlElement('w:tblHeader');table.rows[0]._tr.get_or_add_trPr().append(repeat)
    for offset,line in enumerate(lines):
        if not line.strip():continue
        a,b=table.add_row().cells
        a.text=f'{start+offset:03d}  '+line.strip()
        b.text=explain(line,label)
        for cell in (a,b):
            cell.vertical_alignment=0
            for p in cell.paragraphs:
                p.paragraph_format.space_after=Pt(3);p.paragraph_format.line_spacing=1.0
                for run in p.runs:
                    run.font.name='Times New Roman';run.font.size=Pt(10.5)
            tcpr=cell._tc.get_or_add_tcPr()
            margins=OxmlElement('w:tcMar')
            for edge in ('top','left','bottom','right'):
                m=OxmlElement('w:'+edge);m.set(qn('w:w'),'70');m.set(qn('w:type'),'dxa');margins.append(m)
            tcpr.append(margins)
    borders=OxmlElement('w:tblBorders')
    for edge in ('top','left','bottom','right','insideH','insideV'):
        e=OxmlElement('w:'+edge);e.set(qn('w:val'),'single');e.set(qn('w:sz'),'4');e.set(qn('w:color'),'D9D9D9');borders.append(e)
    table._tbl.tblPr.append(borders)
    para(doc,'')

manifest=[]
for lesson in LESSONS:
    n=lesson['number']; title=f'Bài {n:02d}. {lesson["title"]}'
    doc=newdoc(title,'Giải thích theo mã nguồn ptpmud-backend, chụp ngày 03/12/2026. Đọc sau các bài 1–4 đã trao đổi về đăng ký, Entity User, đăng nhập và JWT.')
    doc.add_heading('Mục tiêu và đường đi dữ liệu',1)
    para(doc,lesson['goal']);para(doc,lesson['flow'])
    doc.add_heading('Quy tắc nghiệp vụ và cách đọc',1)
    for rule in lesson['rules']:para(doc,rule,'List Bullet')
    doc.add_heading('Ví dụ sử dụng',1)
    para(doc,'Các ID và token trong dấu <...> là chỗ bạn tự thay bằng dữ liệu hợp lệ. Ví dụ thao tác ghi không được chạy trên dữ liệu quan trọng khi chưa hiểu tác động.')
    for line in lesson['example'].splitlines():para(doc,line,'SourceCode')
    doc.add_heading('Đọc code theo từng dòng',1)
    para(doc,'Số bên trái là số dòng trong file nguồn thật. Dòng trống được bỏ để dễ đọc; code không được sửa. Các đoạn dùng lại có thể xuất hiện ở nhiều bài. Import dùng chung được giải thích đầy đủ khi chọn toàn file; phần trích phương thức giữ ngữ cảnh trong tên file và luồng phía trên.')
    source_refs=[]
    for file,names in lesson['sources']:
        path=JAVA/file
        digest=hashlib.sha256(path.read_bytes()).hexdigest()
        for start,lines,label in chunks(file,names):
            doc.add_heading(label,2)
            para(doc,f'Nguồn: src/main/java/com/vn/ptpmud_backend/{file}, dòng {start}–{start+len(lines)-1}.','Caption')
            source_table(doc,start,lines,label)
        source_refs.append(dict(file=str(path.relative_to(ROOT)),sha256=digest,methods=names))
    if n==32:
        doc.add_heading('Các ràng buộc SQL cần đối chiếu',1)
        sqlpath=ROOT/'src/main/resources/db/migration/V2__create_project_management.sql'
        para(doc,'Nguồn: '+str(sqlpath.relative_to(ROOT)))
        for ln,line in enumerate(sqlpath.read_text(encoding='utf-8').splitlines(),1):
            if not line.strip():continue
            para(doc,f'{ln:03d}  {line.strip()}','SourceCode')
        para(doc,'Cách đọc SQL: PRIMARY KEY định danh bản ghi; REFERENCES xác nhận ID tham chiếu tồn tại; UNIQUE chặn trùng; CHECK giới hạn giá trị; ON DELETE CASCADE xóa dữ liệu phụ thuộc; SET NULL giữ dòng nhưng gỡ liên kết. Chỉ mục idx_issues_board phục vụ truy vấn project/status/position; idx_members_user phục vụ tìm nhóm theo user. Các CHECK enum, ngày sprint và parent khác chính nó không thay thế kiểm tra Service về quyền, cùng project và giới hạn một cấp subtask.')
    if n==33:
        doc.add_heading('Cấu hình và migration cần mở cạnh bài học',1)
        for file in ['src/main/resources/application.properties','scripts/build.ps1','scripts/start.ps1','pom.xml','src/main/resources/db/migration/V3__create_auth_sessions.sql']:
            doc.add_heading(file,2)
            text=(ROOT/file).read_text(encoding='utf-8-sig')
            for ln,line in enumerate(text.splitlines(),1):
                if line.strip():para(doc,f'{ln:03d}  {line.strip()}','SourceCode')
            para(doc,{'pom.xml':'POM dùng parent Spring Boot 4.2.0, Java 27. WebMVC nhận REST; JPA/Hibernate đọc ghi; PostgreSQL là driver runtime; Flyway quản lý schema; validation kiểm tra DTO; resource server xác thực JWT; websocket là kênh realtime; crypto dùng BCrypt. H2 và các starter-test chỉ nằm scope test. Maven plugin đóng gói jar chạy được.',
                       'scripts/build.ps1':'Đọc từ trên xuống: tham số chọn PostgreSQL/SkipTests; đặt đường dẫn project/cache/stage; copy nguồn vào staging; tìm Maven/cache; lưu biến môi trường cũ; chọn datasource H2 hoặc PostgreSQL; chạy Maven package; kiểm tra exit code; copy jar/report về target; finally phục hồi biến môi trường. Các biến $env chỉ tác động tiến trình và con của nó, không sửa vĩnh viễn cấu hình Windows.',
                       'scripts/start.ps1':'Script kiểm tra jar và file .local, yêu cầu mật khẩu DB, tạo JWT secret ngẫu nhiên 32 byte nếu chưa có, chọn java theo JAVA_HOME hoặc PATH, chuyển working directory về backend rồi chạy jar với port. finally trả lại thư mục terminal. Không ghi mật khẩu hay khóa thực tế vào tài liệu.',
                       'src/main/resources/application.properties':'${TEN_BIEN:mac_dinh} ưu tiên biến môi trường nếu có; DB URL mặc định localhost:5432/devflow. optional:file cho phép cấu hình riêng không bắt buộc file tồn tại. Flyway bật và Hibernate validate. PT15M là 15 phút; graceful shutdown chờ tối đa 20 giây. server.error không tự trả thông báo/stack trace thô.',
                       'src/main/resources/db/migration/V3__create_auth_sessions.sql':'Bảng auth_sessions tham chiếu users, refresh_token_hash là duy nhất. created_at/expires_at bắt buộc; revoked_at NULL là chưa thu hồi. Index user hỗ trợ thu hồi theo tài khoản, index expiry hỗ trợ truy vấn thời hạn. Migration không tự xóa phiên hết hạn theo lịch.'}[file])
    if n==34:
        doc.add_heading('Một test thực tế để đọc từng dòng',1)
        path=ROOT/'src/test/java/com/vn/ptpmud_backend/auth/SessionLifecycleTests.java'
        text=path.read_text(encoding='utf-8');lines=text.splitlines()
        start=next(i for i,l in enumerate(lines) if 'void refreshRotatesAndRejectsOldRefreshToken' in l)
        end=next((i for i in range(start+1,len(lines)) if lines[i].startswith('    @Test')),len(lines))
        for ln in range(start,end):
            if lines[ln].strip():para(doc,f'{ln+1:03d}  {lines[ln].strip()}','SourceCode')
        para(doc,'Đọc test theo ba giai đoạn: setup tạo tài khoản/đăng nhập làm đầu vào; test gửi POST refresh bằng MockMvc, yêu cầu accessToken không rỗng và refresh token thay đổi; sau đó dùng lại token cũ phải nhận 401. Cuối test kiểm tra hash lưu trong DB không chứa token gốc hoặc token thay thế. .andExpect là điều kiện phải đúng; jsonPath đọc field JSON; status xác minh mã HTTP. Đoạn test này không tự kiểm tra gọi /me bằng token mới; không suy thêm điều mà assertion không thực hiện.')
        para(doc,'Các file test cần đọc tiếp: RegistrationTests.java, LoginTests.java, SessionLifecycleTests.java, UserPersistenceTests.java, ProjectManagementTests.java, RealtimeIntegrationTests.java, PtpmudBackendApplicationTests.java trong src/test/java/com/vn/ptpmud_backend. application-test.properties dùng H2 và khóa JWT chỉ dành cho test; không sao chép khóa test sang production.')
    doc.add_heading('Tự kiểm tra và lời giải',1)
    para(doc,lesson['exercise']);para(doc,'Lời giải: '+lesson['answer'])
    doc.add_heading('Cách tự lần theo trong IDE',1)
    para(doc,'Đặt breakpoint đầu Service đang học. Gọi API bằng docs/requests.http hoặc Flutter. Quan sát actor, request, Entity và version trước/sau flush. Dùng SELECT trong DBeaver để kiểm tra kết quả sau commit. Với lỗi 409, xem lại dữ liệu mới trước khi thử lại; không tự bỏ kiểm tra version.')
    para(doc,'Thuật ngữ: DTO là dữ liệu qua API; Entity là đối tượng ánh xạ DB; Repository là cổng truy vấn; transaction là nhóm thay đổi commit/rollback cùng nhau; flush thực thi SQL đang chờ nhưng chưa đồng nghĩa commit; lambda là biểu thức xử lý có dấu ->. UUID là mã định danh, không phải bằng chứng có quyền truy cập.')
    name=f'{n:02d}_{lesson["slug"]}.docx';doc.save(OUT/name)
    manifest.append(dict(file=name,title=title,sources=source_refs))

index=newdoc('Học backend DevFlow','Mục lục và lộ trình cho phần còn lại sau bài JWT. Gồm 30 bài riêng, mỗi chức năng một tài liệu Word.')
para(index,'Bắt đầu ở bài 05, đọc lần lượt. Nếu chưa nhớ Entity/Repository/transaction, xem lại bài 1–4 trong cuộc trò chuyện. Những chức năng CRUD cùng một loại đối tượng được gộp trong một bài để thấy trọn luồng tạo, đọc, sửa, xóa.')
index.add_heading('Mục lục tài liệu',1)
for item in manifest:para(index,item['file']+' — '+item['title'])
index.add_heading('Cách học một bài',1)
for s in ['Đọc mục tiêu và đường đi dữ liệu trước khi xem code.','Mở đúng đường dẫn file nguồn ghi trong tài liệu.','Đọc một dòng code rồi đọc giải thích cùng hàng; đối chiếu quy tắc ở đầu bài.','Thử ví dụ với dữ liệu học tập; không sao chép dấu <...> nguyên văn thành ID/token.','Trả lời câu hỏi trước khi xem lời giải; dùng breakpoint để kiểm chứng.']:para(index,s,'List Number')
index.add_heading('Phạm vi và giới hạn',1)
para(index,'Tài liệu giải thích code hiện có, không bổ sung chức năng và không thay đổi database. Các phần đã học gồm đăng ký, User Entity, đăng nhập và tạo/xác minh JWT. Các bài mới giải thích phần còn lại và có thể nhắc lại helper cần thiết. Source manifest đi kèm lưu SHA-256 của file nguồn để bạn biết tài liệu khớp phiên bản nào. Dòng nguồn có thể đổi nếu bạn sửa file sau ngày 03/12/2026.')
para(index,'Không có mật khẩu DB, khóa JWT thật, access token hoặc refresh token thực trong bộ tài liệu. Các lệnh SQL minh họa dùng SELECT. Ví dụ ghi/xóa qua API cần cân nhắc dữ liệu bạn đang sử dụng.')
index.save(OUT/'00_Muc-luc-va-cach-hoc.docx')
(OUT/'source-manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
(OUT/'DOC-TRUOC.txt').write_text('Mở 00_Muc-luc-va-cach-hoc.docx trước, sau đó đọc bài 05 đến 34. File .docx mở bằng Microsoft Word. Mỗi bảng code ghi số dòng nguồn và giải thích tương ứng. Các file nguồn nằm trong ptpmud-backend/src. Không cần chạy lại hay cài lại backend để đọc tài liệu.\n',encoding='utf-8-sig')
(OUT.parent/'learning_tools'/'annotation-review.json').write_text(json.dumps(UNEXPLAINED,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'documents':len(manifest)+1,'fallback_lines':len(UNEXPLAINED),'output':str(OUT)},ensure_ascii=True))
