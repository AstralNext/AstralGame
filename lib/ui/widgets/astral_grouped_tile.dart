import 'package:astral_game/config/app_dimensions.dart';
import 'package:astral_game/config/app_typography.dart';
import 'package:astral_game/config/theme.dart';
import 'package:astral_game/ui/widgets/grouped_tile_shape.dart';
import 'package:flutter/material.dart';

/// 分组卡片内统一的设置行（MD3）：
/// 主色图标 + 标题/副标题 + trailing 控件（开关/按钮/chevron）+ 缩进分隔线。
///
/// 三种行型：
/// - 导航行：传 [onTap]，不传 [trailing] → 自动显示 chevron
/// - 控件行：传 [trailing]（如 [Switch]），[onTap] 可选（整行点击切换开关）
/// - 纯展示行：都不传
class AstralGroupedTile extends StatelessWidget {
  const AstralGroupedTile({
    super.key,
    required this.icon,
    required this.label,
    required this.index,
    required this.count,
    this.subtitle,
    this.subtitleMuted = false,
    this.onTap,
    this.trailing,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool subtitleMuted;
  final VoidCallback? onTap;

  /// trailing 控件（Switch/按钮/外链图标等）；为 null 且有 onTap 时显示 chevron。
  final Widget? trailing;
  final int index;
  final int count;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.astralPalette;
    final divider = theme.dividerColor;
    final shape = groupedTileShape(index: index, count: count);
    final borderRadius = groupedTileBorderRadius(index: index, count: count);

    Widget? tail = trailing;
    if (tail == null && onTap != null) {
      tail = Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
      );
    }

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            splashColor: palette.accentMuted,
            highlightColor: palette.accent.withValues(
              alpha: AppInteraction.pressedOpacity,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppDimensions.space16,
                subtitle != null ? 12 : 14,
                AppDimensions.space12,
                subtitle != null ? 12 : 14,
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: scheme.primary,
                    size: AppDimensions.iconSize,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: AppTypography.title,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: subtitleMuted
                                  ? scheme.onSurfaceVariant.withValues(
                                      alpha: 0.7,
                                    )
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (tail != null) ...[const SizedBox(width: 12), tail],
                ],
              ),
            ),
          ),
        ),
        if (showDivider && index < count - 1)
          Divider(height: 1, thickness: 1, indent: 56, color: divider),
      ],
    );
  }
}
