import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/game.dart';
import 'package:goalbooze/model/player.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/provider/game_provider.dart';
import 'package:goalbooze/router/app_router.dart';
import 'package:goalbooze/service/api_service.dart';
import 'package:goalbooze/service/local_api_service.dart';
import 'package:goalbooze/service/local_store.dart';
import 'package:goalbooze/service/openligadb_client.dart';
import 'package:goalbooze/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Map<String, dynamic> _match(
  int id, {
  int homeId = 1,
  Object? date,
  bool finished = false,
}) =>
    {
      'matchID': id,
      'matchDateTimeUTC': date ?? '2026-08-28T18:30:00Z',
      'matchIsFinished': finished,
      'team1': {'teamId': homeId, 'teamName': 'Rot'},
      'team2': {'teamId': 2, 'teamName': 'Blau'},
    };

/// OpenLigaDB that answers with [matches], or is unreachable when null.
class _Fixtures {
  List<Map<String, dynamic>>? matches;
  final paths = <String>[];

  _Fixtures([this.matches]);

  OpenLigaDbClient get client {
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      paths.add(options.path);
      matches == null
          ? handler.reject(DioException.connectionError(
              requestOptions: options,
              reason: 'offline',
            ))
          : handler.resolve(Response(
              requestOptions: options,
              statusCode: 200,
              data: matches as List<dynamic>,
            ));
    }));
    return OpenLigaDbClient(dio: dio);
  }
}

LocalApiService _service([_Fixtures? fixtures]) => LocalApiService(
      store: LocalStore(),
      fixtures: (fixtures ?? _Fixtures()).client,
    );

final _event = SportEvent(
  id: 7,
  leagueId: 1,
  homeTeam: 'Rot',
  homeTeamId: 1,
  awayTeam: 'Blau',
  awayTeamId: 2,
  date: DateTime.utc(2027, 1, 9, 14, 30),
  status: 'scheduled',
);

List<Athlete> _athletes(List<String> names) => [
      for (final n in names)
        Athlete(id: 0, name: n, number: 0, position: '', team: ''),
    ];

