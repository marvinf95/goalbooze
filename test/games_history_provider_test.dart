import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/provider/games_history_provider.dart';
import 'package:goalbooze/service/api_service.dart';

import 'fake_api.dart';

Game _game(int id) => Game(
      id: id,
      createdAt: DateTime(2027),
      players: const [],
      events: const [],
      assignments: const [],
    );

void main() {
  late FakeApi api;
  late ProviderContainer container;

  setUp(() {
    api = FakeApi(games: [_game(1), _game(2)]);
    container = ProviderContainer(
      overrides: [apiServiceProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
  });

  test('loads the games', () async {
    expect(await container.read(gamesHistoryProvider.future), hasLength(2));
  });

  test('deleteGame removes only that game', () async {
    await container.read(gamesHistoryProvider.future);
    await container.read(gamesHistoryProvider.notifier).deleteGame(1);
    expect(container.read(gamesHistoryProvider).value!.single.id, 2);
  });

  test('a failed delete keeps the list', () async {
    await container.read(gamesHistoryProvider.future);
    api.error = httpError(500);
    await expectLater(
      container.read(gamesHistoryProvider.notifier).deleteGame(1),
      throwsA(anything),
    );
    expect(container.read(gamesHistoryProvider).value, hasLength(2));
  });
}
