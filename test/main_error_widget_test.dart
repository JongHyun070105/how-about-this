import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/main.dart';

void main() {
  group('buildAppErrorWidget', () {
    final sampleError = FlutterErrorDetails(
      exception: Exception('Sample widget failure'),
    );

    testWidgets('renders safely inside a small bounded slot without overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        Center(
          child: SizedBox(
            width: 80,
            height: 40,
            child: buildAppErrorWidget(sampleError),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('오류가 발생했습니다'), findsOneWidget);
      expect(find.byType(MaterialApp), findsNothing);
    });

    testWidgets('renders safely inside an unbounded ListView', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(children: [buildAppErrorWidget(sampleError)]),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('오류가 발생했습니다'), findsOneWidget);
      expect(find.byType(MaterialApp), findsOneWidget);
    });
  });
}
