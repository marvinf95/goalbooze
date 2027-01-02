import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goalbooze/provider/connection_provider.dart';
import 'package:goalbooze/service/local_store.dart';

/// Names entered for a team in earlier games, to add with a tap. Shows nothing
/// while a server is connected, as that one knows the squads.
class RememberedNames extends ConsumerWidget {
  final String team;

  /// Names already on the list, which are not suggested again.
  final Iterable<String> taken;
  final ValueChanged<List<String>> onAdd;

  const RememberedNames({
    super.key,
    required this.team,
    required this.taken,
    required this.onAdd,
  });

  Future<void> _forget(WidgetRef ref, String name) async {
    await ref.read(localStoreProvider).forgetName(team, name);
    ref.invalidate(rememberedNamesProvider(team));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isLocalProvider) || team.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final used = {for (final name in taken) name.toLowerCase()};
    final names = [
      for (final name
          in ref.watch(rememberedNamesProvider(team)).value ?? const <String>[])
        if (!used.contains(name.toLowerCase())) name,
    ];
    if (names.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Zuletzt eingetragen',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(
              onPressed: () => onAdd(names),
              child: const Text('Alle übernehmen'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final name in names)
              InputChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(name),
                onPressed: () => onAdd([name]),
                deleteButtonTooltipMessage: '$name vergessen',
                onDeleted: () => _forget(ref, name),
              ),
          ],
        ),
      ],
    );
  }
}
