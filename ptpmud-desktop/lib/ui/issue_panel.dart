import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api_client.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';

Future<void> showIssuePanel(
  BuildContext context,
  AppController store,
  String id,
) async {
  try {
    final issue = Issue.fromJson(
      await store.api.request('GET', '/issues/$id') as Json,
    );
    if (store.project?.id != issue.projectId) {
      final project = store.projectById(issue.projectId);
      if (project == null) {
        throw const ApiException(
          'Dự án không còn trong workspace hiện tại. Hãy tải lại danh sách.',
        );
      }
      await store.selectProject(project);
    }
    if (!context.mounted) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Đóng chi tiết công việc',
      barrierColor: Colors.black.withValues(alpha: .22),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: math.min(670, MediaQuery.sizeOf(context).width),
          child: IssuePanel(store: store, initialIssue: issue),
        ),
      ),
      transitionBuilder: (context, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    );
  } catch (error) {
    store.message('$error', error: true);
  }
}

class IssuePanel extends StatefulWidget {
  final AppController store;
  final Issue initialIssue;
  const IssuePanel({
    super.key,
    required this.store,
    required this.initialIssue,
  });
  @override
  State<IssuePanel> createState() => _IssuePanelState();
}

class _IssuePanelState extends State<IssuePanel> {
  late Issue? issue = widget.initialIssue;
  List<Issue> subtasks = [];
  List<IssueComment> comments = [];
  List<IssueSubmission> submissions = [];
  final commentInput = TextEditingController();
  final scroll = ScrollController();
  bool loading = false, sending = false, again = false;
  String? error;
  Timer? debounce;
  late int revision = widget.store.revision;
  AppController get store => widget.store;
  @override
  void initState() {
    super.initState();
    store.addListener(onStoreChanged);
    load();
  }

