import 'package:flutter/material.dart';
import 'package:goalbooze/model/event.dart';
import 'package:goalbooze/util/format.dart';

class MatchTile extends StatelessWidget {
  final SportEvent event;
  final bool isSelected;
  final VoidCallback onTap;

  const MatchTile({
    super.key,
    required this.event,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isSelected
          ? Color.alphaBlend(
              primary.withValues(alpha: 0.1),
              theme.colorScheme.surface,
            )
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected ? primary : theme.colorScheme.outline,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: CheckboxListTile(
        value: isSelected,
        onChanged: (_) => onTap(),
        controlAffinity: ListTileControlAffinity.leading,
        checkboxShape: const CircleBorder(),
        title: Text(
          '${event.homeTeam} – ${event.awayTeam}',
          style: theme.textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          event.status == 'live'
              ? 'Läuft · ${formatKickoff(event.date)}'
              : formatKickoff(event.date),
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }
}
