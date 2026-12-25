import 'package:astral_game/data/models/festival.dart';
import 'package:astral_game/utils/festival_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Festival? at(int year, int month, int day) =>
      FestivalCalendar.resolve(DateTime(year, month, day));

  test('公历固定节日按当天命中', () {
    expect(at(2026, 1, 1)?.id, 'new_year');
    expect(at(2026, 2, 14)?.id, 'valentine');
    expect(at(2026, 3, 8)?.id, 'womens_day');
    expect(at(2026, 4, 1)?.id, 'april_fools');
    expect(at(2026, 5, 1)?.id, 'labour_day');
    expect(at(2026, 6, 1)?.id, 'childrens_day');
    expect(at(2026, 9, 10)?.id, 'teachers_day');
    expect(at(2026, 10, 1)?.id, 'national_day');
    expect(at(2026, 10, 31)?.id, 'halloween');
    expect(at(2026, 12, 24)?.id, 'christmas_eve');
    expect(at(2026, 12, 25)?.id, 'christmas');
    expect(at(2026, 12, 31)?.id, 'new_year_eve');
  });

  test('农历节日按农历换算命中', () {
    expect(at(2026, 2, 16)?.id, 'lunar_new_year_eve');
    expect(at(2026, 2, 17)?.id, 'spring_festival');
    expect(at(2026, 3, 3)?.id, 'lantern_festival');
    expect(at(2026, 6, 19)?.id, 'dragon_boat');
    expect(at(2026, 8, 19)?.id, 'qixi');
    expect(at(2026, 9, 25)?.id, 'mid_autumn');
  });

  test('除夕跟随腊月长度变化', () {
    // 2027 年腊月为廿九，春节 2/6，除夕落在 2/5。
    expect(at(2027, 2, 5)?.id, 'lunar_new_year_eve');
    expect(at(2027, 2, 6)?.id, 'spring_festival');
  });

  test('浮动规则：母亲节、父亲节、感恩节', () {
    expect(at(2026, 5, 10)?.id, 'mothers_day');
    expect(at(2026, 6, 21)?.id, 'fathers_day');
    expect(at(2026, 11, 26)?.id, 'thanksgiving');
  });

  test('清明按节气当天命中', () {
    expect(at(2026, 4, 5)?.id, 'qingming');
    expect(at(2026, 4, 4), isNull);
  });

  test('普通日期不产生彩蛋', () {
    expect(at(2026, 7, 15), isNull);
    expect(at(2026, 11, 3), isNull);
  });

  test('同日多节日取优先级更高者', () {
    // 2020 年中秋与国庆同为 10/1，中秋优先级更高。
    expect(at(2020, 10, 1)?.id, 'mid_autumn');
  });

  test('每个节日都有多条问候，且昵称替换稳定', () {
    final date = DateTime(2026, 12, 25);
    for (final festival in FestivalCalendar.festivals) {
      expect(
        festival.greetings.length,
        greaterThanOrEqualTo(3),
        reason: '${festival.id} 词条太少',
      );
      expect(
        festival.greetings.any((item) => item.contains('{name}')),
        isTrue,
        reason: '${festival.id} 缺少称呼词条',
      );
      expect(
        festival.greetings.any((item) => !item.contains('{name}')),
        isTrue,
        reason: '${festival.id} 全部词条都强行带入昵称',
      );
      final first = festival.greetingFor(date, name: 'Kevin');
      final second = festival.greetingFor(date, name: 'Kevin');
      expect(first, second);
      expect(first, isNot(contains('{name}')));
      final named = festival.greetings.firstWhere(
        (item) => item.contains('{name}'),
      );
      expect(named.replaceAll('{name}', 'Kevin'), contains('Kevin'));
      expect(
        festival.greetingFor(date),
        isNot(contains('{name}')),
        reason: '${festival.id} 空昵称时占位符未替换',
      );
    }
  });
}
