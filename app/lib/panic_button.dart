import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cards.dart';

/// Fires only after being held, so a stray touch cannot start panic mode.
class PanicButton extends StatefulWidget {
  const PanicButton({super.key, required this.label, required this.onPanic});

  static const hold = Duration(milliseconds: 1200);

  final String label;

  /// Null disables the button.
  final VoidCallback? onPanic;

  @override
  State<PanicButton> createState() => _PanicButtonState();
}

class _PanicButtonState extends State<PanicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: PanicButton.hold)
        ..addStatusListener((status) {
          if (status != AnimationStatus.completed) return;
          HapticFeedback.heavyImpact();
          _hold.reset();
          widget.onPanic?.call();
        });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _release([_]) {
    if (_hold.isAnimating) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPanic != null;
    final red = Theme.of(context).colorScheme.error;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onLongPress: widget.onPanic,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: enabled ? (_) => _hold.forward() : null,
        onPointerUp: _release,
        onPointerCancel: _release,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(cardRadius),
            child: SizedBox(
              height: 88,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: Color.lerp(Colors.black, red, 0.45)!),
                  AnimatedBuilder(
                    animation: _hold,
                    builder: (_, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: _hold.value,
                      child: ColoredBox(color: red),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.gpp_maybe_rounded,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
