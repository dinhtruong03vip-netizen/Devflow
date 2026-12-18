import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';
import 'issue_panel.dart';

class BoardPage extends StatefulWidget {
  final AppController store;
  const BoardPage({super.key, required this.store});
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  final horizontal = ScrollController();
  @override
  void dispose() {
    horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store, project = widget.store.project;
    final rows = store.filterIssues(store.issues);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeading(
          project?.name ?? 'Bảng công việc',
          '${rows.length} công việc · Một góc nhìn chung cho cả nhóm',
          actions: [
            if (store.canWrite)
              FilledButton.icon(
                key: const ValueKey('create-issue'),
                onPressed: () => AppForms.issue(context, store),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Công việc mới'),
              ),
          ],
        ),
        const SizedBox(height: 21),
        if (project?.archived == true) ...[
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4DE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: Palette.amber,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Dự án đã lưu trữ. Các công việc hiện ở chế độ chỉ xem.',
                    style: TextStyle(fontSize: 12, color: Palette.amber),
                  ),
                ),
                if (store.canManage)
                  TextButton(
                    onPressed: () =>
                        AppForms.project(context, store, value: project),
                    child: const Text('Cài đặt'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 15),
        ],
        Row(
          children: [
            Expanded(child: IssueFilters(store: store)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Palette.border),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  modeButton(
                    store,
                    false,
                    Icons.view_kanban_outlined,
                    'Bảng Kanban',
                  ),
                  modeButton(
                    store,
                    true,
                    Icons.view_list_outlined,
                    'Danh sách',
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Expanded(
          child: store.listMode
              ? IssueTable(store: store, rows: rows)
              : Scrollbar(
                  controller: horizontal,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: horizontal,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final status in issueStatuses)
                          Padding(
                            padding: const EdgeInsets.only(right: 15),
                            child: SizedBox(
                              width: 286,
                              child: kanbanColumn(
                                store,
                                status,
                                rows.where((i) => i.status == status).toList(),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget modeButton(
    AppController store,
    bool list,
    IconData icon,
    String tooltip,
  ) => Tooltip(
    message: tooltip,
    child: InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        store.listMode = list;
        store.emit();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: store.listMode == list ? Palette.mint : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          icon,
          size: 18,
          color: store.listMode == list ? Palette.primary : Palette.muted,
        ),
      ),
    ),
  );
  Widget kanbanColumn(
    AppController store,
    String status,
    List<Issue> rows,
  ) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFEDF1F3),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 8, 11),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Palette.status(status),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusNames[status]!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${rows.length}',
                  style: const TextStyle(color: Palette.muted, fontSize: 10),
                ),
              ),
              if (store.canWrite)
                IconButton(
                  onPressed: () => AppForms.issue(context, store),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  tooltip: 'Thêm công việc',
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 27,
                  ),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(9, 0, 9, 10),
            children: [
              for (final issue in rows)
                DragTarget<Issue>(
                  key: ValueKey('before-${issue.id}'),
                  onWillAcceptWithDetails: (details) =>
                      store.canWrite &&
                      !store.busy &&
                      details.data.id != issue.id,
                  onAcceptWithDetails: (details) =>
                      store.moveIssue(details.data, status, beforeId: issue.id),
                  builder: (context, candidates, rejected) => Container(
                    padding: const EdgeInsets.only(top: 3, bottom: 7),
                    decoration: candidates.isEmpty
                        ? null
                        : BoxDecoration(
                            border: Border(
                              top: BorderSide(color: Palette.primary, width: 3),
                            ),
                          ),
                    child: store.canWrite
                        ? Draggable<Issue>(
                            data: issue,
                            feedback: Material(
                              color: Colors.transparent,
                              child: SizedBox(
                                width: 268,
                                child: Transform.rotate(
                                  angle: -.025,
                                  child: IssueCard(
                                    store: store,
                                    issue: issue,
                                    dragging: true,
                                  ),
                                ),
                              ),
                            ),
                            childWhenDragging: Opacity(
                              opacity: .25,
                              child: IssueCard(store: store, issue: issue),
                            ),
                            child: IssueCard(store: store, issue: issue),
                          )
                        : IssueCard(store: store, issue: issue),
                  ),
                ),
              DragTarget<Issue>(
                key: ValueKey('drop-$status'),
                onWillAcceptWithDetails: (_) => store.canWrite && !store.busy,
                onAcceptWithDetails: (details) =>
                    store.moveIssue(details.data, status),
                builder: (context, candidates, rejected) => AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: rows.isEmpty ? 170 : 58,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: candidates.isEmpty
                        ? Colors.transparent
                        : Palette.mint,
                    border: Border.all(
                      color: candidates.isEmpty
                          ? const Color(0xFFDCE4E7)
                          : Palette.primary,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    candidates.isNotEmpty
                        ? 'Thả công việc vào đây'
                        : rows.isEmpty
                        ? 'Chưa có công việc\ntrong cột này'
                        : 'Thả để đưa xuống cuối',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: candidates.isEmpty
                          ? Palette.muted
                          : Palette.primary,
                      fontSize: 11,
                      height: 1.8,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class IssueCard extends StatefulWidget {
  final AppController store;
  final Issue issue;
  final bool dragging;
  const IssueCard({
    super.key,
    required this.store,
    required this.issue,
    this.dragging = false,
  });
  @override
  State<IssueCard> createState() => _IssueCardState();
}

class _IssueCardState extends State<IssueCard> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final issue = widget.issue, store = widget.store;
    final assignee = store.member(issue.assigneeId);
    final children = store.issues.where((i) => i.parentId == issue.id).toList();
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hover || widget.dragging
                ? Palette.primary.withValues(alpha: .45)
                : Palette.border,
          ),
          boxShadow: hover || widget.dragging
              ? [
                  BoxShadow(
                    color: Palette.ink.withValues(alpha: .08),
                    blurRadius: 15,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: widget.dragging
                ? null
                : () => showIssuePanel(context, store, issue.id),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        issue.type == 'BUG'
                            ? Icons.bug_report_outlined
                            : issue.type == 'STORY'
                            ? Icons.auto_stories_outlined
                            : Icons.check_box_outlined,
                        size: 15,
                        color: issue.type == 'BUG'
                            ? Palette.red
                            : Palette.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        issue.key,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Palette.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.flag_rounded,
                        size: 14,
                        color: Palette.priority(issue.priority),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    issue.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      Pill(
                        priorityNames[issue.priority]!,
                        color: Palette.priority(issue.priority),
                      ),
                      if (issue.parentId != null)
                        const Pill(
                          'Công việc con',
                          color: Palette.muted,
                          icon: Icons.subdirectory_arrow_right_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      if (issue.dueDate != null) ...[
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 12,
                          color: issue.overdue ? Palette.red : Palette.muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          shortDate(issue.dueDate),
                          style: TextStyle(
                            fontSize: 10,
                            color: issue.overdue ? Palette.red : Palette.muted,
                          ),
                        ),
                      ],
                      if (children.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.checklist_rounded,
                          size: 13,
                          color: Palette.muted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${children.where((c) => c.status == 'DONE').length}/${children.length}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Palette.muted,
                          ),
                        ),
                      ],
                      const Spacer(),
                      UserAvatar(
                        assignee?.displayName ?? '',
                        size: 27,
                        unassigned: assignee == null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IssueFilters extends StatelessWidget {
  final AppController store;
  const IssueFilters({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      filter(
        'Ưu tiên',
        store.priorityFilter,
        priorityNames,
        (v) => store.setFilters(
          priority: v,
          assignee: store.assigneeFilter,
          status: store.statusFilter,
          sprint: store.sprintFilter,
        ),
      ),
      filter(
        'Người phụ trách',
        store.assigneeFilter,
        {
          '__none': 'Chưa giao việc',
          for (final m in store.members) m.userId: m.displayName,
        },
        (v) => store.setFilters(
          priority: store.priorityFilter,
          assignee: v,
          status: store.statusFilter,
          sprint: store.sprintFilter,
        ),
      ),
      filter(
        'Sprint',
        store.sprintFilter,
        {
          '__backlog': 'Chưa xếp sprint',
          for (final s in store.sprints) s.id: s.name,
        },
        (v) => store.setFilters(
          priority: store.priorityFilter,
          assignee: store.assigneeFilter,
          status: store.statusFilter,
          sprint: v,
        ),
      ),
      if (store.priorityFilter != null ||
          store.assigneeFilter != null ||
          store.sprintFilter != null ||
          store.search.isNotEmpty)
        TextButton.icon(
          onPressed: store.clearFilters,
          icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
          label: const Text('Bỏ lọc', style: TextStyle(fontSize: 11)),
        ),
    ],
  );
  Widget filter(
    String label,
    String? selected,
    Map<String, String> options,
    ValueChanged<String?> changed,
  ) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: selected == null ? Colors.white : Palette.mint,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: selected == null
            ? Palette.border
            : Palette.primary.withValues(alpha: .25),
      ),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: options.containsKey(selected) ? selected : '',
        isDense: true,
        icon: const Icon(
          Icons.expand_more_rounded,
          size: 16,
          color: Palette.muted,
        ),
        style: const TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 11,
          color: Palette.ink,
        ),
        items: [
          DropdownMenuItem(value: '', child: Text(label)),
          ...options.entries.map(
            (e) => DropdownMenuItem(
              value: e.key,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ],
        onChanged: (v) => changed(v == '' ? null : v),
      ),
    ),
  );
}

class IssueTable extends StatelessWidget {
  final AppController store;
  final List<Issue> rows;
  const IssueTable({super.key, required this.store, required this.rows});
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return EmptyPanel(
        icon: Icons.fact_check_outlined,
        title: 'Không có công việc phù hợp',
        message: 'Thử đổi bộ lọc hoặc tạo công việc đầu tiên cho dự án.',
        action: store.canWrite
            ? FilledButton.icon(
                onPressed: () => AppForms.issue(context, store),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Tạo công việc'),
              )
            : null,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(860, constraints.maxWidth),
            child: Surface(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFAFBFC),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: tableRow(
                      const Text('MÃ'),
                      const Text('CÔNG VIỆC'),
                      const Text('TRẠNG THÁI'),
                      const Text('ƯU TIÊN'),
                      const Text('GIAO CHO'),
                      const Text('HẠN'),
                      heading: true,
                    ),
                  ),
                  const Divider(),
                  for (final issue in rows)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => showIssuePanel(context, store, issue.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Palette.border),
                            ),
                          ),
                          child: tableRow(
                            Text(
                              issue.key,
                              style: const TextStyle(
                                color: Palette.muted,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              issue.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            Pill(
                              statusNames[issue.status]!,
                              color: Palette.status(issue.status),
                            ),
                            Text(
                              priorityNames[issue.priority]!,
                              style: TextStyle(
                                color: Palette.priority(issue.priority),
                                fontSize: 11,
                              ),
                            ),
                            UserAvatar(
                              store.member(issue.assigneeId)?.displayName ?? '',
                              size: 29,
                              unassigned: issue.assigneeId == null,
                            ),
                            Text(
                              issue.dueDate == null
                                  ? '—'
                                  : shortDate(issue.dueDate),
                              style: TextStyle(
                                fontSize: 11,
                                color: issue.overdue
                                    ? Palette.red
                                    : Palette.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${rows.length} công việc',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Palette.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget tableRow(
    Widget key,
    Widget title,
    Widget status,
    Widget priority,
    Widget assignee,
    Widget due, {
    bool heading = false,
  }) => DefaultTextStyle.merge(
    style: TextStyle(
      fontSize: heading ? 9 : 12,
      color: heading ? Palette.muted : Palette.ink,
      letterSpacing: heading ? .6 : 0,
    ),
    child: Row(
      children: [
        SizedBox(width: 85, child: key),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: title,
          ),
        ),
        SizedBox(
          width: 164,
          child: Align(alignment: Alignment.centerLeft, child: status),
        ),
        SizedBox(width: 90, child: priority),
        SizedBox(
          width: 85,
          child: Align(alignment: Alignment.centerLeft, child: assignee),
        ),
        SizedBox(width: 65, child: due),
      ],
    ),
  );
}
