import 'package:goalbooze/model/athlete.dart';

class Lineup {
  final List<Athlete> home;
  final List<Athlete> away;

  /// True when the backend drew random squad players because no official
  /// lineup was found.
  final bool isSquadPick;

  const Lineup({
    required this.home,
    required this.away,
    this.isSquadPick = false,
  });

  factory Lineup.fromJson(Map<String, dynamic> json) {
    List<Athlete> parse(String key) => (json[key] as List)
        .map((e) => Athlete.fromJson(e as Map<String, dynamic>))
        .toList();
    return Lineup(
      home: parse('home'),
      away: parse('away'),
      isSquadPick: json['is_squad_pick'] as bool? ?? true,
    );
  }
}
