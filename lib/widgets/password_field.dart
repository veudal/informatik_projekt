import 'package:flutter/material.dart';

/// A password [TextField] with an integrated show/hide eye toggle.
/// The visibility state is managed internally, so every usage stays a
/// single widget with no extra state in the surrounding screen.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText,
    this.errorText,
    this.textInputAction,
    this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hintText;
  final String? errorText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  static final BorderRadius _radius = BorderRadius.circular(12);

  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: !_visible,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      enabled: widget.enabled,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: _radius),
        errorBorder: OutlineInputBorder(
          borderRadius: _radius,
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: _radius,
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        hintText: widget.hintText,
        errorText: widget.errorText,
        suffixIcon: Padding(
          padding: const EdgeInsets.all(4),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: Icon(
              _visible
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
            ),
            onPressed: widget.enabled
                ? () => setState(() => _visible = !_visible)
                : null,
          ),
        ),
      ),
    );
  }
}
