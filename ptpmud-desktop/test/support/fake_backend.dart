import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:devflow_desktop/core/api_client.dart';
import 'package:devflow_desktop/core/app_controller.dart';
import 'package:devflow_desktop/core/models.dart';
import 'package:devflow_desktop/core/storage.dart';

// Test fixtures only. The application itself never creates or substitutes demo data.
class FakeBackend {
  static const userId = '10000000-0000-4000-8000-000000000001';
  static const workspaceId = '20000000-0000-4000-8000-000000000001';
  static const projectId = '30000000-0000-4000-8000-000000000001';
  static const otherProjectId = '30000000-0000-4000-8000-000000000002';
  static const sprintId = '40000000-0000-4000-8000-000000000001';
  String role;
  final List<http.Request> requests = [];
  final List<Json> issues = [], comments = [], notices = [];
  final List<Json> projectRows = [];
  int? failureStatus;
  String? failurePath;
  late final http.Client transport = MockClient(handle);
  FakeBackend({this.role = 'OWNER'}) {
    projectRows.addAll([
      {
        'id': projectId,
        'workspaceId': workspaceId,
        'key': 'FLOW',
        'name': 'Nền tảng DevFlow',
        'description': 'Một không gian chung, những mục tiêu rõ ràng.',
        'archived': false,
        'version': 0,
      },
      {
        'id': otherProjectId,
        'workspaceId': workspaceId,
        'key': 'APP',
        'name': 'Ứng dụng desktop',
        'description': 'Trải nghiệm làm việc liền mạch cho cả nhóm.',
        'archived': false,
        'version': 0,
      },
    ]);
    final labels = [
      'Thống nhất cấu trúc API',
      'Khảo sát luồng làm việc của nhóm',
      'Thiết kế giao diện đăng nhập',
      'Viết tài liệu kết nối desktop',
      'Tối ưu bố cục bảng công việc',
      'Xây dựng thông báo realtime',
      'Kiểm thử phân quyền workspace',
      'Review trải nghiệm tạo sprint',
      'Thiết lập migration cơ sở dữ liệu',
      'Hoàn thiện luồng đăng ký',
      'Đồng bộ thông tin thành viên',
    ];
    final statuses = [
      'BACKLOG',
      'BACKLOG',
      'TODO',
      'TODO',
      'IN_PROGRESS',
      'IN_PROGRESS',
      'IN_REVIEW',
      'IN_REVIEW',
      'DONE',
      'DONE',
      'CANCELED',
    ];
    for (var i = 0; i < labels.length; i++) {
      issues.add({
        'id': '50000000-0000-4000-8000-${(i + 1).toString().padLeft(12, '0')}',
        'projectId': projectId,
        'key': 'FLOW-${i + 1}',
        'createdBy': userId,
        'title': labels[i],
        'description':
            'Cùng nhóm hoàn thiện phần việc này.\n\nTiêu chí hoàn thành:\n• Giao diện rõ ràng và dễ sử dụng.\n• Dữ liệu được cập nhật chính xác.\n• Kiểm tra các trường hợp lỗi trước khi bàn giao.',
        'type': i == 6
            ? 'BUG'
            : i == 4
            ? 'STORY'
            : 'TASK',
        'priority': priorities[i % priorities.length],
        'status': statuses[i],
        'assigneeId': i % 4 == 3 ? null : memberRows[i % 4]['userId'],
        'sprintId': i > 1 && i < 10 ? sprintId : null,
        'parentId': null,
        'dueDate': dateValue(DateTime.now().add(Duration(days: i - 2))),
        'version': 0,
        'position': (i + 1) * 1024,
        'createdAt': DateTime.now()
            .subtract(const Duration(days: 3))
            .toUtc()
            .toIso8601String(),
        'updatedAt': DateTime.now()
            .subtract(Duration(hours: i + 1))
            .toUtc()
            .toIso8601String(),
      });
    }
    comments.add({
      'id': 'comment-1',
      'issueId': issues[2]['id'],
      'authorId': memberRows[1]['userId'],
      'body':
          'Mình đã cập nhật các trạng thái lỗi. Cả nhóm xem giúp phần kiểm tra email nhé.',
      'version': 0,
      'createdAt': DateTime.now()
          .subtract(const Duration(hours: 2))
          .toUtc()
          .toIso8601String(),
    });
    notices.addAll([
      {
        'id': 'notice-1',
        'workspaceId': workspaceId,
        'issueId': issues[2]['id'],
        'type': 'ISSUE_ASSIGNED',
        'message': 'You were assigned FLOW-3.',
        'read': false,
        'createdAt': DateTime.now()
            .subtract(const Duration(minutes: 12))
            .toUtc()
            .toIso8601String(),
      },
      {
        'id': 'notice-2',
        'workspaceId': workspaceId,
        'issueId': issues[2]['id'],
        'type': 'ISSUE_COMMENTED',
        'message': 'New comment on FLOW-3.',
        'read': false,
        'createdAt': DateTime.now()
            .subtract(const Duration(hours: 2))
            .toUtc()
            .toIso8601String(),
      },
    ]);
  }
  List<Json> get memberRows => [
    {
      'userId': userId,
      'email': 'linh@example.test',
      'displayName': 'Nguyễn Linh',
      'role': role,
    },
    {
      'userId': '10000000-0000-4000-8000-000000000002',
      'email': 'minh@example.test',
      'displayName': 'Trần Minh',
      'role': 'ADMIN',
    },
    {
      'userId': '10000000-0000-4000-8000-000000000003',
      'email': 'an@example.test',
      'displayName': 'Hoàng An',
      'role': 'MEMBER',
    },
    {
      'userId': '10000000-0000-4000-8000-000000000004',
      'email': 'vy@example.test',
      'displayName': 'Lê Thảo Vy',
      'role': 'MEMBER',
    },
  ];
  Json get user => {
    'id': userId,
    'email': 'linh@example.test',
    'displayName': 'Nguyễn Linh',
  };
  Json get session => {
    'accessToken': 'test-access',
    'refreshToken': 'test-refresh',
    'expiresIn': 900,
    'refreshExpiresIn': 2592000,
    'tokenType': 'Bearer',
    'user': user,
  };
  List<Json> get sprintRows => [
    {
      'id': sprintId,
      'projectId': projectId,
      'name': 'Sprint 01 · Nền tảng cộng tác',
      'goal':
          'Hoàn thiện luồng tài khoản và trải nghiệm quản lý công việc cho nhóm.',
      'status': 'ACTIVE',
      'startDate': dateValue(DateTime.now().subtract(const Duration(days: 4))),
      'endDate': dateValue(DateTime.now().add(const Duration(days: 10))),
      'version': 0,
    },
    {
      'id': '40000000-0000-4000-8000-000000000002',
      'projectId': projectId,
      'name': 'Sprint 02 · Trải nghiệm desktop',
      'goal':
          'Tập trung vào realtime, thông báo và tối ưu thao tác bằng bàn phím.',
      'status': 'PLANNED',
      'startDate': dateValue(DateTime.now().add(const Duration(days: 11))),
      'endDate': dateValue(DateTime.now().add(const Duration(days: 25))),
      'version': 0,
    },
  ];
  Json page(List<Json> rows, http.Request request) {
    final number =
            int.tryParse(request.url.queryParameters['page'] ?? '0') ?? 0,
        size =
            int.tryParse(request.url.queryParameters['size'] ?? '100') ?? 100;
    return {
      'content': rows.skip(number * size).take(size).toList(),
      'page': number,
      'size': size,
      'totalElements': rows.length,
      'totalPages': (rows.length / size).ceil(),
    };
  }

