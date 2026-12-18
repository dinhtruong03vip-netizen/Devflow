import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';
import 'issue_panel.dart';

class OverviewPage extends StatelessWidget {
  final AppController store;
  const OverviewPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final stats = store.statistics;
    final total = (stats['total'] as num?)?.toInt() ?? 0;
    final done = (stats['completed'] as num?)?.toInt() ?? 0;
    final overdue = (stats['overdue'] as num?)?.toInt() ?? 0;
    final percentage = (stats['completionPercent'] as num?)?.toDouble() ?? 0;
    final active = store.sprints.where((s) => s.status == 'ACTIVE').firstOrNull;
    final due =
        store.issues.where((i) => !i.closed && i.dueDate != null).toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final inProgress =
        store.issues
            .where((i) => i.status == 'IN_PROGRESS' || i.status == 'IN_REVIEW')
            .toList()
          ..sort(
            (a, b) => (b.updatedAt ?? DateTime(2000)).compareTo(
              a.updatedAt ?? DateTime(2000),
            ),
          );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            'Tổng quan',
            store.project?.name ?? 'Không gian làm việc',
            actions: [
              Pill(
                shortDate(DateTime.now(), year: true),
                color: Palette.muted,
                icon: Icons.calendar_today_outlined,
              ),
              if (store.canWrite)
                FilledButton.icon(
                  onPressed: () => AppForms.issue(context, store),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Công việc mới'),
                ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) => Container(
              padding: const EdgeInsets.all(27),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE1F3EC), Color(0xFFEDF6F1)],
                ),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: const Color(0xFFCAE7DA)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MỖI BƯỚC TIẾN ĐỀU QUAN TRỌNG',
                          style: TextStyle(
                            color: Palette.primary,
                            fontSize: 9,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Chào ${store.account?.displayName.split(' ').last ?? 'bạn'}, cùng bắt nhịp nhé.',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          active == null
                              ? 'Sắp xếp ưu tiên, chia sẻ kế hoạch và cùng nhóm tiến về phía trước.'
                              : '${active.name} đang diễn ra · ${shortDate(active.startDate)} – ${shortDate(active.endDate)}',
                          style: const TextStyle(
                            color: Color(0xFF608275),
                            fontSize: 12,
                            height: 1.7,
                          ),
                        ),
                        const SizedBox(height: 19),
                        OutlinedButton.icon(
                          onPressed: () => store.navigate(
                            active == null ? AppView.sprints : AppView.board,
                          ),
                          icon: Icon(
                            active == null
                                ? Icons.rocket_launch_outlined
                                : Icons.arrow_forward_rounded,
                            size: 16,
                          ),
                          label: Text(
                            active == null
                                ? 'Xem kế hoạch sprint'
                                : 'Mở bảng công việc',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (constraints.maxWidth > 660) ...[
                    const SizedBox(width: 32),
                    DonutChart(value: percentage, size: 124),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 820 ? 4 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 14) / columns;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  statCard(
                    width,
                    'Tổng công việc',
                    total,
                    Icons.layers_outlined,
                    const Color(0xFF557BAD),
                    'Trong dự án hiện tại',
                  ),
                  statCard(
                    width,
                    'Đang thực hiện',
                    store.issues.where((i) => i.status == 'IN_PROGRESS').length,
                    Icons.timelapse_rounded,
                    const Color(0xFF8A68C3),
                    'Từng bước tiến về đích',
                  ),
                  statCard(
                    width,
                    'Đã hoàn thành',
                    done,
                    Icons.task_alt_rounded,
                    Palette.primary,
                    '${percentage.toStringAsFixed(0)}% tổng công việc',
                  ),
                  statCard(
                    width,
                    'Đã quá hạn',
                    overdue,
                    Icons.event_busy_outlined,
                    overdue > 0 ? Palette.red : Palette.muted,
                    overdue > 0
                        ? 'Cần ưu tiên xử lý'
                        : 'Mọi thứ đang đúng nhịp',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final progress = Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sectionTitle(
                      'Tiến độ công việc',
                      Icons.donut_large_rounded,
                    ),
                    const SizedBox(height: 21),
                    for (final status in issueStatuses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 15),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 130,
                              child: Text(
                                statusNames[status]!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Palette.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  minHeight: 6,
                                  backgroundColor: Palette.canvas,
                                  color: Palette.status(status),
                                  value: total == 0
                                      ? 0
                                      : store.issues
                                                .where(
                                                  (i) => i.status == status,
                                                )
                                                .length /
                                            total,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 24,
                              child: Text(
                                '${store.issues.where((i) => i.status == status).length}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
              final upcoming = Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sectionTitle('Hạn sắp tới', Icons.event_note_outlined),
                    const SizedBox(height: 13),
                    if (due.isEmpty)
                      const SizedBox(
                        height: 208,
                        child: Center(
                          child: Text(
                            'Chưa có công việc cần theo dõi hạn.',
                            style: TextStyle(
                              color: Palette.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ...due
                        .take(4)
                        .map(
                          (i) => InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => showIssuePanel(context, store, i.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 35,
                                    height: 39,
                                    decoration: BoxDecoration(
                                      color: i.overdue
                                          ? Palette.red.withValues(alpha: .07)
                                          : Palette.canvas,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${i.dueDate!.day}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: i.overdue
                                            ? Palette.red
                                            : Palette.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          i.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${i.key} · ${shortDate(i.dueDate)}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: i.overdue
                                                ? Palette.red
                                                : Palette.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  UserAvatar(
                                    store.member(i.assigneeId)?.displayName ??
                                        '',
                                    size: 27,
                                    unassigned: i.assigneeId == null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              );
              return constraints.maxWidth > 930
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: progress),
                        const SizedBox(width: 20),
                        Expanded(flex: 5, child: upcoming),
                      ],
                    )
                  : Column(
                      children: [
                        progress,
                        const SizedBox(height: 20),
                        upcoming,
                      ],
                    );
            },
          ),
          const SizedBox(height: 22),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: sectionTitle(
                        'Nhóm đang tập trung vào',
                        Icons.bolt_outlined,
                      ),
                    ),
                    TextButton(
                      onPressed: () => store.navigate(AppView.board),
                      child: const Text(
                        'Xem tất cả',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                if (inProgress.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        'Chưa có công việc đang thực hiện. Chọn một việc để bắt đầu nhé.',
                        style: TextStyle(color: Palette.muted, fontSize: 12),
                      ),
                    ),
                  ),
                ...inProgress
                    .take(5)
                    .map(
                      (i) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.circle_outlined,
                          color: Palette.status(i.status),
                          size: 19,
                        ),
                        title: Text(
                          i.title,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${i.key} · ${priorityNames[i.priority]}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Palette.muted,
                          ),
                        ),
                        trailing: UserAvatar(
                          store.member(i.assigneeId)?.displayName ?? '',
                          size: 30,
                          unassigned: i.assigneeId == null,
                        ),
                        onTap: () => showIssuePanel(context, store, i.id),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dự án trong workspace',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (store.canManage)
                TextButton.icon(
                  onPressed: () => AppForms.project(context, store),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Tạo dự án'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = math.max(1, (constraints.maxWidth / 280).floor());
              final width = (constraints.maxWidth - (count - 1) * 14) / count;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: store.projects
                    .map(
                      (p) => SizedBox(
                        width: width,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () =>
                              store.selectProject(p, navigate: AppView.board),
                          child: Surface(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 33,
                                      height: 33,
                                      decoration: BoxDecoration(
                                        color: Palette.mint,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        p.key.substring(
                                          0,
                                          math.min(2, p.key.length),
                                        ),
                                        style: const TextStyle(
                                          color: Palette.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (p.archived)
                                      const Icon(
                                        Icons.inventory_2_outlined,
                                        size: 16,
                                        color: Palette.muted,
                                      )
                                    else
                                      const Icon(
                                        Icons.arrow_outward_rounded,
                                        size: 16,
                                        color: Palette.muted,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  p.description?.isNotEmpty == true
                                      ? p.description!
                                      : '${p.key} · Không gian cho ý tưởng và công việc',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Palette.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget sectionTitle(String title, IconData icon) => Row(
    children: [
      Icon(icon, size: 18, color: Palette.muted),
      const SizedBox(width: 9),
      Flexible(
        child: Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
  Widget statCard(
    double width,
    String label,
    int value,
    IconData icon,
    Color color,
    String note,
  ) => SizedBox(
    width: width,
    child: Surface(
      padding: const EdgeInsets.all(19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Palette.muted),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 29,
              fontWeight: FontWeight.w700,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            note,
            style: const TextStyle(color: Palette.muted, fontSize: 10),
          ),
        ],
      ),
    ),
  );
}
