import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/service/api_service.dart';
import 'package:goalbooze/util/error_message.dart';

/// Server address and login for the mobile and desktop apps.
class ConnectionScreen extends ConsumerStatefulWidget {
  const ConnectionScreen({super.key});

  @override
  ConsumerState<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends ConsumerState<ConnectionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _url;
  late final TextEditingController _user;
  late final TextEditingController _password;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current =
        ref.read(connectionProvider) ?? ServerConnection.defaults;
    _url = TextEditingController(text: current.baseUrl);
    _user = TextEditingController(text: current.username);
    _password = TextEditingController(text: current.password);
  }

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final connection = ServerConnection(
      baseUrl: normalizeServerUrl(_url.text)!,
      username: _user.text.trim(),
      password: _password.text,
    );
    try {
      // Only a connection that actually works gets saved.
      await RemoteApiService(
        baseUrl: connection.baseUrl,
        authorization: connection.authorization,
      ).getLeagues();
      await ref.read(connectionProvider.notifier).save(connection);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeError(e);
      });
      return;
    }
    _leave('Verbunden');
  }

  Future<void> _disconnect() async {
    await ref.read(connectionProvider.notifier).disconnect();
    _leave('Du spielst jetzt ohne Server');
  }

  void _leave(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    context.canPop() ? context.pop() : context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLocal = ref.watch(isLocalProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Server')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              isLocal
                  ? 'Du spielst ohne Server. Auslosungen und Verlauf bleiben '
                      'auf diesem Gerät.'
                  : 'Du bist mit einem Server verbunden. Den Verlauf teilst du '
                      'mit allen, die ihn nutzen.',
              style: theme.textTheme.titleMedium,
            ),
            if (!isLocal && !kIsWeb) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _disconnect,
                child: const Text('Ohne Server spielen'),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Ein GoalBooze-Server liefert zusätzlich Kader und offizielle '
              'Aufstellungen. Die Zugangsdaten bekommst du von der Person, die '
              'ihn betreibt. Der Verlauf auf diesem Gerät und der auf dem '
              'Server bleiben getrennt.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _user,
              decoration: const InputDecoration(labelText: 'Benutzername'),
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              decoration: InputDecoration(
                labelText: 'Passwort',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Passwort zeigen' : 'Passwort verbergen',
                  icon: Icon(
                    _obscure ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _connect(),
              autofillHints: const [AutofillHints.password],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _url,
              decoration: const InputDecoration(labelText: 'Serveradresse'),
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (value) => normalizeServerUrl(value ?? '') == null
                  ? 'Gib eine Adresse mit https:// ein'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _connect,
              child: Text(_busy ? 'Verbinde …' : 'Verbinden'),
            ),
          ],
        ),
      ),
    );
  }
}
