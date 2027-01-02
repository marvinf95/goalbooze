import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/provider/connection_provider.dart';

class LegalNoticeScreen extends ConsumerWidget {
  const LegalNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLocal = ref.watch(isLocalProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Impressum')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Impressum',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          const Text('GoalBooze – Das Party-Trinkspiel für Sport-Freunde'),
          const SizedBox(height: 24),
          Text(
            'Haftungsausschluss',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'GoalBooze ist ein reines Freizeit-Spielzeug. '
            'Die App soll zu verantwortungsvollem Trinken anregen. '
            'Bitte konsumiere Alkohol nur in Maßen und verantworte '
            'deinen Konsum selbst. Das Spiel ist für Personen ab 18 Jahren.',
          ),
          const SizedBox(height: 24),
          Text(
            'Daten & API',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isLocal
                ? 'Du spielst ohne Server. Die Spielpläne lädt die App direkt '
                    'von OpenLigaDB. Die Namen eurer Runde, die Auslosungen '
                    'und die eingetragenen Spieler bleiben auf diesem Gerät '
                    'und werden mit der App gelöscht.'
                : 'Spielpläne und Kader kommen von football-data.org und '
            'OpenLigaDB. Aufstellungen sucht eine KI (Google Gemini oder '
                    'Anthropic Claude) anhand von Mannschaften und Datum.\n\n'
                    'Die Namen eurer Runde und die Auslosungen werden auf dem '
                    'GoalBooze-Server gespeichert. Alle, die Zugang zu diesem Server '
                    'haben, können sie sehen und löschen. An die KI-Dienste gehen '
                    'keine Namen aus eurer Runde.',
          ),
          const SizedBox(height: 24),
          Text(
            'Quellcode',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Diese App ist ein Open-Source-Projekt. '
            'Der vollständige Quellcode ist auf GitHub verfügbar.',
          ),
        ],
      ),
    );
  }
}
