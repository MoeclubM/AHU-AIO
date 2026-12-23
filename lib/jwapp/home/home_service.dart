import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/getexams.dart';
import '../services/data_service.dart';
import '../models/schedule_model.dart';
import '../utils/time_utils.dart';
import '../utils/campus_time.dart';
import '../../globals.dart' as globals;

class HomePageLogic extends ChangeNotifier {
  List<ScheduleModel>? _schedules;
  List<dynamic>? _tests;
  bool _isLoading = true;
  String? _currentError;

  List<ScheduleModel>? get schedules => _schedules;
  List<dynamic>? get tests => _tests;
  bool get isLoading => _isLoading;
  String? get currentError => _currentError;

  final DateTime Function() _now;
  final Future<List<ScheduleModel>> Function(String?) _loadSchedules;
  final Future<List<dynamic>> Function() _loadTests;
  Set<String> _knownMonths = {};
  int _request = 0;

  HomePageLogic({
    DateTime Function()? now,
    bool autoFetch = true,
    Future<List<ScheduleModel>> Function(String?)? loadSchedules,
    Future<List<dynamic>> Function()? loadTests,
  }) : _now = now ?? DateTime.now,
       _loadSchedules = loadSchedules ?? DataService.getSchedules,
       _loadTests =
           loadTests ?? (() => ExamApi.getExamList(globals.idToken ?? '')) {
    if (autoFetch) _fetchData();
  }

  /// Load the selected month and every month needed by the current week.
  /// A cache entry only proves completeness for a successfully loaded month.
  Future<void> _fetchData([String? date]) async {
    final request = ++_request;
    final instant = _now();
    final selectedMonth =
        date ?? CampusTime.monthKey(CampusTime.wallTime(instant));
    final months = {selectedMonth, ...CampusTime.remainingWeekMonths(instant)};
    final monthData = <String, List<ScheduleModel>>{};
    final known = <String>{};
    List<dynamic>? tests;
    String? selectedError;

    try {
      final prefs = await SharedPreferences.getInstance();
      try {
        final cachedSchedules = prefs.getString('cachedSchedules');
        if (cachedSchedules != null) {
          for (final raw in jsonDecode(cachedSchedules) as List) {
            final item = Map<String, dynamic>.from(raw as Map);
            final day = CampusTime.parseDate(item['date']?.toString() ?? '');
            if (day == null) continue;
            final month = CampusTime.monthKey(day);
            if (!months.contains(month)) continue;
            monthData
                .putIfAbsent(month, () => [])
                .add(ScheduleModel.fromJson(item, CampusTime.dateKey(day)));
          }
          known.addAll(
            (prefs.getStringList('cachedScheduleMonths') ?? []).where(
              months.contains,
            ),
          );
        }
        final cachedTests = prefs.getString('cachedTests');
        if (cachedTests != null) {
          tests = List<dynamic>.from(jsonDecode(cachedTests));
        }
      } catch (error) {
        known.clear();
        debugPrint('缓存数据加载失败: $error');
      }

      // Fetch independently: failure of a neighboring month or the exams
      // endpoint must not discard a successfully loaded selected month.
      await Future.wait([
        for (final month in months)
          () async {
            try {
              final rows = await _loadSchedules(month);
              monthData[month] = rows.where((row) {
                final day = CampusTime.parseDate(row.date);
                return day != null && CampusTime.monthKey(day) == month;
              }).toList();
              known.add(month);
            } catch (error) {
              if (month == selectedMonth &&
                  !known.contains(month) &&
                  !monthData.containsKey(month)) {
                selectedError = error.toString();
              }
              debugPrint('课程数据获取失败: $error');
            }
          }(),
        () async {
          try {
            tests = await _loadTests();
          } catch (error) {
            debugPrint('考试数据获取失败: $error');
          }
        }(),
      ]);
      if (request != _request) return;

      _schedules = monthData.values.expand((rows) => rows).toList();
      _knownMonths = known;
      _tests = tests;
      _currentError = selectedError;

      try {
        await prefs.setString(
          'cachedSchedules',
          jsonEncode(_schedules!.map((s) => s.toJson()).toList()),
        );
        await prefs.setStringList('cachedScheduleMonths', known.toList());
        if (tests != null) {
          await prefs.setString('cachedTests', jsonEncode(tests));
        }
      } catch (error) {
        debugPrint('缓存保存失败: $error');
      }
    } catch (error) {
      if (request != _request) return;
      _currentError = error.toString();
      _knownMonths = {};
    } finally {
      if (request == _request) {
        _isLoading = false;
        if (hasListeners) notifyListeners();
      }
    }
  }

