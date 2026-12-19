import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';
import 'issue_panel.dart';

class InboxPage extends StatelessWidget {
  final AppController store;
  const InboxPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PageHeading(
        'Hộp thư',
        actions: [
          OutlinedButton.icon(
            onPressed: store.unreadCount == 0 || store.noticesLoading
                ? null
                : () => perform(store, store.readAllNotices),
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Đánh dấu tất cả đã đọc'),
          ),
        ],
      ),
      const SizedBox(height: 23),
      Row(
        children: [
          ChoiceChip(
            label: const Text('Tất cả'),
            selected: !store.unreadOnly,
            onSelected: (_) {
              store.unreadOnly = false;
              store.loadNotices();
            },
          ),
          const SizedBox(width: 9),
          ChoiceChip(
            label: Text('Chưa đọc (${store.unreadCount})'),
            selected: store.unreadOnly,
            onSelected: (_) {
              store.unreadOnly = true;
              store.loadNotices();
            },
          ),
          const Spacer(),
          IconButton(
            onPressed: store.noticesLoading ? null : store.loadNotices,
            tooltip: 'Tải lại thông báo',
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      const SizedBox(height: 18),
      if (store.noticesLoading) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: store.notices.isEmpty
            ? EmptyPanel(
                icon: Icons.mark_email_read_outlined,
                title: store.unreadOnly
                    ? 'Không có thông báo chưa đọc'
                    : 'Chưa có thông báo',
              )
            : ListView.separated(
                itemCount:
                    store.notices.length + (store.hasMoreNotices ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index == store.notices.length) {
                    return Center(
                      child: OutlinedButton(
                        onPressed: store.noticesLoading
                            ? null
                            : () => store.loadNotices(more: true),
                        child: const Text('Tải thêm thông báo'),
                      ),
                    );
                  }
                  final notice = store.notices[index];
                  final workspace = store.workspaces
                      .where((w) => w.id == notice.workspaceId)
                      .firstOrNull;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () => open(context, notice),
                      child: Surface(
                        padding: const EdgeInsets.all(19),
                        color: notice.read
                            ? Colors.white
                            : const Color(0xFFF0F9F5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Palette.primary.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                icon(notice.type),
                                size: 21,
                                color: Palette.primary,
                              ),
                            ),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title(notice),
                                    style: TextStyle(
                                      fontWeight: notice.read
                                          ? FontWeight.w500
                                          : FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    '${workspace?.name ?? 'Workspace'} · ${relativeTime(notice.createdAt)}',
                                    style: const TextStyle(
                                      color: Palette.muted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!notice.read)
                              Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: IconButton(
                                  onPressed: () => perform(
                                    store,
                                    () => store.markRead(notice),
                                  ),
                                  tooltip: 'Đánh dấu đã đọc',
                                  icon: const Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: Palette.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    ],
  );
  Future<void> open(BuildContext context, Notice notice) async {
    try {
      await store.markRead(notice);
      final workspace = store.workspaces
          .where((w) => w.id == notice.workspaceId)
          .firstOrNull;
      if (workspace == null) return;
      if (store.workspace?.id != workspace.id) {
        await store.selectWorkspace(workspace);
      }
      if (!context.mounted) return;
      if (notice.issueId != null) {
        await showIssuePanel(context, store, notice.issueId!);
      } else {
        store.navigate(AppView.members);
      }
    } catch (error) {
      store.message('$error', error: true);
    }
  }

  IconData icon(String type) => switch (type) {
    'ISSUE_ASSIGNED' => Icons.assignment_ind_outlined,
    'ISSUE_COMMENTED' => Icons.chat_bubble_outline_rounded,
    'ISSUE_OVERDUE' || 'ISSUE_DUE_TODAY' => Icons.event_available_outlined,
    'ROLE_CHANGED' ||
    'OWNERSHIP_TRANSFERRED' => Icons.admin_panel_settings_outlined,
    _ => Icons.people_outline_rounded,
  };
  String title(Notice notice) {
    final key = RegExp(
      r'[A-Z][A-Z0-9]{1,9}-\d+',
    ).firstMatch(notice.message)?.group(0);
    final label = switch (notice.type) {
      'ISSUE_ASSIGNED' => 'Bạn được giao công việc',
      'ISSUE_COMMENTED' => 'Bình luận mới',
      'ISSUE_OVERDUE' => 'Công việc quá hạn',
      'ISSUE_DUE_TODAY' => 'Đến hạn hôm nay',
      'ISSUE_SUBMISSION_CREATED' => 'Có link chờ duyệt',
      'ISSUE_SUBMISSION_REVIEWED' =>
        notice.message.contains('approved')
            ? 'Bàn giao đã duyệt'
            : 'Yêu cầu chỉnh sửa',
      'MEMBER_ADDED' => 'Bạn đã được thêm vào workspace',
      'MEMBER_REMOVED' => 'Bạn không còn trong workspace',
      'ROLE_CHANGED' => 'Vai trò của bạn đã thay đổi',
      'OWNERSHIP_TRANSFERRED' => 'Bạn đã trở thành chủ sở hữu',
      _ => null,
    };
    if (label == null) return notice.message;
    return key == null ? label : '$key · $label';
  }
}
