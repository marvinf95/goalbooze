import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/provider/games_history_provider.dart';
import 'package:goalbooze/theme.dart';
import 'package:goalbooze/util/format.dart';
import 'package:goalbooze/util/share_text.dart';
import 'package:goalbooze/widget/error_view.dart';
import 'package:goalbooze/widget/name_avatar.dart';
import 'package:share_plus/share_plus.dart';

final bool _hasShareSheet = !kIsWeb &&
    const {TargetPlatform.android, TargetPlatform.iOS}
        .contains(defaultTargetPlatform);

class GameOverviewScreen extends ConsumerWidget {
  final int gameId;
  final bool readOnly;

  const GameOverviewScreen({
    super.key,
    required this.gameId,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameAsync = ref.watch(gameByIdProvider(gameId));
    final game = gameAsync.value;
    // Reached via go() after a draw or a deep link, there is nothing to pop, so
    // Android's back button would close the app.
    final canPop = context.canPop();

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(readOnly ? 'Vergangenes Spiel' : 'Auslosung'),
          leading: canPop
              ? null
              : IconButton(
                  tooltip: 'Zur Startseite',
                  icon: const Icon(Icons.close),
                  onPressed: () => context.go('/'),
                ),
          actions: [
            if (game != null && game.assignments.isNotEmpty)
              IconButton(
                icon: Icon(_hasShareSheet ? Icons.share : Icons.content_copy),
                tooltip:
                    _hasShareSheet ? 'Auslosung teilen' : 'Auslosung kopieren',
                onPressed: () => _share(context, game),
              ),
          ],
        ),
        body: gameAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(gameByIdProvider(gameId)),
          ),
          data: (game) => _GameView(game: game, showRules: !readOnly),
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context, Game game) async {
    final text = buildAssignmentShareText(game);
    if (_hasShareSheet) {
      await SharePlus.instance.share(ShareParams(text: text));
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Auslosung kopiert')));
  }
}

class _GameView extends StatelessWidget {
  final Game game;
  final bool showRules;

  const _GameView({required this.game, required this.showRules});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grouped = <String, List<Assignment>>{};
    for (final a in game.assignments) {
      grouped.putIfAbsent(a.playerName, () => []).add(a);
    }
    final homeTeamByEvent = {for (final e in game.events) e.id: e.homeTeam};

    return ListView(
      // Edge-to-edge: keep the last card clear of the system navigation bar.
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final event in game.events)
          Text(
            '${event.homeTeam} – ${event.awayTeam}',
            style: theme.textTheme.titleMedium,
          ),
        const SizedBox(height: 4),
        Text(
          'Ausgelost am ${formatDateTime(game.createdAt)}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        for (final (index, entry) in grouped.entries.indexed)
          _PlayerCard(
            playerName: entry.key,
            assignments: entry.value,
            homeTeamByEvent: homeTeamByEvent,
          )
              .animate(delay: (index * 80).ms)
              .fadeIn(duration: 300.ms)
              .slideY(begin: 0.1, end: 0, curve: Curves.easeOut),
        if (showRules) const _RulesQuickRef(),
      ],
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final String playerName;
  final List<Assignment> assignments;
  final Map<int, String> homeTeamByEvent;

  const _PlayerCard({
    required this.playerName,
    required this.assignments,
    required this.homeTeamByEvent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NameAvatar(playerName),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    playerName,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final a in assignments)
              _AssignmentRow(
                assignment: a,
                isHome: homeTeamByEvent[a.eventId] == a.teamName,
              ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentRow extends StatelessWidget {
  final Assignment assignment;
  final bool isHome;

  const _AssignmentRow({required this.assignment, required this.isHome});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final position = formatPosition(assignment.position);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 4,
            backgroundColor: isHome ? AppColors.home : AppColors.away,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assignment.athleteName,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  position.isEmpty
                      ? assignment.teamName
                      : '${assignment.teamName} · $position',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RulesQuickRef extends StatelessWidget {
  const _RulesQuickRef();

  static const _rules = [
    ('⚽ Tor', '2 Schlücke'),
    ('🟥 Rote Karte', '5 Schlücke'),
    ('🧤 Gegentor für deinen Torwart', '1 Schluck'),
    ('🔄 Auswechslung', 'Du bekommst den Neuen'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Trinkregeln', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final (event, rule) in _rules)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(event)),
                    const SizedBox(width: 12),
                    Text(rule, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
