import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/team.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/provider/game_provider.dart';
import 'package:goalbooze/provider/squads_provider.dart';
import 'package:goalbooze/theme.dart';
import 'package:goalbooze/util/format.dart';
import 'package:goalbooze/widget/bottom_action.dart';
import 'package:goalbooze/widget/name_input.dart';
import 'package:goalbooze/widget/remembered_names.dart';

const _lineupSize = 11;

class SquadSelectionScreen extends ConsumerStatefulWidget {
  const SquadSelectionScreen({super.key});

  @override
  ConsumerState<SquadSelectionScreen> createState() =>
      _SquadSelectionScreenState();
}

class _SquadSelectionScreenState extends ConsumerState<SquadSelectionScreen> {
  /// What the user picked per event. Absent means untouched.
  final Map<int, Lineup> _picks = {};

  /// Events whose official lineup the user chose to edit.
  final Set<int> _edited = {};

  /// Official lineups need a server to look them up.
  bool _canHaveOfficial(SportEvent event) =>
      !ref.read(isLocalProvider) && event.isLineupWindowOpen;

  Lineup? _official(SportEvent event) =>
      _canHaveOfficial(event) && !_edited.contains(event.id)
          ? ref.read(eventLineupProvider(event.lineupArgs)).value
          : null;

  bool _hasSquad(SportEvent event, int teamId) =>
      ref
          .read(squadByTeamProvider(
            (leagueId: event.leagueId, teamId: teamId),
          ))
          .value
          ?.squad
          .isNotEmpty ??
      false;

  /// Hands the lineup of [event] to the game, or returns what is missing.
  String? _applyLineup(SportEvent event) {
    final notifier = ref.read(gameProvider.notifier);
    final lineup = _official(event) ?? _picks[event.id];
    final home = lineup?.home ?? const [];
    final away = lineup?.away ?? const [];

    if (home.isNotEmpty && away.isNotEmpty) {
      notifier.setLineup(event.id, home, away);
      return null;
    }
    if (home.isNotEmpty || away.isNotEmpty) {
      final team = home.isEmpty ? event.homeTeam : event.awayTeam;
      return 'Wähle auch für $team Spieler aus';
    }
    // Nothing picked: the backend can only draw a lineup from a known squad or,
    // shortly before kickoff, from the official one.
    final canDraw = _canHaveOfficial(event) ||
        (_hasSquad(event, event.homeTeamId) &&
            _hasSquad(event, event.awayTeamId));
    if (!canDraw) {
      return 'Trage Spieler für ${event.homeTeam} und ${event.awayTeam} ein';
    }
    notifier.clearLineup(event.id);
    return null;
  }

  void _showMessage(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _startGame() async {
    for (final event in ref.read(gameProvider).selectedEvents) {
      final problem = _applyLineup(event);
      if (problem != null) return _showMessage(problem);
    }
    final game = await ref.read(gameProvider.notifier).createGame();
    if (!mounted) return;
    if (game != null) {
      context.go('/game/${game.id}');
    } else {
      _showMessage(ref.read(gameProvider).error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameProvider);
    final events = state.selectedEvents;

    return Scaffold(
      appBar: AppBar(title: const Text('Aufstellung')),
      body: events.isEmpty
          ? const Center(child: Text('Keine Spiele ausgewählt'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final event in events)
                  _EventLineupCard(
                    key: ValueKey(event.id),
                    event: event,
                    pick: _picks[event.id] ?? const Lineup(home: [], away: []),
                    isEdited: _edited.contains(event.id),
                    onChanged: (pick) =>
                        setState(() => _picks[event.id] = pick),
                    onEdit: (official) => setState(() {
                      _edited.add(event.id);
                      _picks[event.id] = official;
                    }),
                  ),
              ],
            ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BottomAction(
          label: state.isLoading ? 'Lose aus …' : 'Spieler auslosen',
          icon: Icons.casino_outlined,
          isLoading: state.isLoading,
          onPressed: events.isEmpty ? null : _startGame,
        ),
      ),
    );
  }
}

class _EventLineupCard extends ConsumerWidget {
  final SportEvent event;
  final Lineup pick;
  final bool isEdited;
  final ValueChanged<Lineup> onChanged;
  final ValueChanged<Lineup> onEdit;

  const _EventLineupCard({
    super.key,
    required this.event,
    required this.pick,
    required this.isEdited,
    required this.onChanged,
    required this.onEdit,
  });

