import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/services/notification_service.dart';
import 'package:review_ai/services/cache_service.dart';
import 'package:review_ai/presentation/widgets/settings/notification_tile.dart';
import 'package:review_ai/presentation/widgets/settings/cache_clear_tile.dart';

/// 앱 설정 바텀시트
///
/// 점심/저녁 알림 및 캐시 관리 설정 UI입니다.
class SettingsSheet extends StatefulWidget {
  final NotificationService? notificationService;
  final CacheService? cacheService;

  const SettingsSheet({super.key, this.notificationService, this.cacheService});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const SettingsSheet(),
    );
  }

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final NotificationService _notificationService;
  late final CacheService _cacheService;

  bool _lunchEnabled = false;
  bool _dinnerEnabled = false;
  bool _isLoading = true;
  bool _isBusy = false;
  String _cacheSize = '계산 중...';
  String? _statusMessage;
  bool _isStatusError = false;

  @override
  void initState() {
    super.initState();
    _notificationService = widget.notificationService ?? NotificationService();
    _cacheService = widget.cacheService ?? CacheService();
    _loadSettings();
  }

  Future<void> _loadNotificationStates() async {
    final lunch = await _notificationService.isLunchNotificationEnabled();
    final dinner = await _notificationService.isDinnerNotificationEnabled();
    if (mounted) {
      setState(() {
        _lunchEnabled = lunch;
        _dinnerEnabled = dinner;
      });
    }
  }

  Future<void> _loadSettings() async {
    try {
      await _loadNotificationStates();

      // 캐시 용량 계산
      final bytes = await _cacheService.calculateTotalCacheSize();
      final mbString = _cacheService.formatBytesToMB(bytes);

      if (mounted) {
        setState(() {
          _cacheSize = mbString;
        });
      }
    } catch (e, stack) {
      LoggerService.e('설정 로드 중 오류 발생', e, stack);
      if (mounted) {
        setState(() => _cacheSize = '확인 불가');
      }
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<bool> _ensurePermission() async {
    if (await _notificationService.hasPermission()) {
      return true;
    }

    final granted = await _notificationService.requestPermissions();
    if (!granted && mounted) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: const Text(
            '알림 권한 필요',
            style: TextStyle(fontFamily: 'SCDream'),
          ),
          content: const Text(
            '알림 권한이 필요합니다. 설정에서 알림을 허용해주세요.',
            style: TextStyle(fontFamily: 'SCDream'),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('취소', style: TextStyle(fontFamily: 'SCDream')),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.of(dialogContext).pop();
                openAppSettings();
              },
              child: const Text('설정', style: TextStyle(fontFamily: 'SCDream')),
            ),
          ],
        ),
      );
    }
    return granted;
  }

  Future<void> _toggleNotification({
    required bool value,
    required Future<void> Function(bool) toggle,
    required String label,
  }) async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    try {
      if (value) {
        final hasPermission = await _ensurePermission();
        if (!hasPermission) {
          await _loadNotificationStates();
          return;
        }
      }

      await toggle(value);
      await _loadNotificationStates();
    } catch (e, stack) {
      LoggerService.e('$label 알림 설정 변경 실패', e, stack);
      await _loadNotificationStates();
      if (mounted) {
        setState(() {
          _statusMessage = '알림 설정 변경에 실패했습니다. 잠시 후 다시 시도해주세요.';
          _isStatusError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      } else {
        _isBusy = false;
      }
    }
  }

  Future<void> _toggleLunch(bool value) => _toggleNotification(
    value: value,
    toggle: _notificationService.toggleLunchNotification,
    label: '점심',
  );

  Future<void> _toggleDinner(bool value) => _toggleNotification(
    value: value,
    toggle: _notificationService.toggleDinnerNotification,
    label: '저녁',
  );

  Future<void> _confirmAndClearCache() async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      final confirmed = await showCupertinoDialog<bool>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: const Text('캐시 지우기', style: TextStyle(fontFamily: 'SCDream')),
          content: const Text(
            '앱에 임시로 저장된 이미지와 데이터를 지웁니다.\n앱 사용 속도가 일시적으로 느려질 수 있습니다.',
            style: TextStyle(fontFamily: 'SCDream'),
          ),
          actions: [
            CupertinoDialogAction(
              child: const Text('취소', style: TextStyle(fontFamily: 'SCDream')),
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('지우기', style: TextStyle(fontFamily: 'SCDream')),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        setState(() {
          _isLoading = true;
          _statusMessage = null;
        });
        await _cacheService.clearAllCache();
        await _loadSettings(); // 다시 캐시 용량 산정 (0MB 확인용)
        if (mounted) {
          setState(() {
            _statusMessage = '캐시를 모두 지웠습니다.';
            _isStatusError = false;
          });
        }
      }
    } catch (e, stack) {
      LoggerService.e('캐시 정리 중 오류 발생', e, stack);
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } finally {
      _isBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:
            Theme.of(context).dialogTheme.backgroundColor ??
            Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 드래그 핸들
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // 헤더
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.notifications_active,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '식사 알림',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'SCDream',
                            ),
                          ),
                          Text(
                            '식사 시간에 알림을 받아보세요',
                            style: TextStyle(
                              fontSize: 13,
                              color:
                                  Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color ??
                                  Colors.grey,
                              fontFamily: 'SCDream',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 알림 설정 목록
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: CupertinoActivityIndicator(),
                )
              else ...[
                NotificationTile(
                  icon: Icons.wb_sunny_outlined,
                  iconColor:
                      Theme.of(context).iconTheme.color ?? Colors.grey[800]!,
                  title: '점심 알림',
                  subtitle: '매일 오후 12:00',
                  value: _lunchEnabled,
                  onChanged: _isBusy ? null : _toggleLunch,
                ),
                NotificationTile(
                  icon: Icons.nightlight_outlined,
                  iconColor:
                      Theme.of(context).iconTheme.color ?? Colors.grey[800]!,
                  title: '저녁 알림',
                  subtitle: '매일 오후 7:00',
                  value: _dinnerEnabled,
                  onChanged: _isBusy ? null : _toggleDinner,
                ),

                const Divider(height: 32),

                CacheClearTile(
                  cacheSize: _cacheSize,
                  onClearPressed: _confirmAndClearCache,
                ),
                if (_statusMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _isStatusError
                            ? Theme.of(context).colorScheme.errorContainer
                            : Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: 'SCDream',
                          color: _isStatusError
                              ? Theme.of(context).colorScheme.onErrorContainer
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
              ],

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
