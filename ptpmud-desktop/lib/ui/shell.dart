import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'board_page.dart';
import 'design.dart';
import 'forms.dart';
import 'inbox_page.dart';
import 'members_page.dart';
import 'overview_page.dart';
import 'settings_page.dart';
import 'sprints_page.dart';

class DesktopShell extends StatefulWidget {
  final AppController store;
  const DesktopShell({super.key, required this.store});
  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  final search = TextEditingController(), searchFocus = FocusNode();
  bool onlyOpenWork = true;
  AppController get store => widget.store;
  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void navigate(AppView view) {
    search.clear();
    store.navigate(view);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
          searchFocus.requestFocus(),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
        if (store.project != null && store.canWrite) {
          AppForms.issue(context, store);
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyR, control: true): () =>
          unawaited(store.reload()),
    },
    child: Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 1120;
          return Row(
            children: [
              sidebar(compact),
              Expanded(
                child: Column(
                  children: [
                    header(),
                    SizedBox(
                      height: 2,
                      child: store.loading || store.busy
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(
                          constraints.maxWidth < 900 ? 20 : 28,
                        ),
                        child: Column(
                          children: [
                            if (store.loadError != null) ...[
                              ErrorPanel(store.loadError!, retry: store.reload),
                              const SizedBox(height: 16),
                            ],
                            Expanded(child: content()),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  Widget sidebar(bool compact) => Container(
    width: compact ? 77 : 235,
    color: Palette.sidebar,
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 20 : 25, 28, 20, 25),
            child: Brand(dark: true, compact: compact),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
            child: PopupMenuButton<String>(
              tooltip: 'Chọn workspace',
              offset: const Offset(0, 52),
              onSelected: (value) async {
                search.clear();
                if (value == '__new') {
                  await AppForms.workspace(context, store);
                } else {
                  await store.selectWorkspace(
                    store.workspaces.firstWhere((w) => w.id == value),
                  );
                }
              },
              itemBuilder: (_) => [
                for (final workspace in store.workspaces)
                  PopupMenuItem(
                    value: workspace.id,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            workspace.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (workspace.id == store.workspace?.id)
                          const Icon(
                            Icons.check_rounded,
                            size: 17,
                            color: Palette.primary,
                          ),
                      ],
                    ),
                  ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: '__new',
                  child: Row(
                    children: [
                      Icon(Icons.add_rounded, size: 18),
                      SizedBox(width: 9),
                      Text('Tạo workspace'),
                    ],
                  ),
                ),
              ],
              child: Container(
                padding: EdgeInsets.all(compact ? 10 : 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .065),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .09),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF355B5B),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        store.workspace?.name.characters.first.toUpperCase() ??
                            'W',
                        style: const TextStyle(
                          color: Color(0xFFB1E5CF),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              store.workspace?.name ?? 'Chọn workspace',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              roleNames[store.workspace?.role] ??
                                  'Không gian làm việc',
                              style: const TextStyle(
                                color: Color(0xFF9BB5B5),
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.unfold_more_rounded,
                        size: 16,
                        color: Color(0xFFA8BFC0),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 23),
          if (!compact)
            const Padding(
              padding: EdgeInsets.fromLTRB(28, 0, 0, 9),
              child: Text(
                'KHÔNG GIAN LÀM VIỆC',
                style: TextStyle(
                  color: Color(0xFF6E9195),
                  fontSize: 8,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          navItem(
            AppView.overview,
            'Tổng quan',
            Icons.space_dashboard_outlined,
            compact,
          ),
          navItem(
            AppView.board,
            'Bảng công việc',
            Icons.view_kanban_outlined,
            compact,
          ),
          navItem(
            AppView.myWork,
            'Công việc của tôi',
            Icons.task_alt_rounded,
            compact,
          ),
          navItem(
            AppView.sprints,
            'Sprint',
            Icons.rocket_launch_outlined,
            compact,
          ),
          navItem(
            AppView.inbox,
            'Hộp thư',
            Icons.inbox_outlined,
            compact,
            badge: store.unreadCount,
          ),
          navItem(
            AppView.members,
            'Thành viên',
            Icons.people_outline_rounded,
            compact,
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              if (!compact)
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: 28),
                    child: Text(
                      'DỰ ÁN',
                      style: TextStyle(
                        color: Color(0xFF6E9195),
                        fontSize: 8,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (store.canManage)
                IconButton(
                  onPressed: () => AppForms.project(context, store),
                  tooltip: 'Tạo dự án',
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 17,
                    color: Color(0xFF89ABAF),
                  ),
                ),
              if (compact) const Spacer(),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 3),
              children: [
                for (final project in store.projects)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 13 : 17,
                      vertical: 3,
                    ),
                    child: Tooltip(
                      message: project.name,
                      child: Material(
                        color: store.project?.id == project.id
                            ? Colors.white.withValues(alpha: .075)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            search.clear();
                            store.selectProject(
                              project,
                              navigate: AppView.board,
                            );
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 10 : 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: project.archived
                                        ? const Color(0xFF708B91)
                                        : projectColor(project.key),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                if (!compact) ...[
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      project.name,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: store.project?.id == project.id
                                            ? Colors.white
                                            : const Color(0xFF9EB7BC),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (project.archived)
                                    const Icon(
                                      Icons.inventory_2_outlined,
                                      size: 12,
                                      color: Color(0xFF79969C),
                                    ),
                                ] else ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    project.key.characters.first,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB3C8CC),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 13 : 24,
              vertical: 13,
            ),
            child: Tooltip(
              message: store.realtimeConnected
                  ? 'Đồng bộ trực tiếp đang hoạt động'
                  : 'Đang kết nối đồng bộ trực tiếp',
              child: Row(
                mainAxisAlignment: compact
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  Icon(
                    Icons.circle,
                    size: 6,
                    color: store.realtimeConnected
                        ? const Color(0xFF6DD5AB)
                        : Palette.amber,
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 8),
                    Text(
                      store.realtimeConnected
                          ? 'Đã đồng bộ'
                          : 'Đang kết nối...',
                      style: const TextStyle(
                        color: Color(0xFF7D9DA2),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          navItem(
            AppView.settings,
            'Cài đặt',
            Icons.settings_outlined,
            compact,
          ),
          const SizedBox(height: 12),
          Container(
            padding: EdgeInsets.fromLTRB(
              compact ? 19 : 23,
              17,
              compact ? 19 : 15,
              22,
            ),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: .08)),
              ),
            ),
            child: PopupMenuButton<String>(
              tooltip: 'Tài khoản',
              offset: const Offset(0, -105),
              onSelected: (action) {
                if (action == 'logout') {
                  store.logout();
                } else {
                  navigate(AppView.settings);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'profile',
                  child: Text('Hồ sơ & cài đặt'),
                ),
                const PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, size: 17),
                      SizedBox(width: 9),
                      Text('Đăng xuất'),
                    ],
                  ),
                ),
              ],
              child: Row(
                children: [
                  UserAvatar(store.account?.displayName ?? '', size: 34),
                  if (!compact) ...[
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store.account?.displayName ?? '',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Tài khoản cá nhân',
                            style: TextStyle(
                              fontSize: 9,
                              color: Color(0xFF7D9DA2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.more_horiz_rounded,
                      color: Color(0xFF7D9DA2),
                      size: 18,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget navItem(
    AppView view,
    String title,
    IconData icon,
    bool compact, {
    int badge = 0,
  }) {
    final active = store.view == view;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: 3),
      child: Tooltip(
        message: compact ? title : '',
        child: Material(
          color: active ? const Color(0xFF244B4A) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => navigate(view),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 12,
                vertical: 11,
              ),
              child: Row(
                children: [
                  Badge(
                    isLabelVisible: compact && badge > 0,
                    label: Text('$badge'),
                    child: Icon(
                      icon,
                      size: 19,
                      color: active
                          ? const Color(0xFF8DDBC1)
                          : const Color(0xFF8AA7AD),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: active
                              ? const Color(0xFFD5F4E7)
                              : const Color(0xFFA4BCC1),
                        ),
                      ),
                    ),
                    if (badge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF355753),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '$badge',
                          style: const TextStyle(
                            color: Color(0xFFA0DABF),
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget header() => Container(
    height: 73,
    padding: const EdgeInsets.symmetric(horizontal: 27),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Palette.border)),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    store.workspace?.name ?? 'DevFlow',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.muted, fontSize: 11),
                  ),
                ),
                if (store.project != null && constraints.maxWidth > 650) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 14,
                      color: Palette.muted,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      store.project!.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: constraints.maxWidth > 900 ? 300 : 210,
            height: 37,
            child: TextField(
              controller: search,
              focusNode: searchFocus,
              enabled: store.project != null,
              onChanged: (value) {
                if (value.isNotEmpty && store.view != AppView.myWork) {
                  store.view = AppView.board;
                }
                store.setSearch(value);
              },
              decoration: InputDecoration(
                hintText: 'Tìm công việc...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 10,
                ),
                suffixIcon: constraints.maxWidth > 900
                    ? Container(
                        margin: const EdgeInsets.all(9),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          border: Border.all(color: Palette.border),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Ctrl K',
                          style: TextStyle(color: Palette.muted, fontSize: 8),
                        ),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 15),
          IconButton(
            onPressed: store.loading ? null : () => store.reload(),
            tooltip: 'Tải lại · Ctrl R',
            icon: const Icon(
              Icons.sync_rounded,
              size: 20,
              color: Palette.muted,
            ),
          ),
          IconButton(
            onPressed: () => navigate(AppView.inbox),
            tooltip: 'Thông báo',
            icon: Badge(
              isLabelVisible: store.unreadCount > 0,
              label: Text('${store.unreadCount}'),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 21,
                color: Palette.muted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => navigate(AppView.settings),
            child: UserAvatar(store.account?.displayName ?? '', size: 34),
          ),
        ],
      ),
    ),
  );
  Widget content() {
    if (store.view == AppView.inbox) return InboxPage(store: store);
    if (store.view == AppView.settings) {
      return SettingsPage(
        key: ValueKey(store.workspace?.id ?? 'account'),
        store: store,
      );
    }
    if (store.workspace == null) {
      return EmptyPanel(
        icon: Icons.workspaces_outline,
        title: 'Bắt đầu không gian của riêng bạn',
        message:
            'Tạo workspace để cùng nhóm tổ chức dự án, lên kế hoạch và theo dõi từng bước tiến.',
        action: FilledButton.icon(
          onPressed: () => AppForms.workspace(context, store),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Tạo workspace đầu tiên'),
        ),
      );
    }
    if (store.view == AppView.members) return MembersPage(store: store);
    if (store.loading && store.project == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (store.project == null) {
      return EmptyPanel(
        icon: Icons.folder_open_outlined,
        title: 'Một dự án mới, một khởi đầu mới',
        message: store.canManage
            ? 'Workspace đã sẵn sàng. Tạo dự án đầu tiên để bắt đầu phân chia công việc.'
            : 'Quản trị viên sẽ tạo dự án để nhóm bắt đầu làm việc. Bạn có thể xem danh sách thành viên trong lúc chờ.',
        action: store.canManage
            ? FilledButton.icon(
                onPressed: () => AppForms.project(context, store),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tạo dự án đầu tiên'),
              )
            : OutlinedButton(
                onPressed: () => navigate(AppView.members),
                child: const Text('Xem thành viên'),
              ),
      );
    }
    return switch (store.view) {
      AppView.overview => OverviewPage(store: store),
      AppView.board => BoardPage(
        key: ValueKey(store.project!.id),
        store: store,
      ),
      AppView.sprints => SprintsPage(store: store),
      AppView.myWork => myWork(),
      _ => OverviewPage(store: store),
    };
  }

  Widget myWork() {
    final rows = store
        .filterIssues(store.myIssues)
        .where((i) => !onlyOpenWork || !i.closed)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PageHeading(
          'Công việc của tôi',
          'Những việc bạn đang phụ trách, trên tất cả dự án trong workspace.',
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            ChoiceChip(
              label: const Text('Chưa hoàn thành'),
              selected: onlyOpenWork,
              onSelected: (_) => setState(() => onlyOpenWork = true),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Tất cả'),
              selected: !onlyOpenWork,
              onSelected: (_) => setState(() => onlyOpenWork = false),
            ),
            const Spacer(),
            IconButton(
              onPressed: store.loadMyWork,
              tooltip: 'Tải lại công việc của tôi',
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Expanded(
          child: store.myWorkLoading && rows.isEmpty
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : rows.isEmpty
              ? EmptyPanel(
                  icon: Icons.checklist_rounded,
                  title: 'Bạn đã có một góc làm việc gọn gàng',
                  message:
                      'Các công việc được giao cho bạn trong workspace sẽ xuất hiện ở đây.',
                  action: OutlinedButton(
                    onPressed: () => navigate(AppView.board),
                    child: const Text('Xem bảng công việc'),
                  ),
                )
              : IssueTable(store: store, rows: rows),
        ),
      ],
    );
  }

  Color projectColor(String key) {
    const colors = [
      Color(0xFF77B4DD),
      Color(0xFFB499D9),
      Color(0xFFE2BC70),
      Color(0xFF79C7AC),
    ];
    return colors[key.hashCode.abs() % colors.length];
  }
}
