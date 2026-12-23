import 'dart:ui' as ui;

import 'package:ahu_aio/app_settings_screen.dart';
import 'package:ahu_aio/adaptive_ui.dart';
import 'package:ahu_aio/design/campus_navigation.dart';
import 'package:ahu_aio/design/campus_scaffold.dart';
import 'package:ahu_aio/design/campus_theme.dart';
import 'package:ahu_aio/design/prism_dashboard.dart';
import 'package:ahu_aio/jwapp/features/room_view.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
    bool glass = false,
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
            disableAnimations: !glass,
          ),
          child: CampusTheme(
            mode: UiMode.prism,
            seed: Colors.indigo,
            amoled: false,
            glass: glass,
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
      tester.getSize(find.byType(PrismDashboardPair)).width,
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

  for (final brightness in Brightness.values) {
    testWidgets('Prism dock samples scrolling page pixels in $brightness', (
      tester,
    ) async {
      const red = Color(0xffe73926);
      const blue = Color(0xff245bdb);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      prism.LiquidGlassDebug.lastCapture = null;
      addTearDown(() => prism.LiquidGlassDebug.lastCapture = null);
      final home = CampusNavigation(
        mode: UiMode.prism,
        selected: 3,
        onSelected: (_) {},
        child: PageView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            CampusScaffold(
              body: ListView.builder(
                controller: scroll,
                padding: EdgeInsets.zero,
                itemExtent: 220,
                itemCount: 10,
                itemBuilder: (_, i) => ColoredBox(color: i.isEven ? red : blue),
              ),
            ),
          ],
        ),
      );
      await show(
        tester,
        const Size(390, 720),
        home,
        brightness: brightness,
        glass: true,
      );
      final bar = tester.getRect(find.byType(prism.FloatingNavigationBar));
      final point = bar.center;
      // Inside the capsule but outside a label, icon or selected lens.
      final glassPixel = bar.topLeft + const Offset(30, 8);

      Future<Color> renderedPixel() async {
        final layer =
            tester.binding.renderViews.first.debugLayer! as OffsetLayer;
        final image = (await tester.runAsync(
          () => layer.toImage(Offset.zero & tester.view.physicalSize),
        ))!;
        try {
          final bytes = (await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          final i =
              (glassPixel.dy.floor() * image.width + glassPixel.dx.floor()) * 4;
          return Color.fromARGB(
            bytes.getUint8(i + 3),
            bytes.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
        } finally {
          image.dispose();
        }
      }

      double change(Color a, Color b) =>
          (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();

      Future<Color> sample() async {
        final capture = prism.LiquidGlassDebug.lastCapture;
        expect(capture, isNotNull, reason: 'a host must capture the live dock');
        final pane = capture!.panes.firstWhere(
          (entry) => entry.pane.contains(point) && entry.pane.width > 220,
        );
        final texel =
            pane.place.topLeft + (point - pane.slot.topLeft) * pane.scale;
        final bytes = (await tester.runAsync(
          () => pane.atlas.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        final b = (texel.dy.floor() * pane.atlas.width + texel.dx.floor()) * 4;
        return Color.fromARGB(
          bytes.getUint8(b + 3),
          bytes.getUint8(b),
          bytes.getUint8(b + 1),
          bytes.getUint8(b + 2),
        );
      }

      // The same dock coordinate moves from a blue row to a red row. This
      // compares the live texture, not the tint or the presence of a widget.
      scroll.jumpTo(90);
      await tester.pump();
      final before = await sample();
      final glassBefore = await renderedPixel();
      scroll.jumpTo(310);
      await tester.pump();
      final after = await sample();
      final glassAfter = await renderedPixel();
      expect(before.a, greaterThan(0.95));
      expect(after.a, greaterThan(0.95));
      expect(before.b - before.r, greaterThan(0.35));
      expect(after.r - after.b, greaterThan(0.35));
      expect(change(glassBefore, glassAfter), greaterThan(0.12));

      prism.LiquidGlassDebug.lastCapture = null;
      await show(tester, const Size(390, 720), home, brightness: brightness);
      scroll.jumpTo(90);
      await tester.pump();
      final solidBefore = await renderedPixel();
      scroll.jumpTo(310);
      await tester.pump();
      final solidAfter = await renderedPixel();
      expect(prism.LiquidGlassDebug.lastCapture, isNull);
      expect(change(solidBefore, solidAfter), lessThan(0.03));
      expect(tester.takeException(), isNull);
    });
  }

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
    expect(find.text('个性化、更新与账号管理。'), findsNothing);
    await tester.tap(find.text('个性化与主题'));
    await tester.pumpAndSettle();
    expect(find.text('界面风格'), findsOneWidget);
    expect(find.byType(prism.NavigationDock), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(prism.NavigationDock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'keyboard inset is consumed exactly once in nested campus pages',
    (tester) async {
      const bodyKey = Key('actual-nested-body');
      double? innerInset;
      await show(
        tester,
        const Size(390, 844),
        CampusNavigation(
          mode: UiMode.prism,
          selected: 0,
          onSelected: (_) {},
          child: Builder(
            builder: (context) {
              innerInset = MediaQuery.viewInsetsOf(context).bottom;
              return Scaffold(
                appBar: AppBar(title: const Text('微教务')),
                body: const CampusScaffold(body: SizedBox.expand(key: bodyKey)),
              );
            },
          ),
        ),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      expect(innerInset, 0);
      expect(tester.getRect(find.byKey(bodyKey)).bottom, closeTo(514, 1));
      expect(find.byType(prism.NavigationDock), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('actual room query keeps search reachable when keyboard opens', (
    tester,
  ) async {
    await show(
      tester,
      const Size(360, 760),
      CampusNavigation(
        mode: UiMode.prism,
        selected: 0,
        onSelected: (_) {},
        child: Scaffold(
          appBar: AppBar(title: const Text('微教务')),
          body: const RoomPage(embed: true, loadOnStart: false),
        ),
      ),
      textScale: 1.3,
    );
    final input = find.byType(EditableText);
    await tester.ensureVisible(input);
    await tester.enterText(input, 'A101');
    tester.view.viewInsets = const FakeViewPadding(bottom: 330);
    await tester.pumpAndSettle();
    expect(find.text('A101'), findsOneWidget);
    expect(tester.getRect(input).bottom, lessThanOrEqualTo(430));
    expect(find.byType(prism.NavigationDock), findsNothing);
    await tester.ensureVisible(find.text('查询空闲教室'));
    expect(tester.getRect(find.text('查询空闲教室')).bottom, lessThanOrEqualTo(430));
    expect(tester.takeException(), isNull);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(find.byType(prism.NavigationDock), findsOneWidget);
  });

  testWidgets('switching destinations releases existing input focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var selected = 0;
    await show(
      tester,
      const Size(390, 844),
      CampusNavigation(
        mode: UiMode.prism,
        selected: 0,
        onSelected: (index) => selected = index,
        child: Align(
          alignment: Alignment.topCenter,
          child: TextField(focusNode: focus),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'test');
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    final dock = tester.getRect(find.byType(prism.NavigationDock));
    await tester.tapAt(Offset(dock.left + dock.width * .875, dock.center.dy));
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('four-character educational tools fit compact phone columns', (
    tester,
  ) async {
    await show(
      tester,
      const Size(360, 760),
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: CampusToolGrid(
            children: [
              CampusToolTile(title: '成绩查询', icon: Icons.grade, onTap: () {}),
              CampusToolTile(title: '考试安排', icon: Icons.quiz, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    final tile = find.byType(CampusToolTile);
    expect(tester.getTopLeft(tile.at(0)).dy, tester.getTopLeft(tile.at(1)).dy);
    expect(tester.getSize(find.text('成绩查询')).height, lessThan(30));
    expect(tester.getSize(find.text('考试安排')).height, lessThan(30));
    expect(tester.takeException(), isNull);
  });
}
