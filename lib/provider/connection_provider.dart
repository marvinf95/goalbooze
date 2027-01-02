import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the backend lives and how to log in. The public server sits behind
/// HTTP Basic Auth; browsers prompt for it, the mobile app has to send it.
@immutable
class ServerConnection {
  final String baseUrl;
  final String username;
  final String password;

  const ServerConnection({
    required this.baseUrl,
    this.username = '',
    this.password = '',
  });

  /// Preset for the login form. In the browser it is also the live server.
  static const defaults = ServerConnection(
    baseUrl: String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8080',
    ),
  );

  String? get authorization => username.isEmpty
      ? null
      : 'Basic ${base64Encode(utf8.encode('$username:$password'))}';
}

/// Normalises a typed server address, or returns null if it is unusable. Plain
/// HTTP is limited to debug builds because it would send the password in clear.
String? normalizeServerUrl(String input, {bool allowHttp = kDebugMode}) {
  var value = input.trim();
  if (value.isEmpty) return null;
  if (!value.contains('://')) value = 'https://$value';
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'https' && !(allowHttp && uri.scheme == 'http')) {
    return null;
  }
  return uri.origin;
}

const _urlKey = 'server_url';
const _userKey = 'server_user';
const _passwordKey = 'server_password';

/// The server the user logged in to, or null when playing without one.
Future<ServerConnection?> loadServerConnection() async {
  final prefs = SharedPreferencesAsync();
  final baseUrl = await prefs.getString(_urlKey);
  if (baseUrl == null) return null;
  return ServerConnection(
    baseUrl: baseUrl,
    username: await prefs.getString(_userKey) ?? '',
    password: await prefs.getString(_passwordKey) ?? '',
  );
}

/// Overridden in main() with the stored connection.
final initialConnectionProvider =
    Provider<ServerConnection?>((ref) => null);

/// The connected server, or null when the app runs on the device alone.
class ConnectionNotifier extends Notifier<ServerConnection?> {
  @override
  ServerConnection? build() => ref.watch(initialConnectionProvider);

  Future<void> save(ServerConnection connection) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(_urlKey, connection.baseUrl);
    await prefs.setString(_userKey, connection.username);
    await prefs.setString(_passwordKey, connection.password);
    state = connection;
  }

  /// Forgets the server including the password and goes on without one.
  Future<void> disconnect() async {
    await SharedPreferencesAsync()
        .clear(allowList: {_urlKey, _userKey, _passwordKey});
    state = null;
  }
}

final connectionProvider =
    NotifierProvider<ConnectionNotifier, ServerConnection?>(
  ConnectionNotifier.new,
);

/// Whether the app runs on the device alone, without a server.
final isLocalProvider =
    Provider<bool>((ref) => ref.watch(connectionProvider) == null);
