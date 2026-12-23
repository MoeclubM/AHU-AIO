import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ahu_aio/jwapp/home/home_service.dart';
import 'package:ahu_aio/jwapp/models/schedule_model.dart';
import 'package:ahu_aio/jwapp/services/data_service.dart';
import 'package:ahu_aio/jwapp/utils/campus_time.dart';

ScheduleModel lesson(
  String date,
  String start,
  String end, {
  String name = '课程',
}) => ScheduleModel(
  date: date,
  whatDay: '',
  context: name,
  place: '教室',
  startTime: start,
  endTime: end,
  type: 1,
  identification: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('周一当天、进行中、结束边界、重复课程和下周一', () {
    final rows = [
      lesson('2026-12-28', '08:00', '09:00'),
      lesson('2026-12-28', '09:00', '10:00'),
      lesson('2026-12-28', '10:00', '11:00'),
      lesson('2026-12-28', '10:00', '11:00'),
      lesson('2026-12-29', '10:00', '11:00'),
      lesson('2027-01-03', '10:00', '11:00'),
      lesson('2027-01-04', '10:00', '11:00'),
      lesson('2026-12-27', '10:00', '11:00'),
      lesson('2026-12-28', '10:00', '11:00', name: '未知课程'),
      lesson('bad', '10:00', '11:00'),
    ];
    expect(
      DataService.getRemainingClassesCount(
        rows,
        now: DateTime.utc(2026, 12, 28, 1, 30),
      ),
      4,
    );
    expect(
      DataService.getRemainingClassesCount(
        rows,
        now: DateTime.utc(2026, 12, 28, 2),
      ),
      3,
    );
    expect(
      DataService.getRemainingClassesCount(
        rows,
        now: DateTime.utc(2027, 1, 3, 3),
      ),
      0,
    );
    expect(
      DataService.getRemainingClassesCount(
        rows,
        now: DateTime.utc(2027, 1, 3, 16),
      ),
      1,
    );
  });

  test('跨年周及北京时间午夜的月份', () {
    expect(CampusTime.remainingWeekMonths(DateTime.utc(2026, 12, 28)), {
      '2026-12',
      '2027-01',
    });
    expect(CampusTime.remainingWeekMonths(DateTime.utc(2027, 1, 3, 16)), {
      '2027-01',
    });
  });

  test('选择其他月份仍加载实际本周，且缓存保留跨月日期', () async {
    final calls = <String?>[];
    final now = DateTime.utc(2026, 12, 28, 1);
    final logic = HomePageLogic(
      autoFetch: false,
      now: () => now,
      loadSchedules: (month) async {
        calls.add(month);
        return switch (month) {
          '2026-12' => [lesson('2026-12-28', '10:00', '11:00')],
          '2027-01' => [lesson('2027-01-03', '10:00', '11:00')],
          _ => [lesson('2026-11-01', '10:00', '11:00')],
        };
      },
      loadTests: () async => [],
    );
    addTearDown(logic.dispose);
    await logic.refreshDataForDate('2026-11-01');
    expect(calls.toSet(), {'2026-11', '2026-12', '2027-01'});
    expect(logic.getRemainingClassesCount(), 2);
    expect(logic.getGroupedSchedulesForDate('2026-11-01'), isNotEmpty);

    final offline = HomePageLogic(
      autoFetch: false,
      now: () => now,
      loadSchedules: (_) async => throw StateError('offline'),
      loadTests: () async => throw StateError('offline'),
    );
    addTearDown(offline.dispose);
    await offline.refreshDataForDate('2026-11-01');
    expect(offline.currentError, isNull);
    expect(offline.getRemainingClassesCount(), 2);
    expect(offline.getGroupedSchedulesForDate('2026-11-01'), isNotEmpty);
  });

  test('跨月缺数据时不误报零，选中日期仍可用', () async {
    final logic = HomePageLogic(
      autoFetch: false,
      now: () => DateTime.utc(2026, 12, 28, 1),
      loadSchedules: (month) async {
        if (month == '2027-01') throw StateError('missing month');
        return [lesson('2026-12-28', '10:00', '11:00')];
      },
      loadTests: () async => throw StateError('exam error'),
    );
    addTearDown(logic.dispose);
    await logic.refreshData();
    expect(logic.getRemainingClassesCount(), isNull);
    expect(logic.currentError, isNull);
    expect(logic.getGroupedSchedulesForDate('2026-12-28'), isNotEmpty);
  });
}
