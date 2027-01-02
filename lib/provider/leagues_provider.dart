import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/league.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/service/api_service.dart';

final leaguesProvider = FutureProvider<List<League>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getLeagues();
});

/// Keeps fixtures once loaded. A failure is dropped with the screen, so coming
/// back tries again.
final eventsByLeagueProvider = FutureProvider.autoDispose
    .family<List<SportEvent>, int>((ref, leagueId) async {
  final api = ref.watch(apiServiceProvider);
  final events = await api.getEvents(leagueId, seasonForLeague(leagueId));
  ref.keepAlive();
  return events;
});
