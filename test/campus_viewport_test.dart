import 'package:ahu_aio/design/campus_status_panel.dart';
import 'package:ahu_aio/design/campus_scaffold.dart';
import 'package:ahu_aio/design/adaptive_controls.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/campus_test_host.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final mode in UiMode.values) {
    testWidgets('$mode constrained page, wide data, full-window content', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1600, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await ThemeManager().setUiMode(mode);
      const sizeKey = Key('panel');
      for (final (wide, edge, expected) in [
        (false, false, 1040.0),
        (true, false, 1480.0),
        (false, true, 1600.0),
      ]) {
        await tester.pumpWidget(
          host(
            CampusScaffold(
              wide: wide,
              edgeToEdge: edge,
              body: const SizedBox(
                key: sizeKey,
                width: double.infinity,
                height: 20,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byKey(sizeKey)).width, expected);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('$mode recovery action remains reachable in landscape', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(510, 320)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await ThemeManager().setUiMode(mode);
      var count = 0;
      await tester.pumpWidget(
        host(
          CampusScaffold(
            body: CampusStatusPanel(
              title: '无法载入',
              detail: List.filled(18, '网络错误').join(' '),
              onRetry: () => count++,
              isError: true,
            ),
          ),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('重试'));
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      expect(count, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$mode narrow form keeps its validation message visible', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 570)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await ThemeManager().setUiMode(mode);
      await tester.pumpWidget(
        host(
          const CampusScaffold(
            body: SingleChildScrollView(
              child: CampusInput(
                decoration: InputDecoration(
                  labelText: '学号',
                  errorText: '请检查输入',
                ),
              ),
            ),
          ),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('请检查输入'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'fixture');
      await tester.pumpAndSettle();
      expect(find.text('fixture'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
