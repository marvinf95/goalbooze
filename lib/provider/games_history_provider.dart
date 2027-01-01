import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/service/api_service.dart';

class GamesHistoryNotifier extends AsyncNotifier<List<Game>> {
  @override
  Future<List<Game>> build() => ref.watch(apiServiceProvider).getGames();

  /// Throws when the server refuses, leaving the list as it was.
  Future<void> deleteGame(int id) async {
    await ref.read(apiServiceProvider).deleteGame(id);
    state = AsyncData([
      for (final game in state.value ?? const <Game>[])
        if (game.id != id) game,
    ]);
  }
}

final gamesHistoryProvider =
    AsyncNotifierProvider<GamesHistoryNotifier, List<Game>>(
  GamesHistoryNotifier.new,
);

final gameByIdProvider = FutureProvider.autoDispose.family<Game, int>(
  (ref, id) => ref.watch(apiServiceProvider).getGame(id),
);
