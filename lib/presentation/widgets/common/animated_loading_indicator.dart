import 'dart:async';
import 'package:flutter/material.dart';

class AnimatedLoadingIndicator extends StatefulWidget {
  final List<String> messages;
  final Duration interval;

  const AnimatedLoadingIndicator({
    super.key,
    required this.messages,
    this.interval = const Duration(seconds: 2),
  });

  @override
  State<AnimatedLoadingIndicator> createState() =>
      _AnimatedLoadingIndicatorState();
}

class _AnimatedLoadingIndicatorState extends State<AnimatedLoadingIndicator> {
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant AnimatedLoadingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages.isEmpty) {
      _currentIndex = 0;
    } else if (_currentIndex >= widget.messages.length) {
      _currentIndex = 0;
    }

    if (oldWidget.interval != widget.interval ||
        oldWidget.messages.isEmpty != widget.messages.isEmpty) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (widget.messages.isNotEmpty) {
      _timer = Timer.periodic(widget.interval, (timer) {
        if (mounted && widget.messages.isNotEmpty) {
          setState(() {
            _currentIndex = (_currentIndex + 1) % widget.messages.length;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeIndex = widget.messages.isEmpty
        ? 0
        : _currentIndex % widget.messages.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          dismissible: false,
          color: Colors.black.withValues(alpha: 0.6), // 고대비 반투명 오버레이 + 터치 차단
        ),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3.0,
              ),
              const SizedBox(height: 24),
              if (widget.messages.isNotEmpty)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return FadeTransition(opacity: animation, child: child);
                      },
                  child: Text(
                    widget.messages[safeIndex],
                    key: ValueKey<int>(safeIndex),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'SCDream',
                      decoration: TextDecoration.none,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
