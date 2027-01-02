import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/provider/games_history_provider.dart';
import 'package:goalbooze/service/api_service.dart';
import 'package:goalbooze/util/error_message.dart';

class GameState {
  final List<Player> players;
  final List<SportEvent> selectedEvents;
  final Map<int, List<Athlete>> homeLineups;
  final Map<int, List<Athlete>> awayLineups;
  final Game? currentGame;
  final bool isLoading;
  final String? error;

  const GameState({
    this.players = const [],
    this.selectedEvents = const [],
    this.homeLineups = const {},
    this.awayLineups = const {},
    this.currentGame,
    this.isLoading = false,
    this.error,
  });

  GameState copyWith({
    List<Player>? players,
    List<SportEvent>? selectedEvents,
    Map<int, List<Athlete>>? homeLineups,
    Map<int, List<Athlete>>? awayLineups,
    Game? currentGame,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return GameState(
      players: players ?? this.players,
      selectedEvents: selectedEvents ?? this.selectedEvents,
      homeLineups: homeLineups ?? this.homeLineups,
      awayLineups: awayLineups ?? this.awayLineups,
      currentGame: currentGame ?? this.currentGame,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  List<int> get selectedEventIds => selectedEvents.map((e) => e.id).toList();
}

class GameNotifier extends Notifier<GameState> {
  ApiService get _api => ref.read(apiServiceProvider);

  @override
  GameState build() {
    // Match ids differ between servers, so a selection does not survive a
    // switch.
    ref.listen(connectionProvider, (_, _) => prepareNewGame());
    return const GameState();
  }

  static const maxPlayers = 10;

  /// Adds a player and returns null, or returns why that was not possible.
  String? addPlayer(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Gib einen Namen ein';
    if (state.players.length >= maxPlayers) {
      return 'Mehr als $maxPlayers Spieler gehen nicht';
    }
    final key = trimmed.toLowerCase();
    if (state.players.any((p) => p.name.toLowerCase() == key)) {
      return '$trimmed ist schon dabei';
    }
    state = state.copyWith(players: [...state.players, Player(name: trimmed)]);
    return null;
  }

  void removePlayer(String name) {
    state = state.copyWith(
      players: state.players.where((p) => p.name != name).toList(),
    );
  }

  void toggleEvent(SportEvent event) {
    final current = [...state.selectedEvents];
    final exists = current.any((e) => e.id == event.id);
    if (exists) {
      current.removeWhere((e) => e.id == event.id);
    } else {
      if (current.length >= 10) return;
      current.add(event);
    }
    state = state.copyWith(selectedEvents: current);
  }

  /// Drops the lineup of an event so the backend picks one.
  void clearLineup(int eventId) {
    state = state.copyWith(
      homeLineups: {...state.homeLineups}..remove(eventId),
      awayLineups: {...state.awayLineups}..remove(eventId),
    );
  }

  void setLineup(int eventId, List<Athlete> home, List<Athlete> away) {
    final newHome = Map<int, List<Athlete>>.from(state.homeLineups);
    final newAway = Map<int, List<Athlete>>.from(state.awayLineups);
    newHome[eventId] = home;
    newAway[eventId] = away;
    state = state.copyWith(homeLineups: newHome, awayLineups: newAway);
  }

  /// Builds a fully manual match (self-entered teams + athlete names) as the
  /// single selected event. Athlete names are turned into [Athlete]s; positions
  /// and numbers are left empty. Used by the manual setup mode.
  static const manualEventId = -1;

  void setManualMatch({
    required String homeTeam,
    required String awayTeam,
    required List<String> homeAthletes,
    required List<String> awayAthletes,
  }) {
    List<Athlete> toAthletes(List<String> names, String team) {
      final cleaned = names.map((n) => n.trim()).where((n) => n.isNotEmpty);
      var i = 0;
      return cleaned
          .map((n) => Athlete(
                id: manualEventId * 1000 - (i++),
                name: n,
                number: 0,
                position: '',
                team: team,
              ))
          .toList();
    }

    final event = SportEvent(
      id: manualEventId,
      leagueId: 0,
      homeTeam: homeTeam.trim(),
      awayTeam: awayTeam.trim(),
      date: DateTime.now().toUtc(),
      status: 'manual',
    );

    state = state.copyWith(
      selectedEvents: [event],
      homeLineups: {manualEventId: toAthletes(homeAthletes, homeTeam.trim())},
      awayLineups: {manualEventId: toAthletes(awayAthletes, awayTeam.trim())},
    );
  }

  /// Returns the created game, or null with [GameState.error] set.
  Future<Game?> createGame({bool manual = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final game = await _api.createGame(
        players: state.players,
        events: state.selectedEvents,
        homeLineups: state.homeLineups.isEmpty ? null : state.homeLineups,
        awayLineups: state.awayLineups.isEmpty ? null : state.awayLineups,
        manual: manual,
      );
      state = state.copyWith(currentGame: game, isLoading: false);
      ref.invalidate(gamesHistoryProvider);
      return game;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: describeError(e, local: ref.read(isLocalProvider)),
      );
      return null;
    }
  }

  void reset() {
    state = const GameState();
  }

  /// Clears matches and lineups but keeps the group for the next round.
  void prepareNewGame() {
    state = GameState(players: state.players);
  }
}

final gameProvider =
    NotifierProvider<GameNotifier, GameState>(GameNotifier.new);
