import 'package:ahu_aio/design/campus_scaffold.dart';
import 'package:ahu_aio/finance/pages/finance_pay_code_page.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/campus_test_host.dart';

class _NonlinearTestScale extends TextScaler {
  const _NonlinearTestScale();

  @override
  double scale(double fontSize) => fontSize * (fontSize <= 16 ? 2 : 1.55);

  @override
  double get textScaleFactor => 2;
}

void main() {
  for (final mode in UiMode.values) {
    testWidgets(
      '$mode long first-load QR error and retry fit the narrow screen',
      (tester) async {
        tester.view
          ..physicalSize = const Size(320, 490)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        await ThemeManager().setUiMode(mode);
        final verboseError = List.filled(12, '此为测试的超长错误详情').join();
        const syntheticCode = 'LOCAL-UI-TEST-NOT-A-CAMPUS-PAYMENT';
        var calls = 0;
        String? code;
        await tester.pumpWidget(
          host(
            Builder(
              builder: (context) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const CampusTextScaler(
                      _NonlinearTestScale(),
                      1.30,
                    ),
                  ),
                  child: CampusScaffold(
                    body: StatefulBuilder(
                      builder: (context, update) {
                        return FinancePayCodeFrame(
                          loading: false,
                          code: code,
                          error: code == null ? verboseError : null,
                          onRetry: () => update(() {
                            calls++;
                            code = syntheticCode;
                          }),
                          ready: (_) => ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 50),
                            children: [FinanceQrDisplay(code: code)],
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text(verboseError), findsNothing);
        await tester.ensureVisible(find.text('重试'));
        await tester.tap(find.text('重试'));
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(find.text('重试'), findsNothing);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(
          tester.widget<FinanceQrDisplay>(find.byType(FinanceQrDisplay)).code,
          syntheticCode,
        );
        final size = tester.getSize(
          find.byKey(const Key('finance-qr-surface')),
        );
        expect(size.width, size.height);
        expect(size.width, lessThan(260));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
