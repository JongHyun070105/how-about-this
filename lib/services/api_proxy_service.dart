import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:review_ai/core/exceptions.dart';
import 'package:review_ai/utils/gemini_response_parser.dart';
import 'package:review_ai/services/prompt_builder.dart';
import 'package:review_ai/services/auth_service.dart';
import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/utils/error_handler.dart';
import 'package:review_ai/core/utils/logger_service.dart';

/// Cloudflare Workers API 프록시 서버를 통한 Gemini API 호출 서비스
class ApiProxyService {
  // 이미지 파일 캐시 (파일 경로 -> {base64, mimeType, size, modified})
  static final Map<
    String,
    ({String base64, String mimeType, int size, DateTime modified})
  >
  _imageMemoryCache = {};

  // 캐시 상태 초기화 기능 (테스트 및 벤치마크용)
  @visibleForTesting
  static void clearImageCache() => _imageMemoryCache.clear();

  /// 특정 이미지 캐시 항목 즉시 제거 (메모리 최적화)
  static void evictImage(String path) => _imageMemoryCache.remove(path);

  final http.Client _client;
  final String _proxyUrl;
  final Future<String?> Function()? _tokenProvider;

  ApiProxyService(
    this._client,
    this._proxyUrl, {
    Future<String?> Function()? tokenProvider,
  }) : _tokenProvider = tokenProvider;

  /// 프록시 서버를 통한 Gemini API 호출 (JWT 인증 사용)
  Future<Map<String, dynamic>> _callGeminiApi(
    String endpoint,
    Map<String, dynamic> requestBody,
  ) async {
    final url = Uri.parse('$_proxyUrl/api/gemini-proxy');

    try {
      Future<http.Response> sendWithToken(String? token) {
        return _client
            .post(
              url,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'endpoint': endpoint,
                'requestBody': requestBody,
              }),
            )
            .timeout(ApiConfig.timeout);
      }

      // JWT 토큰 가져오기 (주입된 provider가 있으면 사용, 없으면 기본 AuthService 사용)
      var accessToken = _tokenProvider != null
          ? await _tokenProvider()
          : await AuthService.getValidAccessToken();

      var response = await sendWithToken(accessToken);

      // 키 로테이션/시계 오차로 401 발생 시 캐시된 토큰 무효화 후 1회 재시도
      if (response.statusCode == 401 && _tokenProvider == null) {
        await AuthService.invalidateAccessToken(failedToken: accessToken);
        accessToken = await AuthService.getValidAccessToken();
        response = await sendWithToken(accessToken);
      }

