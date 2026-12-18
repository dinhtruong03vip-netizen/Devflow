import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';

String? requiredText(String? value) => value == null || value.trim().isEmpty
    ? 'Vui lòng điền thông tin này.'
    : null;

Future<void> perform(
  AppController store,
  Future<dynamic> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null) store.message(success);
  } catch (error) {
    store.message('$error', error: true);
  }
}

Future<T?> showEditor<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget Function(BuildContext, StateSetter, Map<String, String>)
  fields,
  required Future<T> Function() save,
  String saveLabel = 'Lưu thay đổi',
  double width = 540,
}) async {
  final form = GlobalKey<FormState>();
  var saving = false;
  String? error;
  var fieldErrors = <String, String>{};
  final route = DialogRoute<T>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> submit() async {
          if (saving || !form.currentState!.validate()) return;
          setState(() {
            saving = true;
            error = null;
            fieldErrors = {};
          });
          try {
            final result = await save();
            if (context.mounted) Navigator.pop(context, result);
          } catch (exception) {
            if (context.mounted) {
              setState(() {
                saving = false;
                error = '$exception';
                if (exception is ApiException) {
                  fieldErrors = {
                    for (final key in exception.fields.keys)
                      key: 'Thông tin chưa hợp lệ.',
                  };
                }
              });
            }
          }
        }

        return AlertDialog(
          title: Row(
            children: [
              Expanded(child: Text(title)),
              IconButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Đóng',
              ),
            ],
          ),
          content: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != null) ...[
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    fields(context, setState, fieldErrors),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      ErrorPanel(error!),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving ? null : submit,
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(saveLabel),
            ),
          ],
        );
      },
    ),
  );
  final result = await Navigator.of(
    context,
    rootNavigator: true,
  ).push<T>(route);
  await route.completed;
  return result;
}

