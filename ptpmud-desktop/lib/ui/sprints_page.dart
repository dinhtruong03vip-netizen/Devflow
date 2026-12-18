import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';

class SprintsPage extends StatelessWidget {
  final AppController store;
  const SprintsPage({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final active = store.sprints.where((s) => s.status == 'ACTIVE').toList();
    final planned = store.sprints.where((s) => s.status == 'PLANNED').toList();
    final complete = store.sprints
        .where((s) => s.status == 'COMPLETED')
        .toList();
    final manage = store.canManage && store.project?.archived != true;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            'Sprint',
            'Chia hành trình thành những chặng có mục tiêu rõ ràng.',
            actions: [
              if (manage)
                FilledButton.icon(
                  onPressed: () => AppForms.sprint(context, store),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Sprint mới'),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (store.sprints.isEmpty)
            SizedBox(
              height: 450,
              child: EmptyPanel(
                icon: Icons.rocket_launch_outlined,
                title: 'Chuẩn bị chặng đầu tiên',
                message:
                    'Lên mục tiêu, chọn thời gian và đưa công việc vào sprint để cả nhóm cùng tập trung.',
                action: manage
                    ? FilledButton.icon(
                        onPressed: () => AppForms.sprint(context, store),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Tạo sprint đầu tiên'),
                      )
                    : null,
              ),
            ),
          ...active.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 25),
              child: sprintCard(context, s, manage),
            ),
          ),
          if (planned.isNotEmpty) ...[
            section('Sắp diễn ra', planned.length),
            const SizedBox(height: 12),
            ...planned.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: sprintCard(
                  context,
                  s,
                  manage,
                  anotherActive: active.isNotEmpty,
                ),
              ),
            ),
          ],
          if (complete.isNotEmpty) ...[
            const SizedBox(height: 17),
            section('Đã kết thúc', complete.length),
            const SizedBox(height: 12),
            ...complete.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: sprintCard(context, s, false),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget section(String title, int count) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      const SizedBox(width: 9),
      Pill('$count', color: Palette.muted),
    ],
  );
  Widget sprintCard(
    BuildContext context,
    Sprint sprint,
    bool manage, {
    bool anotherActive = false,
  }) {
    final work = store.issues.where((i) => i.sprintId == sprint.id).toList();
    final done = work.where((i) => i.status == 'DONE').length;
    final active = sprint.status == 'ACTIVE',
        finished = sprint.status == 'COMPLETED';
    final totalDays = sprint.endDate.difference(sprint.startDate).inDays + 1;
    final passed = DateTime.now().difference(sprint.startDate).inDays;
    final timeProgress = (passed / totalDays).clamp(0.0, 1.0);
    return Surface(
      color: active ? const Color(0xFFF0FAF5) : Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: active ? Palette.mint : Palette.canvas,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  active
                      ? Icons.rocket_launch_outlined
                      : finished
                      ? Icons.flag_circle_outlined
                      : Icons.event_note_outlined,
                  size: 20,
                  color: active ? Palette.primary : Palette.muted,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sprint.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${shortDate(sprint.startDate, year: true)} — ${shortDate(sprint.endDate, year: true)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Pill(
                sprintNames[sprint.status]!,
                color: active ? Palette.primary : Palette.muted,
              ),
              if (manage)
                PopupMenuButton<String>(
                  tooltip: 'Thao tác sprint',
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await AppForms.sprint(context, store, value: sprint);
                    } else if (await confirmAction(
                      context,
                      title: 'Xóa sprint?',
                      message:
                          'Các công việc sẽ được gỡ khỏi sprint này và vẫn được giữ lại trong dự án.',
                    )) {
                      await perform(
                        store,
                        () => store.mutate('DELETE', '/sprints/${sprint.id}'),
                        success: 'Đã xóa sprint.',
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Chỉnh sửa'),
                    ),
                    if (sprint.status == 'PLANNED')
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Xóa sprint',
                          style: TextStyle(color: Palette.red),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (sprint.goal?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 17),
              child: Text(
                sprint.goal!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Palette.muted,
                  height: 1.7,
                ),
              ),
            ),
          const SizedBox(height: 21),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Tiến độ công việc',
                          style: TextStyle(fontSize: 11, color: Palette.muted),
                        ),
                        const Spacer(),
                        Text(
                          '$done / ${work.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: work.isEmpty ? 0 : done / work.length,
                        minHeight: 7,
                        color: Palette.primary,
                        backgroundColor: Palette.border,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 25),
              SizedBox(
                width: 125,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active
                          ? '${(totalDays - passed).clamp(0, totalDays)} ngày còn lại'
                          : '${work.length} công việc',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                      ),
                    ),
                    const SizedBox(height: 9),
                    if (active)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: timeProgress,
                          minHeight: 7,
                          color: Palette.amber,
                          backgroundColor: Palette.border,
                        ),
                      )
                    else
                      const SizedBox(height: 7),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  store.navigate(AppView.board);
                  store.setFilters(sprint: sprint.id);
                },
                icon: const Icon(Icons.view_kanban_outlined, size: 16),
                label: const Text('Xem công việc'),
              ),
              if (manage && !finished)
                FilledButton.icon(
                  onPressed: store.busy || (!active && anotherActive)
                      ? null
                      : () async {
                          if (active &&
                              !await confirmAction(
                                context,
                                title: 'Kết thúc ${sprint.name}?',
                                message:
                                    'Sprint sẽ được đóng. ${work.length - done} công việc chưa hoàn thành vẫn được giữ liên kết và có thể chuyển sang sprint khác.',
                                confirmLabel: 'Kết thúc sprint',
                                destructive: false,
                              )) {
                            return;
                          }
                          await perform(
                            store,
                            () => store.mutate(
                              'POST',
                              '/sprints/${sprint.id}/${active ? 'complete' : 'start'}',
                              body: {'version': sprint.version},
                            ),
                            success: active
                                ? 'Đã kết thúc sprint.'
                                : 'Sprint đã bắt đầu.',
                          );
                        },
                  icon: Icon(
                    active ? Icons.check_rounded : Icons.play_arrow_rounded,
                    size: 17,
                  ),
                  label: Text(
                    active
                        ? 'Kết thúc sprint'
                        : anotherActive
                        ? 'Đang có sprint khác chạy'
                        : 'Bắt đầu sprint',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
