import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:devflow_desktop/core/api_client.dart';
import 'package:devflow_desktop/core/app_controller.dart';
import 'package:devflow_desktop/core/models.dart';
import 'package:devflow_desktop/core/storage.dart';

const liveServer = String.fromEnvironment('DEVFLOW_LIVE_API');

Future<void> waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Realtime synchronization timed out.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

void main() {
  test(
    'Flutter client completes real backend workflow and receives authenticated WebSocket events',
    () async {
      HttpOverrides.global = null;
      final owner = ApiClient(baseUrl: liveServer, storage: MemoryStorage());
      final member = ApiClient(baseUrl: liveServer, storage: MemoryStorage());
      final report = <String, dynamic>{'users': <String>[]};
      AppController? controller;
      String? workspaceId;
      Future<void> writeReport() async {
        await Directory('.local').create(recursive: true);
        await File(
          '.local/live-fixture.json',
        ).writeAsString(jsonEncode(report));
      }

      final suffix = DateTime.now().microsecondsSinceEpoch.toString();
      try {
        await owner.register(
          'Kiểm thử Flutter',
          'flutter-live-owner-$suffix@devflow.test',
          'LiveTest123!',
        );
        (report['users'] as List<String>).add(owner.account!.id);
        report['ownerId'] = owner.account!.id;
        await writeReport();
        await member.register(
          'Thành viên Flutter',
          'flutter-live-member-$suffix@devflow.test',
          'LiveTest123!',
        );
        (report['users'] as List<String>).add(member.account!.id);
        await writeReport();
        final workspace =
            await owner.request(
                  'POST',
                  '/workspaces',
                  body: {
                    'name': 'Flutter live check $suffix',
                    'description': 'Disposable integration test fixture.',
                  },
                )
                as Json;
        workspaceId = workspace['id'] as String;
        report['workspaceId'] = workspaceId;
        await writeReport();
        await owner.request(
          'POST',
          '/workspaces/$workspaceId/members',
          body: {'email': member.account!.email, 'role': 'MEMBER'},
        );
        final project =
            await owner.request(
                  'POST',
                  '/workspaces/$workspaceId/projects',
                  body: {
                    'key': 'DESKTOP',
                    'name': 'Kiểm thử liên thông desktop',
                  },
                )
                as Json;
        final projectId = project['id'] as String;
        final sprint =
            await owner.request(
                  'POST',
                  '/projects/$projectId/sprints',
                  body: {
                    'name': 'Sprint kiểm thử',
                    'startDate': dateValue(DateTime.now()),
                    'endDate': dateValue(
                      DateTime.now().add(const Duration(days: 7)),
                    ),
                  },
                )
                as Json;
        final active =
            await owner.request(
                  'POST',
                  '/sprints/${sprint['id']}/start',
                  body: {'version': sprint['version']},
                )
                as Json;
        controller = AppController(api: owner, realtimeEnabled: true)
          ..initializing = false;
        await controller.afterLogin();
        await waitUntil(() => controller!.realtimeConnected);
        final created =
            await owner.request(
                  'POST',
                  '/projects/$projectId/issues',
                  body: {
                    'title': 'Công việc từ Flutter thật',
                    'description': 'Giữ nguyên tiếng Việt có dấu.',
                    'type': 'TASK',
                    'priority': 'HIGH',
                    'assigneeId': member.account!.id,
                    'sprintId': sprint['id'],
                    'dueDate': dateValue(
                      DateTime.now().add(const Duration(days: 1)),
                    ),
                  },
                )
                as Json;
        final issueId = created['id'] as String;
        await waitUntil(() => controller!.issues.any((i) => i.id == issueId));
        expect(controller.issues.single.title, 'Công việc từ Flutter thật');
        final child =
            await owner.request(
                  'POST',
                  '/projects/$projectId/issues',
                  body: {
                    'title': 'Công việc con',
                    'type': 'TASK',
                    'priority': 'MEDIUM',
                    'parentId': issueId,
                  },
                )
                as Json;
        expect(child['sprintId'], sprint['id']);
        await owner.request(
          'POST',
          '/issues/${child['id']}/move',
          body: {
            'status': 'DONE',
            'beforeIssueId': null,
            'version': child['version'],
          },
        );
        var issue =
            await owner.request(
                  'POST',
                  '/issues/$issueId/move',
                  body: {
                    'status': 'IN_PROGRESS',
                    'beforeIssueId': null,
                    'version': created['version'],
                  },
                )
                as Json;
        final comment =
            await member.request(
                  'POST',
                  '/issues/$issueId/comments',
                  body: {'body': 'Đã kiểm tra kết nối từ ứng dụng Flutter.'},
                )
                as Json;
        await waitUntil(() => controller!.unreadCount > 0);
        expect(
          controller.notices.any(
            (n) => n.issueId == issueId && n.type == 'ISSUE_COMMENTED',
          ),
          isTrue,
        );
        await owner.request(
          'PUT',
          '/comments/${comment['id']}',
          body: {
            'body': 'Bình luận đã được quản trị viên cập nhật.',
            'version': comment['version'],
          },
        );
        final comments = await owner.allPages('/issues/$issueId/comments');
        expect(
          comments.single['body'],
          'Bình luận đã được quản trị viên cập nhật.',
        );
        issue =
            await owner.request(
                  'PUT',
                  '/issues/$issueId',
                  body: {
                    ...Issue.fromJson(issue).editableBody(),
                    'title': 'Công việc đã cập nhật',
                    'priority': 'URGENT',
                  },
                )
                as Json;
        final stats =
            await owner.request('GET', '/projects/$projectId/statistics')
                as Json;
        expect(stats['total'], 2);
        expect(stats['completed'], 1);
        final path = '/issues/$issueId/submissions';
        final link = {
          'url': 'https://example.org/work',
          'version': issue['version'],
        };
        Future<void> rejected(Future<dynamic> operation, int code) =>
            expectLater(
              operation,
              throwsA(
                isA<ApiException>().having((e) => e.status, 'status', code),
              ),
            );
        await rejected(owner.request('POST', path, body: link), 403);
        await rejected(
          member.request('POST', path, body: {...link, 'url': 'file:///x'}),
          400,
        );
        final first = await member.request('POST', path, body: link) as Json;
        expect(first['status'], 'PENDING');
        final review = "$path/${first['id']}/review";
        await rejected(
          member.request('POST', review, body: {'decision': 'APPROVE'}),
          403,
        );
        await rejected(
          owner.request('POST', review, body: {'decision': 'REQUEST_CHANGES'}),
          400,
        );
        issue = await owner.request('GET', '/issues/$issueId') as Json;
        expect(issue['status'], 'IN_REVIEW');
        await rejected(
          member.request(
            'POST',
            '/issues/$issueId/move',
            body: {'status': 'DONE', 'version': issue['version']},
          ),
          409,
        );
        await owner.request(
          'POST',
          review,
          body: {'decision': 'REQUEST_CHANGES', 'comment': 'Sửa tiêu đề'},
        );
        issue = await member.request('GET', '/issues/$issueId') as Json;
        expect(issue['status'], 'IN_PROGRESS');
        final second =
            await member.request(
                  'POST',
                  path,
                  body: {
                    'url': 'https://example.org/work/v2',
                    'version': issue['version'],
                  },
                )
                as Json;
        await rejected(
          owner.request('POST', review, body: {'decision': 'APPROVE'}),
          409,
        );
        await owner.request(
          'POST',
          "$path/${second['id']}/review",
          body: {'decision': 'APPROVE'},
        );
        final history = await member.request('GET', path) as List;
        expect(history.map((s) => s['status']), [
          'APPROVED',
          'CHANGES_REQUESTED',
        ]);
        expect(history.last['reviewComment'], 'Sửa tiêu đề');
        await waitUntil(
          () => controller!.issues.any(
            (i) => i.id == issueId && i.status == 'DONE',
          ),
        );
        await owner.request(
          'POST',
          '/sprints/${sprint['id']}/complete',
          body: {'version': active['version']},
        );
        final freshProject =
            await owner.request('GET', '/projects/$projectId') as Json;
        final archived =
            await owner.request(
                  'PUT',
                  '/projects/$projectId',
                  body: {
                    'name': freshProject['name'],
                    'archived': true,
                    'version': freshProject['version'],
                  },
                )
                as Json;
        await expectLater(
          owner.request(
            'POST',
            '/projects/$projectId/issues',
            body: {'title': 'Blocked', 'type': 'TASK', 'priority': 'LOW'},
          ),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
        );
        await owner.request(
          'PUT',
          '/projects/$projectId',
          body: {
            'name': archived['name'],
            'archived': false,
            'version': archived['version'],
          },
        );
        final previousRefresh = owner.refreshToken;
        await owner.refresh();
        expect(owner.refreshToken, isNot(previousRefresh));
        await expectLater(
          owner.request(
            'POST',
            '/auth/refresh',
            authorized: false,
            body: {'refreshToken': previousRefresh},
          ),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
        );
        await owner.request('PATCH', '/notifications/read-all');
        await owner.request(
          'DELETE',
          '/workspaces/$workspaceId/members/${member.account!.id}',
        );
        await expectLater(
          member.request('GET', '/projects/$projectId'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
        );
        report['passed'] = true;
        await writeReport();
      } finally {
        if (workspaceId != null && owner.account != null) {
          try {
            await owner.request('DELETE', '/workspaces/$workspaceId');
            report['workspaceDeleted'] = true;
          } catch (_) {
            report['workspaceDeleted'] = false;
          }
        }
        try {
          await owner.logout();
        } catch (_) {}
        try {
          await member.logout();
        } catch (_) {}
        await writeReport();
        controller?.dispose();
        if (controller == null) owner.dispose();
        member.dispose();
      }
    },
    skip: liveServer.isEmpty
        ? 'Pass --dart-define=DEVFLOW_LIVE_API=http://localhost:18080/api/v1 to run against the local backend.'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
