import 'package:go_router/go_router.dart';
import 'package:goalbooze/screen/connection_screen.dart';
import 'package:goalbooze/screen/game_overview_screen.dart';
import 'package:goalbooze/screen/history_screen.dart';
import 'package:goalbooze/screen/home_screen.dart';
import 'package:goalbooze/screen/legal_notice_screen.dart';
import 'package:goalbooze/screen/rules_screen.dart';
import 'package:goalbooze/screen/setup_screen.dart';
import 'package:goalbooze/screen/squad_selection_screen.dart';
import 'package:goalbooze/widget/bottom_nav.dart';

class AppRouter {
  final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => ScaffoldWithBottomNav(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/rules', builder: (_, _) => const RulesScreen()),
          GoRoute(path: '/history', builder: (_, _) => const HistoryScreen()),
          GoRoute(path: '/legal', builder: (_, _) => const LegalNoticeScreen()),
        ],
      ),
      GoRoute(
        path: '/history/:id',
        redirect: _requireNumericId,
        builder: (_, state) => GameOverviewScreen(
          gameId: int.parse(state.pathParameters['id']!),
          readOnly: true,
        ),
      ),
      GoRoute(path: '/new-game', builder: (_, _) => const SetupScreen()),
      GoRoute(
        path: '/new-game/lineup',
        builder: (_, _) => const SquadSelectionScreen(),
      ),
      GoRoute(
        path: '/game/:id',
        redirect: _requireNumericId,
        builder: (_, state) => GameOverviewScreen(
          gameId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/connection',
        builder: (_, _) => const ConnectionScreen(),
      ),
    ],
  );

  static String? _requireNumericId(_, GoRouterState state) =>
      int.tryParse(state.pathParameters['id'] ?? '') == null ? '/' : null;
}
