import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.loading = false,
  });

  final String label;
  final VoidCallback onConfirmed;

  final bool loading;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with TickerProviderStateMixin {
  static const _height = 64.0;
  static const _knob = 54.0;
  static const _pad = 5.0;

  late final AnimationController _position = AnimationController(vsync: this);
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  bool _confirmed = false;

  @override
  void didUpdateWidget(SlideToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loading && !widget.loading) {
      _confirmed = false;
      _animateTo(0);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  void _animateTo(double target) => _position.animateTo(
    target,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
  );

  void _confirm() {
    if (_confirmed || widget.loading) return;
    _confirmed = true;
    _animateTo(1);
    HapticFeedback.mediumImpact();
    widget.onConfirmed();
  }

  void _onDrag(DragUpdateDetails details) {
    if (_confirmed || widget.loading) return;
    final track = context.size!.width - _knob - 2 * _pad;
    _position.value += details.primaryDelta! / track;
  }

  void _onDragEnd([DragEndDetails? _]) {
    if (_confirmed || widget.loading) return;
    if (_position.value > 0.85) {
      _confirm();
    } else {
      _animateTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: widget.label,
      onTap: _confirm,
      child: GestureDetector(
        onHorizontalDragUpdate: _onDrag,
        onHorizontalDragEnd: _onDragEnd,
        onHorizontalDragCancel: _onDragEnd,
        child: Container(
          height: _height,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(_height / 2),
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_position, _shimmer]),
            builder: (context, _) {
              final t = _position.value;
              final align = Alignment(2 * t - 1, 0);

              return Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(_pad),
                      child: LayoutBuilder(
                        builder: (_, box) => Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: _knob + t * (box.maxWidth - _knob),
                            height: _knob,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(_knob / 2),
                              gradient: LinearGradient(
                                colors: [
                                  colors.primary.withValues(alpha: 0.15),
                                  colors.primary.withValues(alpha: 0.55),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Opacity(
                      opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          final x = _shimmer.value * 4 - 2;
                          return LinearGradient(
                            begin: Alignment(x - 1, 0),
                            end: Alignment(x + 1, 0),
                            colors: [
                              colors.onSurface.withValues(alpha: 0.55),
                              colors.primary,
                              colors.onSurface.withValues(alpha: 0.55),
                            ],
                          ).createShader(bounds);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _knob + 8,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                height: 1,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(_pad),
                    child: Align(
                      alignment: align,
                      child: Container(
                        width: _knob,
                        height: _knob,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(colors.primary, Colors.white, 0.25)!,
                              colors.primary,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(
                                alpha: 0.35 + 0.25 * t,
                              ),
                              blurRadius: 10 + 8 * t,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: widget.loading
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: colors.onPrimary,
                                  ),
                                )
                              : Icon(
                                  t > 0.85
                                      ? Icons.check_rounded
                                      : Icons.keyboard_double_arrow_right_rounded,
                                  color: colors.onPrimary,
                                  size: 28,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}