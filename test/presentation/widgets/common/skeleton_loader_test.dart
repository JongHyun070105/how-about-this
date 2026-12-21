import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/widgets/common/skeleton_loader.dart';

void main() {
  testWidgets('standalone SkeletonLoader renders and animates in light/dark', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SkeletonLoader(
                width: 120,
                height: 24,
                borderRadius: 6,
                margin: EdgeInsets.all(8),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(SkeletonLoader), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }

    // Unmount to verify standalone AnimationController disposes cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('SkeletonList shares a single shimmer controller across items', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: SkeletonList())),
      ),
    );

    // 6 items * 4 SkeletonLoader boxes each = 24 loaders.
    expect(find.byType(SkeletonLoader), findsNWidgets(24));
    expect(
      find.descendant(
        of: find.byType(SkeletonList),
        matching: find.byType(RepaintBoundary),
      ),
      findsAtLeastNWidgets(24),
    );

    // Only one AnimationController ticker should be active for the entire list.
    expect(tester.binding.transientCallbackCount, 1);

    await tester.pump(const Duration(milliseconds: 750));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('SkeletonGrid shares a single shimmer controller in dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: SingleChildScrollView(child: SkeletonGrid(itemCount: 4)),
        ),
      ),
    );

    expect(find.byType(SkeletonLoader), findsNWidgets(4));
    expect(tester.binding.transientCallbackCount, 1);

    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.binding.transientCallbackCount, 0);
  });
}
