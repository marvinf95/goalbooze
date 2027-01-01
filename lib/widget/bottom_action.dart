import 'package:flutter/material.dart';

/// The one primary action of a screen, pinned within thumb reach. [hint] says
/// what is missing while the action is disabled.
class BottomAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? hint;
  final bool isLoading;
  final VoidCallback? onPressed;

  const BottomAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.hint,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hint != null) ...[
              Text(
                hint!,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: isLoading ? null : onPressed,
              icon: isLoading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(icon, size: 20),
              label: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
