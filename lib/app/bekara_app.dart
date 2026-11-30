import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/app_update/presentation/update_gate.dart';
import '../features/notifications/application/notification_providers.dart';
import 'router.dart';
import 'security/lock_gate.dart';
import 'theme.dart';
import 'theme/theme_controller.dart';

class BekaraApp extends ConsumerWidget {
  const BekaraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeControllerProvider);
    // Reminders are cancelled on sign-out, and a notification tap is kept
    // until the home page can route it.
    ref.watch(notificationSignOutProvider);
    ref.listen(pendingNotificationTapProvider, (_, _) {});
    return MaterialApp.router(
      title: 'Bekara',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(paletteFor(settings.themeId)),
      darkTheme: buildAppTheme(malamHangat),
      themeMode: settings.themeMode,
      routerConfig: appRouter,
      builder: (context, child) => LockGate(child: UpdateGate(child: child!)),
    );
  }
}
