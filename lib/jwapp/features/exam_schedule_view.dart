import 'dart:async';

import '../../design/campus_status_panel.dart';
import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../globals.dart' as globals;
import '../../adaptive_ui.dart';
import '../../adaptive_dropdown.dart';
import '../../ks_widgets.dart';
import '../../miuix/adaptive_top_app_bar.dart';
import '../api/api_manager.dart';
import '../api/api_models.dart';
import '../utils/campus_time.dart';
import 'exam_status.dart';

/// 考试安排页面
class ExamSchedulePage extends StatefulWidget {
  const ExamSchedulePage({super.key});

  @override
  State<ExamSchedulePage> createState() => _ExamSchedulePageState();
}

class _ExamSchedulePageState extends State<ExamSchedulePage>
    with TickerProviderStateMixin {
  List<ExamInfo> _exams = [];
  bool _isLoading = false;
  String? _error;
  late TabController _tabController;
  Timer? _statusTimer;

  // 筛选参数
  String _selectedStatus = '全部';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadExams();
    _statusTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadExams() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final examsData = await ApiManager.getExamSchedule(globals.idToken ?? '');
      final exams = examsData.map((data) => ExamInfo.fromJson(data)).toList();

      if (!mounted) return;
      setState(() {
        _exams = exams;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '获取考试安排失败: $e';
        _isLoading = false;
      });
    }
  }

  List<ExamInfo> _filterExams(DateTime now) {
    final result = _exams.where((exam) {
      final status = examStatusAt(exam, now);
      final requested = switch (_selectedStatus) {
        '未开始' => ExamStatus.upcoming,
        '进行中' => ExamStatus.inProgress,
        '已结束' => ExamStatus.ended,
        '时间待确认' => ExamStatus.unknown,
        _ => null,
      };
      if (requested != null && status != requested) return false;
      final query = _searchQuery.toLowerCase();
      if (query.isNotEmpty &&
          !exam.courseName.toLowerCase().contains(query) &&
          !exam.examType.toLowerCase().contains(query) &&
          !exam.classroom.toLowerCase().contains(query)) {
        return false;
      }
      final date = CampusTime.parseDate(exam.examDate);
      if (date != null) {
        if (_startDate != null && date.isBefore(CampusTime.day(_startDate!))) {
          return false;
        }
        if (_endDate != null && date.isAfter(CampusTime.day(_endDate!))) {
          return false;
        }
      }
      return true;
    }).toList();
    result.sort((a, b) {
      final dateA = CampusTime.parseDate(a.examDate);
      final dateB = CampusTime.parseDate(b.examDate);
      if (dateA == null) return dateB == null ? 0 : 1;
      if (dateB == null) return -1;
      return (CampusTime.at(dateA, a.startTime) ?? dateA).compareTo(
        CampusTime.at(dateB, b.startTime) ?? dateB,
      );
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final filtered = _filterExams(now);
    return CampusScaffold(
      appBar: AdaptiveTopAppBar(
        title: const Text('考试安排'),
        bottom: AdaptiveTabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '全部考试', icon: Icon(Icons.list)),
            Tab(text: '未结束', icon: Icon(Icons.upcoming)),
            Tab(text: '已结束', icon: Icon(Icons.history)),
          ],
        ),
      ),
      body: Column(
        children: [
          _buildFilterSection(),
          Expanded(
            child: _isLoading
                ? const Center(child: CampusProgress())
                : _error != null
                ? _buildErrorWidget()
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildExamList(filtered, now),
                      _buildExamList(
                        filtered
                            .where(
                              (exam) =>
                                  examStatusAt(exam, now) != ExamStatus.ended,
                            )
                            .toList(),
                        now,
                      ),
                      _buildExamList(
                        filtered
                            .where(
                              (exam) =>
                                  examStatusAt(exam, now) == ExamStatus.ended,
                            )
                            .toList(),
                        now,
                      ),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: AdaptiveFloatingActionButton(
        onPressed: _loadExams,
        backgroundColor: Colors.red.shade600,
        child: const Icon(Icons.refresh),
      ),
    );
  }

  Widget _buildFilterSection() {
    return AdaptiveCard(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // 搜索框（KernelSU SuperSearchBar 风格）
          SuperSearchBar(
            controller: _searchController,
            hintText: '搜索课程名称、考试类型或教室...',
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
          ),

          const SizedBox(height: 12),

          // 状态筛选
          Row(
            children: [
              Expanded(
                child: AdaptiveDropdownFormField<String>(
                  value: _selectedStatus,
                  decoration: const InputDecoration(
                    labelText: '考试状态',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: ['全部', '未开始', '进行中', '已结束', '时间待确认']
                      .map(
                        (status) => AdaptiveDropdownItem<String>(
                          value: status,
                          label: status,
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedStatus = value!;
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AdaptiveOutlinedButton(
                  onPressed: _selectDateRange,
                  icon: const Icon(Icons.date_range, size: 18),
                  child: Text(
                    _startDate == null
                        ? '选择日期范围'
                        : '${DateFormat('MM/dd').format(_startDate!)} - ${DateFormat('MM/dd').format(_endDate ?? _startDate!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme
                .copyWith(primary: Colors.red.shade600),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  Widget _buildExamList(List<ExamInfo> exams, DateTime now) {
    if (exams.isEmpty) {
      return _buildEmptyWidget();
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: exams.length,
      itemBuilder: (context, index) {
        final exam = exams[index];
        return _buildExamCard(exam, now);
      },
    );
  }

  Widget _buildExamCard(ExamInfo exam, DateTime now) {
    final examDate = CampusTime.parseDate(exam.examDate);
    final status = examStatusAt(exam, now);
    final (statusColor, statusIcon) = switch (status) {
      ExamStatus.upcoming => (Colors.red, Icons.schedule),
      ExamStatus.inProgress => (Colors.orange, Icons.play_circle),
      ExamStatus.ended => (Colors.grey, Icons.check_circle),
      ExamStatus.unknown => (Colors.blueGrey, Icons.help_outline),
    };

    return AdaptiveCard(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(statusIcon, color: statusColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.courseName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        exam.examType,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _getStatusText(status),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    AdaptiveIconButton(
                      onPressed: () => _showExamDetails(exam),
                      icon: Icon(
                        Icons.info_outline,
                        color: Colors.blue.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    Icons.calendar_today,
                    examDate == null
                        ? (exam.examDate.isEmpty ? '日期待确认' : exam.examDate)
                        : DateFormat('yyyy年MM月dd日').format(examDate),
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    Icons.access_time,
                    '${exam.startTime} - ${exam.endTime}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(Icons.location_on, exam.classroom),
                ),
                Expanded(
                  child: _buildInfoItem(
                    Icons.event_seat,
                    exam.seatNumber.isNotEmpty
                        ? '座位号: ${exam.seatNumber}'
                        : '座位待分配',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  String _getStatusText(ExamStatus status) {
    switch (status) {
      case ExamStatus.upcoming:
        return '即将考试';
      case ExamStatus.inProgress:
        return '考试中';
      case ExamStatus.ended:
        return '已结束';
      case ExamStatus.unknown:
        return '时间待确认';
    }
  }

  void _showExamDetails(ExamInfo exam) {
    showAdaptiveAppDialog(
      context: context,
      builder: (context) => AdaptiveAlertDialog(
        title: Text(exam.courseName),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('考试类型: ${exam.examType}'),
              Text('考试日期: ${exam.examDate}'),
              Text('考试时间: ${exam.startTime} - ${exam.endTime}'),
              Text('考试地点: ${exam.classroom}'),
              Text('校区: ${exam.campus}'),
              Text('建筑: ${exam.building}'),
              if (exam.seatNumber.isNotEmpty) Text('座位号: ${exam.seatNumber}'),
            ],
          ),
        ),
        actions: [
          AdaptiveTextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          const Text(
            '暂无考试安排',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '当前没有考试安排信息',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() => CampusStatusPanel(
    title: '无法载入考试安排',
    detail: _error,
    isError: true,
    onRetry: _loadExams,
  );
}
