import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/provider/game_provider.dart';
import 'package:goalbooze/provider/leagues_provider.dart';
import 'package:goalbooze/theme.dart';
import 'package:goalbooze/widget/bottom_action.dart';
import 'package:goalbooze/widget/error_view.dart';
import 'package:goalbooze/widget/match_tile.dart';
import 'package:goalbooze/widget/name_avatar.dart';
import 'package:goalbooze/widget/name_input.dart';
import 'package:goalbooze/widget/remembered_names.dart';

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _selectedLeagueId = 1;

  // Manual mode: self-entered match + athletes (no football-data).
  bool _manualMode = false;
  final _homeTeamController = TextEditingController();
  final _awayTeamController = TextEditingController();
  final List<String> _homeAthletes = [];
  final List<String> _awayAthletes = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(_rebuild);
    _homeTeamController.addListener(_rebuild);
    _awayTeamController.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(gameProvider.notifier).prepareNewGame();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _homeTeamController.dispose();
    _awayTeamController.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  /// What is still missing before the game can go on, or null when ready.
  String? _missing(GameState state) {
    if (state.players.isEmpty) return 'Füge mindestens einen Spieler hinzu';
    if (!_manualMode) {
      return state.selectedEvents.isEmpty ? 'Wähle mindestens ein Spiel' : null;
    }
    if (_homeTeamController.text.trim().isEmpty ||
        _awayTeamController.text.trim().isEmpty) {
      return 'Gib beiden Mannschaften einen Namen';
    }
    if (_homeAthletes.isEmpty || _awayAthletes.isEmpty) {
      return 'Trage für beide Mannschaften Spieler ein';
    }
    return null;
  }

  Future<void> _startManualGame() async {
    final notifier = ref.read(gameProvider.notifier)
      ..setManualMatch(
        homeTeam: _homeTeamController.text,
        awayTeam: _awayTeamController.text,
        homeAthletes: _homeAthletes,
        awayAthletes: _awayAthletes,
      );
    final game = await notifier.createGame(manual: true);
    if (!mounted) return;
    if (game != null) {
      context.go('/game/${game.id}');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.read(gameProvider).error!)),
      );
    }
  }

  void _setManualMode(bool manual) {
    // A manual match replaces the selection, so neither may leak into the other.
    ref.read(gameProvider.notifier).prepareNewGame();
    setState(() => _manualMode = manual);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameProvider);
    final onPlayersTab = _tabController.index == 0;
    final missing = _missing(state);

    final Widget action;
    if (onPlayersTab) {
      action = BottomAction(
        label: _manualMode ? 'Weiter zum Match' : 'Weiter zu den Spielen',
        icon: Icons.arrow_forward,
        hint: state.players.isEmpty ? missing : null,
        onPressed: state.players.isEmpty
            ? null
            : () {
                FocusScope.of(context).unfocus();
                _tabController.animateTo(1);
              },
      );
    } else {
      action = BottomAction(
        label: _manualMode ? 'Spiel starten' : 'Weiter zur Aufstellung',
        icon: _manualMode ? Icons.sports_soccer : Icons.arrow_forward,
        hint: missing,
        isLoading: state.isLoading,
        onPressed: missing != null
            ? null
            : _manualMode
                ? _startManualGame
                : () => context.push('/new-game/lineup'),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Neues Spiel'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Spieler (${state.players.length})'),
            Tab(
              text: _manualMode
                  ? 'Match'
                  : 'Spiele (${state.selectedEvents.length})',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _PlayersTab(players: state.players),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Spielplan'),
                      icon: Icon(Icons.calendar_month, size: 18),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Eigenes Match'),
                      icon: Icon(Icons.edit, size: 18),
                    ),
                  ],
                  selected: {_manualMode},
                  onSelectionChanged: (s) => _setManualMode(s.first),
                ),
              ),
              Expanded(
                child: _manualMode
                    ? _ManualMatchForm(
                        homeTeamController: _homeTeamController,
                        awayTeamController: _awayTeamController,
                        homeAthletes: _homeAthletes,
                        awayAthletes: _awayAthletes,
                        onChanged: _rebuild,
                      )
                    : _EventsList(
                        selectedLeagueId: _selectedLeagueId,
                        onLeagueChanged: (id) =>
                            setState(() => _selectedLeagueId = id),
                      ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        // Keeps the action above the on-screen keyboard.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: action,
      ),
    );
  }
}

class _PlayersTab extends ConsumerWidget {
  final List<Player> players;

