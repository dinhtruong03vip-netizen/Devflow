import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_controller.dart';
import 'design.dart';
import 'forms.dart';

class AuthPage extends StatefulWidget {
  final AppController store;
  const AuthPage({super.key, required this.store});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController(),
      confirmation = TextEditingController();
  bool register = false,
      remember = true,
      obscure = true,
      saving = false,
      checking = false;
  String? error, connectionMessage;
  Map<String, String> fieldErrors = {};
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
      fieldErrors = {};
    });
    try {
      await widget.store.authenticate(
        email: email.text,
        password: password.text,
        name: register ? name.text : null,
        remember: remember,
      );
    } catch (exception) {
      if (mounted) {
        setState(() {
          error = '$exception';
          if (exception is ApiException) {
            fieldErrors = {
              for (final key in exception.fields.keys)
                key: 'Vui lòng kiểm tra lại thông tin.',
            };
          }
        });
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> connectionSettings() async {
    final input = TextEditingController(text: widget.store.api.baseUrl);
    try {
      await showEditor<bool>(
        context,
        title: 'Kết nối máy chủ',
        fields: (_, _, errors) => TextFormField(
          controller: input,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Địa chỉ API',
            hintText: 'http://localhost:8080/api/v1',
          ),
          validator: (v) {
            try {
              ApiClient.normalizeServer(v ?? '');
              return null;
            } catch (e) {
              return '$e';
            }
          },
        ),
        save: () async {
          await widget.store.api.configure(input.text);
          return true;
        },
        saveLabel: 'Lưu kết nối',
      );
      if (mounted) {
        setState(() {
          connectionMessage = null;
          error = null;
        });
      }
    } finally {
      input.dispose();
    }
  }

  Future<void> checkConnection() async {
    setState(() {
      checking = true;
      connectionMessage = null;
    });
    try {
      await widget.store.api.request('GET', '/system/info', authorized: false);
      if (mounted) setState(() => connectionMessage = 'Máy chủ đã sẵn sàng.');
    } catch (e) {
      if (mounted) setState(() => connectionMessage = '$e');
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 1100 && constraints.maxHeight >= 760;
        return Row(
          children: [
            if (wide) Expanded(flex: 5, child: _WelcomeArt()),
            Expanded(
              flex: 6,
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 52 : 28,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!wide) ...[
                          const Brand(),
                          const SizedBox(height: 32),
                        ],
                        Text(
                          register ? 'Tham gia DevFlow' : 'Chào mừng trở lại!',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          register
                              ? 'Tạo tài khoản để bắt đầu làm việc cùng nhóm.'
                              : 'Đăng nhập để tiếp tục công việc của bạn.',
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 26),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEBEFF1),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              tab('Đăng nhập', false),
                              tab('Tạo tài khoản', true),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        Form(
                          key: form,
                          child: Column(
                            children: [
                              if (register) ...[
                                TextFormField(
                                  key: const ValueKey('register-name'),
                                  controller: name,
                                  textInputAction: TextInputAction.next,
                                  maxLength: 100,
                                  validator: requiredText,
                                  decoration: InputDecoration(
                                    labelText: 'Tên hiển thị',
                                    prefixIcon: const Icon(
                                      Icons.person_outline_rounded,
                                      size: 20,
                                    ),
                                    errorText: fieldErrors['displayName'],
                                  ),
                                ),
                                const SizedBox(height: 17),
                              ],
                              TextFormField(
                                key: const ValueKey('auth-email'),
                                controller: email,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                validator: (v) =>
                                    RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(v?.trim() ?? '')
                                    ? null
                                    : 'Nhập một email hợp lệ.',
                                decoration: InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'ban@congty.com',
                                  prefixIcon: const Icon(
                                    Icons.mail_outline_rounded,
                                    size: 20,
                                  ),
                                  errorText: fieldErrors['email'],
                                ),
                              ),
                              const SizedBox(height: 20),
                              TextFormField(
                                key: const ValueKey('auth-password'),
                                controller: password,
                                obscureText: obscure,
                                onFieldSubmitted: (_) {
                                  if (!register) submit();
                                },
                                textInputAction: register
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                validator: (v) {
                                  if (v == null || v.length < 8) {
                                    return 'Mật khẩu cần ít nhất 8 ký tự.';
                                  }
                                  if (utf8.encode(v).length > 72) {
                                    return 'Mật khẩu tối đa 72 byte UTF-8.';
                                  }
                                  return null;
                                },
                                decoration: InputDecoration(
                                  labelText: 'Mật khẩu',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: obscure
                                        ? 'Hiện mật khẩu'
                                        : 'Ẩn mật khẩu',
                                    onPressed: () =>
                                        setState(() => obscure = !obscure),
                                    icon: Icon(
                                      obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 19,
                                    ),
                                  ),
                                  errorText: fieldErrors['password'],
                                ),
                              ),
                              if (register) ...[
                                const SizedBox(height: 20),
                                TextFormField(
                                  controller: confirmation,
                                  obscureText: obscure,
                                  onFieldSubmitted: (_) => submit(),
                                  validator: (v) => v == password.text
                                      ? null
                                      : 'Mật khẩu xác nhận chưa khớp.',
                                  decoration: const InputDecoration(
                                    labelText: 'Nhập lại mật khẩu',
                                    prefixIcon: Icon(
                                      Icons.lock_reset_rounded,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 26,
                                    child: Checkbox(
                                      value: remember,
                                      onChanged: saving
                                          ? null
                                          : (v) =>
                                                setState(() => remember = v!),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Flexible(
                                    child: Text(
                                      'Ghi nhớ đăng nhập',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Palette.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (error != null ||
                                  widget.store.authError != null) ...[
                                const SizedBox(height: 16),
                                ErrorPanel(error ?? widget.store.authError!),
                              ],
                              const SizedBox(height: 22),
                              SizedBox(
                                width: double.infinity,
                                height: 47,
                                child: FilledButton(
                                  key: const ValueKey('auth-submit'),
                                  onPressed: saving ? null : submit,
                                  child: saving
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              register
                                                  ? 'Tạo tài khoản'
                                                  : 'Đăng nhập',
                                            ),
                                            const SizedBox(width: 10),
                                            const Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 18,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 30),
                        const Divider(),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(
                              Icons.dns_outlined,
                              size: 16,
                              color: Palette.muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                Uri.tryParse(widget.store.api.baseUrl)?.host ??
                                    'Máy chủ',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Palette.muted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: saving ? null : connectionSettings,
                              child: const Text('Đổi máy chủ'),
                            ),
                            IconButton(
                              onPressed: checking ? null : checkConnection,
                              tooltip: 'Kiểm tra kết nối',
                              icon: checking
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 18),
                            ),
                          ],
                        ),
                        if (connectionMessage != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              connectionMessage!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Palette.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
  Widget tab(String label, bool value) => Expanded(
    child: Material(
      color: register == value ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: saving
            ? null
            : () => setState(() {
                register = value;
                error = null;
                fieldErrors = {};
                form.currentState?.reset();
              }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: register == value ? Palette.ink : Palette.muted,
              fontWeight: register == value ? FontWeight.w600 : FontWeight.w400,
              fontSize: 13,
            ),
          ),
        ),
      ),
    ),
  );
}

class _DotGrid extends StatelessWidget {
  const _DotGrid();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 98,
    child: Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.filled(
        28,
        const Icon(Icons.circle, size: 3, color: Color(0x4084E8C8)),
      ),
    ),
  );
}

class _WelcomeArt extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0E2934), Color(0xFF104740), Color(0xFF126659)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(right: -130, top: -120, child: circle(420)),
        Positioned(left: -180, bottom: -220, child: circle(520)),
        const Positioned(right: 46, top: 60, child: _DotGrid()),
        const Positioned(left: 48, bottom: 40, child: _DotGrid()),
        Padding(
          padding: const EdgeInsets.fromLTRB(48, 42, 48, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Brand(dark: true),
              const Spacer(),
              Flexible(
                flex: 7,
                fit: FlexFit.tight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 540,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text.rich(
                          TextSpan(
                            text: 'Cùng lên kế hoạch.\n',
                            children: [
                              TextSpan(
                                text: 'Cùng về đích.',
                                style: TextStyle(color: Color(0xFF84E8C8)),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 45,
                            height: 1.22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.4,
                          ),
                        ),
                        const SizedBox(height: 17),
                        const Text(
                          'Phân công nhiệm vụ, theo dõi tiến độ và duyệt kết quả\nngay trên bảng công việc của nhóm.',
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.6,
                            color: Color(0xFFC1DEDA),
                          ),
                        ),
                        const SizedBox(height: 43),
                        ExcludeSemantics(child: miniBoard()),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ],
    ),
  );
  Widget circle(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: Colors.white.withValues(alpha: .045),
        width: 40,
      ),
    ),
  );
  Widget miniBoard() => Transform.rotate(
    angle: -.025,
    child: Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        boxShadow: const [
          BoxShadow(
            color: Color(0x24052023),
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
        ],
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, color, icon, task, initials) in [
            (
              'Cần làm',
              const Color(0xFFF2C778),
              Icons.lightbulb_outline_rounded,
              'Phác thảo ý tưởng',
              'AN',
            ),
            (
              'Đang làm',
              const Color(0xFF8BBEDD),
              Icons.code_rounded,
              'Tích hợp API',
              'MK',
            ),
            (
              'Hoàn thành',
              const Color(0xFF76D8AD),
              Icons.check_rounded,
              'Thiết kế logo',
              'LT',
            ),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.circle, size: 6, color: color),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .75),
                              fontSize: 11,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Container(
                      height: 108,
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(icon, size: 21, color: color),
                              const Spacer(),
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: color,
                                child: Text(
                                  initials,
                                  style: const TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Palette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            task,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 5,
                            width: 64,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: .65),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 4,
                            width: 39,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
