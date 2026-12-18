import 'package:ahu_aio/miuix/miuix_kit.dart' show MiuixCard;
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahu_aio/theme_manager.dart';
import 'package:prism_ui/prism_ui.dart' as p;

import 'support/campus_test_host.dart';

import 'package:ahu_aio/theme_settings_screen.dart';

/// 主题设置页的布局回归测试。
///
/// 设计稿里两种风格的布局是**相反**的，这点很容易在重构时又搞混：
/// - Miuix：所有行装在**同一张卡片**里，行内**没有**前置图标；
/// - MD3：按外观、交互与显示分组，行内**有**前置图标。
///
/// 另外界面的缩放是卡内**内联滑块**，不再走弹窗。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pump(WidgetTester tester, UiMode mode) async {
    // 主题设置页有 7 行，默认 800x600 的测试视口装不下最后一行的滑块，
    // 会让针对滑块的拖拽落在视口之外。
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await ThemeManager().setUiMode(mode);
    await tester.pumpWidget(host(const ThemeSettingsScreen()));
    await tester.pumpAndSettle();
  }

  tearDown(() async {
    await ThemeManager().setUiMode(UiMode.miuix);
  });

  testWidgets('Miuix：单张卡片装下所有行，且行内没有前置图标', (tester) async {
    await pump(tester, UiMode.miuix);

    // 只有一张卡片。
    expect(find.byType(MiuixCard), findsOneWidget);
    expect(find.byType(Card), findsNothing);

    // 行内不带图标：页头有一个返回箭头，其余 Icon 只应来自滑块/开关。
    expect(
      find.byIcon(Icons.blur_on_outlined),
      findsNothing,
      reason: 'Miuix 的行内不显示前置图标',
    );
    expect(find.byIcon(Icons.dark_mode_outlined), findsNothing);

    // 六行都在（主题 / 界面风格 / 模糊 / 悬浮底栏 / 液态玻璃 / 预测性返回 / 缩放）
    for (final String title in <String>[
      '主题',
      '界面风格',
      '模糊',
      '悬浮底栏',
      '液态玻璃',
      '预测性返回手势',
      '界面缩放',
    ]) {
      expect(find.text(title), findsOneWidget, reason: '缺少「$title」行');
    }
  });

  testWidgets('Prism 使用原生卡片，界面列表只有两种主题', (tester) async {
    await pump(tester, UiMode.prism);
    expect(find.byType(p.Card), findsNWidgets(2));
    await tester.tap(find.text('界面风格').first);
    await tester.pumpAndSettle();
    expect(find.text('Prism UI'), findsWidgets);
    expect(find.text('Miuix'), findsOneWidget);
    expect(find.text('Material 3'), findsNothing);
  });

  testWidgets('界面缩放是卡内内联滑块，不是弹窗', (tester) async {
    for (final UiMode mode in <UiMode>[UiMode.miuix, UiMode.prism]) {
      await pump(tester, mode);
      expect(
        find.byType(mode == UiMode.miuix ? mx.MiuixSlider : p.Slider),
        findsOneWidget,
        reason: '$mode 下界面缩放应有内联滑块',
      );
      // 不应弹出对话框。
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('确定'), findsNothing);
    }
  });

  testWidgets('Prism 滑块拖动立即改变缩放', (tester) async {
    await ThemeManager().setUiScale(1);
    addTearDown(() => ThemeManager().setUiScale(1));
    await pump(tester, UiMode.prism);
    await tester.drag(find.byType(p.Slider), const Offset(65, 0));
    await tester.pumpAndSettle();
    expect(ThemeManager().uiScale, greaterThan(1));
  });

  testWidgets('Miuix 关闭态不是禁用态，且还能切换', (tester) async {
    await ThemeManager().setPredictiveBack(false);
    addTearDown(() => ThemeManager().setPredictiveBack(false));
    await pump(tester, UiMode.miuix);
    final row = find.widgetWithText(mx.MiuixSwitchPreference, '预测性返回手势');
    final off = tester.widget<mx.MiuixSwitchPreference>(row);
    expect(off.enabled, isTrue);
    expect(off.value, isFalse);
    final colors = off.switchColors!;
    expect(colors.uncheckedThumbColor.a, 1.0);
    expect(
      colors.uncheckedTrackColor,
      isNot(colors.disabledUncheckedTrackColor),
    );
    final a = colors.uncheckedThumbColor.computeLuminance();
    final b = colors.uncheckedTrackColor.computeLuminance();
    expect(
      (a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05)),
      greaterThanOrEqualTo(3),
    );
    await tester.tap(
      find.descendant(of: row, matching: find.byType(mx.MiuixSwitch)),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<mx.MiuixSwitchPreference>(row).value, isTrue);
  });

  testWidgets('缩放滑块直接改主题管理器，无需确认', (tester) async {
    await pump(tester, UiMode.miuix);
    final double before = ThemeManager().uiScale;
    addTearDown(() => ThemeManager().setUiScale(1.0));

    await tester.drag(find.byType(mx.MiuixSlider), const Offset(60, 0));
    await tester.pumpAndSettle();

    expect(ThemeManager().uiScale, greaterThan(before), reason: '拖动滑块应即时生效');
  });

  testWidgets('Miuix 取值行带箭头，Prism 使用自身控件', (tester) async {
    await pump(tester, UiMode.miuix);
    expect(
      find.byIcon(Icons.unfold_more),
      findsWidgets,
      reason: 'Miuix 的取值选择器用上下双箭头',
    );

    await pump(tester, UiMode.prism);
    expect(
      find.byIcon(Icons.unfold_more),
      findsNothing,
      reason: 'Prism 不使用 Miuix 的双箭头',
    );
  });
}
