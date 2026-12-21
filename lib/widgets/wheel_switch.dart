import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Wechselt mit dem Mausrad zum vorigen/nächsten Tab, solange die Maus
/// über [child] (z. B. einer Tab-Leiste) ist. Rad nach unten = nächster Tab.
///
/// Jede Raste des Mausrads ist ein Schritt; zwischen zwei Wechseln liegen
/// mindestens [_pause], damit es nicht zu schlicht durchrauscht.
/// Kleine Bewegungen (Touchpad) werden gesammelt, bis sie einen Schritt
/// ergeben. Die Seite darunter scrollt dabei nicht mit.
class WheelSwitch extends StatefulWidget {
  const WheelSwitch({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
    required this.child,
  });

  final int index;
  final int count;
  final ValueChanged<int> onChanged;
  final Widget child;

  @override
  State<WheelSwitch> createState() => _WheelSwitchState();
}

class _WheelSwitchState extends State<WheelSwitch> {
  /// Ab dieser Stärke zählt ein Ereignis als Mausrad-Raste.
  static const _notch = 40.0;

  /// So viel Touchpad-Bewegung ergibt einen Schritt.
  static const _touchpadStep = 80.0;

  /// Mindestabstand zwischen zwei Wechseln.
  static const _pause = Duration(milliseconds: 200);

  double _collected = 0;
  DateTime _lastSwitch = DateTime(0);

  /// Eigene Position, damit schnelle Rasten hintereinander nicht auf den
  /// noch alten Index aus dem letzten Build aufsetzen.
  late int _current = widget.index;

  @override
  void didUpdateWidget(WheelSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _current = widget.index;
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // Die Seite darunter soll nicht scrollen.
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      final delta = (event as PointerScrollEvent).scrollDelta;
      final amount = delta.dy.abs() >= delta.dx.abs() ? delta.dy : delta.dx;
      if (amount == 0) return;

      int steps;
      if (amount.abs() >= _notch) {
        steps = amount.sign.toInt();
        _collected = 0;
      } else {
        // Richtungswechsel verwirft das Gesammelte.
        if (_collected.sign != amount.sign) _collected = 0;
        _collected += amount;
        if (_collected.abs() < _touchpadStep) return;
        steps = _collected.sign.toInt();
        _collected = 0;
      }

      final now = DateTime.now();
      if (now.difference(_lastSwitch) < _pause) return;

      final next = (_current + steps).clamp(0, widget.count - 1);
      if (next == _current) return;
      _lastSwitch = now;
      _current = next;
      widget.onChanged(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(onPointerSignal: _onSignal, child: widget.child);
  }
}

/// [TabBar] für `AppBar.bottom`, die auf das Mausrad reagiert.
/// Nutzt den [DefaultTabController] darüber.
class WheelTabBar extends StatelessWidget implements PreferredSizeWidget {
  const WheelTabBar({super.key, required this.tabBar});

  final TabBar tabBar;

  @override
  Size get preferredSize => tabBar.preferredSize;

  @override
  Widget build(BuildContext context) {
    final controller = tabBar.controller ?? DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => WheelSwitch(
        index: controller.index,
        count: controller.length,
        onChanged: controller.animateTo,
        child: tabBar,
      ),
    );
  }
}
