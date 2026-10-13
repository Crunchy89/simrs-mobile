import 'package:flutter/material.dart';

/// Left-edge swipe to go back. A quick flick does nothing; the drag must last
/// at least [minHold] and travel [minDistance] before the page pops.
class SwipeBackScope extends StatefulWidget {
  const SwipeBackScope({
    super.key,
    required this.child,
    this.minHold = const Duration(milliseconds: 450),
    this.minDistance = 72,
    this.edgeWidth = 28,
  });

  final Widget child;
  final Duration minHold;
  final double minDistance;
  final double edgeWidth;

  @override
  State<SwipeBackScope> createState() => _SwipeBackScopeState();
}

class _SwipeBackScopeState extends State<SwipeBackScope> {
  DateTime? _startedAt;
  double _dx = 0;
  bool _armed = false;
  bool _tracking = false;

  void _reset() {
    if (!_tracking && !_armed && _dx == 0) {
      return;
    }
    setState(() {
      _startedAt = null;
      _dx = 0;
      _armed = false;
      _tracking = false;
    });
  }

  void _onStart(DragStartDetails details) {
    if (details.globalPosition.dx > widget.edgeWidth) {
      return;
    }
    setState(() {
      _startedAt = DateTime.now();
      _dx = 0;
      _armed = false;
      _tracking = true;
    });
  }

  void _onUpdate(DragUpdateDetails details) {
    if (!_tracking) {
      return;
    }
    final next = (_dx + details.delta.dx).clamp(0.0, 140.0);
    final held = _startedAt != null &&
        DateTime.now().difference(_startedAt!) >= widget.minHold;
    setState(() {
      _dx = next;
      _armed = held && next >= widget.minDistance * 0.45;
    });
  }

  void _onEnd(DragEndDetails details) {
    if (!_tracking) {
      return;
    }
    final held = _startedAt != null &&
        DateTime.now().difference(_startedAt!) >= widget.minHold;
    final farEnough = _dx >= widget.minDistance;
    final shouldPop = held && farEnough;
    _reset();
    if (shouldPop && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final progress = (_dx / widget.minDistance).clamp(0.0, 1.0);
    final showCue = _tracking && (_armed || progress > 0.15);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: widget.edgeWidth + 12,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: _onStart,
            onHorizontalDragUpdate: _onUpdate,
            onHorizontalDragEnd: _onEnd,
            onHorizontalDragCancel: _reset,
          ),
        ),
        if (showCue)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: 4 + (progress * 10),
                color: color.withValues(
                  alpha: _armed ? 0.85 : 0.25 + (progress * 0.35),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
