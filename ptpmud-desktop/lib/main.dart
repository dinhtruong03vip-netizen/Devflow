import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/app_controller.dart';
import 'ui/auth_page.dart';
import 'ui/design.dart';
import 'ui/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DevFlowApp());
}

class DevFlowApp extends StatefulWidget {
  final AppController? controller;
  final bool initialize;
  const DevFlowApp({super.key, this.controller, this.initialize = true});
  @override
  State<DevFlowApp> createState() => _DevFlowAppState();
}

class _DevFlowAppState extends State<DevFlowApp> {
  late final AppController store = widget.controller ?? AppController();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final navigator = GlobalKey<NavigatorState>();
  bool wasSignedIn = false;
  @override
  void initState() {
    super.initState();
    if (widget.initialize) store.initialize();
  }

  @override
  void dispose() {
    if (widget.controller == null) store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      if (wasSignedIn && !store.signedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          navigator.currentState?.popUntil((route) => route.isFirst);
        });
      }
      wasSignedIn = store.signedIn;
      final toast = store.takeToast();
      final error = store.toastIsError;
      if (toast != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            messenger.currentState?.showSnackBar(
              SnackBar(
                content: Text(toast),
                backgroundColor: error ? Palette.red : Palette.ink,
              ),
            );
          }
        });
      }
      return MaterialApp(
        title: 'DevFlow',
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messenger,
        theme: devflowTheme(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: _DesktopTextScaler(media.textScaler),
            ),
            child: child!,
          );
        },
        locale: const Locale('vi', 'VN'),
        supportedLocales: const [Locale('vi', 'VN'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: store.initializing
            ? const _Splash()
            : store.signedIn
            ? DesktopShell(store: store)
            : AuthPage(store: store),
      );
    },
  );
}

class _DesktopTextScaler extends TextScaler {
  final TextScaler system;
  const _DesktopTextScaler(this.system);

  @override
  double scale(double fontSize) =>
      system.scale(fontSize + (fontSize * .2).clamp(0.0, 2.0));

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _DesktopTextScaler && other.system == system;

  @override
  int get hashCode => system.hashCode;
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Brand(),
          SizedBox(height: 30),
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(height: 16),
          Text(
            'Đang chuẩn bị không gian làm việc...',
            style: TextStyle(color: Palette.muted),
          ),
        ],
      ),
    ),
  );
}
