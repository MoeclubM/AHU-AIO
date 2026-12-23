import 'dart:async';

import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'home_service.dart';
import '../utils/campus_time.dart';
import '../../adaptive_ui.dart';
import '../../design/prism_dashboard.dart';
import '../../miuix/adaptive_top_app_bar.dart';

class HomePage extends StatefulWidget {
  final bool isVisible;
  final bool embed;
  const HomePage({super.key, this.isVisible = true, this.embed = false});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  late final HomePageLogic _logic;
  DateTime? _selectedDate;
  DateTime _lastRefreshDate = CampusTime.wallTime(DateTime.now());
  Timer? _clockTimer;
  bool _isUserSelectedDate = false; // 标记用户是否手动选择了日期

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _logic = HomePageLogic();
    WidgetsBinding.instance.addObserver(this);
    _lastRefreshDate = CampusTime.wallTime(DateTime.now());
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (widget.isVisible) {
        _checkAndRefreshIfNeeded();
        _refreshUpcomingDisplay();
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _logic.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 当从其他页面切换回首页时，刷新即将开始课程的显示
    if (widget.isVisible && !oldWidget.isVisible) {
      _checkAndRefreshIfNeeded();
      _refreshUpcomingDisplay();
    }
  }

  /// 刷新即将开始课程的显示状态（不重新请求数据）
  void _refreshUpcomingDisplay() {
    if (!mounted) return;
    try {
      _logic.refreshDisplay();
    } catch (e) {
      debugPrint('Refresh display skipped: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAndRefreshIfNeeded();
      _refreshUpcomingDisplay();
    }
  }

  /// 检查是否需要刷新数据（跨天检测）
  void _checkAndRefreshIfNeeded() {
    if (!mounted) return;

    final now = CampusTime.wallTime(DateTime.now());
    final lastDate = DateTime(
      _lastRefreshDate.year,
      _lastRefreshDate.month,
      _lastRefreshDate.day,
    );
    final today = DateTime(now.year, now.month, now.day);

    // 如果跨天了
    if (today.isAfter(lastDate)) {
      _lastRefreshDate = now;

      // 如果用户没有手动选择日期，或者选择的是旧的今天，则重置为新的今天
      if (!_isUserSelectedDate ||
          (_selectedDate != null &&
              CampusTime.day(_selectedDate!) == CampusTime.day(lastDate))) {
        setState(() {
          _selectedDate = null;
          _isUserSelectedDate = false;
        });
      }

      // 触发数据刷新
      try {
        _logic.refreshData(
          _selectedDate == null ? null : CampusTime.monthKey(_selectedDate!),
        );
      } catch (e) {
        debugPrint('Auto refresh skipped: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ChangeNotifierProvider.value(
      value: _logic,
      child: DefaultTabController(
        length: 2,
        child: CampusScaffold(
          appBar: widget.embed
              ? null
              : AdaptiveTopAppBar(
                  title: const Text('首页'),
                  bottom: const AdaptiveTabBar(
                    tabs: [
                      Tab(icon: Icon(Icons.schedule_outlined), text: '日程'),
                      Tab(icon: Icon(Icons.quiz_outlined), text: '考试'),
                    ],
                  ),
                ),
          body: Consumer<HomePageLogic>(
            builder: (context, logic, child) {
              if (logic.isLoading) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CampusProgress(),
                      SizedBox(height: 16),
                      Text('正在加载数据...'),
                    ],
                  ),
                );
              }

              final content = Column(
                children: [
                  if (widget.embed)
                    const AdaptiveTabBar(
                      tabs: [
                        Tab(icon: Icon(Icons.schedule_outlined), text: '日程'),
                        Tab(icon: Icon(Icons.quiz_outlined), text: '考试'),
                      ],
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        Column(
                          children: [
                            _buildDateSelector(logic),
                            Expanded(
                              child: _buildSchedules(
                                logic.schedules,
                                logic,
                                context,
                              ),
                            ),
                          ],
                        ),
                        // Exam tab without date selector
                        _buildExams(logic.tests, logic, context),
                      ],
                    ),
                  ),
                ],
              );
              return isPrismUi() ? PrismPageFrame(child: content) : content;
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDateSelector(HomePageLogic logic) {
    final theme = Theme.of(context);
    if (isPrismUi()) {
      final gutter = CampusPrismLayout.gutter(MediaQuery.sizeOf(context).width);
      return Padding(
        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
        child: AdaptiveCard(
          onTap: () => _selectDate(context, logic),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _formatSelectedDate(),
                    style: theme.textTheme.titleSmall,
                    semanticsLabel: '选择日期，${_formatSelectedDate()}',
                  ),
                ),
                const Icon(Icons.expand_more, size: 18),
              ],
            ),
          ),
        ),
      );
    }

    return AdaptiveCard(
      margin: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 8.0),
      onTap: () => _selectDate(context, logic),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('选择日期', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    _formatSelectedDate(),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ),
            const Icon(Icons.date_range, size: 20),
          ],
        ),
      ),
    );
  }

  String _formatSelectedDate() {
    final date = _selectedDate ?? CampusTime.wallTime(DateTime.now());
    final weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekday = weekdays[date.weekday - 1];
    return '${date.year}年${date.month}月${date.day}日 $weekday';
  }

  Future<void> _selectDate(BuildContext context, HomePageLogic logic) async {
    final DateTime? picked = await showCampusDatePicker(
      context: context,
      initialDate: _selectedDate ?? CampusTime.wallTime(DateTime.now()),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null && picked != _selectedDate) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final pickedDate = DateTime(picked.year, picked.month, picked.day);

      setState(() {
        _selectedDate = picked;
        // 如果选择的是今天，重置标志；否则标记为用户手动选择
        _isUserSelectedDate = !pickedDate.isAtSameMomentAs(today);
        _lastRefreshDate = now;
      });
      // 格式化日期为API需要的格式
      final dateString =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      logic.refreshDataForDate(dateString);
    }
  }

  Widget _buildSchedules(
    dynamic schedules,
    HomePageLogic logic,
    BuildContext context,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (logic.isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CampusProgress(
              valueColor: AlwaysStoppedAnimation<Color>(
                isDark ? Colors.blue.shade300 : Colors.blue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '正在加载课表数据...',
              style: TextStyle(
                color: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (logic.currentError != null) {
      return Center(
        child: AdaptiveCard(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: isDark ? Colors.red.shade400 : Colors.red.shade600,
                ),
                const SizedBox(height: 16),
                Text(
                  '加载失败',
                  style: TextStyle(
                    fontSize: 18,
                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  logic.currentError!,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final remainingClassesCount = logic.getRemainingClassesCount();

    // 获取选定日期的课程，如果没有选择日期则显示今天的课程
    final selectedDateString = _selectedDate != null
        ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
        : CampusTime.dateKey(CampusTime.wallTime(DateTime.now()));
    final groupedSchedules = logic.getGroupedSchedulesForDate(
      selectedDateString,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 统计信息卡片
        Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
          child: Row(
            children: [
              Expanded(
                child: AdaptiveCard(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      children: [
                        Text(
                          groupedSchedules.values
                              .fold(0, (sum, courses) => sum + courses.length)
                              .toString(),
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedDate != null &&
                                  CampusTime.day(_selectedDate!) !=
                                      CampusTime.day(
                                        CampusTime.wallTime(DateTime.now()),
                                      )
                              ? '选定日期'
                              : '今日课程',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AdaptiveCard(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      children: [
                        Text(
                          remainingClassesCount?.toString() ?? '—',
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          remainingClassesCount == null ? '本周数据不完整' : '本周剩余',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: groupedSchedules.isEmpty
              ? Center(
                  child: AdaptiveCard(
                    margin: const EdgeInsets.all(16),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _selectedDate != null ? '选定日期暂无课程' : '今日暂无课程',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text('请选择其他日期查看', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    adaptiveBottomPadding(context),
                  ),
                  itemCount: groupedSchedules.keys.length,
                  itemBuilder: (context, index) {
                    final timeSlot = groupedSchedules.keys.elementAt(index);
                    final courses = groupedSchedules[timeSlot]!;

                    // 检查此时间段是否包含正在进行或即将进行的课程
                    final hasOngoingOrUpcoming = logic
                        .hasOngoingOrUpcomingCourse(
                          courses,
                          selectedDateString,
                        );

                    return AdaptiveCard(
                      margin: const EdgeInsets.symmetric(vertical: 4.0),
                      // 如果包含正在进行或即将进行的课程，添加边框高亮
                      // 浅色模式使用primaryContainer实现更柔和的背景色
                      color: hasOngoingOrUpcoming
                          ? (isDark
                                ? theme.colorScheme.primary.withValues(
                                    alpha: 0.15,
                                  )
                                : theme.colorScheme.primaryContainer.withValues(
                                    alpha: 0.4,
                                  ))
                          : null,
                      border: hasOngoingOrUpcoming
                          ? BorderSide(
                              color: isDark
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primary.withValues(
                                      alpha: 0.6,
                                    ),
                              width: isDark ? 2 : 1.5,
                            )
                          : null,
                      borderRadius: 12,
                      child: Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: CampusExpansion(
                          // 只展开包含正在进行或即将进行课程的时间段
                          initiallyExpanded: hasOngoingOrUpcoming,
                          title: Row(
                            children: [
                              Text(timeSlot),
                              if (hasOngoingOrUpcoming) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.play_circle_outline,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text('${courses.length} 节课'),
                          children: courses.map((course) {
                            // 检查单个课程是正在进行还是开课前15分钟即将开始
                            final isOngoing = logic.isCourseOngoing(
                              course,
                              selectedDateString,
                            );
                            final isUpcoming = logic.isCourseUpcoming(
                              course,
                              selectedDateString,
                            );
                            final isOngoingOrUpcoming = isOngoing || isUpcoming;

                            return Container(
                              decoration: isOngoingOrUpcoming
                                  ? BoxDecoration(
                                      // 浅色模式使用更柔和的背景
                                      color: isDark
                                          ? theme.colorScheme.primary
                                                .withValues(alpha: 0.12)
                                          : theme.colorScheme.primaryContainer
                                                .withValues(alpha: 0.5),
                                      border: Border(
                                        left: BorderSide(
                                          color: theme.colorScheme.primary,
                                          width: 4,
                                        ),
                                      ),
                                    )
                                  : null,
                              child: CampusRow(
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        course['context'] ?? '未知课程',
                                        style: isOngoingOrUpcoming
                                            ? TextStyle(
                                                fontWeight: FontWeight.bold,
                                                // 浅色模式使用较深的primary色调
                                                color: isDark
                                                    ? theme.colorScheme.primary
                                                    : theme.colorScheme.primary,
                                              )
                                            : null,
                                      ),
                                    ),
                                    if (isOngoingOrUpcoming)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          // 浅色模式使用更柔和的标签背景
                                          color: isDark
                                              ? (isOngoing
                                                    ? theme.colorScheme.primary
                                                    : theme.colorScheme.primary
                                                          .withValues(
                                                            alpha: 0.7,
                                                          ))
                                              : (isOngoing
                                                    ? theme.colorScheme.primary
                                                          .withValues(
                                                            alpha: 0.85,
                                                          )
                                                    : theme.colorScheme.primary
                                                          .withValues(
                                                            alpha: 0.65,
                                                          )),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          isOngoing ? '进行中' : '即将开始',
                                          style: TextStyle(
                                            color: theme.colorScheme.onPrimary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      '${course['startTime']} - ${course['endTime']}',
                                      style: isOngoingOrUpcoming
                                          ? TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? theme.colorScheme.primary
                                                  : theme.colorScheme.primary
                                                        .withValues(alpha: 0.8),
                                            )
                                          : null,
                                    ),
                                    if (course['place'] != null)
                                      Text(course['place']),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildExams(
    List<dynamic>? exams,
    HomePageLogic logic,
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    if (exams == null) {
      return Center(
        child: AdaptiveCard(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [Text('无法获取考试信息', style: theme.textTheme.titleMedium)],
            ),
          ),
        ),
      );
    }

    if (exams.isEmpty) {
      return Center(
        child: AdaptiveCard(
          margin: const EdgeInsets.all(32),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('暂无考试安排', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('请选择其他月份查看', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 0, 16, adaptiveBottomPadding(context)),
      itemCount: exams.length,
      itemBuilder: (context, index) {
        final exam = exams[index];
        final startTime = logic.formatExamTime(exam['startTime']);
        final endTime = logic.formatExamTime(exam['endTime']);
        final classroom = exam['classroom'] ?? exam['place'];

        return AdaptiveCard(
          margin: const EdgeInsets.symmetric(vertical: 4.0),
          child: CampusRow(
            contentPadding: const EdgeInsets.all(16.0),
            title: Text(exam['courseNameZh'] ?? '未知考试'),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exam['examDate'] ?? '未知日期'),
                  const SizedBox(height: 4),
                  Text('$startTime - $endTime'),
                  if (classroom != null) ...[
                    const SizedBox(height: 4),
                    Text(classroom),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
