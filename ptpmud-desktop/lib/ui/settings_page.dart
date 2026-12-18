import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';

class SettingsPage extends StatefulWidget {
  final AppController store;
  const SettingsPage({super.key, required this.store});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final name = TextEditingController(
    text: widget.store.account?.displayName,
  );
  bool saving = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> profile() async {
    if (name.text.trim().isEmpty || name.text.trim().length > 100) {
      widget.store.message('Tên hiển thị cần từ 1 đến 100 ký tự.', error: true);
      return;
    }
    setState(() => saving = true);
    try {
      final data =
          await widget.store.mutate(
                'PUT',
                '/auth/me',
                body: {'displayName': name.text.trim()},
                reloadData: false,
              )
              as Json;
      widget.store.api.account = Account.fromJson(data);
      await widget.store.reload();
      widget.store.emit();
      widget.store.message('Đã cập nhật hồ sơ.');
    } catch (e) {
      widget.store.message('$e', error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> password() async {
    final current = TextEditingController(),
        replacement = TextEditingController(),
        confirm = TextEditingController();
    try {
      await showEditor<bool>(
        context,
        title: 'Đổi mật khẩu',
        subtitle: 'Sau khi đổi mật khẩu, tất cả thiết bị sẽ cần đăng nhập lại.',
        fields: (_, _, errors) => Column(
          children: [
            TextFormField(
              controller: current,
              obscureText: true,
              validator: requiredText,
              decoration: const InputDecoration(labelText: 'Mật khẩu hiện tại'),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: replacement,
              obscureText: true,
              validator: (v) => v == null || v.length < 8
                  ? 'Cần ít nhất 8 ký tự.'
                  : utf8.encode(v).length > 72
                  ? 'Tối đa 72 byte UTF-8.'
                  : null,
              decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: confirm,
              obscureText: true,
              validator: (v) =>
                  v == replacement.text ? null : 'Mật khẩu xác nhận chưa khớp.',
              decoration: const InputDecoration(
                labelText: 'Nhập lại mật khẩu mới',
              ),
            ),
          ],
        ),
        save: () async {
          await widget.store.changePassword(current.text, replacement.text);
          return true;
        },
        saveLabel: 'Đổi mật khẩu',
      );
    } finally {
      current.dispose();
      replacement.dispose();
      confirm.dispose();
    }
  }

  Future<void> transferOwner() async {
    final store = widget.store, workspace = widget.store.workspace;
    if (workspace == null) return;
    final options = store.members
        .where((m) => m.userId != store.account?.id)
        .toList();
    if (options.isEmpty) {
      store.message(
        'Hãy thêm ít nhất một thành viên trước khi chuyển chủ sở hữu.',
        error: true,
      );
      return;
    }
    String? selected;
    await showEditor<bool>(
      context,
      title: 'Chuyển chủ sở hữu',
      subtitle:
          'Bạn sẽ trở thành quản trị viên. Chủ sở hữu mới sẽ có toàn quyền quản lý workspace.',
      fields: (_, setState, errors) => DropdownButtonFormField<String>(
        decoration: const InputDecoration(labelText: 'Chủ sở hữu mới'),
        items: options
            .map(
              (m) => DropdownMenuItem(
                value: m.userId,
                child: Text(
                  '${m.displayName} · ${m.email}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => selected = v),
        validator: (v) => v == null ? 'Chọn một thành viên.' : null,
        isExpanded: true,
      ),
      save: () async {
        if (selected == null) throw const ApiException('Chọn một thành viên.');
        await store.mutate(
          'PUT',
          '/workspaces/${workspace.id}/owner',
          body: {'userId': selected},
        );
        return true;
      },
      saveLabel: 'Chuyển chủ sở hữu',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store,
        workspace = widget.store.workspace,
        project = widget.store.project;
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              'Cài đặt',
              'Quản lý hồ sơ, workspace và không gian làm việc của bạn.',
            ),
            const SizedBox(height: 24),
            Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  section('Hồ sơ cá nhân', Icons.person_outline_rounded),
                  const SizedBox(height: 23),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UserAvatar(store.account?.displayName ?? '', size: 62),
                      const SizedBox(width: 22),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: name,
                              maxLength: 100,
                              decoration: const InputDecoration(
                                labelText: 'Tên hiển thị',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              store.account?.email ?? '',
                              style: const TextStyle(
                                color: Palette.muted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              children: [
                                FilledButton(
                                  onPressed: saving ? null : profile,
                                  child: Text(
                                    saving ? 'Đang lưu...' : 'Lưu hồ sơ',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: password,
                                  icon: const Icon(
                                    Icons.lock_reset_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Đổi mật khẩu'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (workspace != null) ...[
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: section('Workspace', Icons.workspaces_outline),
                        ),
                        Pill(
                          roleNames[workspace.role]!,
                          color: workspace.isOwner
                              ? Palette.primary
                              : Palette.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 23),
                    Text(
                      workspace.name,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (workspace.description?.isNotEmpty == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          workspace.description!,
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 12,
                            height: 1.7,
                          ),
                        ),
                      ),
                    const SizedBox(height: 17),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        if (workspace.canManage)
                          OutlinedButton.icon(
                            onPressed: () => AppForms.workspace(
                              context,
                              store,
                              value: workspace,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Chỉnh sửa workspace'),
                          ),
                        if (workspace.isOwner)
                          OutlinedButton.icon(
                            onPressed: transferOwner,
                            icon: const Icon(
                              Icons.swap_horiz_rounded,
                              size: 17,
                            ),
                            label: const Text('Chuyển chủ sở hữu'),
                          ),
                        if (!workspace.isOwner)
                          OutlinedButton.icon(
                            onPressed: () async {
                              if (!await confirmAction(
                                context,
                                title: 'Rời ${workspace.name}?',
                                message:
                                    'Bạn sẽ không còn truy cập được các dự án trong workspace này.',
                                confirmLabel: 'Rời workspace',
                              )) {
                                return;
                              }
                              await perform(
                                store,
                                () => store.mutate(
                                  'DELETE',
                                  '/workspaces/${workspace.id}/members/${store.account!.id}',
                                ),
                                success: 'Đã rời workspace.',
                              );
                            },
                            icon: const Icon(Icons.logout_rounded, size: 17),
                            label: const Text('Rời workspace'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (project != null) ...[
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    section('Dự án đang chọn', Icons.folder_open_outlined),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Pill(project.key),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            project.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (project.archived)
                          const Pill('Đã lưu trữ', color: Palette.muted),
                      ],
                    ),
                    const SizedBox(height: 17),
                    if (store.canManage)
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => AppForms.project(
                              context,
                              store,
                              value: project,
                            ),
                            icon: const Icon(Icons.tune_rounded, size: 17),
                            label: const Text('Cài đặt dự án'),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Palette.red,
                            ),
                            onPressed: () async {
                              if (!await confirmAction(
                                context,
                                title: 'Xóa dự án ${project.name}?',
                                message:
                                    'Tất cả sprint, công việc và bình luận trong dự án sẽ bị xóa.',
                                typeToConfirm: project.name,
                              )) {
                                return;
                              }
                              await perform(
                                store,
                                () => store.mutate(
                                  'DELETE',
                                  '/projects/${project.id}',
                                ),
                                success: 'Đã xóa dự án.',
                              );
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                            ),
                            label: const Text('Xóa dự án'),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Quản trị viên workspace có thể thay đổi cài đặt dự án.',
                        style: TextStyle(color: Palette.muted, fontSize: 12),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  section('Ứng dụng', Icons.desktop_windows_outlined),
                  const SizedBox(height: 16),
                  const Text(
                    'DevFlow Desktop 1.0.0',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 7,
                        color: store.realtimeConnected
                            ? Palette.primary
                            : Palette.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          store.realtimeConnected
                              ? 'Đồng bộ trực tiếp đang hoạt động'
                              : 'Đang chờ kết nối đồng bộ trực tiếp',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Palette.muted,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: store.reload,
                        child: const Text('Đồng bộ lại'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Máy chủ: ${store.api.baseUrl}',
                    style: const TextStyle(color: Palette.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Để đổi máy chủ, đăng xuất rồi chọn “Đổi máy chủ” trên màn hình đăng nhập.',
                    style: TextStyle(fontSize: 11, color: Palette.muted),
                  ),
                ],
              ),
            ),
            if (workspace?.isOwner == true) ...[
              const SizedBox(height: 28),
              Surface(
                color: const Color(0xFFFFFAFA),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Xóa workspace',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Palette.red,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Thao tác này xóa toàn bộ dự án, sprint, công việc và thông báo liên quan. Bạn có thể chuyển chủ sở hữu nếu chỉ muốn rời nhóm.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Palette.muted,
                        height: 1.7,
                      ),
                    ),
                    const SizedBox(height: 17),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Palette.red,
                        side: BorderSide(
                          color: Palette.red.withValues(alpha: .3),
                        ),
                      ),
                      onPressed: () async {
                        if (!await confirmAction(
                          context,
                          title: 'Xóa ${workspace!.name}?',
                          message:
                              'Toàn bộ dữ liệu của workspace sẽ bị xóa và không thể khôi phục từ ứng dụng.',
                          typeToConfirm: workspace.name,
                        )) {
                          return;
                        }
                        await perform(
                          store,
                          () => store.mutate(
                            'DELETE',
                            '/workspaces/${workspace.id}',
                          ),
                          success: 'Đã xóa workspace.',
                        );
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Xóa workspace'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget section(String title, IconData icon) => Row(
    children: [
      Icon(icon, size: 19, color: Palette.muted),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
