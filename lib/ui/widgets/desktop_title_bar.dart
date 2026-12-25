import 'package:astral_game/config/theme.dart';
import 'package:astral_game/ui/widgets/chrome_bar.dart';
import 'package:astral_game/ui/widgets/window_button.dart';
import 'package:astral_game/utils/runtime_platform.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// 桌面窗口标题栏（拖拽 + 窗口控制按钮）。
///
/// 底色透明：桌面壳整窗统一用页面底色，顶栏不再单独铺一条画布色，
/// 否则会在侧栏胶囊旁边露出一块颜色不同的接缝。
///
/// macOS 已有原生左上角红黄绿窗口按钮，因此隐藏右侧 Windows 三键，
/// 并支持双击标题栏缩放/还原窗口。
///
/// 由父级 Shell 维护 [isMaximized] 状态，通过 WindowListener 同步
/// 最大化/还原事件，避免本地状态与系统真实状态漂移（双击标题栏、
/// 系统菜单最大化、拖拽到顶部边缘都不会触发按钮自身 setState）。
///
/// [center] 非空时隐藏应用名，中间区域显示该组件（如收藏页搜索胶囊）。
class DesktopTitleBar extends StatelessWidget {
  const DesktopTitleBar({
    super.key,
    required this.onClose,
    required this.isMaximized,
    required this.onToggleMaximize,
    this.center,
  });

  final VoidCallback onClose;
  final bool isMaximized;
  final Future<void> Function() onToggleMaximize;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final palette = context.astralPalette;
    final isMacOS = RuntimePlatform.isMacOS;

    return GestureDetector(
      // 顶栏不再铺底色，必须显式吃下整个区域，否则空白处拖不动窗口。
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: isMacOS ? () => onToggleMaximize() : null,
      child: ChromeBar(
        center: center,
        minHeight: isMacOS ? 38 : 44,
        trailing: isMacOS
            ? const SizedBox.shrink()
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WindowButton(
                    icon: Icons.remove,
                    iconSize: 16,
                    hoverColor: palette.accentMuted,
                    iconColor: palette.textPrimary,
                    onTap: () => windowManager.minimize(),
                  ),
                  WindowButton(
                    icon: isMaximized ? Icons.filter_none : Icons.crop_square,
                    iconSize: 14,
                    hoverColor: palette.accentMuted,
                    iconColor: palette.textPrimary,
                    onTap: () => onToggleMaximize(),
                  ),
                  WindowButton(
                    icon: Icons.close,
                    iconSize: 16,
                    hoverColor: palette.error.withValues(alpha: 0.2),
                    iconColor: palette.textPrimary,
                    onTap: () => onClose(),
                  ),
                ],
              ),
      ),
    );
  }
}