  void onStoreChanged() {
    if (revision != store.revision) {
      revision = store.revision;
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), load);
    }
  }

  @override
  void dispose() {
    store.removeListener(onStoreChanged);
    debounce?.cancel();
    commentInput.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) {
      again = true;
      return;
    }
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        store.api.request('GET', '/issues/${widget.initialIssue.id}'),
        store.api.request('GET', '/issues/${widget.initialIssue.id}/subtasks'),
        store.api.allPages('/issues/${widget.initialIssue.id}/comments'),
        store.api.request(
          'GET',
          '/issues/${widget.initialIssue.id}/submissions',
        ),
      ]);
      if (!mounted) return;
      setState(() {
        issue = Issue.fromJson(results[0] as Json);
        subtasks = (results[1] as List)
            .map((j) => Issue.fromJson(j as Json))
            .toList();
        comments = (results[2] as List)
            .map((j) => IssueComment.fromJson(j as Json))
            .toList();
        submissions = (results[3] as List)
            .map((j) => IssueSubmission.fromJson(j as Json))
            .toList();
      });
    } catch (exception) {
      if (mounted) {
        setState(() {
          error = '$exception';
          if (exception is ApiException &&
              [401, 403, 404].contains(exception.status)) {
            issue = null;
            comments = [];
            subtasks = [];
            submissions = [];
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
        if (again) {
          again = false;
          unawaited(load());
        }
      }
    }
  }

  Future<void> sendComment() async {
    if (sending || commentInput.text.trim().isEmpty) return;
    if (commentInput.text.length > 10000) {
      store.message('Bình luận tối đa 10.000 ký tự.', error: true);
      return;
    }
    setState(() => sending = true);
    try {
      await store.mutate(
        'POST',
        '/issues/${widget.initialIssue.id}/comments',
        body: {'body': commentInput.text.trim()},
      );
      commentInput.clear();
      await load();
    } catch (exception) {
      store.message('$exception', error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  bool validLink(String link) {
    final uri = Uri.tryParse(link);
    return uri != null &&
        ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        !uri.authority.contains('@') &&
        !RegExp(r'\s').hasMatch(link) &&
        !link.contains('\\');
  }

  Future<void> submitDeliverable(Issue current) async {
    final url = TextEditingController();
    final note = TextEditingController();
    try {
      final result = await showEditor<bool>(
        context,
        title: 'Gửi link bàn giao',
        saveLabel: 'Gửi để duyệt',
        fields: (_, _, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: url,
              autofocus: true,
              maxLength: 2048,
              decoration: const InputDecoration(
                labelText: 'Link GitHub hoặc tài liệu',
                hintText: 'https://github.com/...',
              ),
              validator: (v) => validLink(v?.trim() ?? '')
                  ? null
                  : 'Nhập một link http hoặc https hợp lệ.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: note,
              maxLength: 5000,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (không bắt buộc)',
              ),
            ),
          ],
        ),
        save: () async {
          await store.mutate(
            'POST',
            '/issues/${current.id}/submissions',
            body: {
              'url': url.text.trim(),
              'note': note.text.trim(),
              'version': current.version,
            },
          );
          return true;
        },
      );
      if (mounted && result == true) {
        store.message('Đã gửi link. Công việc đang chờ duyệt.');
        await load();
      }
    } finally {
      url.dispose();
      note.dispose();
    }
  }

  Future<void> reviewDeliverable(
    Issue current,
    IssueSubmission submission,
    String decision,
  ) async {
    final comment = TextEditingController();
    final approved = decision == 'APPROVE';
    try {
      final result = await showEditor<bool>(
        context,
        title: approved ? 'Duyệt bàn giao?' : 'Yêu cầu chỉnh sửa?',
        saveLabel: approved ? 'Duyệt' : 'Gửi yêu cầu',
        fields: (_, _, _) => TextFormField(
          controller: comment,
          autofocus: true,
          maxLength: 5000,
          minLines: 2,
          maxLines: 5,
          validator: approved ? null : requiredText,
          decoration: InputDecoration(
            labelText: approved
                ? 'Nhận xét (không bắt buộc)'
                : 'Nội dung cần chỉnh sửa',
          ),
        ),
        save: () async {
          await store.mutate(
            'POST',
            '/issues/${current.id}/submissions/${submission.id}/review',
            body: {'decision': decision, 'comment': comment.text.trim()},
          );
          return true;
        },
      );
      if (mounted && result == true) {
        store.message(
          approved ? 'Đã duyệt bàn giao.' : 'Đã gửi yêu cầu chỉnh sửa.',
        );
        await load();
      }
    } finally {
      comment.dispose();
    }
  }

  Future<void> openDeliverable(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null || !validLink(link)) {
      store.message('Link bàn giao không hợp lệ.', error: true);
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.start('rundll32', [
          'url.dll,FileProtocolHandler',
          uri.toString(),
        ], mode: ProcessStartMode.detached);
      } else if (Platform.isMacOS) {
        await Process.start('open', [uri.toString()]);
      } else {
        await Process.start('xdg-open', [uri.toString()]);
      }
    } catch (e) {
      store.message('Không mở được link: $e', error: true);
    }
  }

  Future<void> deleteIssue() async {
    final current = issue;
    if (current == null) return;
    if (!await confirmAction(
      context,
      title: 'Xóa ${current.key}?',
      message: 'Công việc, các công việc con và bình luận liên quan sẽ bị xóa.',
    )) {
      return;
    }
    try {
      await store.mutate(
        'DELETE',
        '/issues/${current.id}',
        query: {'version': current.version},
      );
      if (mounted) Navigator.pop(context);
      store.message('Đã xóa công việc.');
    } catch (e) {
      store.message('$e', error: true);
      await load();
    }
  }

  Future<void> editComment(IssueComment comment) async {
    final input = TextEditingController(text: comment.body);
    try {
      if (!mounted) return;
      final result = await showEditor<bool>(
        context,
        title: 'Chỉnh sửa bình luận',
        fields: (_, _, errors) => TextFormField(
          controller: input,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          maxLength: 10000,
          validator: requiredText,
          decoration: const InputDecoration(labelText: 'Bình luận'),
        ),
        save: () async {
          await store.mutate(
            'PUT',
            '/comments/${comment.id}',
            body: {'body': input.text.trim(), 'version': comment.version},
          );
          return true;
        },
      );
      if (result == true) await load();
    } finally {
      input.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 16,
    child: SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final current = issue;
          final pendingReview = submissions.any((s) => s.status == 'PENDING');
          final editable = store.canWrite && !pendingReview;
          return Column(
            children: [
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Palette.border)),
                ),
                child: Row(
                  children: [
                    Icon(
                      current?.type == 'BUG'
                          ? Icons.bug_report_outlined
                          : Icons.task_alt_rounded,
                      size: 19,
                      color: Palette.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      current?.key ?? widget.initialIssue.key,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(
                            text: current?.key ?? widget.initialIssue.key,
                          ),
                        );
                        store.message('Đã sao chép mã công việc.');
                      },
                      icon: const Icon(Icons.copy_outlined, size: 15),
                      tooltip: 'Sao chép mã',
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: loading ? null : load,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      tooltip: 'Tải lại',
                    ),
                    if (current != null && editable)
                      PopupMenuButton<String>(
                        tooltip: 'Thao tác',
                        onSelected: (action) async {
                          if (action == 'edit') {
                            if (await AppForms.issue(
                              context,
                              store,
                              value: current,
                            )) {
                              await load();
                            }
                          } else {
                            await deleteIssue();
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Chỉnh sửa công việc'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              'Xóa công việc',
                              style: TextStyle(color: Palette.red),
                            ),
                          ),
                        ],
                      ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Đóng',
                    ),
                  ],
                ),
              ),
              if (loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: current == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: ErrorPanel(
                            error ?? 'Không tìm thấy công việc.',
                            retry: load,
                          ),
                        ),
                      )
                    : Scrollbar(
                        controller: scroll,
                        child: SingleChildScrollView(
                          controller: scroll,
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (error != null) ...[
                                ErrorPanel(error!, retry: load),
                                const SizedBox(height: 16),
                              ],
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  Pill(
                                    typeNames[current.type] ?? current.type,
                                    icon: current.type == 'BUG'
                                        ? Icons.bug_report_outlined
                                        : Icons.check_box_outlined,
                                  ),
                                  Pill(
                                    priorityNames[current.priority] ??
                                        current.priority,
                                    color: Palette.priority(current.priority),
                                    icon: Icons.flag_outlined,
                                  ),
                                  if (current.parentId != null)
                                    ActionChip(
                                      label: const Text('Công việc cha'),
                                      avatar: const Icon(
                                        Icons.subdirectory_arrow_left_rounded,
                                        size: 16,
                                      ),
                                      onPressed: () async {
                                        await showIssuePanel(
                                          context,
                                          store,
                                          current.parentId!,
                                        );
                                        if (mounted) await load();
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 17),
                              SelectableText(
                                current.title,
                                style: const TextStyle(
                                  fontSize: 25,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.5,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  PopupMenuButton<String>(
                                    enabled: editable && !store.busy,
                                    onSelected: (value) async {
                                      await store.moveIssue(current, value);
                                      await load();
                                    },
                                    itemBuilder: (_) => issueStatuses
                                        .where(
                                          (s) =>
                                              s != 'IN_REVIEW' &&
                                              (s != 'DONE' ||
                                                  current.assigneeId == null),
                                        )
                                        .map(
                                          (s) => PopupMenuItem(
                                            value: s,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.circle,
                                                  size: 8,
                                                  color: Palette.status(s),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(statusNames[s]!),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    child: Pill(
                                      statusNames[current.status] ??
                                          current.status,
                                      color: Palette.status(current.status),
                                      icon: editable
                                          ? Icons.expand_more_rounded
                                          : Icons.circle_outlined,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (editable)
                                    TextButton.icon(
                                      onPressed: () async {
                                        if (await AppForms.issue(
                                          context,
                                          store,
                                          value: current,
                                        )) {
                                          await load();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Chỉnh sửa'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 25),
                              Surface(
                                padding: const EdgeInsets.all(17),
                                color: const Color(0xFFFAFBFC),
                                child: Column(
                                  children: [
                                    detail(
                                      'Người phụ trách',
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          UserAvatar(
                                            store
                                                    .member(current.assigneeId)
                                                    ?.displayName ??
                                                '',
                                            size: 27,
                                            unassigned:
                                                current.assigneeId == null,
                                          ),
                                          const SizedBox(width: 7),
                                          Text(
                                            store
                                                    .member(current.assigneeId)
                                                    ?.displayName ??
                                                'Chưa giao việc',
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    detail(
                                      'Sprint',
                                      Text(_sprintName(current.sprintId)),
                                    ),
                                    const SizedBox(height: 14),
                                    detail(
                                      'Hạn hoàn thành',
                                      Text(
                                        shortDate(current.dueDate, year: true),
                                        style: TextStyle(
                                          color: current.overdue
                                              ? Palette.red
                                              : Palette.ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    detail(
                                      'Tạo bởi',
                                      Text(
                                        store
                                                .member(current.createdBy)
                                                ?.displayName ??
                                            'Thành viên',
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    detail(
                                      'Cập nhật',
                                      Text(
                                        relativeTime(current.updatedAt),
                                        style: const TextStyle(
                                          color: Palette.muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 27),
                              const Text(
                                'Mô tả',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SelectableText(
                                current.description?.isNotEmpty == true
                                    ? current.description!
                                    : 'Chưa có mô tả. Thêm bối cảnh để cả nhóm hiểu rõ công việc.',
                                style: TextStyle(
                                  color: current.description?.isNotEmpty == true
                                      ? Palette.ink
                                      : Palette.muted,
                                  fontSize: 13,
                                  height: 1.8,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Row(
                                children: [
                                  const Icon(Icons.link_rounded, size: 18),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Bàn giao',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Pill(
                                    '${submissions.length}',
                                    color: Palette.muted,
                                  ),
                                  const Spacer(),
                                  if (editable &&
                                      current.assigneeId == store.account?.id &&
                                      current.status == 'IN_PROGRESS')
                                    FilledButton.tonalIcon(
                                      onPressed: sending || loading
                                          ? null
                                          : () => submitDeliverable(current),
                                      icon: const Icon(
                                        Icons.send_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Gửi link'),
                                    ),
                                ],
                              ),
                              if (submissions.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Text(
                                    'Người được giao chuyển công việc sang “Đang thực hiện”, rồi chọn “Gửi link” để yêu cầu duyệt.',
                                    style: TextStyle(
                                      color: Palette.muted,
                                      fontSize: 12,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ...submissions.map((submission) {
                                final pending = submission.status == 'PENDING';
                                final approved =
                                    submission.status == 'APPROVED';
                                final color = pending
                                    ? const Color(0xFF8A68C3)
                                    : approved
                                    ? Palette.primary
                                    : Palette.red;
                                final submitter =
                                    store
                                        .member(submission.submittedBy)
                                        ?.displayName ??
                                    'Thành viên';
                                return Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Surface(
                                    padding: const EdgeInsets.all(14),
                                    color: const Color(0xFFFAFBFC),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Pill(
                                              pending
                                                  ? 'Chờ duyệt'
                                                  : approved
                                                  ? 'Đã duyệt'
                                                  : 'Cần chỉnh sửa',
                                              color: color,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '$submitter · ${relativeTime(submission.createdAt)}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Palette.muted,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: SelectableText(
                                                submission.url,
                                                style: const TextStyle(
                                                  color: Palette.primary,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Mở link',
                                              onPressed: () => openDeliverable(
                                                submission.url,
                                              ),
                                              icon: const Icon(
                                                Icons.open_in_new_rounded,
                                                size: 17,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (submission.note?.isNotEmpty == true)
                                          Text(
                                            submission.note!,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              height: 1.5,
                                            ),
                                          ),
                                        if (submission
                                                .reviewComment
                                                ?.isNotEmpty ==
                                            true) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            'Nhận xét: ${submission.reviewComment}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Palette.muted,
                                            ),
                                          ),
                                        ],
                                        if (pending &&
                                            store.canManage &&
                                            store.canWrite &&
                                            !loading &&
                                            !store.busy) ...[
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            children: [
                                              FilledButton.tonalIcon(
                                                onPressed: () =>
                                                    reviewDeliverable(
                                                      current,
                                                      submission,
                                                      'APPROVE',
                                                    ),
                                                icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text('Duyệt'),
                                              ),
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    reviewDeliverable(
                                                      current,
                                                      submission,
                                                      'REQUEST_CHANGES',
                                                    ),
                                                icon: const Icon(
                                                  Icons.edit_note_rounded,
                                                  size: 17,
                                                ),
                                                label: const Text(
                                                  'Yêu cầu sửa',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(height: 28),
                              if (current.parentId == null) ...[
                                Row(
                                  children: [
                                    const Text(
                                      'Công việc con',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Pill(
                                      '${subtasks.where((s) => s.status == 'DONE').length}/${subtasks.length}',
                                      color: Palette.muted,
                                    ),
                                    const Spacer(),
                                    if (store.canWrite &&
                                        current.status != 'DONE')
                                      TextButton.icon(
                                        onPressed: () async {
                                          if (await AppForms.issue(
                                            context,
                                            store,
                                            parent: current,
                                          )) {
                                            await load();
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Thêm'),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (subtasks.isEmpty)
                                  const Text(
                                    'Chia công việc lớn thành những bước nhỏ hơn.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Palette.muted,
                                    ),
                                  ),
                                ...subtasks.map(
                                  (child) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Checkbox(
                                      value: child.status == 'DONE',
                                      onChanged:
                                          store.canWrite &&
                                              (child.assigneeId == null ||
                                                  child.closed) &&
                                              child.status != 'IN_REVIEW'
                                          ? (v) async {
                                              await store.moveIssue(
                                                child,
                                                v! ? 'DONE' : 'TODO',
                                              );
                                              await load();
                                            }
                                          : null,
                                    ),
                                    title: Text(
                                      child.title,
                                      style: TextStyle(
                                        fontSize: 13,
                                        decoration: child.status == 'DONE'
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    subtitle: Text(
                                      child.key,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Palette.muted,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                    ),
                                    onTap: () async {
                                      await showIssuePanel(
                                        context,
                                        store,
                                        child.id,
                                      );
                                      if (mounted) await load();
                                    },
                                  ),
                                ),
                                const SizedBox(height: 26),
                              ],
                              const Divider(),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  const Text(
                                    'Trao đổi',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Pill(
                                    '${comments.length}',
                                    color: Palette.muted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (comments.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 15),
                                  child: Text(
                                    'Chưa có bình luận. Bắt đầu trao đổi cùng nhóm.',
                                    style: TextStyle(
                                      color: Palette.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ...comments.map(commentCard),
                            ],
                          ),
                        ),
                      ),
              ),
              if (current != null && store.canWrite)
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Palette.border)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentInput,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 10000,
                          decoration: const InputDecoration(
                            hintText: 'Viết bình luận cho nhóm...',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: sending ? null : sendComment,
                        child: sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 19),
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
  Widget detail(String label, Widget value) => Row(
    children: [
      SizedBox(
        width: 140,
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, color: Palette.muted),
        ),
      ),
      Expanded(
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 12),
          child: value,
        ),
      ),
    ],
  );
  String _sprintName(String? id) {
    for (final s in store.sprints) {
      if (s.id == id) return s.name;
    }
    return 'Chưa xếp sprint';
  }

  Widget commentCard(IssueComment comment) {
    final author = store.member(comment.authorId)?.displayName ?? 'Thành viên';
    final editable =
        store.canWrite &&
        (comment.authorId == store.account?.id || store.canManage);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(author, size: 33),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        author,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      relativeTime(comment.createdAt),
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 10,
                      ),
                    ),
                    const Spacer(),
                    if (editable)
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_horiz_rounded, size: 18),
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await editComment(comment);
                          } else if (await confirmAction(
                            context,
                            title: 'Xóa bình luận?',
                            message:
                                'Bình luận này sẽ bị xóa khỏi cuộc trao đổi.',
                          )) {
                            try {
                              await store.mutate(
                                'DELETE',
                                '/comments/${comment.id}',
                                query: {'version': comment.version},
                              );
                              await load();
                            } catch (e) {
                              store.message('$e', error: true);
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Chỉnh sửa'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              'Xóa',
                              style: TextStyle(color: Palette.red),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  comment.body,
                  style: const TextStyle(fontSize: 13, height: 1.7),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