  Future<void> refreshDataForDate(String date) async {
    await refreshData(date.substring(0, 7));
  }

  Future<void> refreshData([String? date]) async {
    _isLoading = true;
    if (hasListeners) notifyListeners();
    await _fetchData(date);
  }

  /// 刷新显示状态（不重新请求数据），用于更新即将开始课程的高亮
  void refreshDisplay() {
    if (hasListeners) {
      notifyListeners();
    }
  }

  /// 获取今日课程数量
  int getTodayClassesCount() {
    if (_schedules == null) return 0;
    final today = CampusTime.dateKey(CampusTime.wallTime(_now()));
    return DataService.getClassesCountForDate(_schedules!, today);
  }

  /// Null means that the data for this week is incomplete (not zero classes).
  int? getRemainingClassesCount() {
    final instant = _now();
    if (_schedules == null ||
        !CampusTime.remainingWeekMonths(instant).every(_knownMonths.contains)) {
      return null;
    }
    return DataService.getRemainingClassesCount(_schedules!, now: instant);
  }

  TextStyle getEventStyle(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(color: isDarkMode ? Colors.white : Colors.black);
  }

  String formatExamTime(int time) {
    return TimeUtils.formatTime(time);
  }

  /// 获取指定日期的课程分组，返回时间段分组的课程列表
  Map<String, List<Map<String, dynamic>>> getGroupedSchedulesForDate(
    String targetDate,
  ) {
    if (_schedules == null) return {};

    final groupedSchedules = DataService.groupSchedulesByTimeSlot(
      _schedules!,
      targetDate,
    );

    // 转换为原来的格式以保持UI兼容性
    final Map<String, List<Map<String, dynamic>>> result = {};

    groupedSchedules.forEach((timeSlot, schedules) {
      final filtered = schedules
          .where(
            (schedule) =>
                schedule.context.isNotEmpty && schedule.context != '未知课程',
          )
          .map((schedule) => schedule.toJson())
          .toList();
      if (filtered.isNotEmpty) {
        result[timeSlot] = filtered;
      }
    });

    return result;
  }

  /// 只对校园日期的当天课程显示实时状态。
  ({DateTime start, DateTime end})? _resolveCourseTimeRange(
    Map<String, dynamic> course,
    String targetDate,
    DateTime civilNow,
  ) {
    final date = CampusTime.parseDate(targetDate);
    if (date == null || date != CampusTime.day(civilNow)) return null;
    final start = CampusTime.at(date, course['startTime']?.toString() ?? '');
    final end = CampusTime.at(date, course['endTime']?.toString() ?? '');
    if (start == null || end == null || !end.isAfter(start)) return null;
    return (start: start, end: end);
  }

  /// 检查课程是否正在进行（当前时间处于开课与结课之间）
  bool isCourseOngoing(Map<String, dynamic> course, String targetDate) {
    final now = CampusTime.wallTime(_now());
    final range = _resolveCourseTimeRange(course, targetDate, now);
    if (range == null) return false;
    return (now.isAfter(range.start) || now.isAtSameMomentAs(range.start)) &&
        now.isBefore(range.end);
  }

  /// 检查课程是否即将进行（开课前15分钟内）
  bool isCourseUpcoming(
    Map<String, dynamic> course,
    String targetDate, {
    int thresholdMinutes = 15,
  }) {
    final now = CampusTime.wallTime(_now());
    final range = _resolveCourseTimeRange(course, targetDate, now);
    if (range == null) return false;
    final upcomingThreshold = now.add(Duration(minutes: thresholdMinutes));
    return range.start.isAfter(now) &&
        (range.start.isBefore(upcomingThreshold) ||
            range.start.isAtSameMomentAs(upcomingThreshold));
  }

  /// 检查课程是否正在进行或即将进行（15分钟内）
  bool isCourseOngoingOrUpcoming(
    Map<String, dynamic> course,
    String targetDate,
  ) {
    return isCourseOngoing(course, targetDate) ||
        isCourseUpcoming(course, targetDate);
  }

  /// 检查时间段是否包含正在进行或即将进行的课程
  bool hasOngoingOrUpcomingCourse(
    List<Map<String, dynamic>> courses,
    String targetDate,
  ) {
    return courses.any(
      (course) => isCourseOngoingOrUpcoming(course, targetDate),
    );
  }
}
