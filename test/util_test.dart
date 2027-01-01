import 'package:flutter_test/flutter_test.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/util/error_message.dart';
import 'package:goalbooze/util/format.dart';

import 'fake_api.dart';

void main() {
  test('normalizeServerUrl only accepts usable, encrypted addresses', () {
    String? normalize(String s) => normalizeServerUrl(s, allowHttp: false);
    expect(normalize(' example.org/ '), 'https://example.org');
    expect(normalize('https://example.org:8443/x'), 'https://example.org:8443');
    expect(normalize('http://example.org'), isNull);
    expect(normalize('ftp://example.org'), isNull);
    expect(normalize(''), isNull);
    expect(
      normalizeServerUrl('http://10.0.2.2:8080', allowHttp: true),
      'http://10.0.2.2:8080',
    );
  });

  test('authorization is sent only with a username and encodes UTF-8', () {
    expect(const ServerConnection(baseUrl: '').authorization, isNull);
    expect(
      const ServerConnection(baseUrl: '', username: 'u', password: 'ü')
          .authorization,
      'Basic dTrDvA==',
    );
  });

  test('formatRelativeDay counts calendar days, not 24h blocks', () {
    final now = DateTime(2027, 1, 2, 0, 30);
    expect(formatRelativeDay(DateTime(2027, 1, 2, 0, 5), now: now), 'Heute');
    expect(formatRelativeDay(DateTime(2027, 1, 1, 23, 50), now: now), 'Gestern');
    expect(formatRelativeDay(DateTime(2026, 12, 31), now: now), '31.12.2026');
  });

  test('UTC timestamps are shown in local time', () {
    final local = DateTime(2027, 1, 2, 20, 30);
    expect(formatDateTime(local.toUtc()), '2.1.2027, 20:30 Uhr');
  });

  test('formatGameSummary uses the singular', () {
    expect(formatGameSummary(1, 1), '1 Spieler · 1 Spiel');
    expect(formatGameSummary(3, 2), '3 Spieler · 2 Spiele');
  });

  test('describeError distinguishes login, outage and missing lineup', () {
    expect(describeError(httpError(401)), contains('Anmeldung'));
    expect(describeError(httpError(503)), contains('gerade nicht verfügbar'));
    expect(
      describeError(httpError(502, method: 'POST')),
      contains('keine Aufstellung'),
    );
  });
}
