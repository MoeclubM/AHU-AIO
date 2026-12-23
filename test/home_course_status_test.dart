import 'package:flutter_test/flutter_test.dart';
import 'package:ahu_aio/jwapp/home/home_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomePageLogic 课程状态细分测试', () {
    final now = DateTime.utc(2026, 12, 18, 12);
    final instant = now.subtract(const Duration(hours: 8));
    const today = '2026-12-18';
    late HomePageLogic logic;

    setUp(() {
      logic = HomePageLogic(now: () => instant, autoFetch: false);
    });

    tearDown(() => logic.dispose());

    String formatTime(DateTime dt) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }

    test('当前正在进行的课程应被识别为 ongoing，但不是 upcoming', () {
      final start = now.subtract(const Duration(minutes: 20));
      final end = now.add(const Duration(minutes: 40));

      final course = {
        'context': '正在上课的课程',
        'startTime': formatTime(start),
        'endTime': formatTime(end),
      };

      expect(logic.isCourseOngoing(course, today), isTrue);
      expect(logic.isCourseUpcoming(course, today), isFalse);
      expect(logic.isCourseOngoingOrUpcoming(course, today), isTrue);
    });

    test('提前 10 分钟（<= 15 分钟）的课程应被识别为 upcoming，但不是 ongoing', () {
      final start = now.add(const Duration(minutes: 10));
      final end = now.add(const Duration(minutes: 70));

      final course = {
        'context': '即将开始的课程',
        'startTime': formatTime(start),
        'endTime': formatTime(end),
      };

      expect(logic.isCourseOngoing(course, today), isFalse);
      expect(logic.isCourseUpcoming(course, today), isTrue);
      expect(logic.isCourseOngoingOrUpcoming(course, today), isTrue);
    });

    test('提前 25 分钟（> 15 分钟）的课程不应提前高亮', () {
      final start = now.add(const Duration(minutes: 25));
      final end = now.add(const Duration(minutes: 85));

      final course = {
        'context': '较远未来的课程',
        'startTime': formatTime(start),
        'endTime': formatTime(end),
      };

      expect(logic.isCourseOngoing(course, today), isFalse);
      expect(logic.isCourseUpcoming(course, today), isFalse);
      expect(logic.isCourseOngoingOrUpcoming(course, today), isFalse);
    });

    test('已经结束的课程不应高亮', () {
      final start = now.subtract(const Duration(minutes: 60));
      final end = now.subtract(const Duration(minutes: 10));

      final course = {
        'context': '已下课的课程',
        'startTime': formatTime(start),
        'endTime': formatTime(end),
      };

      expect(logic.isCourseOngoing(course, today), isFalse);
      expect(logic.isCourseUpcoming(course, today), isFalse);
      expect(logic.isCourseOngoingOrUpcoming(course, today), isFalse);
    });

    test('开课时刻算正在进行，结课时刻不算', () {
      final starting = {'startTime': '12:00', 'endTime': '13:00'};
      final ending = {'startTime': '11:00', 'endTime': '12:00'};

      expect(logic.isCourseOngoing(starting, today), isTrue);
      expect(logic.isCourseUpcoming(starting, today), isFalse);
      expect(logic.isCourseOngoingOrUpcoming(ending, today), isFalse);
    });

    test('提前高亮包含整 15 分钟，不包含 15 分钟零 1 秒', () {
      final course = {'startTime': '12:15', 'endTime': '13:00'};
      final earlier = HomePageLogic(
        now: () => instant.subtract(const Duration(seconds: 1)),
        autoFetch: false,
      );
      addTearDown(earlier.dispose);

      expect(logic.isCourseUpcoming(course, today), isTrue);
      expect(earlier.isCourseUpcoming(course, today), isFalse);
    });

    test('非当天的同时间课程不高亮', () {
      final course = {'startTime': '11:40', 'endTime': '12:40'};

      expect(logic.isCourseOngoingOrUpcoming(course, '2026-12-17'), isFalse);
    });
  });
}
