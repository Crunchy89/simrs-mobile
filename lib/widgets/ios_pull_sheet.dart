import 'package:flutter/material.dart';

/// iOS-like modal sheet:
/// - scroll content normally when not at top
/// - at top, pull down moves the sheet
/// - swipe back up (or release under threshold) cancels and snaps home
/// - release past threshold / fling down → close
class IosPullSheet extends StatefulWidget {
  const IosPullSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.buildBody,
    this.initialSize = 0.85,
  });

  final String title;
  final String? subtitle;
  final List<Widget> Function(BuildContext context, double bottomInset)
  buildBody;
  final double initialSize;

  @override
  State<IosPullSheet> createState() => _IosPullSheetState();
}

class _IosPullSheetState extends State<IosPullSheet> {
  final _scrollController = ScrollController();
  double _drag = 0;
  bool _closing = false;

  static const _dismissDistance = 140.0;
  static const _dismissVelocity = 900.0;
  /// Upward fling stronger than this cancels even if past distance.
  static const _cancelVelocity = 600.0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool get _atTop =>
      !_scrollController.hasClients || _scrollController.offset <= 0.5;

  bool get _dismissing => _drag > 0.5;

  void _addDrag(double dy) {
    if (_closing) {
      return;
    }
    final next = (_drag + dy).clamp(0.0, 420.0);
    if (next == _drag) {
      return;
    }
    setState(() => _drag = next);
  }

  void _snapHome() {
    if (_closing) {
      return;
    }
    setState(() => _drag = 0);
  }

  void _settle(double velocity) {
    if (_closing) {
      return;
    }

    // Swipe / fling back up → cancel close and restore sheet.
    if (velocity <= -_cancelVelocity) {
      _snapHome();
      return;
    }

    // Strong fling down → close.
    if (velocity >= _dismissVelocity) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }

    // Soft release: if user dragged back under threshold, cancel.
    if (_drag >= _dismissDistance) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }

    _snapHome();
  }

  bool _onScroll(ScrollNotification notification) {
    if (_closing) {
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final dy = notification.dragDetails?.delta.dy ?? 0;
      final atTop = notification.metrics.pixels <= 0.5;

      // Already pulled down: further down OR swipe up to cancel.
      if (_dismissing) {
        _addDrag(dy);
        if (_scrollController.hasClients && _scrollController.offset != 0) {
          _scrollController.jumpTo(0);
        }
        return true;
      }

      // At top + pull down → start dismiss.
      if (atTop && dy > 0) {
        _addDrag(dy);
        return true;
      }
    }

    if (notification is ScrollEndNotification && _dismissing) {
      _settle(notification.dragDetails?.primaryVelocity ?? 0);
      return true;
    }

    if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        _atTop) {
      _addDrag(-notification.overscroll);
      return true;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final subtitleText = widget.subtitle?.trim() ?? '';
    final sheetHeight = MediaQuery.sizeOf(context).height * widget.initialSize;

    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!_closing) {
                  Navigator.of(context).maybePop();
                }
              },
              child: const ColoredBox(color: Colors.transparent),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: _drag == 0
                  ? const Duration(milliseconds: 240)
                  : Duration.zero,
              curve: Curves.easeOutCubic,
              transform: Matrix4.translationValues(0, _drag, 0),
              child: Material(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: sheetHeight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Handle + title: always drag to pull / cancel.
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (details) =>
                            _addDrag(details.delta.dy),
                        onVerticalDragEnd: (details) =>
                            _settle(details.primaryVelocity ?? 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 10),
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: colorScheme.outlineVariant,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                14,
                                20,
                                8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.title,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (subtitleText.isNotEmpty)
                                    Text(
                                      subtitleText,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                          ],
                        ),
                      ),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScroll,
                          child: ListView(
                            controller: _scrollController,
                            physics: const ClampingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            padding: EdgeInsets.only(bottom: 16 + bottom),
                            children: widget.buildBody(context, bottom),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
