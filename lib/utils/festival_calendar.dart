import 'package:astral_game/data/models/festival.dart';
import 'package:flutter/material.dart';
import 'package:lunar/lunar.dart';

/// 内置节日清单与日期解析。
///
/// 判定窗口为当天 00:00–23:59：
/// - 公历固定节日直接比对月日；
/// - 春节 / 元宵 / 端午 / 七夕 / 中秋按农历换算，闰月不重复触发；
/// - 清明按节气判定；
/// - 母亲节、父亲节、感恩节按浮动规则计算。
abstract final class FestivalCalendar {
  /// 全部彩蛋节日。同日命中多个时取 [Festival.priority] 最大者。
  static const List<Festival> festivals = [
    _springFestival,
    _lunarNewYearEve,
    _midAutumn,
    _newYear,
    _christmas,
    _christmasEve,
    _lantern,
    _valentine,
    _qixi,
    _nationalDay,
    _dragonBoat,
    _childrensDay,
    _womensDay,
    _labourDay,
    _teachersDay,
    _mothersDay,
    _fathersDay,
    _thanksgiving,
    _qingming,
    _aprilFools,
    _halloween,
    _newYearEve,
  ];

  /// 返回 [date] 当天命中的节日，无节日返回 null。
  static Festival? resolve(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    Festival? matched;
    for (final festival in festivals) {
      if (!_matches(festival, day)) continue;
      if (matched == null || festival.priority > matched.priority) {
        matched = festival;
      }
    }
    return matched;
  }

  static bool _matches(Festival festival, DateTime date) {
    switch (festival.rule) {
      case FestivalDateRule.solar:
        return date.month == festival.month && date.day == festival.day;
      case FestivalDateRule.lunar:
        final lunar = Lunar.fromDate(date);
        return lunar.getMonth() == festival.month &&
            lunar.getDay() == festival.day;
      case FestivalDateRule.nthWeekday:
        if (date.month != festival.month || date.weekday != festival.weekday) {
          return false;
        }
        return (date.day - 1) ~/ 7 + 1 == festival.nth;
      case FestivalDateRule.lunarEve:
        // 次日为农历正月初一，则当天为除夕（廿九或三十皆可）。
        final next = DateTime(date.year, date.month, date.day + 1);
        final lunar = Lunar.fromDate(next);
        return lunar.getMonth() == 1 && lunar.getDay() == 1;
      case FestivalDateRule.solarTerm:
        return Lunar.fromDate(date).getJieQi() == festival.term;
    }
  }

  static const _newYear = Festival(
    id: 'new_year',
    name: '元旦',
    greetings: [
      '新年好，{name}，愿今年第一局就顺。',
      '新的 365 天，从一次顺利连线开始。',
      '去年的坑，今年不踩了。',
      '新年第一件事，把想见的人拉进同一个房间。',
    ],
    icon: Icons.auto_awesome,
    color: Color(0xFFD9A441),
    rule: FestivalDateRule.solar,
    month: 1,
    day: 1,
    mood: FestivalMood.confetti,
    priority: 80,
  );

  static const _newYearEve = Festival(
    id: 'new_year_eve',
    name: '跨年',
    greetings: [
      '旧年最后一局，明年接着连。',
      '倒计时结束前，再开一局？',
      '今年最后一晚，愿所有连接都不掉线。',
      '{name}，把遗憾留在旧年，把队友带进新年。',
    ],
    icon: Icons.celebration,
    color: Color(0xFFD9A441),
    rule: FestivalDateRule.solar,
    month: 12,
    day: 31,
    mood: FestivalMood.confetti,
    priority: 70,
  );

  static const _springFestival = Festival(
    id: 'spring_festival',
    name: '春节',
    greetings: [
      '新春快乐，{name}，事事顺遂。',
      '爆竹声里，等你上线。',
      '年夜饭吃完，房间还留着位置。',
      '新的一年，愿你和队友都不掉线。',
    ],
    icon: Icons.celebration,
    color: Color(0xFFC8342E),
    rule: FestivalDateRule.lunar,
    month: 1,
    day: 1,
    mood: FestivalMood.lantern,
    priority: 100,
  );

  static const _lunarNewYearEve = Festival(
    id: 'lunar_new_year_eve',
    name: '除夕',
    greetings: [
      '守岁中，今晚连线不断。',
      '除夕夜，先把这局打完。',
      '灯火通明，等你进房。',
      '{name}，旧年的最后一晚，也要热热闹闹。',
    ],
    icon: Icons.light,
    color: Color(0xFFD9553F),
    rule: FestivalDateRule.lunarEve,
    mood: FestivalMood.lantern,
    priority: 100,
  );

