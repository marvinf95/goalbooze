import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/provider/games_history_provider.dart';
import 'package:goalbooze/util/format.dart';
import 'package:goalbooze/widget/error_view.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final games = ref.watch(gamesHistoryProvider);
    final lastGame = games.value?.firstOrNull;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (!kIsWeb)
            IconButton(
              tooltip: 'Server einstellen',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push('/connection'),
            ),
          IconButton(
            tooltip: 'Impressum',
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.push('/legal'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/icon/goalbooze_logo.png',
                    width: 120,
                    height: 120,
                    cacheWidth: 360,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'GoalBooze',
                style: theme.textTheme.displaySmall
                    ?.copyWith(color: theme.colorScheme.primary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Das Party-Trinkspiel für Sport-Freunde',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              if (games.hasError && !games.isLoading)
                ErrorView(
                  error: games.error!,
                  onRetry: () => ref.invalidate(gamesHistoryProvider),
                )
              else
                FilledButton.icon(
                  onPressed: () => context.push('/new-game'),
                  icon: const Icon(Icons.sports_soccer, size: 20),
                  label: const Text('Neues Spiel'),
                ),
              if (lastGame != null) ...[
                const SizedBox(height: 32),
                _LastGameCard(game: lastGame),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LastGameCard extends StatelessWidget {
  final Game game;

  const _LastGameCard({required this.game});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: const Text('Letztes Spiel'),
        subtitle: Text(
          '${formatRelativeDay(game.createdAt)} · '
          '${formatGameSummary(game.players.length, game.events.length)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/history/${game.id}'),
      ),
    );
  }
}
