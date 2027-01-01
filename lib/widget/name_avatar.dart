import 'package:flutter/material.dart';

class NameAvatar extends StatelessWidget {
  final String name;

  const NameAvatar(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return CircleAvatar(
      radius: 18,
      backgroundColor: primary.withValues(alpha: 0.2),
      child: Text(
        // characters, not [0]: names may start with an emoji
        name.characters.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(color: primary, fontWeight: FontWeight.bold),
      ),
    );
  }
}