abstract final class AppForms {
  static Future<void> workspace(
    BuildContext context,
    AppController store, {
    Workspace? value,
  }) async {
    final name = TextEditingController(text: value?.name),
        description = TextEditingController(text: value?.description);
    try {
      final result = await showEditor<bool>(
        context,
        title: value == null ? 'Tạo workspace' : 'Chỉnh sửa workspace',
        subtitle:
            'Một không gian chung để dự án, công việc và thành viên cùng kết nối.',
        fields: (_, _, errors) => Column(
          children: [
            TextFormField(
              controller: name,
              autofocus: true,
              maxLength: 150,
              validator: requiredText,
              decoration: InputDecoration(
                labelText: 'Tên workspace',
                errorText: errors['name'],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: description,
              maxLines: 3,
              maxLength: 5000,
              decoration: const InputDecoration(
                labelText: 'Mô tả (không bắt buộc)',
              ),
            ),
          ],
        ),
        save: () async {
          final data =
              await store.mutate(
                    value == null ? 'POST' : 'PUT',
                    value == null ? '/workspaces' : '/workspaces/${value.id}',
                    body: {
                      'name': name.text.trim(),
                      'description': description.text.trim().isEmpty
                          ? null
                          : description.text.trim(),
                      if (value != null) 'version': value.version,
                    },
                  )
                  as Json;
          if (value == null) {
            final w = Workspace.fromJson(data);
            await store.selectWorkspace(w);
          }
          return true;
        },
        saveLabel: value == null ? 'Tạo workspace' : 'Lưu thay đổi',
      );
      if (result == true) {
        store.message(
          value == null ? 'Đã tạo workspace.' : 'Đã cập nhật workspace.',
        );
      }
    } finally {
      name.dispose();
      description.dispose();
    }
  }

  static Future<void> project(
    BuildContext context,
    AppController store, {
    Project? value,
  }) async {
    final workspace = store.workspace;
    if (workspace == null) return;
    final name = TextEditingController(text: value?.name),
        key = TextEditingController(text: value?.key),
        description = TextEditingController(text: value?.description);
    var archived = value?.archived ?? false;
    try {
      final result = await showEditor<bool>(
        context,
        title: value == null ? 'Dự án mới' : 'Cài đặt dự án',
        fields: (_, setState, errors) => Column(
          children: [
            TextFormField(
              controller: name,
              autofocus: true,
              maxLength: 150,
              validator: requiredText,
              decoration: InputDecoration(
                labelText: 'Tên dự án',
                errorText: errors['name'],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: key,
              enabled: value == null,
              maxLength: 10,
              textCapitalization: TextCapitalization.characters,
              onChanged: (text) {
                final upper = text.toUpperCase();
                if (text != upper) {
                  key.value = key.value.copyWith(
                    text: upper,
                    selection: TextSelection.collapsed(offset: upper.length),
                  );
                }
              },
              validator: (v) =>
                  RegExp(r'^[A-Z][A-Z0-9]{1,9}$').hasMatch(v ?? '')
                  ? null
                  : 'Từ 2–10 ký tự: chữ in hoa và số, bắt đầu bằng chữ.',
              decoration: const InputDecoration(
                labelText: 'Mã dự án',
                helperText:
                    'Ví dụ APP → APP-1, APP-2. Mã không đổi sau khi tạo.',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: description,
              maxLines: 3,
              maxLength: 10000,
              decoration: const InputDecoration(labelText: 'Mô tả'),
            ),
            if (value != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lưu trữ dự án'),
                subtitle: const Text(
                  'Vẫn xem được; tạm dừng chỉnh sửa công việc.',
                  style: TextStyle(fontSize: 12),
                ),
                value: archived,
                onChanged: (v) => setState(() => archived = v),
              ),
          ],
        ),
        save: () async {
          final data =
              await store.mutate(
                    value == null ? 'POST' : 'PUT',
                    value == null
                        ? '/workspaces/${workspace.id}/projects'
                        : '/projects/${value.id}',
                    body: {
                      'name': name.text.trim(),
                      'description': description.text.trim().isEmpty
                          ? null
                          : description.text.trim(),
                      if (value == null) 'key': key.text.toUpperCase().trim(),
                      if (value != null) ...{
                        'archived': archived,
                        'version': value.version,
                      },
                    },
                  )
                  as Json;
          await store.selectProject(
            Project.fromJson(data),
            navigate: AppView.board,
          );
          return true;
        },
        saveLabel: value == null ? 'Tạo dự án' : 'Lưu thay đổi',
      );
      if (result == true) {
        store.message(
          value == null ? 'Dự án đã sẵn sàng.' : 'Đã cập nhật dự án.',
        );
      }
    } finally {
      name.dispose();
      key.dispose();
      description.dispose();
    }
  }

  static Future<bool> issue(
    BuildContext context,
    AppController store, {
    Issue? value,
    Issue? parent,
  }) async {
    final project = value == null && parent == null
        ? store.project
        : store.projectById((value ?? parent!).projectId);
    if (project == null) return false;
    final title = TextEditingController(text: value?.title),
        description = TextEditingController(text: value?.description);
    var type = value?.type ?? 'TASK', priority = value?.priority ?? 'MEDIUM';
    String? assignee = value?.assigneeId,
        sprint = value?.sprintId ?? parent?.sprintId;
    DateTime? due = value?.dueDate;
    final contributors = store.members
        .where((m) => m.role != 'VIEWER')
        .toList();
    final options = store.sprints
        .where((s) => s.status != 'COMPLETED' || s.id == sprint)
        .toList();
    if (!contributors.any((m) => m.userId == assignee)) assignee = null;
    if (!options.any((s) => s.id == sprint)) sprint = null;
    try {
      final result = await showEditor<bool>(
        context,
        width: 640,
        title: value != null
            ? 'Chỉnh sửa ${value.key}'
            : parent != null
            ? 'Thêm công việc con'
            : 'Tạo công việc',
        subtitle: parent != null
            ? 'Thuộc ${parent.key} · ${parent.title}'
            : project.name,
        fields: (context, setState, errors) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: title,
              autofocus: true,
              maxLength: 200,
              validator: requiredText,
              decoration: InputDecoration(
                labelText: 'Tên công việc',
                hintText: 'Cần làm điều gì?',
                errorText: errors['title'],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: description,
              minLines: 3,
              maxLines: 7,
              maxLength: 20000,
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                hintText: 'Bối cảnh, yêu cầu và tiêu chí hoàn thành...',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Loại'),
                    items: typeNames.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => type = v!),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: priority,
                    decoration: const InputDecoration(labelText: 'Ưu tiên'),
                    items: priorityNames.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => priority = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: contributors.any((m) => m.userId == assignee)
                  ? assignee
                  : '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Người phụ trách'),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Chưa giao việc'),
                ),
                ...contributors.map(
                  (m) => DropdownMenuItem(
                    value: m.userId,
                    child: Text(m.displayName),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => assignee = v == '' ? null : v),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: sprint ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sprint'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Chưa xếp sprint'),
                      ),
                      ...options.map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(s.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: parent != null || value?.parentId != null
                        ? null
                        : (v) => setState(() => sprint = v == '' ? null : v),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: DateField(
                    label: 'Hạn hoàn thành',
                    value: due,
                    onChanged: (v) => setState(() => due = v),
                  ),
                ),
              ],
            ),
            if (parent != null || value?.parentId != null)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Sprint được kế thừa từ công việc cha.',
                  style: TextStyle(color: Palette.muted, fontSize: 11),
                ),
              ),
          ],
        ),
        save: () async {
          await store.mutate(
            value == null ? 'POST' : 'PUT',
            value == null
                ? '/projects/${project.id}/issues'
                : '/issues/${value.id}',
            body: {
              'title': title.text.trim(),
              'description': description.text.trim().isEmpty
                  ? null
                  : description.text.trim(),
              'type': type,
              'priority': priority,
              'assigneeId': assignee,
              'sprintId': sprint,
              'dueDate': dateValue(due),
              if (value != null) 'version': value.version,
              if (parent != null) 'parentId': parent.id,
            },
          );
          return true;
        },
        saveLabel: value == null ? 'Tạo công việc' : 'Lưu thay đổi',
      );
      if (result == true) {
        store.message(
          value == null ? 'Đã tạo công việc.' : 'Đã lưu công việc.',
        );
      }
      return result == true;
    } finally {
      title.dispose();
      description.dispose();
    }
  }

  static Future<void> sprint(
    BuildContext context,
    AppController store, {
    Sprint? value,
  }) async {
    final project = store.project;
    if (project == null) return;
    final name = TextEditingController(text: value?.name),
        goal = TextEditingController(text: value?.goal);
    var start = value?.startDate ?? DateTime.now(),
        end = value?.endDate ?? DateTime.now().add(const Duration(days: 14));
    try {
      final result = await showEditor<bool>(
        context,
        title: value == null ? 'Lên kế hoạch sprint' : 'Chỉnh sửa sprint',
        fields: (_, setState, errors) => Column(
          children: [
            TextFormField(
              controller: name,
              autofocus: true,
              validator: requiredText,
              maxLength: 150,
              decoration: InputDecoration(
                labelText: 'Tên sprint',
                errorText: errors['name'],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: goal,
              maxLines: 3,
              maxLength: 5000,
              decoration: const InputDecoration(labelText: 'Mục tiêu sprint'),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: DateField(
                    label: 'Bắt đầu',
                    value: start,
                    clearable: false,
                    onChanged: (v) => setState(() => start = v!),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: DateField(
                    label: 'Kết thúc',
                    value: end,
                    clearable: false,
                    onChanged: (v) => setState(() => end = v!),
                  ),
                ),
              ],
            ),
          ],
        ),
        save: () async {
          if (DateTime(
            end.year,
            end.month,
            end.day,
          ).isBefore(DateTime(start.year, start.month, start.day))) {
            throw const ApiException(
              'Ngày kết thúc không được trước ngày bắt đầu.',
            );
          }
          await store.mutate(
            value == null ? 'POST' : 'PUT',
            value == null
                ? '/projects/${project.id}/sprints'
                : '/sprints/${value.id}',
            body: {
              'name': name.text.trim(),
              'goal': goal.text.trim().isEmpty ? null : goal.text.trim(),
              'startDate': dateValue(start),
              'endDate': dateValue(end),
              if (value != null) 'version': value.version,
            },
          );
          return true;
        },
        saveLabel: value == null ? 'Tạo sprint' : 'Lưu thay đổi',
      );
      if (result == true) store.message('Đã lưu sprint.');
    } finally {
      name.dispose();
      goal.dispose();
    }
  }

  static Future<void> addMember(
    BuildContext context,
    AppController store,
  ) async {
    final workspace = store.workspace;
    if (workspace == null) return;
    final email = TextEditingController();
    var role = 'MEMBER';
    try {
      final result = await showEditor<bool>(
        context,
        title: 'Thêm thành viên',
        subtitle:
            'Thành viên cần có tài khoản DevFlow đã đăng ký với email này.',
        fields: (_, setState, errors) => Column(
          children: [
            TextFormField(
              controller: email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              validator: (v) =>
                  v != null &&
                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())
                  ? null
                  : 'Nhập email hợp lệ.',
              decoration: InputDecoration(
                labelText: 'Email',
                errorText: errors['email'],
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: role,
              decoration: const InputDecoration(labelText: 'Vai trò'),
              items: [if (workspace.isOwner) 'ADMIN', 'MEMBER', 'VIEWER']
                  .map(
                    (r) =>
                        DropdownMenuItem(value: r, child: Text(roleNames[r]!)),
                  )
                  .toList(),
              onChanged: (v) => setState(() => role = v!),
            ),
          ],
        ),
        save: () async {
          await store.mutate(
            'POST',
            '/workspaces/${workspace.id}/members',
            body: {'email': email.text.trim(), 'role': role},
          );
          return true;
        },
        saveLabel: 'Thêm thành viên',
      );
      if (result == true) store.message('Đã thêm thành viên.');
    } finally {
      email.dispose();
    }
  }
}
