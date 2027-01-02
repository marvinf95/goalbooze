import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/router/app_router.dart';
import 'package:goalbooze/theme.dart';

final _routerProvider = Provider((ref) {
  final router = AppRouter().router;
  ref.onDispose(router.dispose);
  return router;
});

class GoalBoozeApp extends ConsumerWidget {
  const GoalBoozeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'GoalBooze',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(_routerProvider),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('de'), Locale('en')],
      locale: const Locale('de'),
      theme: buildAppTheme(),
    );
  }
}