  const _PlayersTab({required this.players});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(gameProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        NameInput(hint: 'Wer spielt mit?', onAdd: notifier.addPlayer),
        const SizedBox(height: 16),
        if (players.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Text(
              'Noch niemand dabei.\n'
              'Bis zu ${GameNotifier.maxPlayers} Leute können mitspielen.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ),
        for (final player in players)
          Card(
            key: ValueKey(player.name),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: NameAvatar(player.name),
              title: Text(player.name),
              trailing: IconButton(
                tooltip: '${player.name} entfernen',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => notifier.removePlayer(player.name),
              ),
            ),
          ),
      ],
    );
  }
}

class _ManualMatchForm extends StatelessWidget {
  final TextEditingController homeTeamController;
  final TextEditingController awayTeamController;
  final List<String> homeAthletes;
  final List<String> awayAthletes;
  final VoidCallback onChanged;

  const _ManualMatchForm({
    required this.homeTeamController,
    required this.awayTeamController,
    required this.homeAthletes,
    required this.awayAthletes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Jeder aus eurer Runde bekommt zufällig einen Spieler aus jeder '
          'Mannschaft.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        _TeamCard(
          accent: AppColors.home,
          label: 'Heim',
          teamController: homeTeamController,
          athletes: homeAthletes,
          onChanged: onChanged,
        ),
        _TeamCard(
          accent: AppColors.away,
          label: 'Gast',
          teamController: awayTeamController,
          athletes: awayAthletes,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _TeamCard extends StatelessWidget {
  final Color accent;
  final String label;
  final TextEditingController teamController;
  final List<String> athletes;
  final VoidCallback onChanged;

  const _TeamCard({
    required this.accent,
    required this.label,
    required this.teamController,
    required this.athletes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: accent, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: teamController,
              decoration: const InputDecoration(hintText: 'Mannschaft'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            NameChipsEditor(
              names: athletes,
              onAdd: (name) {
                athletes.add(name);
                onChanged();
              },
              onRemove: (index) {
                athletes.removeAt(index);
                onChanged();
              },
            ),
            RememberedNames(
              team: teamController.text,
              taken: athletes,
              onAdd: (names) {
                athletes.addAll(names);
                onChanged();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EventsList extends ConsumerStatefulWidget {
  final int selectedLeagueId;
  final ValueChanged<int> onLeagueChanged;

  const _EventsList({
    required this.selectedLeagueId,
    required this.onLeagueChanged,
  });

  @override
  ConsumerState<_EventsList> createState() => _EventsListState();
}

class _EventsListState extends ConsumerState<_EventsList> {
  // When false, only games of the current day are shown.
  bool _showAll = false;

  List<SportEvent> _upcoming(List<SportEvent> events) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 3));
    return events
        .where((e) => e.date.isAfter(cutoff))
        .where((e) => !const {'finished', 'postponed', 'cancelled'}
            .contains(e.status))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leagues = ref.watch(leaguesProvider).value ?? const [];
    final eventsProvider = eventsByLeagueProvider(widget.selectedLeagueId);
    final selectedIds = ref.watch(gameProvider).selectedEventIds.toSet();

    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final league in leagues)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(league.name),
                    selected: league.id == widget.selectedLeagueId,
                    onSelected: (_) => widget.onLeagueChanged(league.id),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ref.watch(eventsProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorView(
                  error: e,
                  onRetry: () {
                    ref.invalidate(leaguesProvider);
                    ref.invalidate(eventsProvider);
                  },
                ),
                data: (events) {
                  final upcoming = _upcoming(events);
                  final now = DateTime.now();
                  final visible = _showAll
                      ? upcoming
                      : upcoming.where((e) => e.isOnSameLocalDay(now)).toList();

                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(eventsProvider.future),
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: visible.length + 1,
                      itemBuilder: (_, i) {
                        if (i < visible.length) {
                          final event = visible[i];
                          return MatchTile(
                            key: ValueKey(event.id),
                            event: event,
                            isSelected: selectedIds.contains(event.id),
                            onTap: () => ref
                                .read(gameProvider.notifier)
                                .toggleEvent(event),
                          );
                        }
                        return Column(
                          children: [
                            if (visible.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 48),
                                child: Text(
                                  upcoming.isEmpty
                                      ? 'In dieser Liga stehen keine Spiele an.'
                                      : 'Heute spielt hier niemand.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            if (upcoming.isNotEmpty)
                              TextButton(
                                onPressed: () =>
                                    setState(() => _showAll = !_showAll),
                                child: Text(
                                  _showAll
                                      ? 'Nur heutige Spiele'
                                      : 'Kommende Spiele anzeigen',
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
        ),
      ],
    );
  }
}
