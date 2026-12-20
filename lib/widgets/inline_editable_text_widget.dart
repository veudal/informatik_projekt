import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class InlineEditableTextWidget extends StatefulWidget {
  final String text;
  final String hint;
  final bool showFallbackText;
  final String fallback;
  final FutureOr<void> Function(String value) onSubmit;

  const new({
    super.key,
    required this.text,
    required this.hint,
    required this.showFallbackText,
    required this.fallback,
    required this.onSubmit,
  });

  @override
  State<StatefulWidget> createState() => _InlineEditableTextWidgetState();
}

class _InlineEditableTextWidgetState extends State<InlineEditableTextWidget> {
  late final TextEditingController controller = TextEditingController(
    text: widget.text,
  );
  final FocusNode focusNode = FocusNode();
  bool isEditing = false;
  bool isSubmitting = false;

  @override
  void initState() {
    super.initState();
    focusNode.addListener(onFocusChange);
  }

  @override
  void didUpdateWidget(covariant InlineEditableTextWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isEditing && !isSubmitting && widget.text != oldWidget.text) {
      controller.text = widget.text;
    }
  }

  @override
  void dispose() {
    focusNode.removeListener(onFocusChange);
    focusNode.dispose();
    controller.dispose();
    super.dispose();
  }

  void onFocusChange() {
    if (!focusNode.hasFocus && isEditing) {
      unawaited(commit());
    }
  }

  void startEditing() {
    if (isSubmitting) return;

    controller.text = widget.text;
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
    setState(() {
      isEditing = true;
    });
  }

  Future<void> commit() async {
    if (isSubmitting || !isEditing) return;

    String newText = controller.text;

    if (newText == widget.text) {
      setState(() {
        isEditing = false;
      });
      return;
    }

    setState(() {
      isEditing = false;
      isSubmitting = true;
    });

    try {
      await widget.onSubmit(newText);
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  void cancel() {
    if (isSubmitting) return;

    controller.text = widget.text;
    setState(() {
      isEditing = false;
    });
    focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    if (isEditing || isSubmitting) {
      return CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): cancel},
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          enabled: !isSubmitting,
          maxLines: 1,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            border: OutlineInputBorder(),
            hintText: widget.hint,
            suffixIcon: isSubmitting
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(),
                    ),
                  )
                : null,
          ),
          onSubmitted: (_) => focusNode.unfocus(),
          onTapOutside: (_) => focusNode.unfocus(),
        ),
      );
    }

    bool isEmpty = widget.text.isEmpty && widget.showFallbackText;

    return MouseRegion(
      cursor: SystemMouseCursors.text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: startEditing,
        child: Text(
          isEmpty ? widget.fallback : widget.text,
          maxLines: 1,
          style: isEmpty ? TextStyle(fontStyle: FontStyle.italic) : null,
        ),
      ),
    );
  }
}
