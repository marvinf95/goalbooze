import 'dart:math';

import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/model/league.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/model/team.dart';
import 'package:goalbooze/service/api_service.dart';
import 'package:goalbooze/service/local_store.dart';
import 'package:goalbooze/service/openligadb_client.dart';

class GameNotFoundException implements Exception {
  const GameNotFoundException();
}

/// Runs the whole game on the device. Only the fixtures need a connection.
class LocalApiService implements ApiService {
  final LocalStore _store;
  final OpenLigaDbClient _fixtures;
  final Random _random;

  LocalApiService({
    required this._store,
    required this._fixtures,
    Random? random,
  }) : _random = random ?? Random();

  @override
  Future<List<League>> getLeagues() async =>
      _fixtures.leagues(seasonForLeague(0));

  @override
  Future<List<SportEvent>> getEvents(int leagueId, int season) async {
    final List<SportEvent> events;
    try {
      events = await _fixtures.getEvents(leagueId, season);
    } catch (_) {
      final saved = await _store.events(leagueId, season);
      if (saved == null) rethrow;
      return saved;
    }
    await _store.saveEvents(leagueId, season, events);
    return events;
  }

  /// There is no key-less source for squads, so names are typed in.
  @override
  Future<List<Team>> getTeams(int leagueId, {int? season}) async => const [];

  @override
  Future<Lineup> getEventLineup(
    int eventId, {
    required int homeTeamId,
    required int awayTeamId,
    required String homeTeam,
    required String awayTeam,
    String? date,
  }) async =>
      // A squad pick means "no official lineup" to the caller.
      const Lineup(home: [], away: [], isSquadPick: true);

  @override
  Future<Game> createGame({
    required List<Player> players,
    required List<SportEvent> events,
    Map<int, List<Athlete>>? homeLineups,
    Map<int, List<Athlete>>? awayLineups,
    bool manual = false,
  }) async {
    if (players.isEmpty || events.isEmpty) {
      throw ArgumentError('players and events must not be empty');
    }
    final assignments = <Assignment>[];
    final namesByTeam = <String, List<String>>{};
    for (final event in events) {
      for (final (team, athletes) in [
        (event.homeTeam, homeLineups?[event.id]),
        (event.awayTeam, awayLineups?[event.id]),
      ]) {
        if (athletes == null || athletes.isEmpty) {
          throw ArgumentError('no athletes for $team');
        }
        namesByTeam
            .putIfAbsent(team, () => [])
            .addAll(athletes.map((a) => a.name));
        final drawn = [...athletes]..shuffle(_random);
        // Starts over when a team has fewer athletes than there are players.
        for (final (i, player) in players.indexed) {
          final athlete = drawn[i % drawn.length];
          assignments.add(Assignment(
            playerName: player.name,
            athleteName: athlete.name,
            teamName: team,
            eventId: event.id,
            position: athlete.position,
          ));
        }
      }
    }

    final game = await _store.addGame(
      (id) => Game(
        id: id,
        createdAt: DateTime.now(),
        players: players,
        events: events,
        assignments: assignments,
      ),
    );
    for (final MapEntry(key: team, value: names) in namesByTeam.entries) {
      await _store.rememberNames(team, names);
    }
    return game;
  }

  @override
  Future<List<Game>> getGames() => _store.games();

  @override
  Future<Game> getGame(int id) async {
    for (final game in await _store.games()) {
      if (game.id == id) return game;
    }
    throw const GameNotFoundException();
  }

  @override
  Future<void> deleteGame(int id) => _store.deleteGame(id);
}
