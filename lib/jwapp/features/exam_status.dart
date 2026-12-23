import '../api/api_models.dart';
import '../utils/campus_time.dart';

enum ExamStatus { upcoming, inProgress, ended, unknown }

ExamStatus examStatusAt(ExamInfo exam, DateTime instant) {
  final date = CampusTime.parseDate(exam.examDate);
  if (date == null) return ExamStatus.unknown;
  final start = CampusTime.at(date, exam.startTime);
  final end = CampusTime.at(date, exam.endTime);
  if (start == null || end == null || !end.isAfter(start)) {
    return ExamStatus.unknown;
  }
  final now = CampusTime.wallTime(instant);
  if (now.isBefore(start)) return ExamStatus.upcoming;
  if (now.isBefore(end)) return ExamStatus.inProgress;
  return ExamStatus.ended;
}
