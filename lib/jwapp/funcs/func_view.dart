import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';

import '../../adaptive_ui.dart';
import '../../miuix/adaptive_top_app_bar.dart';
import '../features/grades_view.dart';
import '../features/room_view.dart';

class FuncPage extends StatelessWidget {
  final bool embed;
  const FuncPage({super.key, this.embed = false});

  @override
  Widget build(BuildContext context) {
    return CampusScaffold(
      appBar: embed ? null : AdaptiveTopAppBar(title: const Text('更多功能')),
      body: ListView.separated(
        padding: adaptivePagePadding(context, top: 12),
        itemCount: _features.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final feature = _features[index];
          return AdaptiveCard(
            child: CampusRow(
              leading: Icon(
                index == 0 ? Icons.grade_outlined : Icons.meeting_room_outlined,
              ),
              title: Text(feature.title),
              subtitle: Text(feature.subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _handleFeatureTap(context, feature),
            ),
          );
        },
      ),
    );
  }

  void _handleFeatureTap(BuildContext context, Feature feature) {
    if (feature.isComingSoon) {
      campusNotice(
        context,
        '${feature.title}功能正在开发中...',
        duration: const Duration(seconds: 2),
      );
    } else {
      // 根据功能标题导航到对应页面
      switch (feature.title) {
        case '成绩查询':
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const GradesPage()),
          );
          break;
        case '空闲教室查询':
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const RoomPage()),
          );
          break;
        default:
          campusNotice(
            context,
            '正在打开${feature.title}...',
            duration: const Duration(seconds: 1),
          );
      }
    }
  }
}

class Feature {
  final String title;
  final String subtitle;
  final bool isComingSoon;

  const Feature({
    required this.title,
    required this.subtitle,
    this.isComingSoon = true,
  });
}

final List<Feature> _features = [
  const Feature(title: '成绩查询', subtitle: '查看考试成绩', isComingSoon: false),
  const Feature(title: '空闲教室查询', subtitle: '查找可用教室', isComingSoon: false),
];
