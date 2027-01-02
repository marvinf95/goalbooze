import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/model/league.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/model/team.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/router/app_router.dart';
import 'package:goalbooze/service/api_service.dart';
import 'package:goalbooze/theme.dart';

DioException httpError(int status, {String method = 'GET'}) {
  final options = RequestOptions(path: '/', method: method);
  return DioException(
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status),
  );
}

/// In-memory backend for widget tests.
class FakeApi implements ApiService {
  List<Game> games;
  List<SportEvent> events;
  List<Team> teams;
  Lineup? lineup;
  Object? error;

  Map<int, List<Athlete>>? sentHome;
  Map<int, List<Athlete>>? sentAway;

  FakeApi({
    this.games = const [],
    this.events = const [],
    this.teams = const [],
    this.lineup,
    this.error,
  });

  Future<T> _reply<T>(T value) async {
    if (error != null) throw error!;
    return value;
  }

  @override
  Future<List<Game>> getGames() => _reply(games);

  @override
  Future<Game> getGame(int id) => _reply(games.firstWhere((g) => g.id == id));

  @override
  Future<void> deleteGame(int id) => _reply(null);

  @override
  Future<List<League>> getLeagues() => _reply(const [
        League(id: 1, name: '1. Bundesliga', slug: 'BL1', season: 2026),
      ]);

  @override
  Future<List<SportEvent>> getEvents(int leagueId, int season) =>
      _reply(events);

  @override
  Future<List<Team>> getTeams(int leagueId, {int? season}) => _reply(teams);

  @override
  Future<Lineup> getEventLineup(
    int eventId, {
    required int homeTeamId,
    required int awayTeamId,
    required String homeTeam,
    required String awayTeam,
    String? date,
  }) async =>
      lineup ?? (throw httpError(502));

  @override
  Future<Game> createGame({
    required List<Player> players,
    required List<SportEvent> events,
    Map<int, List<Athlete>>? homeLineups,
    Map<int, List<Athlete>>? awayLineups,
    bool manual = false,
  }) async {
    if (error != null) throw error!;
    sentHome = homeLineups;
    sentAway = awayLineups;
    final game = Game(
      id: 99,
      createdAt: DateTime.now(),
      players: players,
      events: events,
      assignments: [
        for (final p in players)
          for (final e in events)
            Assignment(
              playerName: p.name,
              athleteName: 'Kane',
              teamName: e.homeTeam,
              eventId: e.id,
              position: 'GK',
            ),
      ],
    );
    games = [game, ...games];
    return game;
  }
}

/// The app connected to a server that [api] stands in for.
Widget testApp(FakeApi api, {GoRouter? router}) => ProviderScope(
      retry: (_, _) => null,
      overrides: [
        apiServiceProvider.overrideWithValue(api),
        initialConnectionProvider.overrideWithValue(
          const ServerConnection(baseUrl: 'https://test'),
        ),
      ],
      child: MaterialApp.router(
        theme: buildAppTheme(),
        routerConfig: router ?? AppRouter().router,
      ),
    );
