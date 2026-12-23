import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../adaptive_ui.dart';
import '../../miuix/adaptive_top_app_bar.dart';
import '../../theme_manager.dart';
import '../home/home_view.dart';
import '../schedule/schedule_view.dart';
import '../schedule/schedule_logic.dart';
import '../features/grades_view.dart';
import '../features/room_view.dart';
import '../features/notice_view.dart';
import 'mainpage_service.dart';

class MainPage extends StatefulWidget {
  final bool isActive;
  final PreferredSizeWidget? sectionTabs;
  final PageController pageController;
  const MainPage({
    super.key,
    this.isActive = false,
    this.sectionTabs,
    required this.pageController,
  });

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage>
    with AutomaticKeepAliveClientMixin {
  int _currentPage = 0;
  final _themeManager = ThemeManager();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _themeManager.addListener(_onThemeChanged);
    MainPageService.checkTokenAndNavigate(context);
    _currentPage = widget.pageController.hasClients
        ? widget.pageController.page?.round() ?? 0
        : 0;
    widget.pageController.addListener(_onPageChanged);
  }

  @override
  void dispose() {
    _themeManager.removeListener(_onThemeChanged);
    widget.pageController.removeListener(_onPageChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MainPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive && _currentPage == 1) {
      if (Get.isRegistered<ScheduleLogic>()) {
        Get.find<ScheduleLogic>().refreshData();
      }
    }
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  void _onPageChanged() {
    if (widget.pageController.hasClients) {
      final newPage = widget.pageController.page?.round() ?? 0;
      if (newPage != _currentPage) {
        final wasOnSchedule = _currentPage == 1;
        setState(() {
          _currentPage = newPage;
        });
        if (newPage == 1 &&
            !wasOnSchedule &&
            Get.isRegistered<ScheduleLogic>()) {
          Get.find<ScheduleLogic>().refreshData();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final showTitle = _themeManager.showAppBarTitle;
    return Scaffold(
      appBar: showTitle
          ? AdaptiveTopAppBar(
              bottom: widget.sectionTabs,
              title: const Text('安大微教务'),
              actions: [
                AdaptiveIconButton(
                  icon: const Icon(Icons.notifications_none_outlined),
                  tooltip: '通知公告',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const NoticePage(),
                      ),
                    );
                  },
                ),
              ],
            )
          : null,
      body: SafeArea(
        top: !showTitle,
        bottom: false,
        child: Column(
          children: [
            if (!showTitle && widget.sectionTabs != null) widget.sectionTabs!,
            Expanded(
              child: PageView(
                physics: const NeverScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                controller: widget.pageController,
                children: [
                  ExcludeFocus(
                    excluding: !widget.isActive || _currentPage != 0,
                    child: HomePage(
                      isVisible: widget.isActive && _currentPage == 0,
                      embed: true,
                    ),
                  ),
                  ExcludeFocus(
                    excluding: !widget.isActive || _currentPage != 1,
                    child: const SchedulePage(embed: true),
                  ),
                  ExcludeFocus(
                    excluding: !widget.isActive || _currentPage != 2,
                    child: const GradesPage(embed: true),
                  ),
                  ExcludeFocus(
                    excluding: !widget.isActive || _currentPage != 3,
                    child: const RoomPage(embed: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