Future<Game> _play(
  LocalApiService api, {
  List<String> players = const ['Max', 'Mia', 'Tom'],
  List<String> home = const ['Anna', 'Lena'],
  List<String> away = const ['Ben'],
}) =>
    api.createGame(
      players: [for (final p in players) Player(name: p)],
      events: [_event],
      homeLineups: {7: _athletes(home)},
      awayLineups: {7: _athletes(away)},
    );

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('fixtures', () {
    test('parses matches and skips pairings that are not fixed yet', () async {
      final fixtures = _Fixtures([
        _match(1),
        _match(2, finished: true),
        _match(3, homeId: 0),
        _match(4, date: ''),
      ]);

      final events = await _service(fixtures).getEvents(3, 2026);

      expect(fixtures.paths, ['/getmatchdata/ucl/2026']);
      expect([for (final e in events) e.id], [1, 2]);
      expect(events.first.homeTeam, 'Rot');
      expect(events.first.leagueId, 3);
      expect(events.first.date, DateTime.utc(2026, 8, 28, 18, 30));
      expect([for (final e in events) e.status], ['scheduled', 'finished']);
    });

    test('falls back to the last known ones when offline', () async {
      final fixtures = _Fixtures([_match(1)]);
      await _service(fixtures).getEvents(1, 2026);
      fixtures.matches = null;

      final events = await _service(fixtures).getEvents(1, 2026);

      expect(events.single.awayTeam, 'Blau');
      // Neither another season nor another league may be passed off as this one.
      expect(
        _service(fixtures).getEvents(1, 2027),
        throwsA(isA<DioException>()),
      );
      expect(
        _service(fixtures).getEvents(2, 2026),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('draw', () {
    test('gives everyone one athlete per team, even with too few', () async {
      final game = await _play(_service());

      for (final name in ['Max', 'Mia', 'Tom']) {
        final own = game.assignments.where((a) => a.playerName == name);
        expect([for (final a in own) a.teamName], ['Rot', 'Blau']);
      }
      final home = game.assignments.where((a) => a.teamName == 'Rot');
      expect({for (final a in home) a.athleteName}, {'Anna', 'Lena'});
    });

    test('never repeats an athlete while there are enough', () async {
      for (var i = 0; i < 20; i++) {
        final game = await _play(_service(), home: ['A', 'B', 'C', 'D']);
        final home = game.assignments.where((a) => a.teamName == 'Rot');
        expect({for (final a in home) a.athleteName}, hasLength(3));
      }
    });

    test('refuses a match without athletes', () async {
      final api = _service();
      await expectLater(_play(api, away: []), throwsArgumentError);
      expect(await api.getGames(), isEmpty);
    });
  });

  group('storage', () {
    test('games survive a restart, newest first, and can be deleted', () async {
      final first = await _play(_service());
      final second = await _play(_service(), players: ['Ina']);

      final api = _service();
      expect([for (final g in await api.getGames()) g.id],
          [second.id, first.id]);
      final loaded = await api.getGame(first.id);
      expect(loaded.toJson(), first.toJson());

      await api.deleteGame(first.id);
      expect((await api.getGames()).single.id, second.id);
      expect(api.getGame(first.id), throwsA(isA<GameNotFoundException>()));
    });

    test('parallel writes do not overwrite each other', () async {
      final api = _service();
      await Future.wait([for (var i = 0; i < 5; i++) _play(api)]);
      expect({for (final g in await api.getGames()) g.id}, hasLength(5));
    });

    test('a damaged entry does not hide the others', () async {
      await _play(_service());
      final prefs = SharedPreferencesAsync();
      final raw = (await prefs.getStringList('local_games'))!;
      await prefs.setStringList('local_games', ['{broken', ...raw]);

      expect(await _service().getGames(), hasLength(1));
      await _play(_service());
      expect(await _service().getGames(), hasLength(2));
    });

    test('names are remembered per team without duplicates', () async {
      final store = LocalStore();
      await _play(_service());
      await store.rememberNames(' rot ', ['anna', 'Eva']);

      expect(await store.names('Rot'), ['anna', 'Eva', 'Lena']);
      await store.forgetName('Rot', 'Eva');
      expect(await store.names('Rot'), ['anna', 'Lena']);
      expect(await store.names('Blau'), ['Ben']);
    });
  });

  group('choice of source', () {
    test('a fresh install needs no server', () async {
      expect(await loadServerConnection(), isNull);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(apiServiceProvider), isA<LocalApiService>());
    });

    test('a saved login stays in use until it is disconnected', () async {
      final prefs = SharedPreferencesAsync();
      await prefs.setString('server_url', 'https://example.org');
      await prefs.setString('server_user', 'u');
      await prefs.setString('server_password', 'p');
      final container = ProviderContainer(overrides: [
        initialConnectionProvider
            .overrideWithValue(await loadServerConnection()),
      ]);
      addTearDown(container.dispose);
      expect(container.read(apiServiceProvider), isA<RemoteApiService>());
      container.read(gameProvider.notifier)
        ..addPlayer('Max')
        ..toggleEvent(_event);

      await _play(_service());
      await container.read(connectionProvider.notifier).disconnect();

      expect(container.read(apiServiceProvider), isA<LocalApiService>());
      expect(container.read(gameProvider).selectedEvents, isEmpty);
      expect(container.read(gameProvider).players.single.name, 'Max');
      expect(await prefs.getString('server_password'), isNull);
      expect(await loadServerConnection(), isNull);
      // The local history is not part of the login.
      expect(await _service().getGames(), hasLength(1));
    });
  });

  group('screens', () {
    Future<void> start(WidgetTester tester, _Fixtures fixtures) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [apiServiceProvider.overrideWithValue(_service(fixtures))],
        child: MaterialApp.router(
          theme: buildAppTheme(),
          routerConfig: AppRouter().router,
        ),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    Future<void> enter(WidgetTester tester, Finder field, String text) async {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    Future<void> openMatches(WidgetTester tester) async {
      await tap(tester, 'Neues Spiel');
      await enter(tester, find.byType(TextField), 'Max');
      await tap(tester, 'Weiter zu den Spielen');
    }

    Future<void> openLineup(WidgetTester tester) async {
      await openMatches(tester);
      // Near midnight the match may already be tomorrow.
      if (find.text('Rot – Blau').evaluate().isEmpty) {
        await tap(tester, 'Kommende Spiele anzeigen');
      }
      await tap(tester, 'Rot – Blau');
      await tap(tester, 'Weiter zur Aufstellung');
    }

    testWidgets('plays without a login and suggests the names next time',
        (tester) async {
      final soon = DateTime.now().toUtc().add(const Duration(minutes: 10));
      final fixtures = _Fixtures([_match(7, date: soon.toIso8601String())]);
      await start(tester, fixtures);
      await openLineup(tester);

      // Even right before kickoff nothing is drawn from thin air.
      await tap(tester, 'Spieler auslosen');
      expect(find.text('Trage Spieler für Rot und Blau ein'), findsOneWidget);

      await enter(tester, find.byType(TextField).first, 'Anna');
      await enter(tester, find.byType(TextField).last, 'Ben');
      await tap(tester, 'Spieler auslosen');
      expect(find.text('Anna'), findsOneWidget);
      expect(find.text('Ben'), findsOneWidget);

      await start(tester, fixtures);
      expect(find.text('Letztes Spiel'), findsOneWidget);
      await openLineup(tester);
      expect(find.text('Zuletzt eingetragen'), findsNWidgets(2));
      await tester.tap(find.text('Alle übernehmen').first);
      await tester.pumpAndSettle();
      await tap(tester, 'Ben');
      expect(find.text('1 gewählt'), findsNWidgets(2));
      await tap(tester, 'Spieler auslosen');
      expect(await _service().getGames(), hasLength(2));
    });

    testWidgets('offline, it points to a match of your own', (tester) async {
      final fixtures = _Fixtures();
      await start(tester, fixtures);
      await openMatches(tester);

      expect(find.textContaining('eigenes Match'), findsOneWidget);
      expect(find.text('Server einstellen'), findsNothing);
      expect(find.text('Anmelden'), findsNothing);

      // Back online, reopening the screen is enough.
      fixtures.matches = [_match(7, date: '2999-01-01T12:00:00Z')];
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'Neues Spiel');
      await tap(tester, 'Weiter zu den Spielen');
      expect(find.text('Kommende Spiele anzeigen'), findsOneWidget);
    });
  });
}
