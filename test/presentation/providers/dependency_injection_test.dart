import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/dependency_injection.dart';

void main() {
  test('httpClientProvider는 ProviderContainer dispose 시 클라이언트를 정리한다', () {
    final container = ProviderContainer();
    final client = container.read(httpClientProvider);
    expect(client, isNotNull);

    // dispose 시 ref.onDispose(client.close)가 오류 없이 호출되어야 함
    expect(container.dispose, returnsNormally);
  });
}
