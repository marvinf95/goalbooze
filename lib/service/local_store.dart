import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps games, fixtures and athlete names on the device.
class LocalStore {
  final SharedPreferencesAsync _prefs;

  LocalStore([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const _gamesKey = 'local_games';
  static const _maxNamesPerTeam = 30;

  static String _eventsKey(int leagueId) => 'local_events_$leagueId';
  static String _namesKey(String team) => 'local_names_${_normalize(team)}';
  static String _normalize(String s) => s.trim().toLowerCase();

  Future<void> _lastWrite = Future.value();

  /// Runs read-modify-write steps one after another so none gets lost.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _lastWrite.then((_) => action());
    _lastWrite = result.then((_) {}, onError: (_) {});
    return result;
  }

  // Each game is its own entry, so a damaged one does not take the rest along.
  Future<List<String>> _rawGames() async =>
      await _prefs.getStringList(_gamesKey) ?? const [];

  Game? _decodeGame(String raw) {
    try {
      return Game.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// All readable games, newest first.
  Future<List<Game>> games() async =>
      [for (final raw in await _rawGames()) ?_decodeGame(raw)];

  /// Stores the game that [build] creates for a fresh id.
  Future<Game> addGame(Game Function(int id) build) => _exclusive(() async {
        final raw = await _rawGames();
        final ids = [for (final r in raw) _decodeGame(r)?.id ?? 0];
        final game = build(ids.fold(0, (a, b) => a > b ? a : b) + 1);
        await _prefs.setStringList(
          _gamesKey,
          [jsonEncode(game.toJson()), ...raw],
        );
        return game;
      });

  Future<void> deleteGame(int id) => _exclusive(() async {
        await _prefs.setStringList(_gamesKey, [
          for (final raw in await _rawGames())
            if (_decodeGame(raw)?.id != id) raw,
        ]);
      });

  Future<void> saveEvents(int leagueId, int season, List<SportEvent> events) =>
      _prefs.setString(
        _eventsKey(leagueId),
        jsonEncode({
          'season': season,
          'events': [for (final e in events) e.toJson()],
        }),
      );

  /// The fixtures as last saved, or null if there are none for this season.
  Future<List<SportEvent>?> events(int leagueId, int season) async {
    try {
      final raw = await _prefs.getString(_eventsKey(leagueId));
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['season'] != season) return null;
      return [
        for (final e in data['events'] as List)
          SportEvent.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return null;
    }
  }

  /// Athletes entered for [team] before, most recent first.
  Future<List<String>> names(String team) async =>
      await _prefs.getStringList(_namesKey(team)) ?? const [];

  Future<void> rememberNames(String team, Iterable<String> names) =>
      _exclusive(() async {
        final seen = <String>{};
        await _prefs.setStringList(
          _namesKey(team),
          [
            for (final name in [...names, ...await this.names(team)])
              if (seen.add(_normalize(name))) name,
          ].take(_maxNamesPerTeam).toList(),
        );
      });

  Future<void> forgetName(String team, String name) => _exclusive(() async {
        await _prefs.setStringList(_namesKey(team), [
          for (final n in await names(team))
            if (_normalize(n) != _normalize(name)) n,
        ]);
      });
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final rememberedNamesProvider =
    FutureProvider.autoDispose.family<List<String>, String>(
  (ref, team) => ref.watch(localStoreProvider).names(team),
);
