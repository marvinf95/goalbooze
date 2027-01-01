import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/team.dart';
import 'package:goalbooze/service/api_service.dart';

final teamsByLeagueProvider =
    FutureProvider.family<List<Team>, int>((ref, leagueId) async {
  final api = ref.watch(apiServiceProvider);
  return api.getTeams(leagueId);
});

/// Fetches a single team (with full squad) by loading all teams for the given
/// league. This ensures the backend squad cache is warmed before game creation.
final squadByTeamProvider =
    FutureProvider.family<Team?, ({int leagueId, int teamId})>((ref, args) async {
  if (args.teamId == 0 || args.leagueId == 0) return null;
  final teams = await ref.watch(teamsByLeagueProvider(args.leagueId).future);
  final matches = teams.where((t) => t.id == args.teamId);
  return matches.isEmpty ? null : matches.first;
});

typedef LineupArgs = ({
  int eventId,
  int homeTeamId,
  int awayTeamId,
  String homeTeam,
  String awayTeam,
  String date,
});

extension LineupArgsX on SportEvent {
  /// The key used to look up this event's live lineup via [eventLineupProvider].
  LineupArgs get lineupArgs => (
        eventId: id,
        homeTeamId: homeTeamId,
        awayTeamId: awayTeamId,
        homeTeam: homeTeam,
        awayTeam: awayTeam,
        date: date.toIso8601String(),
      );
}

/// Fetches the official starting lineup for an event (the backend looks it up
/// via AI web search). Null means there is none yet, so the caller can fall back
/// to squad selection. Not kept alive, so reopening the screen looks again.
final eventLineupProvider =
    FutureProvider.autoDispose.family<Lineup?, LineupArgs>((ref, args) async {
  try {
    final lineup = await ref.watch(apiServiceProvider).getEventLineup(
          args.eventId,
          homeTeamId: args.homeTeamId,
          awayTeamId: args.awayTeamId,
          homeTeam: args.homeTeam,
          awayTeam: args.awayTeam,
          date: args.date,
        );
    return lineup.isSquadPick ? null : lineup;
  } catch (_) {
    return null;
  }
});
