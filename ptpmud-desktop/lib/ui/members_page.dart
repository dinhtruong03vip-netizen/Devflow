import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import 'design.dart';
import 'forms.dart';

class MembersPage extends StatefulWidget {
  final AppController store;
  const MembersPage({super.key, required this.store});
  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final store = widget.store, workspace = widget.store.workspace;
    final rows = store.members
        .where(
          (m) => '${m.displayName} ${m.email}'.toLowerCase().contains(
            query.toLowerCase(),
          ),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeading(
          'Thành viên',
          '${store.members.length} người cùng xây dựng ${workspace?.name ?? 'workspace'}',
          actions: [
            if (store.canManage)
              FilledButton.icon(
                onPressed: () => AppForms.addMember(context, store),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Thêm thành viên'),
              ),
          ],
        ),
        const SizedBox(height: 23),
        SizedBox(
          width: 330,
          child: TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              hintText: 'Tìm theo tên hoặc email',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: rows.isEmpty
              ? const EmptyPanel(
                  icon: Icons.people_outline_rounded,
                  title: 'Không tìm thấy thành viên',
                  message: 'Thử một tên hoặc địa chỉ email khác.',
                )
              : LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: math.max(720, constraints.maxWidth),
                        child: Surface(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 15,
                                ),
                                color: const Color(0xFFFAFBFC),
                                child: const Row(
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: Text(
                                        'THÀNH VIÊN',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Palette.muted,
                                          letterSpacing: .7,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        'VAI TRÒ',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Palette.muted,
                                          letterSpacing: .7,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 50),
                                  ],
                                ),
                              ),
                              ...rows.map((member) {
                                final self = member.userId == store.account?.id;
                                final canManageRole =
                                    store.canManage &&
                                    member.role != 'OWNER' &&
                                    (workspace!.isOwner ||
                                        member.role != 'ADMIN');
                                final canRemove =
                                    member.role != 'OWNER' &&
                                    (self || canManageRole);
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 16,
                                  ),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: Palette.border),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: Row(
                                          children: [
                                            UserAvatar(
                                              member.displayName,
                                              size: 39,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          member.displayName,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                fontSize: 13,
                                                              ),
                                                        ),
                                                      ),
                                                      if (self)
                                                        const Padding(
                                                          padding:
                                                              EdgeInsets.only(
                                                                left: 7,
                                                              ),
                                                          child: Pill(
                                                            'Bạn',
                                                            color:
                                                                Palette.muted,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    member.email,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Palette.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: canManageRole
                                              ? DropdownButtonHideUnderline(
                                                  child: DropdownButton<String>(
                                                    value: member.role,
                                                    style: const TextStyle(
                                                      fontFamily: 'Segoe UI',
                                                      fontSize: 12,
                                                      color: Palette.ink,
                                                    ),
                                                    icon: const Icon(
                                                      Icons.expand_more_rounded,
                                                      size: 17,
                                                    ),
                                                    items:
                                                        [
                                                              if (workspace
                                                                  .isOwner)
                                                                'ADMIN',
                                                              'MEMBER',
                                                              'VIEWER',
                                                            ]
                                                            .map(
                                                              (
                                                                r,
                                                              ) => DropdownMenuItem(
                                                                value: r,
                                                                child: Text(
                                                                  roleNames[r]!,
                                                                ),
                                                              ),
                                                            )
                                                            .toList(),
                                                    onChanged: store.busy
                                                        ? null
                                                        : (role) async {
                                                            if (role == null ||
                                                                role ==
                                                                    member
                                                                        .role) {
                                                              return;
                                                            }
                                                            if (role ==
                                                                    'VIEWER' &&
                                                                !await confirmAction(
                                                                  context,
                                                                  title:
                                                                      'Đổi sang quyền chỉ xem?',
                                                                  message:
                                                                      'Các công việc đang giao cho ${member.displayName} sẽ được bỏ người phụ trách.',
                                                                  confirmLabel:
                                                                      'Đổi vai trò',
                                                                  destructive:
                                                                      false,
                                                                )) {
                                                              return;
                                                            }
                                                            await perform(
                                                              store,
                                                              () => store.mutate(
                                                                'PUT',
                                                                '/workspaces/${workspace.id}/members/${member.userId}',
                                                                body: {
                                                                  'role': role,
                                                                },
                                                              ),
                                                              success:
                                                                  'Đã cập nhật vai trò.',
                                                            );
                                                          },
                                                  ),
                                                )
                                              : Pill(
                                                  roleNames[member.role]!,
                                                  color: member.role == 'OWNER'
                                                      ? Palette.primary
                                                      : Palette.muted,
                                                  icon: member.role == 'OWNER'
                                                      ? Icons
                                                            .verified_user_outlined
                                                      : null,
                                                ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 50,
                                        child: canRemove
                                            ? IconButton(
                                                tooltip: self
                                                    ? 'Rời workspace'
                                                    : 'Xóa khỏi workspace',
                                                icon: Icon(
                                                  self
                                                      ? Icons.logout_rounded
                                                      : Icons
                                                            .person_remove_outlined,
                                                  size: 18,
                                                  color: Palette.muted,
                                                ),
                                                onPressed: () async {
                                                  if (!await confirmAction(
                                                    context,
                                                    title: self
                                                        ? 'Rời workspace?'
                                                        : 'Xóa thành viên?',
                                                    message: self
                                                        ? 'Bạn sẽ mất quyền truy cập các dự án trong workspace này.'
                                                        : '${member.displayName} sẽ mất quyền truy cập. Các công việc đang giao sẽ được bỏ người phụ trách.',
                                                    confirmLabel: self
                                                        ? 'Rời workspace'
                                                        : 'Xóa thành viên',
                                                  )) {
                                                    return;
                                                  }
                                                  await perform(
                                                    store,
                                                    () => store.mutate(
                                                      'DELETE',
                                                      '/workspaces/${workspace!.id}/members/${member.userId}',
                                                    ),
                                                    success: self
                                                        ? 'Đã rời workspace.'
                                                        : 'Đã xóa thành viên.',
                                                  );
                                                },
                                              )
                                            : null,
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 15),
        const Text(
          'OWNER: toàn quyền · ADMIN: quản lý dự án · MEMBER: làm việc cùng nhóm · VIEWER: chỉ xem',
          style: TextStyle(color: Palette.muted, fontSize: 10),
        ),
      ],
    );
  }
}
