import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/model/league.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/team.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/service/local_api_service.dart';
import 'package:goalbooze/service/local_store.dart';
import 'package:goalbooze/service/openligadb_client.dart';

/// Returns the football-data season to query for a league. A club season that
/// starts in autumn is labelled by its starting year, so before July the season
/// is the previous calendar year.
int seasonForLeague(int leagueId) {
  final now = DateTime.now();
  return now.month < 7 ? now.year - 1 : now.year;
}

/// What the app needs to run a round. Backed by the GoalBooze server or, when
/// none is connected, by the device itself.
abstract interface class ApiService {
  Future<List<League>> getLeagues();

  Future<List<SportEvent>> getEvents(int leagueId, int season);

  Future<List<Team>> getTeams(int leagueId, {int? season});

  Future<Lineup> getEventLineup(
    int eventId, {
    required int homeTeamId,
    required int awayTeamId,
    required String homeTeam,
    required String awayTeam,
    String? date,
  });

  Future<Game> createGame({
    required List<Player> players,
    required List<SportEvent> events,
    Map<int, List<Athlete>>? homeLineups,
    Map<int, List<Athlete>>? awayLineups,
    bool manual = false,
  });

  Future<List<Game>> getGames();

  Future<Game> getGame(int id);

  Future<void> deleteGame(int id);
}

class RemoteApiService implements ApiService {
  final Dio _dio;

  /// [dio] can be injected in tests; production uses a configured client.
  RemoteApiService({required String baseUrl, String? authorization, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 60),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': ?authorization,
              },
            ));

  @override
  Future<List<League>> getLeagues() async {
    final response = await _dio.get('/api/v1/leagues');
    return (response.data as List)
        .map((e) => League.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<SportEvent>> getEvents(int leagueId, int season) async {
    final response =
        await _dio.get('/api/v1/leagues/$leagueId/events?season=$season');
    return (response.data as List)
        .map((e) => SportEvent.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<Team>> getTeams(int leagueId, {int? season}) async {
    final s = season ?? seasonForLeague(leagueId);
    final response =
        await _dio.get('/api/v1/leagues/$leagueId/teams?season=$s');
    return (response.data as List)
        .map((e) => Team.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Lineup> getEventLineup(
    int eventId, {
    required int homeTeamId,
    required int awayTeamId,
    required String homeTeam,
    required String awayTeam,
    String? date,
  }) async {
    final params = {
      'home_team_id': homeTeamId,
      'away_team_id': awayTeamId,
      'home_team': homeTeam,
      'away_team': awayTeam,
      'date': ?date,
    };
    final response =
        await _dio.get('/api/v1/events/$eventId/lineup', queryParameters: params);
    return Lineup.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<Game> createGame({
    required List<Player> players,
    required List<SportEvent> events,
    Map<int, List<Athlete>>? homeLineups,
    Map<int, List<Athlete>>? awayLineups,
    bool manual = false,
  }) async {
    final eventsPayload = events.map((e) {
      final payload = <String, dynamic>{
        'id': e.id,
        'league_id': e.leagueId,
        'home_team': e.homeTeam,
        'home_team_id': e.homeTeamId,
        'away_team': e.awayTeam,
        'away_team_id': e.awayTeamId,
        // Always send UTC so the string carries a timezone (…Z); the Go backend
        // parses strictly as RFC3339, which requires an offset. A local
        // DateTime (e.g. DateTime.now()) would serialize without one and 400.
        'date': e.date.toUtc().toIso8601String(),
        if (manual) 'manual': true,
      };
      if (homeLineups != null && homeLineups.containsKey(e.id)) {
        payload['home_lineup'] =
            homeLineups[e.id]!.map((a) => a.toJson()).toList();
      }
      if (awayLineups != null && awayLineups.containsKey(e.id)) {
        payload['away_lineup'] =
            awayLineups[e.id]!.map((a) => a.toJson()).toList();
      }
      return payload;
    }).toList();

    final response = await _dio.post('/api/v1/games', data: {
      'players': players.map((p) => p.toJson()).toList(),
      'events': eventsPayload,
    });
    return Game.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<List<Game>> getGames() async {
    final response = await _dio.get('/api/v1/games');
    return (response.data as List)
        .map((e) => Game.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Game> getGame(int id) async {
    final response = await _dio.get('/api/v1/games/$id');
    return Game.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteGame(int id) async {
    await _dio.delete('/api/v1/games/$id');
  }
}

final apiServiceProvider = Provider<ApiService>((ref) {
  final connection = ref.watch(connectionProvider);
  if (connection == null) {
    return LocalApiService(
      store: ref.watch(localStoreProvider),
      fixtures: OpenLigaDbClient(),
    );
  }
  return RemoteApiService(
    baseUrl: connection.baseUrl,
    authorization: connection.authorization,
  );
});
