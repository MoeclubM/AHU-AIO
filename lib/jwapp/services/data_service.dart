import 'package:flutter/material.dart';

import '../api/getuserinfo_extended.dart';
import '../models/schedule_model.dart';
import '../utils/campus_time.dart';
import '../../globals.dart' as globals;

/// 数据服务类 - 提供类型安全的数据获取和处理
class DataService {
  /// 获取课表数据
  static Future<List<ScheduleModel>> getSchedules(String? date) async {
    try {
      final data = await UserInfoExtendedApi.getSchedules(
        globals.idToken ?? '',
        date: date,
      );
      return _parseScheduleData(data);
    } catch (e) {
      throw Exception('数据获取失败: $e');
    }
  }

  /// 解析课表数据，处理多种可能的数据格式
  ///
  /// 支持两种API返回格式：
  /// 1. 按日期分组: { "2024-01-15": [ {...}, {...} ] }
  /// 2. 平铺列表: [ {...}, {...} ]
  ///
  /// 只添加type=1且identification=true的有效课程
  static List<ScheduleModel> _parseScheduleData(dynamic data) {
    final List<ScheduleModel> schedules = [];

    if (data is Map<String, dynamic>) {
      // 格式1: { "2024-01-15": [ {...}, {...} ] }
      // 按日期组织的课程数据，常见于月度/周度课表查询
      data.forEach((dateKey, events) {
        if (events is List) {
          for (var event in events) {
            if (event is Map<String, dynamic>) {
              try {
                final date = CampusTime.parseDate(dateKey);
                if (date == null) continue;
                final schedule = ScheduleModel.fromJson(
                  event,
                  CampusTime.dateKey(date),
                );
                // 保留所有非空有效课程，防止因硬编码过滤(如type/确认状态)导致漏课
                if (schedule.context.isNotEmpty) {
                  schedules.add(schedule);
                }
              } catch (e) {
                debugPrint('解析课程数据失败: $e');
                continue; // 跳过解析失败的数据，不影响其他课程显示
              }
            }
          }
        }
      });
    } else if (data is List) {
      // 格式2: [ {...}, {...} ]
      // 直接的课程列表，常见于单日课表查询
      for (var event in data) {
        if (event is Map<String, dynamic>) {
          try {
            // 对于列表格式，优先使用事件中的日期，否则使用当前日期
            final date = CampusTime.parseDate(event['date']?.toString() ?? '');
            if (date == null) continue;
            final schedule = ScheduleModel.fromJson(
              event,
              CampusTime.dateKey(date),
            );
            if (schedule.context.isNotEmpty) {
              schedules.add(schedule);
            }
          } catch (e) {
            debugPrint('解析课程数据失败: $e');
            continue;
          }
        }
      }
    }

    return schedules;
  }

  /// 按日期分组课表数据
  static Map<String, List<ScheduleModel>> groupSchedulesByDate(
    List<ScheduleModel> schedules,
  ) {
    final Map<String, List<ScheduleModel>> grouped = {};

    for (final schedule in schedules) {
      if (!grouped.containsKey(schedule.date)) {
        grouped[schedule.date] = [];
      }
      grouped[schedule.date]!.add(schedule);
    }

    // 按日期排序
    final sortedKeys = grouped.keys.toList()..sort();
    final Map<String, List<ScheduleModel>> sortedGrouped = {};
    for (final key in sortedKeys) {
      sortedGrouped[key] = grouped[key]!;
    }

    return sortedGrouped;
  }

  /// 按时间段分组课表数据（用于首页显示）
  ///
  /// 将指定日期的课程按时间段（早晨、上午、中午、下午、晚上）分组
  /// 自动去除重复课程（基于课程名、地点、时间的组合）
  /// 按时间顺序排序各时间段
  static Map<String, List<ScheduleModel>> groupSchedulesByTimeSlot(
    List<ScheduleModel> schedules,
    String targetDate,
  ) {
    final Map<String, List<ScheduleModel>> grouped = {};
    final Map<String, ScheduleModel> uniqueCourses = {};

    for (final schedule in schedules) {
      if (schedule.date == targetDate &&
          schedule.context.isNotEmpty &&
          schedule.context != '未知课程') {
        final uniqueKey = schedule.uniqueKey;

        // 使用uniqueKey去重，避免同一课程重复显示
        if (!uniqueCourses.containsKey(uniqueKey)) {
          uniqueCourses[uniqueKey] = schedule;

          // 按时间段分组（早晨、上午、中午、下午、晚上）
          if (!grouped.containsKey(schedule.timeSlot)) {
            grouped[schedule.timeSlot] = [];
          }
          grouped[schedule.timeSlot]!.add(schedule);
        }
      }
    }

    // 按时间顺序排序各个时间段
    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) {
        final aTime = _extractStartTime(a);
        final bTime = _extractStartTime(b);
        return aTime.compareTo(bTime);
      });

    final Map<String, List<ScheduleModel>> sortedGrouped = {};
    for (final key in sortedKeys) {
      sortedGrouped[key] = grouped[key]!;
    }

    return sortedGrouped;
  }

  /// 从时间段字符串中提取开始时间
  static int _extractStartTime(String timeSlot) {
    if (timeSlot.contains('(') && timeSlot.contains(')')) {
      final timeStr = timeSlot.split('(')[1].split(')')[0];
      if (timeStr.contains('-')) {
        final startStr = timeStr.split('-')[0];
        final parts = startStr.split(':');
        if (parts.length == 2) {
          final hours = int.tryParse(parts[0]) ?? 0;
          final minutes = int.tryParse(parts[1]) ?? 0;
          return hours * 100 + minutes;
        }
      }
    }
    return 0;
  }

  /// 获取指定日期的课程数量
  static int getClassesCountForDate(
    List<ScheduleModel> schedules,
    String targetDate,
  ) {
    return groupSchedulesByTimeSlot(
      schedules,
      targetDate,
    ).values.fold(0, (sum, courses) => sum + courses.length);
  }

  /// Count distinct course occurrences that have not finished in the
  /// current campus week. An active course remains until its end time.
  static int getRemainingClassesCount(
    List<ScheduleModel> schedules, {
    DateTime? now,
  }) {
    final civil = CampusTime.wallTime(now ?? DateTime.now());
    final today = CampusTime.day(civil);
    final nextMonday = CampusTime.nextWeekStart(civil);
    final distinct = <(String, String)>{};

    for (final schedule in schedules) {
      if (schedule.context.isEmpty || schedule.context == '未知课程') continue;
      final date = CampusTime.parseDate(schedule.date);
      if (date == null || date.isBefore(today) || !date.isBefore(nextMonday)) {
        continue;
      }
      if (date == today) {
        final start = CampusTime.at(date, schedule.startTime);
        final end = CampusTime.at(date, schedule.endTime);
        if (start != null &&
            end != null &&
            end.isAfter(start) &&
            !civil.isBefore(end)) {
          continue;
        }
      }
      distinct.add((CampusTime.dateKey(date), schedule.uniqueKey));
    }
    return distinct.length;
  }
}
