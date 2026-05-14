import 'package:flutter/material.dart';

/// Displays [text] in a single line. When the text overflows the available
/// width it smoothly scrolls left, pauses, resets, and repeats.
///
/// If the text fits, it renders as a plain [Text] with no animation.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.velocity = 40.0, // pixels per second
    this.pauseDuration = const Duration(seconds: 4),
    this.startPause = const Duration(seconds: 1),
  });

  final String text;
  final TextStyle? style;

  /// Scroll speed in logical pixels per second.
  final double velocity;

  /// How long to pause at the end before resetting.
  final Duration pauseDuration;

  /// How long to wait before starting to scroll.
  final Duration startPause;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scroll;
  bool _shouldScroll = false;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController();
    // Check after the first frame whether the text actually overflows.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAndScroll());
  }

  @override
  void didUpdateWidget(MarqueeText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      // Text changed (new song) — restart from the beginning.
      _scroll.jumpTo(0);
      _shouldScroll = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkAndScroll());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _checkAndScroll() async {
    if (!mounted) return;

    final maxScroll = _scroll.position.maxScrollExtent;
    if (maxScroll <= 0) return; // Text fits — nothing to scroll.

    setState(() => _shouldScroll = true);

    // Loop forever while the widget is alive.
    while (mounted) {
      await Future<void>.delayed(widget.startPause);
      if (!mounted) return;

      // Scroll to the end.
      final scrollDuration = Duration(
        milliseconds: ((maxScroll / widget.velocity) * 1000).round(),
      );
      await _scroll.animateTo(
        maxScroll,
        duration: scrollDuration,
        curve: Curves.linear,
      );
      if (!mounted) return;

      await Future<void>.delayed(widget.pauseDuration);
      if (!mounted) return;

      // Jump back to the start (instant reset, no animation).
      _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      // Disable manual user scrolling — animation only.
      physics: const NeverScrollableScrollPhysics(),
      child: Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