  http.Response response(dynamic data, [int code = 200]) => http.Response(
    jsonEncode(data),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path.replaceFirst('/api/v1', '');
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Json;
    if (path == failurePath && request.method != 'GET') {
      return response({
        'detail':
            'Data has changed. Reload and retry with the current version.',
      }, failureStatus ?? 409);
    }
    if (path == '/auth/login' || path == '/auth/refresh') {
      return response(session);
    }
    if (path == '/auth/register') return response(user, 201);
    if (path == '/auth/me') return response(user);
    if (path == '/auth/logout') return http.Response('', 204);
    if (path == '/system/info') {
      return response({
        'application': 'DevFlow',
        'message': 'Backend is running',
      });
    }
    if (path == '/workspaces') {
      return response(
        page([
          {
            'id': workspaceId,
            'ownerId': userId,
            'name': 'Product Studio',
            'description': 'Cùng xây dựng sản phẩm tốt hơn mỗi ngày.',
            'role': role,
            'version': 0,
          },
        ], request),
      );
    }
    if (path == '/workspaces/$workspaceId/projects') {
      return response(page(projectRows, request));
    }
    if (path == '/workspaces/$workspaceId/members') return response(memberRows);
    if (path.endsWith('/board')) {
      final project = path.split('/')[2];
      return response({
        for (final status in issueStatuses)
          status: issues
              .where((i) => i['projectId'] == project && i['status'] == status)
              .toList(),
      });
    }
    if (path.endsWith('/sprints')) return response(sprintRows);
    if (path.endsWith('/statistics')) {
      return response({
        'total': issues.length,
        'completed': issues.where((i) => i['status'] == 'DONE').length,
        'overdue': issues.map(Issue.fromJson).where((i) => i.overdue).length,
        'completionPercent':
            issues.where((i) => i['status'] == 'DONE').length *
            100 /
            issues.length,
      });
    }
    if (path == '/notifications/unread-count') {
      return response({
        'count': notices.where((n) => n['read'] == false).length,
      });
    }
    if (path == '/notifications') {
      return response(
        page(
          notices
              .where(
                (n) =>
                    request.url.queryParameters['unreadOnly'] != 'true' ||
                    n['read'] == false,
              )
              .toList(),
          request,
        ),
      );
    }
    if (path == '/notifications/read-all') {
      for (final notice in notices) {
        notice['read'] = true;
      }
      return response({'updated': notices.length});
    }
    if (path.startsWith('/notifications/') && path.endsWith('/read')) {
      final notice = notices.firstWhere((n) => n['id'] == path.split('/')[2]);
      notice['read'] = true;
      return response(notice);
    }
    if (path.startsWith('/issues/')) {
      final id = path.split('/')[2],
          issue = issues.firstWhere((i) => i['id'] == id);
      if (path.endsWith('/submissions')) return response(<Json>[]);
      if (path.endsWith('/subtasks')) {
        return response(issues.where((i) => i['parentId'] == id).toList());
      }
      if (path.endsWith('/comments')) {
        if (request.method == 'POST') {
          final comment = {
            'id': 'comment-${comments.length + 1}',
            'issueId': id,
            'authorId': userId,
            'body': body['body'],
            'version': 0,
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          };
          comments.add(comment);
          return response(comment, 201);
        }
        return response(
          page(comments.where((c) => c['issueId'] == id).toList(), request),
        );
      }
      if (path.endsWith('/move')) {
        issue['status'] = body['status'];
        issue['version'] = (issue['version'] as int) + 1;
        return response(issue);
      }
      return response(issue);
    }
    if (path.startsWith('/projects/') &&
        path.endsWith('/issues') &&
        request.method == 'POST') {
      final item = {
        ...issues.first,
        ...body,
        'id': 'created-issue',
        'key': 'FLOW-12',
        'status': 'TODO',
        'parentId': body['parentId'],
        'version': 0,
      };
      issues.add(item);
      return response(item, 201);
    }
    return response({'detail': 'No test route: ${request.method} $path'}, 404);
  }

  Future<AppController> controller() async {
    final api = ApiClient(transport: transport, storage: MemoryStorage());
    final store = AppController(api: api, realtimeEnabled: false)
      ..initializing = false;
    await store.authenticate(
      email: 'linh@example.test',
      password: 'Testing123!',
    );
    return store;
  }
}
