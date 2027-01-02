import 'package:dio/dio.dart';
import 'package:goalbooze/service/local_api_service.dart';

bool isLoginError(Object error) =>
    error is DioException &&
    (error.response?.statusCode == 401 || error.response?.statusCode == 403);

/// Turns an exception into a sentence a player can act on. With [local] there
/// is no server, so only loading the fixtures can fail on the network.
String describeError(Object error, {bool local = false}) {
  if (error is GameNotFoundException) return 'Das gibt es nicht mehr.';
  if (error is! DioException) return 'Da ist etwas schiefgelaufen.';
  if (local) {
    return error.response == null
        ? 'Der Spielplan lässt sich nicht laden. Prüfe deine '
            'Internetverbindung oder lege ein eigenes Match an.'
        : 'Der Spielplan ist gerade nicht verfügbar. Versuch es später noch '
            'mal oder lege ein eigenes Match an.';
  }
  if (isLoginError(error)) {
    return 'Der Server verlangt eine Anmeldung. Prüfe Benutzername und Passwort.';
  }
  final status = error.response?.statusCode;
  if (status == null) {
    return 'Der Server ist nicht erreichbar. Prüfe deine Internetverbindung.';
  }
  if (status == 404) return 'Das gibt es nicht mehr.';
  if (status == 502 && error.requestOptions.method == 'POST') {
    return 'Für ein Spiel ist noch keine Aufstellung verfügbar. '
        'Trage die Spieler von Hand ein.';
  }
  if (status >= 500) {
    return 'Die Daten sind gerade nicht verfügbar. Versuch es gleich noch mal.';
  }
  return 'Der Server hat die Anfrage abgelehnt.';
}
