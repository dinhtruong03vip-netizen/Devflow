import 'package:flutter_test/flutter_test.dart';
import 'package:devflow_desktop/core/api_client.dart';
import 'package:devflow_desktop/core/models.dart';
import 'support/fake_backend.dart';

void main() {
  test(
    'loads backend workspace, membership, board, sprint and inbox together',
    () async {
      final backend = FakeBackend();
      final store = await backend.controller();
      addTearDown(store.dispose);
      expect(store.workspaces.length, 1);
      expect(store.projects.length, 2);
      expect(store.members.length, 4);
      expect(store.issues.length, 11);
      expect(store.sprints.length, 2);
      expect(store.unreadCount, 2);
      expect(store.canManage, isTrue);
      expect(store.canWrite, isTrue);
      expect(
        backend.requests.where((r) => r.url.path.endsWith('/board')),
        isNotEmpty,
      );
    },
  );
  test(
    'viewer sees real data but has no write or management actions',
    () async {
      final store = await FakeBackend(role: 'VIEWER').controller();
      addTearDown(store.dispose);
      expect(store.canWrite, isFalse);
      expect(store.canManage, isFalse);
      expect(store.issues, isNotEmpty);
    },
  );
  test(
    'issue filters combine text, priority, assignment and unplanned sprint',
    () async {
      final store = await FakeBackend().controller();
      addTearDown(store.dispose);
      store.setSearch('FLOW-1');
      store.setFilters(
        priority: 'LOW',
        assignee: FakeBackend.userId,
        sprint: '__backlog',
      );
      final filtered = store.filterIssues(store.issues);
      expect(filtered.length, 1);
      expect(filtered.single.key, 'FLOW-1');
      store.clearFilters();
      expect(store.filterIssues(store.issues).length, 11);
    },
  );
  test(
    'moving a card sends the current version and server anchor then reloads board',
    () async {
      final backend = FakeBackend();
      final store = await backend.controller();
      addTearDown(store.dispose);
      final issue = store.issues.firstWhere((i) => i.status == 'TODO');
      await store.moveIssue(issue, 'IN_PROGRESS');
      final request = backend.requests.firstWhere(
        (r) => r.url.path.endsWith('/move'),
      );
      expect(request.body, contains('"version":0'));
      expect(request.body, contains('"beforeIssueId":null'));
      expect(
        store.issues.firstWhere((i) => i.id == issue.id).status,
        'IN_PROGRESS',
      );
      expect(store.issues.firstWhere((i) => i.id == issue.id).version, 1);
    },
  );
  test(
    'stale mutation reloads current data and reports conflict without overwriting',
    () async {
      final backend = FakeBackend();
      final store = await backend.controller();
      addTearDown(store.dispose);
      final issue = store.issues.first;
      backend.issues.firstWhere((i) => i['id'] == issue.id)['version'] = 5;
      backend.failurePath = '/issues/${issue.id}/move';
      backend.failureStatus = 409;
      await expectLater(
        store.mutate(
          'POST',
          backend.failurePath!,
          body: {'status': 'DONE', 'version': 0},
        ),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
      );
      expect(store.issues.firstWhere((i) => i.id == issue.id).version, 5);
      expect(
        store.issues.firstWhere((i) => i.id == issue.id).status,
        issue.status,
      );
    },
  );
  test(
    'my work includes only current user assignments across workspace projects',
    () async {
      final store = await FakeBackend().controller();
      addTearDown(store.dispose);
      await store.loadMyWork();
      expect(store.myIssues, isNotEmpty);
      expect(
        store.myIssues.every((i) => i.assigneeId == FakeBackend.userId),
        isTrue,
      );
      expect(store.myWorkLoading, isFalse);
    },
  );
  test('reading inbox updates the server and clears unread count', () async {
    final backend = FakeBackend();
    final store = await backend.controller();
    addTearDown(store.dispose);
    await store.markRead(store.notices.first);
    expect(store.unreadCount, 1);
    await store.readAllNotices();
    expect(store.unreadCount, 0);
    expect(backend.notices.every((n) => n['read'] == true), isTrue);
  });
  test('deadline excludes completed and canceled tasks', () {
    final source = FakeBackend().issues.first;
    final old = DateTime.now().subtract(const Duration(days: 2));
    final open = Issue.fromJson({
      ...source,
      'dueDate': dateValue(old),
      'status': 'TODO',
    });
    expect(open.overdue, isTrue);
    expect(
      Issue.fromJson({
        ...source,
        'dueDate': dateValue(old),
        'status': 'DONE',
      }).overdue,
      isFalse,
    );
    expect(open.editableBody()['version'], 0);
    expect(open.editableBody().containsKey('assigneeId'), isTrue);
  });
}
