import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CopySound {
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> play() async {
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/copy.mp3'));
    } catch (_) {
      // Sound is optional, never break copying because of it.
    }
  }
}

/// Copies [text], plays haptics + sound and shows a small snackbar.
Future<void> copyToClipboard(
  BuildContext context,
  String text, {
  String message = 'Kopiert',
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  HapticFeedback.mediumImpact();
  CopySound.play();

  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.check_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Text(message),
          ],
        ),
      ),
    );
}

class CopyableTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? copyText;

  const CopyableTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.copyText,
  });

  @override
  State<CopyableTile> createState() => _CopyableTileState();
}

class _CopyableTileState extends State<CopyableTile> {
  bool _copied = false;
  Timer? _timer;

  bool get _canCopy => widget.value != '–';

  Future<void> _copy() async {
    if (!_canCopy) return;
    await copyToClipboard(
      context,
      widget.copyText ?? widget.value,
      message: '${widget.label} kopiert',
    );
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(widget.icon, color: Colors.indigo),
      title: Text(widget.label, style: Theme.of(context).textTheme.bodySmall),
      subtitle: Text(
        widget.value,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      trailing: _canCopy
          ? AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: _copied
                  ? const Icon(
                      Icons.check_rounded,
                      key: ValueKey('check'),
                      color: Colors.indigo,
                    )
                  : Icon(
                      Icons.copy_rounded,
                      key: const ValueKey('copy'),
                      size: 18,
                      color: Colors.grey[500],
                    ),
            )
          : null,
      onTap: _canCopy ? _copy : null,
    );
  }
}