import 'package:astral_game/config/app_dimensions.dart';
import 'package:astral_game/config/theme.dart';
import 'package:astral_game/data/models/festival.dart';
import 'package:astral_game/data/services/settings/app_settings_service.dart';
import 'package:astral_game/di.dart';
import 'package:astral_game/ui/widgets/festival_particles.dart';
import 'package:astral_game/utils/runtime_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 解析问候语要带入的玩家昵称：优先调用方传入，其次读当前玩家资料。
String _resolveUserName(String provided) {
  final trimmed = provided.trim();
  if (trimmed.isNotEmpty) return trimmed;
  if (!getIt.isRegistered<AppSettingsService>()) return '';
  return getIt<AppSettingsService>().getUsername().trim();
}

/// 风景卡左上角的节日徽标；点击弹出节日祝福卡片。
class FestivalBadge extends StatelessWidget {
  const FestivalBadge({super.key, required this.festival, this.userName = ''});

  final Festival festival;

  /// 用于替换问候语中的 `{name}` 占位符。
  final String userName;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.34),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showFestivalCard(
          context,
          festival,
          userName: _resolveUserName(userName),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(festival.icon, size: 15, color: festival.color),
              const SizedBox(width: 6),
              Text(
                festival.name,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 展示节日祝福卡片；移动端轻震动，桌面播放系统提示音。
Future<void> showFestivalCard(
  BuildContext context,
  Festival festival, {
  String userName = '',
}) {
  if (RuntimePlatform.isMobile) {
    HapticFeedback.lightImpact();
  } else {
    SystemSound.play(SystemSoundType.click);
  }
  return showDialog<void>(
    context: context,
    barrierColor: astralDialogBarrierColor,
    builder: (ctx) => FestivalCard(festival: festival, userName: userName),
  );
}

/// 节日祝福卡片内容；独立成组件便于预览与测试。
class FestivalCard extends StatelessWidget {
  const FestivalCard({super.key, required this.festival, this.userName = ''});

  final Festival festival;

  /// 用于替换问候语中的 `{name}` 占位符。
  final String userName;

  @override
  Widget build(BuildContext context) {
    final palette = context.astralPalette;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          child: ColoredBox(
            color: palette.card,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 132,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(festival.color, Colors.black, 0.18)!,
                              festival.color.withValues(alpha: 0.82),
                            ],
                          ),
                        ),
                      ),
                      FestivalParticles(
                        mood: festival.mood,
                        color: Colors.white,
                      ),
                      Center(
                        child: Icon(
                          festival.icon,
                          size: 52,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        festival.name,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        festival.greetingFor(
                          DateTime.now(),
                          name: _resolveUserName(userName),
                        ),
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('收下祝福'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '节日氛围可在 设置 - 应用 中关闭',
                        style: textTheme.labelSmall?.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
