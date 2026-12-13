import 'package:flutter/widgets.dart';

/// 页面边距、分区间距与列表项内边距。
abstract final class AppDimensions {
  /// 圆角六档：8 / 12 / 16 / 18 / 20 / 999（胶囊）。
  static const radiusXs = 8.0;
  static const radiusSm = 12.0;
  static const radiusMd = 16.0;
  static const radiusCard = 18.0;
  static const radiusLg = 20.0;
  static const radiusPill = 999.0;

  /// 间距八档：2 / 4 / 8 / 12 / 16 / 20 / 24 / 32。
  static const space2 = 2.0;
  static const space4 = 4.0;
  static const space8 = 8.0;
  static const space12 = 12.0;
  static const space16 = 16.0;
  static const space20 = 20.0;
  static const space24 = 24.0;
  static const space32 = 32.0;

  static const pagePaddingH = 24.0;
  static const pagePaddingV = 20.0;
  static const sectionGap = 16.0;

  /// 宽屏有悬浮侧栏时，页面内容左侧的内边距。
  ///
  /// 侧栏胶囊自身已经留出投影空间，页面若再按 [pagePaddingH] 留白，
  /// 主体和胶囊之间会空出一条明显的缝隙。这里只收紧左侧，
  /// 右侧仍保持 [pagePaddingH]，避免内容整体贴边。
  static const pagePaddingHWithSideNav = 8.0;

  /// 窄屏（手机）左右边距，给内容更多横向空间。
  static const pagePaddingHMobile = 16.0;

  /// 页面底部留白。
  static const pagePaddingBottom = 24.0;

  /// 桌面侧栏总宽（悬浮胶囊 + 靠近窗口一侧的投影留白）。
  static const sideNavWidth = 92.0;

  /// 悬浮胶囊底栏的基准高度（与 BottomNav 保持一致）。
  static const navBarHeight = 64.0;

  /// 动效三档统一节奏：微交互 150 / 常规过渡 200 / 页面级 260。
  ///
  /// 所有动画都必须取这里的档位，禁止再散写 180 / 190 / 220 / 240 这类近似值——
  /// 相邻档只差 10~20ms 时人眼能察觉「节奏不齐」，却说不清哪里怪。
  static const motionFast = Duration(milliseconds: 150);

  /// 页签切换、搜索胶囊、底部弹层、状态点渐变等常规过渡。
  static const motionBase = Duration(milliseconds: 200);

  /// 二级页推入 / 退出。
  static const motionPage = Duration(milliseconds: 260);

  /// 列表项逐个入场的起始延迟（[FadeInSection.order] 的乘数）。
  static const fadeStagger = Duration(milliseconds: 60);

  /// 骨架屏 shimmer 一个完整周期。
  static const shimmerPeriod = Duration(milliseconds: 1100);

  /// 主题切换水滴揭示的总时长。
  static const motionReveal = Duration(milliseconds: 580);

  /// 底栏随系统字号放大，最多放大到 1.3 倍。
  static double navBarHeightFor(BuildContext context) {
    final scale = (MediaQuery.textScalerOf(context).scale(11) / 11).clamp(
      1.0,
      1.3,
    );
    return navBarHeight * scale;
  }

  /// 胶囊底栏内部的上下留白（与 BottomNav 的内边距保持一致）。
  static const navBarPadding = 10.0;

  /// 悬浮底栏距屏幕底边的留白。
  ///
  /// 手势导航的系统安全区较高，整段让出会让胶囊离底边太远；
  /// 这里只保留一点呼吸位，把多余的安全区压掉。三键导航仍需完整让出。
  static double navBottomGap(BuildContext context) {
    // 必须用 viewPadding：Scaffold 在 extendBody 时会把底栏高度
    // 写进 body 的 padding.bottom，用 padding 会把自己算进去（90/164）。
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return inset >= 40 ? inset : 12;
  }

  /// 有悬浮底栏时，滚动内容末尾需要预留的底部留白。
  ///
  /// 留到胶囊上沿，再多留 [navContentGap]，最后一项不会贴死胶囊。
  static double listBottomWithNav(BuildContext context) =>
      navBottomGap(context) +
      navBarPadding +
      navBarHeightFor(context) +
      navContentGap;

  /// 内容末尾与胶囊上沿之间的呼吸位。
  static const navContentGap = 12.0;

  /// 有 FAB 时列表底部需要额外让出的高度。
  static const listBottomWithFab = 88.0;

  /// 可点击图标按钮的最小触控区域（Material 规范 48，视觉 40）。
  static const iconButtonSize = 40.0;

  static const iconSize = 22.0;
}

/// 全站统一断点，避免各页面各写一套魔法数字。
abstract final class AppBreakpoints {
  /// 窄屏 / 宽屏分界（手机与桌面布局切换）。
  static const narrow = 600.0;
}
