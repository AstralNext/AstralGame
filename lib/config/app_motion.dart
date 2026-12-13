import 'package:flutter/widgets.dart';

/// 动效统一入口：唯一负责「减少动态效果」的判断。
///
/// 系统开启减少动效时返回 [Duration.zero]，动画直接跳到终态；
/// 需要非零时长的 [AnimationController] 用 [tick] 取 1ms 替代。
/// 新写动画一律走这里，不要各自 `MediaQuery.disableAnimationsOf`。
abstract final class AppMotion {
  /// 常规动画时长；减少动效时归零。
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

  /// [AnimationController] 等不接受零时长的场景；减少动效时取 1ms。
  static Duration tick(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context)
      ? const Duration(milliseconds: 1)
      : duration;
}
