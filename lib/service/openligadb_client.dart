import 'package:dio/dio.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/league.dart';

/// Loads fixtures straight from OpenLigaDB, which is free and needs no key. It
/// has no squads or lineups.
class OpenLigaDbClient {
  final Dio _dio;

  OpenLigaDbClient({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://api.openligadb.de',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
            ));

  /// Same ids as in backend/config/config.go.
  static const _leagues = [
    (id: 1, name: '1. Bundesliga', slug: 'BL1', shortcut: 'bl1'),
    (id: 2, name: '2. Bundesliga', slug: 'BL2', shortcut: 'bl2'),
    (id: 3, name: 'Champions League', slug: 'CL', shortcut: 'ucl'),
    (id: 5, name: 'DFB Pokal', slug: 'DFB', shortcut: 'dfb'),
  ];

  List<League> leagues(int season) => [
        for (final l in _leagues)
          League(id: l.id, name: l.name, slug: l.slug, season: season),
      ];

  Future<List<SportEvent>> getEvents(int leagueId, int season) async {
    final shortcut = _leagues.firstWhere((l) => l.id == leagueId).shortcut;
    final response =
        await _dio.get<List<dynamic>>('/getmatchdata/$shortcut/$season');
    return [
      for (final match in response.data!)
        ?_parse(match as Map<String, dynamic>, leagueId),
    ];
  }

  /// Returns null for pairings that are not drawn or scheduled yet.
  SportEvent? _parse(Map<String, dynamic> match, int leagueId) {
    final home = match['team1'] as Map<String, dynamic>?;
    final away = match['team2'] as Map<String, dynamic>?;
    final date = DateTime.tryParse(match['matchDateTimeUTC'] as String? ?? '');
    final homeId = home?['teamId'] as int? ?? 0;
    final awayId = away?['teamId'] as int? ?? 0;
    if (homeId == 0 || awayId == 0 || date == null) return null;
    return SportEvent(
      id: match['matchID'] as int,
      leagueId: leagueId,
      homeTeam: home!['teamName'] as String,
      homeTeamId: homeId,
      awayTeam: away!['teamName'] as String,
      awayTeamId: awayId,
      date: date,
      status: match['matchIsFinished'] == true ? 'finished' : 'scheduled',
    );
  }
}
