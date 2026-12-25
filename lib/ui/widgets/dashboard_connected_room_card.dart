import 'package:astral_game/config/app_dimensions.dart';
import 'package:astral_game/config/theme.dart';
import 'package:astral_game/data/models/game_catalog.dart';
import 'package:astral_game/ui/widgets/app_toast.dart';
import 'package:astral_game/ui/widgets/astral_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 已连接房间卡：游戏封面、房间名、房间码、分享/收藏/离开按钮。
class ConnectedRoomCard extends StatelessWidget {
  const ConnectedRoomCard({
    super.key,
    required this.roomDisplayName,
    this.roomGameId,
    this.roomShortCode,
    this.isLinking = false,
    required this.onShare,
    required this.onDisconnect,
    required this.onBookmark,
    this.isBookmarked = false,
    this.showEasyTierActions = true,
  });

  final String roomDisplayName;
  final String? roomGameId;
  final String? roomShortCode;
  final bool isLinking;
  final VoidCallback onShare;
  final VoidCallback onDisconnect;
  final VoidCallback onBookmark;
  final bool isBookmarked;

  /// 短码、收藏、分享都是 EasyTier 专属；Steam 大厅随时消失，没有可分享/收藏的对象。
  final bool showEasyTierActions;

  @override
  Widget build(BuildContext context) {
    final palette = context.astralPalette;
    final textTheme = Theme.of(context).textTheme;
    final game = GameCatalog.byId(roomGameId);
    final code = roomShortCode?.trim() ?? '';

    return AstralCard(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.space16,
        AppDimensions.space16,
        AppDimensions.space16,
        AppDimensions.space16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLinking) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.space12,
                vertical: AppDimensions.space12,
              ),
              decoration: BoxDecoration(
                color: palette.accentMuted,
                borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '正在连接组网…'
                      '${showEasyTierActions && code.isNotEmpty ? '短码可先分享给好友' : ''}',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (game != null)
                GameGridCover(game: game)
              else
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: palette.accentMuted,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
                  ),
                  child: Icon(Icons.meeting_room, color: palette.accent),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roomDisplayName,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      game?.displayName ?? '',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (showEasyTierActions && code.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '房间码',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: palette.textTertiary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // 字号随可用宽度自适应：始终按整宽铺满，不折行、不省略。
                                SizedBox(
                                  width: double.infinity,
                                  child: FittedBox(
                                    fit: BoxFit.fitWidth,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      code,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 3,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '复制短码',
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: code),
                              );
                              if (context.mounted) {
                                showAppToast(context, '已复制：$code');
                              }
                            },
                            icon: Icon(
                              Icons.copy,
                              size: 18,
                              color: palette.accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (showEasyTierActions) ...[
                IconButton(
                  tooltip: isBookmarked ? '取消收藏' : '收藏当前房间',
                  onPressed: onBookmark,
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: palette.accent,
                    fill: isBookmarked ? 1 : 0,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: showEasyTierActions
                    ? FilledButton.tonal(
                        onPressed: onShare,
                        child: const Text('分享'),
                      )
                    : OutlinedButton(
                        onPressed: onDisconnect,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.error,
                          side: BorderSide(
                            color: palette.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Text('离开房间'),
                      ),
              ),
              if (showEasyTierActions) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDisconnect,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.error,
                      side: BorderSide(
                        color: palette.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Text('离开'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
