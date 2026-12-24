import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/state/rideflow_controller.dart';
import 'core/theme/rideflow_theme.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Hydrate saved login session, profile, active route, and workspace state BEFORE first frame
  // so switching to another app or Android process restart NEVER resets the user back to Splash/Login.
  final controller = RideFlowController(autoLoadSession: false);
  await controller.hydrateFromStorage();

  runApp(
    ProviderScope(
      overrides: [
        rideFlowProvider.overrideWith((_) => controller),
      ],
      child: RideFlowApp(controller: controller),
    ),
  );
}

class RideFlowApp extends StatefulWidget {
  final RideFlowController controller;
  const RideFlowApp({super.key, required this.controller});

  @override
  State<RideFlowApp> createState() => _RideFlowAppState();
}

class _RideFlowAppState extends State<RideFlowApp> with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createRideFlowRouter(controller: widget.controller);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Immediately persist full login session & app state whenever user switches to another app!
      widget.controller.saveFullStateNow();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RideFlow',
      debugShowCheckedModeBanner: false,
      theme: RideFlowTheme.light,
      routerConfig: _router,
    );
  }
}
