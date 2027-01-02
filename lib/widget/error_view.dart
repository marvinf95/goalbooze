import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/util/error_message.dart';

class ErrorView extends ConsumerWidget {
  final Object error;
  final VoidCallback onRetry;

  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLocal = ref.watch(isLocalProvider);
    final login = !isLocal && isLoginError(error);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              login ? Icons.lock_outline : Icons.cloud_off,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              describeError(error, local: isLocal),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (!kIsWeb && login)
              FilledButton(
                onPressed: () => context.push('/connection'),
                child: const Text('Anmelden'),
              )
            else ...[
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Erneut versuchen'),
              ),
              if (!kIsWeb && !isLocal)
                TextButton(
                  onPressed: () => context.push('/connection'),
                  child: const Text('Server einstellen'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