  static const _lantern = Festival(
    id: 'lantern_festival',
    name: '元宵节',
    greetings: [
      '花好月圆，灯火可亲。',
      '猜个灯谜，还是先开一局，{name}？',
      '汤圆要甜，队伍要齐。',
      '月亮很圆，房间也快满了。',
    ],
    icon: Icons.lightbulb,
    color: Color(0xFFE0813C),
    rule: FestivalDateRule.lunar,
    month: 1,
    day: 15,
    mood: FestivalMood.lantern,
    priority: 95,
  );

  static const _valentine = Festival(
    id: 'valentine',
    name: '情人节',
    greetings: ['有情人终成队友。', '今天适合双排。', '玫瑰会枯，靠谱的队友不会。', '愿 {name} 喜欢的人，也刚好在线。'],
    icon: Icons.favorite,
    color: Color(0xFFD9627F),
    rule: FestivalDateRule.solar,
    month: 2,
    day: 14,
    mood: FestivalMood.heart,
    priority: 60,
  );

  static const _womensDay = Festival(
    id: 'womens_day',
    name: '妇女节',
    greetings: [
      '致敬每一位了不起的她。',
      '今天把键盘让给她，{name}。',
      '愿她被世界温柔以待，也被人稳稳接住。',
      '她可以是任何样子，包括带队 carry。',
    ],
    icon: Icons.local_florist,
    color: Color(0xFFC87BA0),
    rule: FestivalDateRule.solar,
    month: 3,
    day: 8,
    mood: FestivalMood.petal,
    priority: 50,
  );

  static const _aprilFools = Festival(
    id: 'april_fools',
    name: '愚人节',
    greetings: [
      '今天说的话，只信一半。',
      '说好带你飞，可能是玩笑。',
      '别信「最后一把」这四个字。',
      '愚人节快乐，{name}，骗你是小狗。',
    ],
    icon: Icons.sentiment_very_satisfied,
    color: Color(0xFF8C7BB8),
    rule: FestivalDateRule.solar,
    month: 4,
    day: 1,
    priority: 50,
  );

  static const _qingming = Festival(
    id: 'qingming',
    name: '清明',
    greetings: [
      '清明时节，踏青也念故人。',
      '天气很好，记得出门走走。',
      '春草又生，故人常念。',
      '{name}，把思念放在心里，把今天过好。',
    ],
    icon: Icons.grass,
    color: Color(0xFF6F9C8A),
    rule: FestivalDateRule.solarTerm,
    term: '清明',
    mood: FestivalMood.drizzle,
    priority: 55,
  );

  static const _labourDay = Festival(
    id: 'labour_day',
    name: '劳动节',
    greetings: [
      '劳动光荣，开黑也光荣。',
      '假期第一天，先睡到自然醒。',
      '今天不卷，今天只开黑。',
      '五天假期，够打通一个存档，{name}。',
    ],
    icon: Icons.handyman,
    color: Color(0xFFC06A3E),
    rule: FestivalDateRule.solar,
    month: 5,
    day: 1,
    mood: FestivalMood.confetti,
    priority: 60,
  );

  static const _mothersDay = Festival(
    id: 'mothers_day',
    name: '母亲节',
    greetings: [
      '愿妈妈永远年轻。',
      '今天记得给妈妈打个电话，{name}。',
      '她把最好的都给了你，今天换你陪陪她。',
      '妈妈的爱，从不需要加载。',
    ],
    icon: Icons.spa,
    color: Color(0xFFD47A96),
    rule: FestivalDateRule.nthWeekday,
    month: 5,
    weekday: DateTime.sunday,
    nth: 2,
    mood: FestivalMood.petal,
    priority: 55,
  );

  static const _childrensDay = Festival(
    id: 'childrens_day',
    name: '儿童节',
    greetings: [
      '今天允许你幼稚一点。',
      '小时候的快乐很简单，现在也是。',
      '谁还不是个孩子，先玩一局再说。',
      '{name}，愿你心里那个小孩，一直没长大。',
    ],
    icon: Icons.toys,
    color: Color(0xFF4FA3C7),
    rule: FestivalDateRule.solar,
    month: 6,
    day: 1,
    mood: FestivalMood.confetti,
    priority: 60,
  );

  static const _dragonBoat = Festival(
    id: 'dragon_boat',
    name: '端午节',
    greetings: [
      '端午安康，粽有好事。',
      '甜粽咸粽，先站个队。',
      '龙舟划得快，不如你上线快。',
      '艾草挂门上，好运挂在 {name} 身上。',
    ],
    icon: Icons.directions_boat,
    color: Color(0xFF4E8B5E),
    rule: FestivalDateRule.lunar,
    month: 5,
    day: 5,
    mood: FestivalMood.leaf,
    priority: 90,
  );

