import 'package:ahu_aio/app_settings_screen.dart';
import 'package:ahu_aio/adaptive_ui.dart';
import 'package:ahu_aio/design/campus_navigation.dart';
import 'package:ahu_aio/design/campus_theme.dart';
import 'package:ahu_aio/design/prism_dashboard.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const first = Key('first');
  const second = Key('second');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'AHU AIO',
      packageName: 'moe.telecom.ahu_aio',
      version: '1.1.1',
      buildNumber: '10101',
      buildSignature: '',
    );
  });

  Future<void> show(
    WidgetTester tester,
    Size size,
    Widget child, {
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await ThemeManager().setUiMode(UiMode.prism);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: const [
          CampusStrings(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: prismBridge(Colors.indigo, brightness, false),
        builder: (context, nav) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: CampusTheme(
            mode: UiMode.prism,
            seed: Colors.indigo,
            amoled: false,
            glass: false,
            child: nav!,
          ),
        ),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget fixture() => const PrismPageFrame(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrismOverviewCard(
            label: '校园学习',
            title: '安大教务',
            description: '教学周、通知和常用教务入口。',
            icon: Icons.school_outlined,
          ),
          SizedBox(height: 12),
          PrismDashboardPair(
            first: SizedBox(key: first, height: 80),
            second: SizedBox(key: second, height: 80),
          ),
        ],
      ),
    ),
  );

  testWidgets('narrow Prism dock and stacked dashboard fit large text', (
    tester,
  ) async {
    var selected = 0;
    await show(
      tester,
      const Size(320, 650),
      CampusNavigation(
        mode: UiMode.prism,
        selected: 0,
        onSelected: (index) => selected = index,
        child: fixture(),
      ),
      textScale: 1.5,
    );
    expect(find.byType(prism.NavigationDock), findsOneWidget);
    expect(find.byType(prism.NavigationSidebar), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(second)).dy,
      greaterThan(tester.getTopLeft(find.byKey(first)).dy),
    );
    final dock = tester.getRect(find.byType(prism.NavigationDock));
    await tester.tapAt(Offset(dock.left + dock.width / 2, dock.center.dy));
    await tester.pumpAndSettle();
    expect(selected, anyOf(1, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop dashboard uses sidebar, columns and bounded width', (
    tester,
  ) async {
    await show(
      tester,
      const Size(1500, 800),
      CampusNavigation(
        mode: UiMode.prism,
        selected: 1,
        onSelected: (_) {},
        child: fixture(),
      ),
      brightness: Brightness.dark,
    );
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
    expect(find.byType(prism.NavigationDock), findsNothing);
    final left = tester.getTopLeft(find.byKey(first));
    final right = tester.getTopLeft(find.byKey(second));
    expect(right.dy, left.dy);
    expect(right.dx, greaterThan(left.dx));
    expect(
      tester.getSize(find.byType(PrismOverviewCard)).width,
      lessThanOrEqualTo(CampusPrismLayout.maxContentWidth),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Prism paints above the scroll viewport and clears its last item',
    (tester) async {
      const viewport = Key('home-scroll-viewport');
      const last = Key('last-action');
      var presses = 0;
      await show(
        tester,
        const Size(320, 650),
        CampusNavigation(
          mode: UiMode.prism,
          selected: 0,
          onSelected: (_) {},
          child: Builder(
            builder: (context) => ListView(
              key: viewport,
              padding: adaptivePagePadding(context),
              children: [
                const SizedBox(height: 720),
                TextButton(
                  key: last,
                  onPressed: () => presses++,
                  child: const Text('最后的操作'),
                ),
              ],
            ),
          ),
        ),
        textScale: 1.5,
      );
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      await tester.pumpAndSettle();
      final dock = find.byType(prism.NavigationDock);
      expect(tester.getRect(find.byKey(viewport)).bottom, 650);
      expect(tester.getRect(dock).bottom, 650);
      expect(
        tester.getRect(find.byType(prism.FloatingNavigationBar)).bottom,
        650 - 34,
      );
      await tester.drag(find.byKey(viewport), const Offset(0, -550));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(last)).bottom,
        lessThan(tester.getRect(dock).top),
      );
      await tester.tap(find.byKey(last));
      expect(presses, 1);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(dock, findsNothing);
      expect(tester.getRect(find.byKey(viewport)).bottom, 410);
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pumpAndSettle();
      expect(dock, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('actual settings opens theme settings from the Prism shell', (
    tester,
  ) async {
    await show(
      tester,
      const Size(390, 844),
      CampusNavigation(
        mode: UiMode.prism,
        selected: 3,
        onSelected: (_) {},
        child: AppSettingsScreen(onSwitchTab: (_) {}),
      ),
    );
    expect(find.text('系统设置'), findsOneWidget);
    await tester.tap(find.text('个性化与主题'));
    await tester.pumpAndSettle();
    expect(find.text('界面风格'), findsOneWidget);
    expect(find.byType(prism.NavigationDock), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(prism.NavigationDock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
