import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';

import '../api/jw_api.dart';
import '../models/jw_models.dart';
import '../../adaptive_ui.dart';
import '../../adaptive_dropdown.dart';
import '../../miuix/adaptive_top_app_bar.dart';

class JwGradesPage extends StatefulWidget {
  final bool embed;
  const JwGradesPage({super.key, this.embed = false});

  @override
  State<JwGradesPage> createState() => _JwGradesPageState();
}

class _JwGradesPageState extends State<JwGradesPage>
    with AutomaticKeepAliveClientMixin {
  final _api = JwApi();
  List<JwSemester> _semesters = [];
  Map<int, List<GradeInfo>> _gradesMap = {};
  int? _selectedSemesterId;
  bool _isLoading = true;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadAllGrades();
  }

  Future<void> _loadAllGrades() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      if (_api.studentId == null) {
        await _api.fetchStudentIdDirect();
      }
      if (!mounted) return;
      if (_api.studentId == null) {
        setState(() {
          _error = '无法获取学生信息，请重新登录';
          _isLoading = false;
        });
        return;
      }

      // 先获取学期列表（内部会调用 getGrades 有效学期 ID）
      final semList = await _api.getSemesters();
      if (!mounted) return;
      final semesters = semList.map((s) => JwSemester.fromJson(s)).toList();

      if (semesters.isEmpty) {
        setState(() {
          _error = '无法获取学期列表，请检查网络';
          _isLoading = false;
        });
        return;
      }

      // 加载最新学期的成绩
      final firstSemId = semesters.first.id ?? 0;
      final raw = await _api.getGrades(firstSemId);
      if (!mounted) return;
      final gradesMap = <int, List<GradeInfo>>{};
      final semGrades =
          raw['semesterId2studentGrades'] as Map<String, dynamic>?;
      if (semGrades != null) {
        for (final entry in semGrades.entries) {
          final semId = int.tryParse(entry.key);
          if (semId == null) continue;
          final gradeList = entry.value as List?;
          if (gradeList == null) continue;
          gradesMap[semId] = gradeList
              .map((g) => GradeInfo.fromJson(g as Map<String, dynamic>))
              .toList();
        }
      }

      setState(() {
        _semesters = semesters;
        _gradesMap = gradesMap;
        _selectedSemesterId = semesters.first.id;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '加载失败: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadSemesterGrades(int semesterId) async {
    if (_gradesMap.containsKey(semesterId)) {
      if (!mounted) return;
      setState(() => _selectedSemesterId = semesterId);
      return;
    }
    try {
      final raw = await _api.getGrades(semesterId);
      if (!mounted) return;
      final semGrades =
          raw['semesterId2studentGrades'] as Map<String, dynamic>?;
      if (semGrades != null && semGrades.containsKey(semesterId.toString())) {
        final gradeList = semGrades[semesterId.toString()] as List;
        _gradesMap[semesterId] = gradeList
            .map((g) => GradeInfo.fromJson(g as Map<String, dynamic>))
            .toList();
      }
      setState(() => _selectedSemesterId = semesterId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _selectedSemesterId = semesterId);
    }
  }

  List<GradeInfo> get _currentGrades => _gradesMap[_selectedSemesterId] ?? [];

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CampusScaffold(
      appBar: widget.embed
          ? null
          : AdaptiveTopAppBar(title: const Text('成绩查询')),
      body: _isLoading
          ? const Center(child: CampusProgress())
          : _error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 16),
                  AdaptivePrimaryButton(
                    minimumSize: const Size(120, 40),
                    onPressed: _loadAllGrades,
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                if (_semesters.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: AdaptiveDropdownFormField<int>(
                      value: _selectedSemesterId,
                      decoration: const InputDecoration(
                        labelText: '选择学期',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: _semesters
                          .map(
                            (s) => AdaptiveDropdownItem<int>(
                              value: s.id,
                              label: s.displayName,
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _loadSemesterGrades(v);
                      },
                    ),
                  ),
                Expanded(
                  child: _currentGrades.isEmpty
                      ? const Center(child: Text('暂无成绩数据'))
                      : _buildGradeList(),
                ),
              ],
            ),
    );
  }

  Widget _buildGradeList() {
    final grades = _currentGrades;
    double totalGpTimesCredit = 0;
    double totalCredits = 0;

    for (final g in grades) {
      if (g.gp != null && g.credits != null) {
        totalGpTimesCredit += g.gp! * g.credits!;
        totalCredits += g.credits!;
      }
    }

    final gpa = totalCredits > 0
        ? (totalGpTimesCredit / totalCredits).toStringAsFixed(2)
        : null;

    return ListView(
      padding: adaptivePagePadding(context, horizontal: 12, top: 12),
      children: [
        if (gpa != null)
          AdaptiveCard(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _statItem('课程数', '${grades.length}'),
                  _statItem('总学分', totalCredits.toStringAsFixed(1)),
                  _statItem('GPA', gpa),
                ],
              ),
            ),
          ),
        ...grades.map(_buildGradeCard),
      ],
    );
  }

  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildGradeCard(GradeInfo g) {
    final score = g.numericGrade;
    final isLow = score != null && score < 60;

    return AdaptiveCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    g.courseName ?? '未知课程',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${g.courseCode ?? ''}  ${g.courseProperty ?? ''}  ${g.courseType ?? ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  if (g.credits != null)
                    Text(
                      '学分: ${g.credits}',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  g.gaGrade ?? '-',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isLow
                        ? Colors.red
                        : (g.passed ? Colors.blue : Colors.orange),
                  ),
                ),
                if (g.gp != null)
                  Text(
                    '绩点 ${g.gp!.toStringAsFixed(1)}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
