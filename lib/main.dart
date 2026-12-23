import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/rideflow_theme.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // RideFlow reads/writes directly to encrypted `rideflow.rfdb` in Google Drive
  // via `RfdbDriveClient` (no Firebase startup initialization required).
  runApp(const ProviderScope(child: RideFlowApp()));
}

class RideFlowApp extends StatelessWidget {
  const RideFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RideFlow',
      debugShowCheckedModeBanner: false,
      theme: RideFlowTheme.light,
      routerConfig: rideFlowRouter,
    );
  }
}
