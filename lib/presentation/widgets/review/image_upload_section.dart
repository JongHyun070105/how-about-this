import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/config/security_config.dart';
import 'package:review_ai/config/ui_constants.dart';
import 'package:review_ai/core/utils/logger_service.dart';

class _ImageValidationException implements Exception {
  final String message;
  const _ImageValidationException(this.message);
}

final isPickingImageProvider = StateProvider<bool>((ref) => false);

class ImageUploadSection extends ConsumerWidget {
  const ImageUploadSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(reviewProvider.select((s) => s.image));
    final isPicking = ref.watch(isPickingImageProvider);

    return Semantics(
      label: image == null
          ? '음식 사진 업로드. 현재 선택된 사진 없음.'
          : '음식 사진 업로드. 현재 사진 선택됨.',
      hint: '탭하여 갤러리에서 사진을 선택하세요',
      button: true,
      child: GestureDetector(
        onTap: isPicking ? null : () => _pickImage(ref, context),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(
                color: Theme.of(context).dividerColor,
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(
                    context,
                  ).shadowColor.withAlpha((255 * 0.05).round()),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: _buildImageContent(context, image, isPicking),
          ),
        ),
      ),
    );
  }

  Widget _buildImageContent(
    BuildContext context,
    File? imageFile,
    bool isPicking,
  ) {
    if (isPicking) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12.0),
                Text(
                  '이미지 처리 중...',
                  style: TextStyle(
                    fontSize: 14.0,
                    fontFamily: 'SCDream',
                    color: Theme.of(context).disabledColor,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  '잠시만 기다려주세요',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontFamily: 'SCDream',
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (imageFile == null) {
      return _buildEmptyPlaceholder(context);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12.0),
      child: Image.file(
        imageFile,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _buildEmptyPlaceholder(context),
      ),
    );
  }

  Widget _buildEmptyPlaceholder(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).hoverColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 48.0,
                  color: Theme.of(context).disabledColor,
                ),
              ),
              const SizedBox(height: 16.0),
              Text(
                '이미지 업로드',
                style: TextStyle(
                  fontSize: 16.0,
                  fontFamily: 'SCDream',
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4.0),
              Text(
                '탭하여 사진 선택',
                style: TextStyle(
                  fontSize: 12.0,
                  fontFamily: 'SCDream',
                  color: Theme.of(context).disabledColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pickImage(WidgetRef ref, BuildContext context) async {
    final pickingNotifier = ref.read(isPickingImageProvider.notifier);
    if (pickingNotifier.state) return;

    pickingNotifier.state = true;
    try {
      final picker = ImagePicker();

      // 향상된 이미지 선택 옵션
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: UiConstants.maxImageDimension,
        maxHeight: UiConstants.maxImageDimension,
        imageQuality: UiConstants.imageQuality,
      );

      // 권한 거부 처리: picked가 null이면 사용자가 취소했거나 권한이 없음
      if (picked == null) {
        // 사용자가 직접 취소한 경우는 조용히 리턴
        return;
      }

      final imageFile = File(picked.path);

      // 파일 존재 확인
      if (!await imageFile.exists()) {
        throw const _ImageValidationException('선택된 이미지 파일을 찾을 수 없습니다.');
      }

      // 파일 크기 체크
      final fileSize = await imageFile.length();
      const maxSizeBytes = UiConstants.maxImageSizeMB * 1024 * 1024;
      if (fileSize > maxSizeBytes) {
        throw const _ImageValidationException(
          '이미지 파일이 너무 큽니다.\n${UiConstants.maxImageSizeMB}MB 이하의 이미지를 선택해주세요.',
        );
      }

      if (fileSize == 0) {
        throw const _ImageValidationException('선택된 이미지 파일이 손상되었습니다.');
      }

      LoggerService.d(
        '선택된 이미지: ${imageFile.path}, 크기: ${(fileSize / 1024 / 1024).toStringAsFixed(2)}MB',
      );

      // 약간의 지연을 추가하여 사용자 경험 개선
      await Future.delayed(UiConstants.mediumAnimation);

      if (!context.mounted) return;
      ref.read(reviewProvider.notifier).setImage(imageFile);
    } on _ImageValidationException catch (e) {
      if (!context.mounted) return;
      showAppDialog(
        context,
        title: '이미지 선택 오류',
        message: e.message,
        isError: true,
      );
    } catch (e) {
      LoggerService.e(
        '이미지 선택 오류: ${SecurityConfig.sanitizeErrorMessage(e.toString())}',
      );
      if (!context.mounted) return;
      showAppDialog(
        context,
        title: '이미지 선택 오류',
        message: '이미지를 불러오는 중 오류가 발생했습니다. 다시 시도해주세요.',
        isError: true,
      );
    } finally {
      if (pickingNotifier.mounted) {
        pickingNotifier.state = false;
      }
    }
  }
}
