import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

abstract final class Palette {
  static const ink = Color(0xFF182F36),
      muted = Color(0xFF74848B),
      primary = Color(0xFF087F74),
      mint = Color(0xFFE0F5EE),
      canvas = Color(0xFFF5F7F9),
      border = Color(0xFFE4EAED),
      sidebar = Color(0xFF152D35),
      red = Color(0xFFD24F56),
      amber = Color(0xFFBE861E);
  static Color status(String value) => switch (value) {
    'IN_PROGRESS' => const Color(0xFF3B82C4),
    'IN_REVIEW' => const Color(0xFF8A68C3),
    'DONE' => primary,
    'CANCELED' => muted,
    'BACKLOG' => const Color(0xFF8D98A4),
    _ => const Color(0xFFC39131),
  };
  static Color priority(String value) => switch (value) {
    'URGENT' => red,
    'HIGH' => const Color(0xFFDC8C43),
    'MEDIUM' => const Color(0xFF4782B0),
    _ => muted,
  };
}

ThemeData devflowTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: Palette.primary,
        brightness: Brightness.light,
      ).copyWith(
        primary: Palette.primary,
        surface: Colors.white,
        onSurface: Palette.ink,
        error: Palette.red,
      );
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: Palette.border),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Segoe UI',
    scaffoldBackgroundColor: Palette.canvas,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -1,
      ),
      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
      ),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(fontSize: 13, height: 1.5),
      bodySmall: TextStyle(fontSize: 12, color: Palette.muted, height: 1.4),
      labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFAFBFC),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: Palette.primary, width: 1.5),
      ),
      errorBorder: outline.copyWith(
        borderSide: const BorderSide(color: Palette.red),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      labelStyle: const TextStyle(fontSize: 13, color: Palette.muted),
      hintStyle: const TextStyle(fontSize: 13, color: Palette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        foregroundColor: Palette.ink,
        side: const BorderSide(color: Palette.border),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Palette.border,
      thickness: 1,
      space: 1,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: Palette.ink,
        borderRadius: BorderRadius.circular(7),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll(7),
      thumbColor: WidgetStatePropertyAll(Palette.muted.withValues(alpha: .35)),
    ),
  );
}

class Brand extends StatelessWidget {
  final bool dark, compact;
  const Brand({super.key, this.dark = false, this.compact = false});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF37B99B) : Palette.primary,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(
          Icons.stacked_bar_chart_rounded,
          color: Colors.white,
          size: 23,
        ),
      ),
      if (!compact) ...[
        const SizedBox(width: 10),
        Text(
          'DevFlow',
          style: TextStyle(
            color: dark ? Colors.white : Palette.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
      ],
    ],
  );
}

class Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.color,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      border: Border.all(color: Palette.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

class PageHeading extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> actions;
  const PageHeading(
    this.title,
    this.subtitle, {
    super.key,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: Palette.muted, fontSize: 13),
          ),
        ],
      );
      if (constraints.maxWidth < 660) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 8, children: actions),
            ],
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: heading),
          ...actions.map(
            (w) => Padding(padding: const EdgeInsets.only(left: 10), child: w),
          ),
        ],
      );
    },
  );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, {super.key, this.color = Palette.primary, this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class UserAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool unassigned;
  const UserAvatar(
    this.name, {
    super.key,
    this.size = 30,
    this.unassigned = false,
  });
  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? '?'
        : '${words.first.characters.first}${words.length > 1 ? words.last.characters.first : ''}'
              .toUpperCase();
    const colors = [
      Color(0xFFE4EEE9),
      Color(0xFFE7E8F5),
      Color(0xFFFAEBD8),
      Color(0xFFE3EEF8),
      Color(0xFFF4E3E9),
    ];
    return Tooltip(
      message: unassigned ? 'Chưa giao việc' : name,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: unassigned
              ? Palette.canvas
              : colors[name.hashCode.abs() % colors.length],
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: unassigned
            ? Icon(
                Icons.person_outline_rounded,
                size: size * .55,
                color: Palette.muted,
              )
            : Text(
                initials,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: size * .33,
                  color: Palette.ink,
                ),
              ),
      ),
    );
  }
}

class EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final Widget? action;
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Palette.mint,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: Palette.primary, size: 36),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 9),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Palette.muted, height: 1.6),
            ),
            if (action != null) ...[const SizedBox(height: 22), action!],
          ],
        ),
      ),
    ),
  );
}

class ErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback? retry;
  const ErrorPanel(this.message, {super.key, this.retry});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Palette.red.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Palette.red.withValues(alpha: .18)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, size: 19, color: Palette.red),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Palette.red, fontSize: 12),
          ),
        ),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Thử lại')),
      ],
    ),
  );
}

String shortDate(DateTime? value, {bool year = false}) => value == null
    ? 'Chưa đặt hạn'
    : DateFormat(year ? 'dd/MM/yyyy' : 'dd/MM').format(value);
String relativeTime(DateTime? value) {
  if (value == null) return '';
  final difference = DateTime.now().difference(value);
  if (difference.inMinutes < 1) return 'Vừa xong';
  if (difference.inHours < 1) return '${difference.inMinutes} phút trước';
  if (difference.inDays < 1) return '${difference.inHours} giờ trước';
  if (difference.inDays < 7) return '${difference.inDays} ngày trước';
  return shortDate(value, year: true);
}

class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = true,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () async {
      final date = await showDatePicker(
        context: context,
        initialDate: value ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (context.mounted && date != null) onChanged(date);
    },
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: value != null && clearable
            ? IconButton(
                onPressed: () => onChanged(null),
                tooltip: 'Bỏ ngày',
                icon: const Icon(Icons.close_rounded, size: 17),
              )
            : const Icon(Icons.calendar_today_outlined, size: 17),
      ),
      child: Text(
        value == null ? 'Chọn ngày' : shortDate(value, year: true),
        style: TextStyle(
          color: value == null ? Palette.muted : Palette.ink,
          fontSize: 13,
        ),
      ),
    ),
  );
}

class DonutChart extends StatelessWidget {
  final double value;
  final double size;
  const DonutChart({super.key, required this.value, this.size = 140});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _DonutPainter(value),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${value.round()}%',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
            ),
            const Text(
              'hoàn thành',
              style: TextStyle(color: Palette.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  final double value;
  _DonutPainter(this.value);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(9, 9, size.width - 18, size.height - 18);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..color = Palette.border;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value.clamp(0, 100) / 100,
        false,
        paint..color = Palette.primary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.value != value;
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Xóa',
  bool destructive = true,
  String? typeToConfirm,
}) async {
  final input = TextEditingController();
  try {
    final route = DialogRoute<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message),
                if (typeToConfirm != null) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Nhập "$typeToConfirm" để xác nhận.',
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: input,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Tên xác nhận',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: Palette.red)
                  : null,
              onPressed: typeToConfirm != null && input.text != typeToConfirm
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    final result = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(route);
    await route.completed;
    return result ?? false;
  } finally {
    input.dispose();
  }
}
