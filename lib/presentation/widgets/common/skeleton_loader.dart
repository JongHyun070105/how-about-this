import 'package:flutter/material.dart';

const _shimmerDuration = Duration(milliseconds: 1500);

class _InheritedShimmer extends InheritedWidget {
  final Animation<double> animation;

  const _InheritedShimmer({required this.animation, required super.child});

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedShimmer>()
        ?.animation;
  }

  @override
  bool updateShouldNotify(_InheritedShimmer oldWidget) =>
      animation != oldWidget.animation;
}

/// Shares a single shimmer [AnimationController] across descendant [SkeletonLoader]s.
class _ShimmerScope extends StatefulWidget {
  final Widget child;

  const _ShimmerScope({required this.child});

  @override
  State<_ShimmerScope> createState() => _ShimmerScopeState();
}

class _ShimmerScopeState extends State<_ShimmerScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _shimmerDuration)
      ..repeat();
    _animation = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _InheritedShimmer(animation: _animation, child: widget.child);
  }
}

class SkeletonLoader extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;

  const SkeletonLoader({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
    this.margin,
  });

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  AnimationController? _ownController;
  Animation<double>? _ownAnimation;
  Animation<double>? _sharedAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shared = _InheritedShimmer.maybeOf(context);
    if (shared != null) {
      _sharedAnimation = shared;
      if (_ownController != null) {
        _ownController!.dispose();
        _ownController = null;
        _ownAnimation = null;
      }
    } else {
      _sharedAnimation = null;
      if (_ownController == null) {
        _ownController = AnimationController(
          vsync: this,
          duration: _shimmerDuration,
        )..repeat();
        _ownAnimation = Tween<double>(begin: -2, end: 2).animate(
          CurvedAnimation(parent: _ownController!, curve: Curves.easeInOutSine),
        );
      }
    }
  }

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final animation = _sharedAnimation ?? _ownAnimation!;

    final shimmerOverlay = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            isDark
                ? Colors.grey[700]!.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.5),
            Colors.transparent,
          ],
          stops: const [0.1, 0.5, 0.9],
        ),
      ),
    );

    return RepaintBoundary(
      child: Container(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          color: isDark ? Colors.grey[800] : Colors.grey[200],
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final actualWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 200.0;

            return AnimatedBuilder(
              animation: animation,
              child: shimmerOverlay,
              builder: (context, child) {
                return FractionallySizedBox(
                  widthFactor: 1.5,
                  child: Transform.translate(
                    offset: Offset(actualWidth * animation.value, 0),
                    child: child,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;
  final EdgeInsetsGeometry padding;

  const SkeletonList({
    super.key,
    this.itemCount = 6,
    this.itemHeight = 100.0,
    this.padding = const EdgeInsets.all(16.0),
  });

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: ListView.builder(
        padding: padding,
        itemCount: itemCount,
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemBuilder: (context, index) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 80, height: 80, borderRadius: 8),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonLoader(
                        width: double.infinity,
                        height: 16,
                        borderRadius: 4,
                      ),
                      SizedBox(height: 8),
                      SkeletonLoader(width: 150, height: 14, borderRadius: 4),
                      SizedBox(height: 8),
                      SkeletonLoader(width: 100, height: 14, borderRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SkeletonGrid extends StatelessWidget {
  final int itemCount;
  final int crossAxisCount;
  final double childAspectRatio;
  final EdgeInsetsGeometry padding;

  const SkeletonGrid({
    super.key,
    this.itemCount = 6,
    this.crossAxisCount = 2,
    this.childAspectRatio = 1.0,
    this.padding = const EdgeInsets.all(16.0),
  });

  @override
  Widget build(BuildContext context) {
    return _ShimmerScope(
      child: GridView.builder(
        padding: padding,
        itemCount: itemCount,
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: childAspectRatio,
        ),
        itemBuilder: (context, index) {
          return const SkeletonLoader(
            width: double.infinity,
            height: double.infinity,
            borderRadius: 16,
          );
        },
      ),
    );
  }
}
