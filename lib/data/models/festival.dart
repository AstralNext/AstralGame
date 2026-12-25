import 'package:flutter/material.dart';

/// 节日日期规则：决定该节日在每个公历年里的落点。
enum FestivalDateRule {
  /// 固定公历月日。
  solar,

  /// 农历月日（闰月不重复触发）。
  lunar,

  /// 公历某月第 n 个星期几（如母亲节、感恩节）。
  nthWeekday,

  /// 农历腊月最后一天（除夕，廿九或三十）。
  lunarEve,

  /// 二十四节气中的某一天（如清明）。
  solarTerm,
}

/// 节日氛围粒子类型，首页风景卡据此选择叠绘的粒子形态。
enum FestivalMood {
  none,
  snow,
  petal,
  lantern,
  heart,
  confetti,
  moon,
  pumpkin,
  leaf,
  drizzle,
}

/// 单个节日彩蛋的静态定义：文案、图标、主题色与日期规则。
@immutable
class Festival {
  const Festival({
    required this.id,
    required this.name,
    required this.greetings,
    required this.icon,
    required this.color,
    required this.rule,
    this.month = 0,
    this.day = 0,
    this.weekday = DateTime.monday,
    this.nth = 1,
    this.term = '',
    this.mood = FestivalMood.none,
    this.priority = 0,
  });

  /// 稳定标识，用于持久化"今天已展示"等状态。
  final String id;

  /// 节日名，作为徽标文字。
  final String name;

  /// 问候词条；`{name}` 会替换成用户昵称。
  final List<String> greetings;

  final IconData icon;

  /// 节日主题色；粒子与徽标按该色着色。
  final Color color;

  final FestivalDateRule rule;

  /// 公历或农历月份。
  final int month;

  /// 公历或农历日。
  final int day;

  /// [FestivalDateRule.nthWeekday] 使用的星期几。
  final int weekday;

  /// [FestivalDateRule.nthWeekday] 使用的第几个。
  final int nth;

  /// [FestivalDateRule.solarTerm] 使用的节气名。
  final String term;

  final FestivalMood mood;

  /// 同日多节日的展示优先级，数值大者胜出（如中秋与国庆重合成中秋）。
  final int priority;

  /// 当天问候语：按日期确定性选取一条，同一天多次构建结果一致。
  ///
  /// [name] 用于替换文案中的 `{name}` 占位符；为空时退回「你」。
  String greetingFor(DateTime date, {String name = ''}) {
    if (greetings.isEmpty) return '';
    final seed = _hashOf(id) + date.year * 372 + date.month * 31 + date.day;
    final picked = greetings[seed % greetings.length];
    return picked.replaceAll('{name}', name.isEmpty ? '你' : name);
  }

  static int _hashOf(String value) {
    var hash = 17;
    for (final unit in value.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return hash;
  }
}
