const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

/// The backend sends timestamps with an offset, which Dart parses to UTC, so
/// every formatter converts to local time first.
String formatTime(DateTime dt) {
  final d = dt.toLocal();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '$hh:$mm Uhr';
}

String formatDateTime(DateTime dt) {
  final d = dt.toLocal();
  return '${d.day}.${d.month}.${d.year}, ${formatTime(dt)}';
}

String formatKickoff(DateTime dt) {
  final d = dt.toLocal();
  return '${_weekdays[d.weekday - 1]} ${d.day}.${d.month}. · ${formatTime(dt)}';
}

/// "Heute", "Gestern" or the date, by calendar day rather than elapsed hours.
String formatRelativeDay(DateTime dt, {DateTime? now}) {
  final d = dt.toLocal();
  final n = (now ?? DateTime.now()).toLocal();
  final days = DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(d.year, d.month, d.day))
      .inDays;
  if (days == 0) return 'Heute';
  if (days == 1) return 'Gestern';
  return '${d.day}.${d.month}.${d.year}';
}

/// "Spieler" is the same in singular and plural, "Spiel" is not.
String formatGameSummary(int players, int events) =>
    '$players Spieler · $events ${events == 1 ? 'Spiel' : 'Spiele'}';

enum PositionGroup {
  goalkeeper('Torwart', {'GK'}),
  defence('Abwehr', {'DEF', 'CB', 'RB', 'LB', 'RWB', 'LWB'}),
  midfield('Mittelfeld', {'MF', 'CM', 'DM', 'RM', 'LM', 'AM'}),
  attack('Angriff', {'FW', 'RW', 'LW', 'CF', 'ST'}),
  other('Weitere', {});

  final String label;
  final Set<String> codes;
  const PositionGroup(this.label, this.codes);

  static PositionGroup of(String position) {
    final code = position.trim().toUpperCase();
    return values.firstWhere(
      (g) => g.codes.contains(code),
      orElse: () => other,
    );
  }
}

/// German label for a position code; unknown text is passed through.
String formatPosition(String position) {
  final group = PositionGroup.of(position);
  return group == PositionGroup.other ? position : group.label;
}