  static const _fathersDay = Festival(
    id: 'fathers_day',
    name: '父亲节',
    greetings: [
      '父爱如山，今天给家里打个电话。',
      '和爸爸开一局，他可能会很认真。',
      '他从不说累，但今天可以歇一歇。',
      '{name}，小时候他带你玩，现在换你带他。',
    ],
    icon: Icons.shield,
    color: Color(0xFF5C7A99),
    rule: FestivalDateRule.nthWeekday,
    month: 6,
    weekday: DateTime.sunday,
    nth: 3,
    priority: 55,
  );

  static const _qixi = Festival(
    id: 'qixi',
    name: '七夕',
    greetings: [
      '银河不远，队友就在身边。',
      '今晚的鹊桥，通向你的房间。',
      '牛郎织女一年一见，你们随时能连。',
      '愿 {name} 喜欢的人，也在等你上线。',
    ],
    icon: Icons.favorite_border,
    color: Color(0xFF9A6FB8),
    rule: FestivalDateRule.lunar,
    month: 7,
    day: 7,
    mood: FestivalMood.heart,
    priority: 85,
  );

  static const _teachersDay = Festival(
    id: 'teachers_day',
    name: '教师节',
    greetings: [
      '谢谢每一位引路的人。',
      '今天给老师发条消息吧。',
      '那些讲过的题，后来都成了路。',
      '{name}，黑板擦掉了公式，擦不掉感谢。',
    ],
    icon: Icons.school,
    color: Color(0xFFB08A4A),
    rule: FestivalDateRule.solar,
    month: 9,
    day: 10,
    mood: FestivalMood.petal,
    priority: 50,
  );

  static const _midAutumn = Festival(
    id: 'mid_autumn',
    name: '中秋节',
    greetings: [
      '月圆人圆，连线也圆。',
      '今晚的月亮，适合和队友一起看。',
      '月饼分你一半，房间留你一位。',
      '千里共婵娟，{name} 的延迟别太高。',
    ],
    icon: Icons.nights_stay,
    color: Color(0xFFD9993C),
    rule: FestivalDateRule.lunar,
    month: 8,
    day: 15,
    mood: FestivalMood.moon,
    priority: 98,
  );

  static const _nationalDay = Festival(
    id: 'national_day',
    name: '国庆节',
    greetings: [
      '与国同庆，假期愉快。',
      '七天假期，先从一局开始。',
      '山河无恙，人间皆安。',
      '出门看人海，不如在家开黑，{name}。',
    ],
    icon: Icons.flag,
    color: Color(0xFFC93B33),
    rule: FestivalDateRule.solar,
    month: 10,
    day: 1,
    mood: FestivalMood.confetti,
    priority: 70,
  );

  static const _halloween = Festival(
    id: 'halloween',
    name: '万圣夜',
    greetings: [
      '不给糖，就来一局。',
      '今晚的鬼，都不如你的操作吓人。',
      '南瓜灯亮着，房间给你留着。',
      '{name}，化个妆，来吓队友一跳。',
    ],
    icon: Icons.dark_mode,
    color: Color(0xFFD9772E),
    rule: FestivalDateRule.solar,
    month: 10,
    day: 31,
    mood: FestivalMood.pumpkin,
    priority: 60,
  );

  static const _thanksgiving = Festival(
    id: 'thanksgiving',
    name: '感恩节',
    greetings: [
      '感谢一起开黑的每个夜晚。',
      '谢谢你一直都在。',
      '想感谢的人很多，先感谢没坑我的你。',
      '{name}，火鸡可以不烤，感谢要说出口。',
    ],
    icon: Icons.volunteer_activism,
    color: Color(0xFFB4773C),
    rule: FestivalDateRule.nthWeekday,
    month: 11,
    weekday: DateTime.thursday,
    nth: 4,
    mood: FestivalMood.leaf,
    priority: 55,
  );

  static const _christmasEve = Festival(
    id: 'christmas_eve',
    name: '平安夜',
    greetings: [
      '平安夜，愿连接常伴。',
      '苹果记得吃，队友记得等。',
      '铃儿响，愿今夜无风无浪。',
      '愿 {name} 和在意的人，都平平安安。',
    ],
    icon: Icons.card_giftcard,
    color: Color(0xFF4E8C6A),
    rule: FestivalDateRule.solar,
    month: 12,
    day: 24,
    mood: FestivalMood.snow,
    priority: 65,
  );

  static const _christmas = Festival(
    id: 'christmas',
    name: '圣诞节',
    greetings: [
      '圣诞快乐，礼物在下一局。',
      '袜子挂好了吗？我先挂了个房间号。',
      '驯鹿今晚很忙，队友今晚很闲。',
      '{name}，下雪了，愿你被温柔包围。',
    ],
    icon: Icons.park,
    color: Color(0xFF3E8E5A),
    rule: FestivalDateRule.solar,
    month: 12,
    day: 25,
    mood: FestivalMood.snow,
    priority: 75,
  );
}
