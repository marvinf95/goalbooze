import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/app.dart';
import 'package:goalbooze/provider/connection_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // In the browser the app and API share an origin and the browser itself
  // handles the login, so there is nothing to load.
  final connection =
      kIsWeb ? ServerConnection.defaults : await loadServerConnection();

  runApp(
    ProviderScope(
      // Errors are shown right away together with a retry button.
      retry: (_, _) => null,
      overrides: [initialConnectionProvider.overrideWithValue(connection)],
      child: const GoalBoozeApp(),
    ),
  );
}
