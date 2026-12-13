/// 全站字号档位。
///
/// 只允许这七档整数：10.5 / 11.5 / 15.5 这类半像素在 100% 缩放下会被
/// 栅格化成模糊边缘，同一屏出现 10 与 10.5 两种「小字」也会显得排版不齐。
abstract final class AppTypography {
  /// 极小注脚、图表刻度。
  static const micro = 10.0;

  /// 次要说明文字。
  static const caption = 11.0;

  /// 列表标签、辅助数值。
  static const label = 12.0;

  /// 正文。
  static const body = 13.0;

  /// 强调正文、按钮文字。
  static const emphasis = 14.0;

  /// 小标题。
  static const title = 15.0;

  /// 弹窗标题、成员主名称。
  static const heading = 16.0;
}
