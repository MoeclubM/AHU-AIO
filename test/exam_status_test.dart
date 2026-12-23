import 'package:flutter_test/flutter_test.dart';
import 'package:ahu_aio/jwapp/api/api_models.dart';
import 'package:ahu_aio/jwapp/features/exam_status.dart';

void main() {
  ExamInfo exam({
    String date = '2027-01-11',
    dynamic start = 900,
    dynamic end = 1100,
  }) =>
      ExamInfo.fromJson({'examDate': date, 'startTime': start, 'endTime': end});

  test('同日考试开始和结束边界按北京时间判断', () {
    final record = exam();
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 11, 0, 30)),
      ExamStatus.upcoming,
    );
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 11, 1)),
      ExamStatus.inProgress,
    );
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 11, 2)),
      ExamStatus.inProgress,
    );
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 11, 3)),
      ExamStatus.ended,
    );
  });

  test('支持时间文本，且在次日凌晨之前就能识别已结束', () {
    final record = exam(start: '09:00', end: '11:00:00');
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 10, 23)),
      ExamStatus.upcoming,
    );
    expect(
      examStatusAt(record, DateTime.utc(2027, 1, 11, 3, 1)),
      ExamStatus.ended,
    );
  });

  test('缺少数据、无效日期与逆序时间均为待确认', () {
    final instant = DateTime.utc(2027, 1, 11, 1);
    for (final record in [
      exam(date: '2027-02-30'),
      exam(start: '09:60'),
      exam(start: ''),
      exam(end: 800),
      exam(end: 900),
    ]) {
      expect(examStatusAt(record, instant), ExamStatus.unknown);
    }
  });
}
