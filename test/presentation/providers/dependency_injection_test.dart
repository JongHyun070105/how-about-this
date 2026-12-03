import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/dependency_injection.dart';

void main() {
  test(
    'httpClientProvider는 소비자가 유지되는 동안 살아있고 container dispose 시 정리된다',
    () async {
      final container = ProviderContainer();
      final client = container.read(httpClientProvider);
      final proxy = container.read(apiProxyServiceProvider);
      expect(client, isNotNull);
      expect(proxy, isNotNull);

      // microtask/프레임 이후에도 auto-dispose 되지 않고 동일 인스턴스를 유지해야 함
      await Future<void>.delayed(Duration.zero);
      expect(container.read(httpClientProvider), same(client));

      // container dispose 시 ref.onDispose(client.close)가 오류 없이 호출되어야 함
      expect(container.dispose, returnsNormally);
    },
  );
}
