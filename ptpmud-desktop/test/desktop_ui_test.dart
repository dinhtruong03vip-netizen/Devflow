import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:devflow_desktop/main.dart';
import 'package:devflow_desktop/core/api_client.dart';
import 'package:devflow_desktop/core/app_controller.dart';
import 'package:devflow_desktop/core/storage.dart';
import 'package:devflow_desktop/ui/issue_panel.dart';
import 'package:devflow_desktop/ui/design.dart';
import 'support/fake_backend.dart';

const capturePreviews = bool.fromEnvironment('CAPTURE_PREVIEWS');
final captureKey = GlobalKey();

Future<void> mount(
  WidgetTester tester,
  AppController store, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    RepaintBoundary(
      key: captureKey,
      child: DevFlowApp(controller: store, initialize: false),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!capturePreviews) return;
  await tester.runAsync(() async {
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final folder = Directory('.local/previews');
    await folder.create(recursive: true);
    await File(
      '${folder.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (Platform.isWindows) {
      final file = File(r'C:\Windows\Fonts\segoeui.ttf');
      if (await file.exists()) {
        final data = await file.readAsBytes();
        await (FontLoader(
          'Segoe UI',
        )..addFont(Future.value(ByteData.sublistView(data)))).load();
      }
    }
    var sdk = File(Platform.resolvedExecutable).parent;
    while (sdk.parent.path != sdk.path &&
        !Directory(
          '${sdk.path}/bin/cache/artifacts/material_fonts',
        ).existsSync()) {
      sdk = sdk.parent;
    }
    final fonts = '${sdk.path}/bin/cache/artifacts/material_fonts';
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final file = File('$fonts/${entry.value}');
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        await (FontLoader(
          entry.key,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
    }
  });
  testWidgets('login is usable on large and compact windows', (tester) async {
    final store = AppController(
      api: ApiClient(storage: MemoryStorage()),
      realtimeEnabled: false,
    )..initializing = false;
    addTearDown(store.dispose);
    await mount(tester, store);
    expect(find.byKey(const ValueKey('auth-submit')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, '01-login');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Nhập một email hợp lệ.'), findsOneWidget);
    for (final size in [
      const Size(900, 720),
      const Size(1024, 640),
      const Size(1440, 680),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Login at $size');
    }
  });
  testWidgets(
    'all desktop sections render real controller data without layout exceptions',
    (tester) async {
      final store = await FakeBackend().controller();
      addTearDown(store.dispose);
      await mount(tester, store);
      expect(find.text('Nguyễn Linh'), findsWidgets);
      expect(tester.takeException(), isNull);
      await capture(tester, '02-overview');
      for (final (view, file) in [
        (AppView.board, '03-kanban'),
        (AppView.sprints, '04-sprints'),
        (AppView.members, '05-members'),
        (AppView.inbox, '06-inbox'),
        (AppView.settings, '07-settings'),
      ]) {
        store.navigate(view);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Render $view');
        await capture(tester, file);
      }
      store.navigate(AppView.board);
      store.listMode = true;
      store.emit();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(tester, '08-list');
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('viewer cannot see create issue and management controls', (
    tester,
  ) async {
    final store = await FakeBackend(role: 'VIEWER').controller();
    addTearDown(store.dispose);
    store.navigate(AppView.board);
    await mount(tester, store);
    expect(find.byKey(const ValueKey('create-issue')), findsNothing);
    store.navigate(AppView.members);
    await tester.pumpAndSettle();
    expect(find.text('Thêm thành viên'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'creating an issue validates title then submits actual API payload',
    (tester) async {
      final backend = FakeBackend();
      final store = await backend.controller();
      addTearDown(store.dispose);
      store.navigate(AppView.board);
      await mount(tester, store);
      await tester.tap(find.byKey(const ValueKey('create-issue')));
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Tạo công việc');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng điền thông tin này.'), findsOneWidget);
      final title = find.widgetWithText(TextFormField, 'Tên công việc');
      await tester.enterText(title, 'Công việc từ giao diện');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        backend.requests
            .where((r) => r.method == 'POST' && r.url.path.endsWith('/issues'))
            .last
            .body,
        contains('Công việc từ giao diện'),
      );
      expect(
        store.issues.any((i) => i.title == 'Công việc từ giao diện'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('dragging a card calls move endpoint and refreshes Kanban', (
    tester,
  ) async {
    final backend = FakeBackend();
    final store = await backend.controller();
    addTearDown(store.dispose);
    store.navigate(AppView.board);
    await mount(tester, store);
    final source = find.text('Thiết kế giao diện đăng nhập');
    final target = find.byKey(const ValueKey('drop-IN_PROGRESS'));
    await tester.ensureVisible(source);
    final start = tester.getCenter(source), end = tester.getCenter(target);
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    expect(
      backend.requests.where((r) => r.url.path.endsWith('/move')),
      isNotEmpty,
    );
    expect(
      store.issues
          .firstWhere((i) => i.title == 'Thiết kế giao diện đăng nhập')
          .status,
      'IN_PROGRESS',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'submission validates links and retains input after an API failure',
    (tester) async {
      final backend = FakeBackend();
      final row = backend.issues[2];
      row['status'] = 'IN_PROGRESS';
      row['assigneeId'] = FakeBackend.userId;
      final store = await backend.controller();
      addTearDown(store.dispose);
      store.navigate(AppView.board);
      await mount(tester, store);
      unawaitedPanel(
        tester.element(find.byType(Brand).first),
        store,
        row['id'] as String,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Gửi link'));
      await tester.tap(find.text('Gửi link'));
      await tester.pumpAndSettle();
      final field = find.byType(TextFormField).first;
      await tester.enterText(field, 'file:///tmp');
      await tester.tap(find.text('Gửi để duyệt'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nhập một link http hoặc https hợp lệ.'),
        findsOneWidget,
      );
      backend.failurePath = "/issues/${row['id']}/submissions";
      backend.failureStatus = 400;
      await tester.enterText(field, 'https://example.org/task');
      await tester.tap(find.text('Gửi để duyệt'));
      await tester.pumpAndSettle();
      expect(find.text('https://example.org/task'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'issue detail loads comments and sends a new comment to backend',
    (tester) async {
      final backend = FakeBackend();
      final store = await backend.controller();
      addTearDown(store.dispose);
      store.navigate(AppView.board);
      await mount(tester, store);
      final context = tester.element(find.byType(Brand).first);
      unawaitedPanel(context, store, backend.issues[2]['id'] as String);
      await tester.pumpAndSettle();
      expect(find.text('Trao đổi'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, '09-issue-detail');
      final input = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'Viết bình luận cho nhóm...',
      );
      await tester.enterText(input, 'Đã kiểm tra kết nối từ Flutter.');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(
        backend.comments.any(
          (c) => c['body'] == 'Đã kiểm tra kết nối từ Flutter.',
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Đóng').first);
      await tester.pumpAndSettle();
    },
  );
}

void unawaitedPanel(BuildContext context, AppController store, String id) {
  showIssuePanel(context, store, id);
}