  AsyncValue<Team?> _squad(WidgetRef ref, int teamId) => ref.watch(
        squadByTeamProvider((leagueId: event.leagueId, teamId: teamId)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isLocal = ref.watch(isLocalProvider);
    final windowOpen = !isLocal && event.isLineupWindowOpen;
    final lineupAsync = windowOpen
        ? ref.watch(eventLineupProvider(event.lineupArgs))
        : const AsyncValue<Lineup?>.data(null);
    final official = isEdited ? null : lineupAsync.value;
    // Loaded even when an official lineup is shown: this warms the backend's
    // squad cache, which game creation falls back to.
    final homeSquad = _squad(ref, event.homeTeamId);
    final awaySquad = _squad(ref, event.awayTeamId);
    final hasSquads = [homeSquad, awaySquad]
        .every((squad) => squad.value?.squad.isNotEmpty ?? false);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${event.homeTeam} – ${event.awayTeam}',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(formatKickoff(event.date), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (lineupAsync.isLoading) ...[
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 8),
              Text(
                'Suche die offizielle Aufstellung. Das kann eine Minute dauern.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
            ],
            if (official != null) ...[
              Row(
                children: [
                  Icon(
                    Icons.verified,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Offizielle Aufstellung',
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onEdit(official),
                    child: const Text('Anpassen'),
                  ),
                ],
              ),
              _OfficialTeam(
                name: event.homeTeam,
                athletes: official.home,
                accent: AppColors.home,
              ),
              const SizedBox(height: 12),
              _OfficialTeam(
                name: event.awayTeam,
                athletes: official.away,
                accent: AppColors.away,
              ),
            ] else ...[
              if (isLocal) ...[
                Text(
                  'Trage für beide Mannschaften ein, wen ihr ziehen könnt. '
                  'Die App merkt sich die Namen für das nächste Mal.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
              ] else if (!windowOpen && !isEdited) ...[
                Text(
                  hasSquads
                      ? 'Die offizielle Aufstellung kommt etwa eine Stunde vor '
                          'Anstoß. Ohne Auswahl ziehen wir elf Spieler aus dem '
                          'Kader.'
                      : 'Die offizielle Aufstellung kommt etwa eine Stunde vor '
                          'Anstoß.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
              ],
              _TeamPicker(
                teamName: event.homeTeam,
                squad: homeSquad,
                freeText: isEdited,
                selected: pick.home,
                onChanged: (home) =>
                    onChanged(Lineup(home: home, away: pick.away)),
                accent: AppColors.home,
              ),
              const Divider(height: 32),
              _TeamPicker(
                teamName: event.awayTeam,
                squad: awaySquad,
                freeText: isEdited,
                selected: pick.away,
                onChanged: (away) =>
                    onChanged(Lineup(home: pick.home, away: away)),
                accent: AppColors.away,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OfficialTeam extends StatelessWidget {
  final String name;
  final List<Athlete> athletes;
  final Color accent;

  const _OfficialTeam({
    required this.name,
    required this.athletes,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(athletes.map((a) => a.name).join(' · ')),
      ],
    );
  }
}

/// Picks athletes of one team: from the squad when it is known, otherwise by
/// typing names.
class _TeamPicker extends ConsumerWidget {
  final String teamName;
  final AsyncValue<Team?> squad;
  final bool freeText;
  final List<Athlete> selected;
  final ValueChanged<List<Athlete>> onChanged;
  final Color accent;

  const _TeamPicker({
    required this.teamName,
    required this.squad,
    required this.freeText,
    required this.selected,
    required this.onChanged,
    required this.accent,
  });

  Athlete _typed(String name) =>
      Athlete(id: 0, name: name, number: 0, position: '', team: teamName);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final athletes = squad.value?.squad ?? const <Athlete>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                teamName,
                style: TextStyle(color: accent, fontWeight: FontWeight.w600),
              ),
            ),
            Text('${selected.length} gewählt', style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 8),
        if (squad.isLoading && !freeText)
          const LinearProgressIndicator(minHeight: 2)
        else if (freeText || athletes.isEmpty) ...[
          if (!freeText && !ref.watch(isLocalProvider)) ...[
            Text(
              'Für diese Mannschaft gibt es keinen Kader. Trage Spieler von '
              'Hand ein.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
          ],
          NameChipsEditor(
            names: [for (final a in selected) a.name],
            onAdd: (name) => onChanged([...selected, _typed(name)]),
            onRemove: (index) => onChanged([...selected]..removeAt(index)),
          ),
          RememberedNames(
            team: teamName,
            taken: selected.map((a) => a.name),
            onAdd: (names) => onChanged([...selected, ...names.map(_typed)]),
          ),
        ] else
          _SquadChips(
            squad: athletes,
            selected: selected,
            onChanged: onChanged,
          ),
      ],
    );
  }
}

class _SquadChips extends StatelessWidget {
  final List<Athlete> squad;
  final List<Athlete> selected;
  final ValueChanged<List<Athlete>> onChanged;

  const _SquadChips({
    required this.squad,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedIds = {for (final a in selected) a.id};
    final isFull = selected.length >= _lineupSize;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          children: [
            TextButton.icon(
              onPressed: () => onChanged(
                ([...squad]..shuffle()).take(_lineupSize).toList(),
              ),
              icon: const Icon(Icons.shuffle, size: 18),
              label: const Text('Zufällige Elf'),
            ),
            if (selected.isNotEmpty)
              TextButton(
                onPressed: () => onChanged(const []),
                child: const Text('Leeren'),
              ),
          ],
        ),
        for (final group in PositionGroup.values)
          if (squad.any((a) => PositionGroup.of(a.position) == group)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(group.label, style: theme.textTheme.bodySmall),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final athlete in squad)
                  if (PositionGroup.of(athlete.position) == group)
                    FilterChip(
                      label: Text(athlete.name),
                      selected: selectedIds.contains(athlete.id),
                      onSelected:
                          isFull && !selectedIds.contains(athlete.id)
                              ? null
                              : (on) => onChanged([
                                    for (final a in selected)
                                      if (a.id != athlete.id) a,
                                    if (on) athlete,
                                  ]),
                    ),
              ],
            ),
          ],
      ],
    );
  }
}
