import 'package:ahu_aio/main_layout_screen.dart';
import 'package:ahu_aio/miuix/miuix_floating_bar.dart';
import 'package:ahu_aio/miuix/miuix_kit.dart' show MiuixNavigationBar;
import 'package:ahu_aio/globals.dart' as globals;
import 'package:ahu_aio/auth/unified_login_page.dart';
import 'package:ahu_aio/design/campus_navigation.dart';
import 'package:ahu_aio/design/campus_theme.dart';
import 'package:ahu_aio/design/overlays.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:ahu_aio/theme_settings_screen.dart';
import 'package:ahu_aio/widgets/schedule_week_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/campus_test_host.dart';

void main() {
  final tm = ThemeManager();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await tm.loadThemeMode();
  });
  void screen(WidgetTester tester, double width, [double height = 770]) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('默认使用 Prism；保留老用户选择和各风格独立的玻璃开关', () async {
    expect(tm.uiMode, UiMode.prism);
    expect(UiMode.fromValue('unknown'), UiMode.prism);
    for (final mode in UiMode.values) {
      await tm.setUiMode(mode);
      expect(
        (await SharedPreferences.getInstance()).getString('uiMode'),
        mode.name,
      );
      await tm.loadThemeMode();
      expect(tm.uiMode, mode);
    }
    await tm.setEnableBlur(false);
    await tm.setEnableLiquidGlass(false);
    await tm.loadThemeMode();
    expect(tm.prismGlass, isTrue);
    await tm.setPrismGlass(false);
    await tm.setEnableLiquidGlass(true);
    await tm.loadThemeMode();
    expect(tm.prismGlass, isFalse);
    expect(tm.enableLiquidGlass, isTrue);
  });

  test('Prism 默认用 FlClash 红色，保留已选主题色与 Miuix 默认色', () async {
    expect(tm.keyColor, const Color(0xFFF44847));
    await tm.setUiMode(UiMode.miuix);
    expect(tm.keyColor, const Color(0xFF3482FF));
    await tm.setKeyColor(Colors.teal);
    await tm.setUiMode(UiMode.prism);
    await tm.loadThemeMode();
    expect(tm.keyColor.toARGB32(), Colors.teal.toARGB32());
  });

  test('Prism 明暗底色使用原生色阶，仅 AMOLED 使用纯黑', () {
    final light = prismData(Colors.red, Brightness.light, false);
    final dark = prismData(Colors.red, Brightness.dark, false);
    final black = prismData(Colors.red, Brightness.dark, true);
    expect(
      light.colorScheme.surface.computeLuminance(),
      greaterThan(dark.colorScheme.surface.computeLuminance()),
    );
    expect(dark.colorScheme.surface, isNot(Colors.black));
    expect(black.colorScheme.surface, const Color(0xFF000000));
    expect(black.colorScheme.primary, dark.colorScheme.primary);
    expect(
      prismBridge(Colors.red, Brightness.dark, true).colorScheme.surface,
      black.colorScheme.surface,
    );
  });

  test('旧 MD3 偏好迁移到 Prism，不清除已有账号和缩放', () async {
    SharedPreferences.setMockInitialValues({
      'uiMode': 'material3',
      'idToken': 'fixture',
      'uiScale': 1.2,
      'prismGlass': false,
    });
    await tm.loadThemeMode();
    final prefs = await SharedPreferences.getInstance();
    expect(UiMode.values, [UiMode.prism, UiMode.miuix]);
    expect(tm.uiMode, UiMode.prism);
    expect(prefs.getString('uiMode'), 'prism');
    expect(prefs.getString('idToken'), 'fixture');
    expect(tm.uiScale, 1.2);
    expect(tm.prismGlass, isFalse);
  });

  testWidgets('Prism registers one glass capture host only when enabled', (
    tester,
  ) async {
    Future<void> pump({
      UiMode mode = UiMode.prism,
      bool glass = true,
      bool reducedMotion = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reducedMotion),
              child: CampusTheme(
                mode: mode,
                seed: Colors.indigo,
                amoled: false,
                glass: glass,
                child: const SizedBox.expand(key: Key('glass-content')),
              ),
            ),
          ),
        ),
      );
    }

    final host = find.ancestor(
      of: find.byKey(const Key('glass-content')),
      matching: find.byType(p.LiquidGlassHost),
    );
    await pump();
    expect(host, findsOneWidget);
    expect(tester.widget<p.LiquidGlassHost>(host).enabled, isTrue);
    expect(
      p.LiquidGlassScope.qualityOf(
        tester.element(find.byKey(const Key('glass-content'))),
      ),
      p.LiquidGlassQuality.standard,
    );
    await pump(glass: false);
    expect(tester.widget<p.LiquidGlassHost>(host).enabled, isFalse);
    await pump(reducedMotion: true);
    expect(tester.widget<p.LiquidGlassHost>(host).enabled, isFalse);
    await pump(mode: UiMode.miuix);
    expect(host, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final mode in UiMode.values) {
    testWidgets('$mode 独立通知与日期选择器可以关闭并返回值', (tester) async {
      screen(tester, 370, 820);
      await tm.setUiMode(mode);
      final sample = DateTime(2026, 12, 17);
      DateTime? choice;
      await tester.pumpWidget(
        host(
          Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => campusNotice(ctx, '消息'),
                      child: const Text('notice'),
                    ),
                    TextButton(
                      onPressed: () async {
                        choice = await showCampusDatePicker(
                          context: ctx,
                          initialDate: sample,
                          firstDate: DateTime(2025),
                          lastDate: DateTime(2028),
                        );
                      },
                      child: const Text('date'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('notice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      expect(find.text('消息'), findsWidgets);
      expect(find.byType(SnackBar), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.tap(find.text('date'));
      await tester.pumpAndSettle();
      if (mode == UiMode.miuix) {
        expect(find.byType(mx.MiuixDatePicker), findsOneWidget);
        expect(find.byType(DatePickerDialog), findsNothing);
      }
      await tester.tap(find.text('确定').last);
      await tester.pumpAndSettle();
      expect(choice, sample);
      expect(find.text('date'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$mode 登录页使用独立输入框，320dp 放大后仍然可输入', (tester) async {
      screen(tester, 320, 650);
      await tm.setUiMode(mode);
      await tester.pumpWidget(host(const UnifiedLoginPage(), scale: 1.25));
      await tester.pumpAndSettle();
      final field = switch (mode) {
        UiMode.prism => p.TextField,
        UiMode.miuix => mx.MiuixTextField,
      };
      expect(find.byType(field), findsNWidgets(2));
      expect(find.byType(EditableText), findsNWidgets(2));
      expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isTrue,
      );
      await tester.enterText(find.byType(EditableText).first, 'sample');
      await tester.pump();
      expect(find.text('sample'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
    testWidgets('$mode 课表周次保留当前周并响应选择', (tester) async {
      screen(tester, 320, 650);
      await tm.setUiMode(mode);
      var picked = -1;
      await tester.pumpWidget(
        host(
          Scaffold(
            body: ScheduleWeekSelector(
              weekCount: 20,
              currentWeek: 11,
              selectedWeek: 10,
              onSelected: (week) => picked = week,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final current = find.textContaining('本周');
      expect(current, findsOneWidget);
      await tester.tap(current);
      await tester.pumpAndSettle();
      expect(picked, 11);
      expect(tester.takeException(), isNull);
    });
  }

  for (final mode in UiMode.values) {
    testWidgets('$mode 竖屏底栏、横屏侧栏，保留当前选项', (tester) async {
      screen(tester, 340, 730);
      await tm.setUiMode(mode);
      var picked = 1;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, update) => CampusNavigation(
              mode: mode,
              selected: picked,
              onSelected: (index) => update(() => picked = index),
              child: Text('page:$picked'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(
          mode == UiMode.prism ? p.NavigationDock : MiuixNavigationBar,
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('一卡通').last);
      await tester.pumpAndSettle();
      expect(picked, 2);
      tester.view.physicalSize = const Size(840, 390);
      await tester.pumpAndSettle();
      expect(
        find.byType(
          mode == UiMode.prism ? p.NavigationSidebar : mx.MiuixBasicComponent,
        ),
        mode == UiMode.prism ? findsOneWidget : findsNWidgets(4),
      );
      expect(find.text('page:2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('在主题页连续切换两种风格，保留导航栈和设置入口', (tester) async {
    screen(tester, 370, 820);
    await tester.pumpWidget(
      host(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ThemeSettingsScreen(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final mode in [UiMode.miuix, UiMode.prism]) {
      await tester.tap(find.text('界面风格').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(mode.displayName).last);
      await tester.pumpAndSettle();
      expect(tm.uiMode, mode);
      expect(find.byType(ThemeSettingsScreen), findsOneWidget);
      expect(navigator.canPop(), isTrue);
      expect(
        tester.state<NavigatorState>(find.byType(Navigator)),
        same(navigator),
      );
      expect(tester.takeException(), isNull);
    }
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
  testWidgets('主界面跨风格保留已选中的设置页和登录状态', (tester) async {
    tester.view.physicalSize = const Size(390, 790);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'idToken': 'mock_token'});
    globals.idToken = 'mock_token';
    addTearDown(() => globals.idToken = null);
    await tm.setUiMode(UiMode.prism);
    await tester.pumpWidget(host(const MainLayoutScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(p.NavigationDock), findsOneWidget);
    await tester.tap(find.text('设置').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<p.NavigationDock>(find.byType(p.NavigationDock))
          .selectedIndex,
      3,
    );
    await tm.setUiMode(UiMode.miuix);
    await tester.pumpAndSettle();
    expect(find.byType(MiuixFloatingTabBar), findsWidgets);
    expect(find.byType(p.NavigationDock), findsNothing);
    await tm.setUiMode(UiMode.prism);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<p.NavigationDock>(find.byType(p.NavigationDock))
          .selectedIndex,
      3,
    );
    expect(find.text('控件'), findsWidgets);
    expect(globals.idToken, 'mock_token');
    expect(tester.takeException(), isNull);
  });
}
