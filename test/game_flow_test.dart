import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalbooze/model/athlete.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/model/lineup.dart';
import 'package:goalbooze/model/team.dart';

import 'fake_api.dart';

Athlete _athlete(int id, String name, [String position = 'FW']) =>
    Athlete(id: id, name: name, number: 0, position: position, team: '');

SportEvent _event(Duration untilKickoff) => SportEvent(
      id: 7,
      leagueId: 1,
      homeTeam: 'Rot',
      homeTeamId: 1,
      awayTeam: 'Blau',
      awayTeamId: 2,
      date: DateTime.now().add(untilKickoff),
      status: 'scheduled',
    );

final _squads = [
  Team(id: 1, name: 'Rot', leagueId: 1, squad: [_athlete(1, 'Anna', 'GK')]),
  Team(id: 2, name: 'Blau', leagueId: 1, squad: [_athlete(2, 'Ben')]),
];

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _openLineup(WidgetTester tester, FakeApi api) async {
  _usePhoneSize(tester);
  await tester.pumpWidget(testApp(api));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Neues Spiel'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'Max');
  await tester.tap(find.byTooltip('Hinzufügen'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Weiter zu den Spielen'));
  await tester.pumpAndSettle();
  if (find.text('Kommende Spiele anzeigen').evaluate().isNotEmpty) {
    await tester.tap(find.text('Kommende Spiele anzeigen'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Rot – Blau'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Weiter zur Aufstellung'));
  await tester.pumpAndSettle();
}

Future<void> _draw(WidgetTester tester) async {
  await tester.tap(find.text('Spieler auslosen'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('plays from names to draw and returns home on back',
      (tester) async {
    final api = FakeApi(
      events: [_event(const Duration(days: 2))],
      teams: _squads,
    );
    await _openLineup(tester, api);

    expect(find.text('Torwart'), findsOneWidget);
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await _draw(tester);
    expect(find.text('Wähle auch für Blau Spieler aus'), findsOneWidget);

    await tester.tap(find.text('Ben'));
    await tester.pumpAndSettle();
    await _draw(tester);
    expect(api.sentHome![7]!.single.name, 'Anna');
    expect(api.sentAway![7]!.single.name, 'Ben');
    expect(find.text('Kane'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Letztes Spiel'), findsOneWidget);
  });

  testWidgets('without squads, asks for names instead of failing',
      (tester) async {
    final api = FakeApi(events: [_event(const Duration(days: 2))]);
    await _openLineup(tester, api);

    await _draw(tester);

    expect(find.text('Trage Spieler für Rot und Blau ein'), findsOneWidget);
    expect(api.sentHome, isNull);
  });

  testWidgets('official lineup is used and can be edited', (tester) async {
    final api = FakeApi(
      events: [_event(const Duration(minutes: 10))],
      teams: _squads,
      lineup: Lineup(
        home: [_athlete(10, 'Kimmich'), _athlete(11, 'Musiala')],
        away: [_athlete(12, 'Brandt')],
      ),
    );
    await _openLineup(tester, api);

    expect(find.text('Offizielle Aufstellung'), findsOneWidget);
    await tester.tap(find.text('Anpassen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Entfernen').first);
    await tester.pumpAndSettle();
    await _draw(tester);

    expect(api.sentHome![7]!.single.name, 'Musiala');
    expect(api.sentAway![7]!.single.name, 'Brandt');
  });

  testWidgets('a rejected login leads to the server screen', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(testApp(FakeApi(error: httpError(401))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();

    expect(find.text('Passwort'), findsOneWidget);
  });
}
