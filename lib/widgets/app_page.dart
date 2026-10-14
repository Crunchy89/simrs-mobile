import 'package:flutter/material.dart';

/// Shared post-login page chrome: brand gradient background + optional fade list.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.child,
    this.safeArea = true,
  });

  final Widget child;
  final bool safeArea;

  static const Color bottomWash = Color(0xFFF4F6F5);

  static BoxDecoration background(ColorScheme colorScheme) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorScheme.primaryContainer.withValues(alpha: 0.45),
          bottomWash,
        ],
      ),
    );
  }

  /// Soft surface card used on login, profile, and form screens.
  static BoxDecoration cardDecoration(ColorScheme colorScheme) {
    return BoxDecoration(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: colorScheme.outlineVariant.withValues(alpha: 0.45),
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF143633).withValues(alpha: 0.05),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = DecoratedBox(
      decoration: background(Theme.of(context).colorScheme),
      child: safeArea ? SafeArea(child: child) : child,
    );
    return body;
  }
}

/// Fades list edges only while content can scroll.
/// No top fade at the start; no bottom fade at the end; none if not scrollable.
class FadeScroll extends StatefulWidget {
  const FadeScroll({
    super.key,
    required this.child,
    this.fadeExtent = 0.12,
  });

  /// Extra top/bottom inset so content clears the fade band.
  static const double edgePadding = 28;

  final Widget child;
  final double fadeExtent;

  @override
  State<FadeScroll> createState() => _FadeScrollState();
}

class _FadeScrollState extends State<FadeScroll> {
  bool _fadeTop = false;
  bool _fadeBottom = false;

  void _sync(ScrollMetrics metrics) {
    if (!metrics.hasContentDimensions) {
      return;
    }
    final canScroll = metrics.maxScrollExtent > 1;
    final atTop = metrics.pixels <= metrics.minScrollExtent + 1;
    final atBottom = metrics.pixels >= metrics.maxScrollExtent - 1;
    final fadeTop = canScroll && !atTop;
    final fadeBottom = canScroll && !atBottom;
    if (fadeTop == _fadeTop && fadeBottom == _fadeBottom) {
      return;
    }
    setState(() {
      _fadeTop = fadeTop;
      _fadeBottom = fadeBottom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final edge = widget.fadeExtent.clamp(0.06, 0.22);
    final topStop = _fadeTop ? edge : 0.0;
    final bottomStop = _fadeBottom ? (1.0 - edge) : 1.0;

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        _sync(notification.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          _sync(notification.metrics);
          return false;
        },
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _fadeTop ? Colors.transparent : Colors.white,
                Colors.white,
                Colors.white,
                _fadeBottom ? Colors.transparent : Colors.white,
              ],
              stops: [0.0, topStop, bottomStop, 1.0],
            ).createShader(bounds);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
