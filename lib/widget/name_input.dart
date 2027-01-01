import 'package:flutter/material.dart';

/// Text field with an add button. Keeps focus so several names can be typed in
/// a row; [onAdd] returns an error to show, or null when the name was accepted.
class NameInput extends StatefulWidget {
  final String hint;
  final String? Function(String name) onAdd;

  const NameInput({super.key, required this.hint, required this.onAdd});

  @override
  State<NameInput> createState() => _NameInputState();
}

class _NameInputState extends State<NameInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.onAdd(_controller.text);
    if (error == null) _controller.clear();
    setState(() => _error = error);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focus,
      maxLength: 60,
      decoration: InputDecoration(
        hintText: widget.hint,
        errorText: _error,
        counterText: '',
        suffixIcon: IconButton(
          tooltip: 'Hinzufügen',
          icon: const Icon(Icons.add),
          onPressed: _submit,
        ),
      ),
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      // Overrides the default, which would close the keyboard.
      onEditingComplete: () {},
      onSubmitted: (_) => _submit(),
    );
  }
}

/// Editable list of athlete names, shown as chips.
class NameChipsEditor extends StatelessWidget {
  final List<String> names;
  final ValueChanged<String> onAdd;
  final ValueChanged<int> onRemove;

  const NameChipsEditor({
    super.key,
    required this.names,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NameInput(
          hint: 'Spielername',
          onAdd: (name) {
            if (name.trim().isEmpty) return 'Gib einen Namen ein';
            onAdd(name.trim());
            return null;
          },
        ),
        if (names.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (index, name) in names.indexed)
                InputChip(
                  label: Text(name),
                  deleteButtonTooltipMessage: 'Entfernen',
                  onDeleted: () => onRemove(index),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
