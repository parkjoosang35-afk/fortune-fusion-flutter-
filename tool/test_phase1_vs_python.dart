import 'package:flutter_app/features/home/domain/manseryeok/manseryeok_core_engine.dart';
import 'package:flutter_app/features/home/domain/manseryeok/manseryeok_policy.dart';

void main() {
  final cases = [
    {'y': 1990, 'mo': 5, 'd': 15, 'h': 14, 'mi': 30, 'g': 'male'},
    {'y': 1985, 'mo': 1, 'd': 3, 'h': 23, 'mi': 10, 'g': 'female'},
    {'y': 1998, 'mo': 3, 'd': 12, 'h': 10, 'mi': 20, 'g': 'female'},
    {'y': 2000, 'mo': 11, 'd': 25, 'h': 23, 'mi': 50, 'g': 'male'},
  ];
  for (final c in cases) {
    final r = ManseryeokCoreEngine.buildProfileWithCore(
      year: c['y'] as int,
      month: c['mo'] as int,
      day: c['d'] as int,
      hour: c['h'] as int,
      minute: c['mi'] as int,
      gender: c['g'] as String,
      calendarType: CalendarInputType.solar,
      isLeapMonth: false,
    );
    final p = r.profile;
    print('${c['y']}-${c['mo']}-${c['d']} ${c['h']}:${c['mi']} => '
        '연주=${p.yearPillar.hanja} 월주=${p.monthPillar.hanja} '
        '일주=${p.dayPillar.hanja} 시주=${p.hourPillar.hanja}');
  }
}
