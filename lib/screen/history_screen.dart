import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/provider/games_history_provider.dart';
import 'package:goalbooze/util/error_message.dart';
import 'package:goalbooze/util/format.dart';
import 'package:goalbooze/widget/error_view.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    // Others share the same server, so look for their games on every visit.
    Future.microtask(() {
      if (mounted) ref.invalidate(gamesHistoryProvider);
    });
  }

  Future<void> _delete(Game game) async {
    final isLocal = ref.read(isLocalProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Spiel löschen?'),
        content: Text(
          isLocal
              ? 'Das lässt sich nicht rückgängig machen.'
              : 'Das Spiel verschwindet für alle, die diesen Server nutzen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(gamesHistoryProvider.notifier).deleteGame(game.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(content: Text(describeError(e, local: isLocal))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Verlauf')),
      body: ref.watch(gamesHistoryProvider).when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () => ref.invalidate(gamesHistoryProvider),
            ),
            data: (games) => RefreshIndicator(
              onRefresh: () => ref.refresh(gamesHistoryProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (games.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 120),
                      child: Text(
                        'Noch keine Spiele.\nDein erstes Spiel erscheint hier.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final game in games)
                    _GameHistoryCard(
                      key: ValueKey(game.id),
                      game: game,
                      onDelete: () => _delete(game),
                    ),
                ],
              ),
            ),
          ),
    );
  }
}

class _GameHistoryCard extends StatelessWidget {
  final Game game;
  final VoidCallback onDelete;

  const _GameHistoryCard({
    super.key,
    required this.game,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final matches = game.events.take(2).map((e) => e.displayName).join('\n');
    final more = game.events.length - 2;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        title: Text(more > 0 ? '$matches\n+ $more weitere' : matches),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${formatRelativeDay(game.createdAt)}, ${formatTime(game.createdAt)}'
            ' · ${game.players.length} Spieler',
          ),
        ),
        trailing: IconButton(
          tooltip: 'Spiel löschen',
          icon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
        ),
        onTap: () => context.push('/history/${game.id}'),
      ),
    );
  }
}
