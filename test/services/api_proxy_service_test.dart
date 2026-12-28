import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:review_ai/services/api_proxy_service.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/core/exceptions.dart';

void main() {
  group('ApiProxyService', () {
    group('generateContent', () {
      test('성공적인 200 응답 시 JSON 데이터 반환', () async {
        final responseData = {
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'test response'},
                ],
              },
            },
          ],
        };

        final mockClient = http_testing.MockClient((request) async {
          expect(request.url.path, contains('/api/gemini-proxy'));
          expect(request.headers['Authorization'], startsWith('Bearer '));
          return http.Response(
            jsonEncode(responseData),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        final result = await service.generateContent('test prompt');
        expect(result, isA<Map<String, dynamic>>());
        expect(result['candidates'], isNotNull);
        expect(result['candidates'], isList);
      });

      test('500 에러 시 GeminiApiException 발생', () async {
        final mockClient = http_testing.MockClient((request) async {
          return http.Response(
            'Internal Server Error',
            500,
            headers: {'content-type': 'text/plain'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        await expectLater(
          () => service.generateContent('test'),
          throwsA(isA<ApiException>()),
        );
      });

      test('429 Rate limit 에러 시 서버에서 반환한 JSON 에러 메시지를 보존하여 전달한다', () async {
        final mockClient = http_testing.MockClient((request) async {
          return http.Response(
            jsonEncode({
              'error': 'Too many requests',
              'message': 'Rate limit exceeded. Please try again later.',
            }),
            429,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        await expectLater(
          () => service.generateContent('test'),
          throwsA(
            isA<GeminiApiException>().having(
              (e) => e.message,
              'message',
              contains('Rate limit exceeded'),
            ),
          ),
        );
      });

      test('evictImage 호출 시 예외 없이 이미지 캐시를 해제한다', () {
        expect(() {
          ApiProxyService.clearImageCache();
          ApiProxyService.evictImage('/tmp/test_image.jpg');
        }, returnsNormally);
      });

      test('Authorization 헤더에 Bearer 토큰 포함', () async {
        String? capturedAuth;

        final mockClient = http_testing.MockClient((request) async {
          capturedAuth = request.headers['Authorization'];
          return http.Response(
            jsonEncode({'candidates': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'my-secret-token',
        );

        try {
          await service.generateContent('test');
        } catch (_) {}

        expect(capturedAuth, 'Bearer my-secret-token');
      });

      test('요청 본문에 endpoint와 requestBody 포함', () async {
        Map<String, dynamic>? capturedBody;

        final mockClient = http_testing.MockClient((request) async {
          capturedBody = jsonDecode(request.body);
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'ok'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token',
        );

        await service.generateContent('my prompt');

        expect(capturedBody, isNotNull);
        expect(capturedBody!['endpoint'], 'generateContent');
        expect(capturedBody!['requestBody'], isA<Map>());
      });
    });

    group('generateReviews', () {
      test('빈 candidates 시 ParsingException 발생', () async {
        final mockClient = http_testing.MockClient((request) async {
          return http.Response(
            jsonEncode({'candidates': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        expect(
          () => service.generateReviews(
            foodName: 'food',
            deliveryRating: 4.5,
            tasteRating: 4.0,
            portionRating: 3.5,
            priceRating: 3.0,
            reviewStyle: 'serious',
          ),
          throwsA(isA<ParsingException>()),
        );
      });

      test('유효한 JSON 배열 응답에서 리뷰 목록 반환', () async {
        final mockClient = http_testing.MockClient((request) async {
          final responseJson = jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '["Review 1", "Review 2", "Review 3"]'},
                  ],
                },
              },
            ],
          });
          return http.Response.bytes(
            utf8.encode(responseJson),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        final reviews = await service.generateReviews(
          foodName: 'food',
          deliveryRating: 4.5,
          tasteRating: 4.0,
          portionRating: 3.5,
          priceRating: 3.0,
          reviewStyle: 'serious',
        );

        expect(reviews, isA<List<String>>());
        expect(reviews.length, 3);
      });

      test('json 코드블록 래핑 응답도 정상 파싱', () async {
        final mockClient = http_testing.MockClient((request) async {
          final responseJson = jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '```json\n["R1", "R2", "R3"]\n```'},
                  ],
                },
              },
            ],
          });
          return http.Response.bytes(
            utf8.encode(responseJson),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        final reviews = await service.generateReviews(
          foodName: 'food',
          deliveryRating: 4.0,
          tasteRating: 4.0,
          portionRating: 4.0,
          priceRating: 4.0,
          reviewStyle: 'humorous',
        );

        expect(reviews.length, 3);
      });

      test('객체 래핑 응답도 정상 파싱', () async {
        final mockClient = http_testing.MockClient((request) async {
          final responseJson = jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"reviews": ["R1", "R2", "R3"]}'},
                  ],
                },
              },
            ],
          });
          return http.Response.bytes(
            utf8.encode(responseJson),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'test-token-123',
        );

        final reviews = await service.generateReviews(
          foodName: 'food',
          deliveryRating: 4.0,
          tasteRating: 4.0,
          portionRating: 4.0,
          priceRating: 4.0,
          reviewStyle: 'humorous',
        );

        expect(reviews, ['R1', 'R2', 'R3']);
      });
    });

    group('프록시 URL 검증', () {
      test('올바른 프록시 URL로 요청', () async {
        Uri? capturedUrl;

        final mockClient = http_testing.MockClient((request) async {
          capturedUrl = request.url;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'ok'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = ApiProxyService(
          mockClient,
          'https://my-proxy.workers.dev',
          tokenProvider: () async => 'token',
        );

        await service.generateContent('test');

        expect(
          capturedUrl.toString(),
          'https://my-proxy.workers.dev/api/gemini-proxy',
        );
      });
    });

    group('analyzeFoodImage', () {
      test(
        'parts가 비어있어도 RangeError 없이 ParsingException을 던지고 정상 응답은 음식명을 반환한다',
        () async {
          final tempDir = await Directory.systemTemp.createTemp(
            'api_proxy_vision_test_',
          );
          final imageFile = File('${tempDir.path}/sample.jpg')
            ..writeAsBytesSync([1, 2, 3, 4]);
          addTearDown(() async {
            ApiProxyService.clearImageCache();
            if (await tempDir.exists()) {
              await tempDir.delete(recursive: true);
            }
          });

          final emptyPartsClient = http_testing.MockClient((request) async {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {'parts': <Map<String, dynamic>>[]},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          });
          final emptyService = ApiProxyService(
            emptyPartsClient,
            'https://test-proxy.example.com',
            tokenProvider: () async => 'token',
          );
          await expectLater(
            emptyService.analyzeFoodImage(imageFile),
            throwsA(isA<ParsingException>()),
          );

          final okClient = http_testing.MockClient((request) async {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'candidates': [
                    {
                      'content': {
                        'parts': [
                          {'text': '  김치찌개  '},
                        ],
                      },
                    },
                  ],
                }),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          });
          final okService = ApiProxyService(
            okClient,
            'https://test-proxy.example.com',
            tokenProvider: () async => 'token',
          );
          expect(await okService.analyzeFoodImage(imageFile), '김치찌개');
        },
      );

      test('401 응답 시 캐시된 토큰을 무효화하고 새 토큰으로 1회 재시도한다', () async {
        final memoryStorage = _MemorySecureStorage();
        addTearDown(() {
          AuthService.mockClient = null;
          AuthService.mockStorage = null;
          AuthService.mockAppCheckTokenProvider = null;
          AuthService.setMockToken();
        });
        AuthService.mockStorage = memoryStorage;
        AuthService.mockAppCheckTokenProvider = () async => null;
        AuthService.setMockToken(
          accessToken: 'stale_access_token',
          refreshToken: 'valid_refresh_token',
          expiry: DateTime.now().add(const Duration(hours: 1)),
        );
        AuthService.mockClient = http_testing.MockClient((request) async {
          return http.Response(
            jsonEncode({
              'accessToken': 'fresh_access_token',
              'expiresIn': 3600,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final seenAuthHeaders = <String?>[];
        final proxyClient = http_testing.MockClient((request) async {
          seenAuthHeaders.add(request.headers['Authorization']);
          if (seenAuthHeaders.length == 1) {
            return http.Response('{"error":"Invalid token"}', 401);
          }
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'ok'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ApiProxyService(
          proxyClient,
          'https://test-proxy.example.com',
        );
        final result = await service.generateContent('hello');

        expect(result['candidates'], isNotEmpty);
        expect(seenAuthHeaders, [
          'Bearer stale_access_token',
          'Bearer fresh_access_token',
        ]);
      });

      test('PNG/WebP 시그니처에 맞는 mime_type을 전송하고 4MB 초과 파일은 사전 거부한다', () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'api_proxy_mime_test_',
        );
        addTearDown(() async {
          ApiProxyService.clearImageCache();
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final seenMimeTypes = <String>[];
        final client = http_testing.MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final parts =
              body['requestBody']['contents'][0]['parts'] as List<dynamic>;
          final inlineData = parts[1]['inline_data'] as Map<String, dynamic>;
          seenMimeTypes.add(inlineData['mime_type'] as String);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '김치찌개'},
                      ],
                    },
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });
        final service = ApiProxyService(
          client,
          'https://test-proxy.example.com',
          tokenProvider: () async => 'token',
        );

        final pngFile = File('${tempDir.path}/sample.png')
          ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
        final webpFile = File('${tempDir.path}/sample.webp')
          ..writeAsBytesSync([
            0x52,
            0x49,
            0x46,
            0x46,
            0x00,
            0x00,
            0x00,
            0x00,
            0x57,
            0x45,
            0x42,
            0x50,
          ]);
        final oversizedFile = File('${tempDir.path}/huge.jpg');
        final raf = await oversizedFile.open(mode: FileMode.write);
        await raf.truncate(4 * 1024 * 1024 + 1);
        await raf.close();

        expect(await service.analyzeFoodImage(pngFile), '김치찌개');
        expect(await service.analyzeFoodImage(webpFile), '김치찌개');
        expect(seenMimeTypes, ['image/png', 'image/webp']);

        await expectLater(
          service.analyzeFoodImage(oversizedFile),
          throwsA(isA<ImageValidationException>()),
        );
      });

      test(
        '삭제되거나 존재하지 않는 이미지 파일은 validateImage에서 즉시 ImageValidationException을 던진다',
        () async {
          var httpCalls = 0;
          final client = http_testing.MockClient((request) async {
            httpCalls++;
            return http.Response('{}', 200);
          });
          final service = ApiProxyService(
            client,
            'https://test-proxy.example.com',
            tokenProvider: () async => 'token',
          );

          await expectLater(
            service.validateImage(
              File('/nonexistent/review_ai_missing_img.jpg'),
            ),
            throwsA(
              isA<ImageValidationException>().having(
                (e) => e.message,
                'message',
                contains('찾을 수 없습니다'),
              ),
            ),
          );
          expect(httpCalls, 0);
        },
      );

      test(
        'AuthService 네트워크/타임아웃 오류는 ApiProxyService에서 NetworkException으로 보존된다',
        () async {
          final service = ApiProxyService(
            http_testing.MockClient((_) async => http.Response('{}', 200)),
            'https://test-proxy.example.com',
            tokenProvider: () async =>
                throw AuthException('네트워크 연결을 확인해주세요.', isNetworkError: true),
          );

          await expectLater(
            service.generateContent('hello'),
            throwsA(
              isA<NetworkException>().having(
                (e) => e.message,
                'message',
                contains('네트워크 연결을 확인해주세요.'),
              ),
            ),
          );

          final authFailService = ApiProxyService(
            http_testing.MockClient((_) async => http.Response('{}', 200)),
            'https://test-proxy.example.com',
            tokenProvider: () async =>
                throw AuthException('인증 서버에 연결할 수 없습니다.'),
          );

          await expectLater(
            authFailService.generateContent('hello'),
            throwsA(
              isA<ApiException>().having(
                (e) => e.message,
                'message',
                '인증 서버에 연결할 수 없습니다.',
              ),
            ),
          );
        },
      );
    });
  });
}

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> _values = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => _values[key];

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _values.remove(key);
  }
}
