import 'dart:ui';
import 'package:flutter/material.dart';

/// Wraps a popup card with the shared open/close animation (dim + blur + scale).
class PopupShell extends StatefulWidget {
  const PopupShell({super.key, required this.child});

  final Widget child;

  @override
  State<PopupShell> createState() => PopupShellState();
}

class PopupShellState extends State<PopupShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final CurvedAnimation _scale =
      CurvedAnimation(parent: _anim, curve: Curves.easeOutBack);
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    // Build the card first (invisible), then start animating.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _anim.forward();
    });
  }

  @override
  void dispose() {
    _scale.dispose();
    _anim.dispose();
    super.dispose();
  }

  /// Plays the closing animation, then pops with [result].
  Future<void> close([Object? result]) async {
    if (_closing) return;
    _closing = true;
    await _anim.reverse();
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Android back plays the closing animation too
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: AnimatedBuilder(
        animation: _anim,
        child: ScaleTransition(
          scale: _scale,
          child: RepaintBoundary(child: widget.child),
        ),
        builder: (context, child) {
          final t = _anim.value.clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  enabled: t > 0.01,
                  filter: ImageFilter.blur(sigmaX: 8 * t, sigmaY: 8 * t),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.25 * t),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
      ),
    );
  }
}