      if (response.statusCode == 200) {
        final responseBody = utf8.decode(response.bodyBytes);
        LoggerService.i(
          'Proxy API Response received (length: ${responseBody.length})',
        );
        return jsonDecode(responseBody);
      } else {
        // 에러 응답 처리 - JSON이 아닐 수도 있음
        final responseBody = utf8.decode(response.bodyBytes);
        LoggerService.w(
          'API Error Response (${response.statusCode}): $responseBody',
        );

        // JSON 파싱 시도
        try {
          final errorData = jsonDecode(responseBody);
          if (errorData is Map) {
            final message =
                errorData['message'] ??
                errorData['details'] ??
                errorData['error'];
            if (message != null) {
              throw GeminiApiException(
                message.toString(),
                statusCode: response.statusCode,
              );
            }
          }
        } on FormatException {
          // JSON 형식이 아닌 경우 fallback 처리로 진행
        }
        LoggerService.w(
          'API Error Response (non-JSON): ${responseBody.length > 100 ? responseBody.substring(0, 100) : responseBody}',
        );
        throw GeminiApiException(
          'API 서버 응답 오류가 발생했습니다.',
          statusCode: response.statusCode,
        );
      }
    } on TimeoutException {
      throw NetworkException('요청 시간이 초과되었습니다.');
    } on SocketException {
      throw NetworkException('인터넷 연결을 확인해주세요.');
    } on AuthException catch (e) {
      if (e.isNetworkError) {
        throw NetworkException(e.message);
      }
      throw ApiException(e.message);
    } catch (e) {
      LoggerService.e('ApiProxyService Error: $e');
      if (e is ApiException) rethrow;
      throw ApiException(ErrorHandler.sanitizeMessage(e));
    }
  }

  /// 콘텐츠 생성
  Future<Map<String, dynamic>> generateContent(String prompt) async {
    final requestBody = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.0,
        'topK': 10,
        'topP': 0.6,
        'maxOutputTokens': 2048,
      },
    };
    return await _callGeminiApi('generateContent', requestBody);
  }

  /// 리뷰 생성
  Future<List<String>> generateReviews({
    required String foodName,
    required double deliveryRating,
    required double tasteRating,
    required double portionRating,
    required double priceRating,
    required String reviewStyle,
    File? foodImage,
  }) async {
    final prompt = PromptBuilder.buildReviewPrompt(
      foodName: foodName,
      deliveryRating: deliveryRating,
      tasteRating: tasteRating,
      portionRating: portionRating,
      priceRating: priceRating,
      reviewStyle: reviewStyle,
      foodImage: foodImage,
    );

    try {
      final parts = await _buildParts(prompt, foodImage);

      final requestBody = {
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {
          'temperature': 0.3,
          'topK': 40,
          'topP': 0.8,
          'maxOutputTokens': 512,
        },
      };

      final data = await _callGeminiApi('generateContent', requestBody);

      final content = GeminiResponseParser.extractText(data);
      if (content == null) {
        throw ParsingException('리뷰 텍스트를 찾을 수 없습니다.');
      }

      try {
        final cleanedContent = GeminiResponseParser.cleanMarkdownJson(content);
        final decodedJson = json.decode(cleanedContent);
        final decoded = GeminiResponseParser.extractListFromWrappedJson(
          decodedJson,
        );
        final reviews = decoded.map((e) => e.toString()).toList();

        if (reviews.isEmpty) {
          throw ParsingException('유효한 리뷰가 생성되지 않았습니다.');
        }

        return reviews;
      } on FormatException {
        throw ParsingException('API 응답 형식이 올바르지 않습니다.');
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ParsingException('리뷰 생성 중 오류가 발생했습니다.');
    }
  }

  /// 이미지 검증
  Future<bool> validateImage(File foodImage) async {
    const prompt =
        'Analyze the attached image. Is this a picture of food, a dish, a meal, snacks, or drinks suitable for a food review? '
        'Respond with only a JSON object: {"is_food": true} or {"is_food": false}.';

    try {
      final parts = await _buildParts(prompt, foodImage);

      final requestBody = {
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {
          'temperature': 0.0,
          'maxOutputTokens': 256,
          'responseMimeType': 'application/json',
        },
      };

      final data = await _callGeminiApi('generateContent', requestBody);

      final content = GeminiResponseParser.extractText(data);
      if (content == null || content.isEmpty) {
        LoggerService.w('validateImage: 모델 응답이 비어있어 기본 통과 처리');
        return true;
      }

      try {
        final cleanedContent = GeminiResponseParser.cleanMarkdownJson(content);
        final decoded = json.decode(cleanedContent);
        if (decoded is Map<String, dynamic>) {
          final isFood = decoded['is_food'];
          if (isFood is bool) return isFood;
        }
        return content.toLowerCase().contains('true');
      } on FormatException {
        final containsTrue = content.toLowerCase().contains('true');
        final containsFalse = content.toLowerCase().contains('false');
        if (containsTrue && !containsFalse) return true;
        if (containsFalse && !containsTrue) return false;
        return true;
      } catch (e) {
        LoggerService.w('validateImage 파싱 오류: $e (기본 통과)');
        return true;
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      LoggerService.e('이미지 검증 중 오류 발생 (기본 통과): $e');
      return true;
    }
  }

  /// 음식 이미지 분석 (Vision AI)
  Future<String> analyzeFoodImage(File foodImage) async {
    const prompt =
        'Analyze this image. Is it food? If NO, return "NOT_FOOD". If YES, return its name in Korean. Return ONLY the name or "NOT_FOOD". Do not add any punctuation or extra words.';

    try {
      final parts = await _buildParts(prompt, foodImage);

      final requestBody = {
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {'temperature': 0.0, 'maxOutputTokens': 100},
      };

      final data = await _callGeminiApi('generateContent', requestBody);

      final content = GeminiResponseParser.extractText(data);
      if (content == null) {
        throw ParsingException('모델의 응답을 파싱할 수 없습니다.');
      }

      return content.trim();
    } on ApiException {
      rethrow;
    } catch (e) {
      LoggerService.e('Vision AI Error', e);
      throw ParsingException('이미지 분석 중 오류가 발생했습니다.');
    }
  }

  /// 개인화된 추천 프롬프트 생성 (PromptBuilder에 위임)
  Future<String> buildPersonalizedRecommendationPrompt({
    required String category,
    required List<String> recentFoods,
  }) {
    return PromptBuilder.buildPersonalizedRecommendationPrompt(
      category: category,
      recentFoods: recentFoods,
    );
  }

  static String _detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  static Future<({String base64, String mimeType})> _getOrCacheImageBase64(
    File file,
  ) async {
    const int maxImageBytes = 4 * 1024 * 1024;
    final path = file.path;
    final stat = await file.stat();
    if (stat.type == FileSystemEntityType.notFound) {
      _imageMemoryCache.remove(path);
      throw ImageValidationException('선택된 이미지 파일을 찾을 수 없습니다. 사진을 다시 선택해주세요.');
    }
    if (stat.size > maxImageBytes) {
      throw ImageValidationException('이미지 크기가 너무 큽니다 (최대 4MB).');
    }

    final cached = _imageMemoryCache.remove(path);
    if (cached != null &&
        cached.size == stat.size &&
        cached.modified == stat.modified) {
      _imageMemoryCache[path] = cached;
      LoggerService.d(
        'Serving base64 image encoding from memory cache for path: $path',
      );
      return (base64: cached.base64, mimeType: cached.mimeType);
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException {
      _imageMemoryCache.remove(path);
      throw ImageValidationException('선택된 이미지 파일을 읽을 수 없습니다. 사진을 다시 선택해주세요.');
    }
    if (bytes.length > maxImageBytes) {
      throw ImageValidationException('이미지 크기가 너무 큽니다 (최대 4MB).');
    }
    final mimeType = _detectImageMimeType(bytes);
    final base64 = bytes.length >= 64 * 1024
        ? await Isolate.run(() => base64Encode(bytes))
        : base64Encode(bytes);
    final result = (
      base64: base64,
      mimeType: mimeType,
      size: stat.size,
      modified: stat.modified,
    );

    // 캐시 용량 초과 시 가장 오래된 항목 제거 (메모리 누수 방지)
    const int maxCacheEntries = 3;
    if (_imageMemoryCache.length >= maxCacheEntries) {
      _imageMemoryCache.remove(_imageMemoryCache.keys.first);
    }
    _imageMemoryCache[path] = result;
    return (base64: base64, mimeType: mimeType);
  }

  /// 이미지 파트 구성
  Future<List<Map<String, dynamic>>> _buildParts(
    String prompt,
    File? foodImage,
  ) async {
    final List<Map<String, dynamic>> parts = [
      {'text': prompt},
    ];

    if (foodImage != null) {
      final encoded = await _getOrCacheImageBase64(foodImage);
      parts.add({
        'inline_data': {'mime_type': encoded.mimeType, 'data': encoded.base64},
      });
    }
    return parts;
  }
}
