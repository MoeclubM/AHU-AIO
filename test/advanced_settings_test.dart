import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ahu_aio/auth/auth_manager.dart';
import 'package:ahu_aio/advanced_settings_screen.dart';
import 'package:ahu_aio/app_settings_screen.dart';

import 'support/campus_test_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthManager unit tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('default behavior is unified', () {
      final manager = AuthManager();
      expect(manager.behavior, AuthBehavior.unified);
      expect(manager.isUnified, isTrue);
      expect(manager.isIndependent, isFalse);
    });

    test('setBehavior updates and persists to SharedPreferences', () async {
      final manager = AuthManager();
      await manager.setBehavior(AuthBehavior.independent);

      expect(manager.behavior, AuthBehavior.independent);
      expect(manager.isIndependent, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('auth_behavior'), 'independent');

      // Switch back
      await manager.setBehavior(AuthBehavior.unified);
      expect(manager.behavior, AuthBehavior.unified);
      expect(prefs.getString('auth_behavior'), 'unified');
    });

    test('loadConfig restores saved preference', () async {
      SharedPreferences.setMockInitialValues({'auth_behavior': 'independent'});
      final manager = AuthManager();
      await manager.loadConfig();

      expect(manager.behavior, AuthBehavior.independent);

      // Clean up
      await manager.setBehavior(AuthBehavior.unified);
    });

    test(
      'platform passwords fallback to unified password in unified mode',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('password', 'unifiedPass123');
        await prefs.setString('jwapp_password', 'jwappPass456');

        final manager = AuthManager();
        await manager.setBehavior(AuthBehavior.unified);

        // In unified mode, all should return unified password
        expect(await manager.getJwappPassword(), 'unifiedPass123');
        expect(await manager.getJwPassword(), 'unifiedPass123');
        expect(await manager.getFinancePassword(), 'unifiedPass123');

        // In independent mode, platform specific password should be preferred
        await manager.setBehavior(AuthBehavior.independent);
        expect(await manager.getJwappPassword(), 'jwappPass456');
        expect(
          await manager.getJwPassword(),
          'unifiedPass123',
          reason: 'falls back if not set',
        );

        await manager.savePlatformPassword('jw', 'jwPass789');
        expect(await manager.getJwPassword(), 'jwPass789');

        // Clean up
        await manager.setBehavior(AuthBehavior.unified);
      },
    );

    test('clearAllPasswords removes all saved passwords', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('password', 'unifiedPass123');
      await prefs.setString('jwapp_password', 'jwappPass456');
      await prefs.setString('jw_password', 'jwPass789');
      await prefs.setString('finance_password', 'finPass000');

      final manager = AuthManager();
      await manager.clearAllPasswords();

      expect(prefs.containsKey('password'), isFalse);
      expect(prefs.containsKey('jwapp_password'), isFalse);
      expect(prefs.containsKey('jw_password'), isFalse);
      expect(prefs.containsKey('finance_password'), isFalse);
    });

    test('更换学号不复用另一账号的已存密码', () async {
      SharedPreferences.setMockInitialValues({
        'username': 'first',
        'password': 'fixture',
        'savePassword': true,
        'finance_password': 'fixture-card',
      });
      final result = await AuthManager().loginAllPlatforms(
        usernameOverride: 'second',
      );
      expect(result.allSuccess, isFalse);
      expect(result.finance.message, AuthManager.differentAccount);
      expect(
        (await SharedPreferences.getInstance()).getString('username'),
        'first',
      );
    });

    test('loginAllPlatforms returns failure when username is empty', () async {
      final manager = AuthManager();
      final result = await manager.loginAllPlatforms();
      expect(result.allSuccess, isFalse);
      expect(result.jwapp.message, contains('未配置认证学号/账号'));
      expect(result.jw.message, contains('未配置认证学号/账号'));
      expect(result.finance.message, contains('未配置认证学号/账号'));
    });

    test(
      'loginAllPlatforms reports missing password when credentials incomplete',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('username', 'E02114001');

        final manager = AuthManager();
        await manager.setBehavior(AuthBehavior.unified);
        final result = await manager.loginAllPlatforms();
        expect(result.allSuccess, isFalse);
        expect(result.jwapp.message, '未配置密码');
        expect(result.jw.message, '未配置密码');
        expect(result.finance.message, '未配置密码');
      },
    );
  });

  group('AdvancedSettingsScreen widget tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets(
      'displays 密码认证行为 and switches between options via bottom sheet',
      (tester) async {
        final manager = AuthManager();
        await manager.setBehavior(AuthBehavior.unified);

        await tester.pumpWidget(host(const AdvancedSettingsScreen()));
        await tester.pump();

        // Check title and item
        expect(find.text('高级'), findsOneWidget);
        expect(find.text('密码认证行为'), findsOneWidget);
        expect(find.text('统一密码认证'), findsWidgets);

        // In unified mode, shows info card
        expect(find.textContaining('当前为统一密码认证模式'), findsOneWidget);
        expect(find.text('微教务平台'), findsNothing);

        // Tap 密码认证行为 to open bottom sheet
        await tester.tap(find.text('密码认证行为'));
        await tester.pumpAndSettle();

        // Check options in modal bottom sheet
        expect(find.text('统一密码认证'), findsWidgets);
        expect(find.text('独立密码认证'), findsOneWidget);
        expect(find.text('各业务平台使用各自独立的账号密码分别认证与维护'), findsOneWidget);

        // Tap 独立密码认证
        await tester.tap(find.text('独立密码认证'));
        await tester.pumpAndSettle();

        // Verify AuthManager updated and persisted
        expect(manager.behavior, AuthBehavior.independent);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('auth_behavior'), 'independent');

        // Verify UI updated to independent mode with 3 platform boxes and verification buttons
        expect(find.text('独立密码认证'), findsWidgets);
        expect(find.text('独立密码配置'), findsOneWidget);
        expect(find.text('认证学号/账号'), findsOneWidget);
        expect(find.text('微教务平台'), findsOneWidget);
        expect(find.text('安大教务系统 (CAS)'), findsOneWidget);
        expect(find.text('一卡通系统 (CAS)'), findsOneWidget);
        expect(find.text('验证'), findsNWidgets(3));

        // Verify all platforms login triggered
        expect(find.textContaining('全平台登录'), findsOneWidget);

        // Clean up
        await manager.setBehavior(AuthBehavior.unified);
      },
    );

    testWidgets(
      'shows warning when tapping 验证 with empty fields in independent mode',
      (tester) async {
        final manager = AuthManager();
        await manager.setBehavior(AuthBehavior.independent);

        await tester.pumpWidget(host(const AdvancedSettingsScreen()));
        await tester.pump();

        // Tap first 验证 button with empty username
        await tester.tap(find.text('验证').first);
        await tester.pump();

        // Shows SnackBar for empty username
        expect(find.text('请先输入认证学号/账号'), findsOneWidget);

        // Clean up
        await manager.setBehavior(AuthBehavior.unified);
      },
    );

    testWidgets(
      'populates username with saved username, but does NOT fill internal jwStudentNo',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'auth_behavior': 'independent',
          'jwStudentNo': '28475', // Internal DB id from grade sheet
        });

        final manager = AuthManager();
        await manager.setBehavior(AuthBehavior.independent);

        await tester.pumpWidget(host(AdvancedSettingsScreen(key: UniqueKey())));
        await tester.pumpAndSettle();

        // Should NOT contain the internal studentId '28475'
        expect(find.text('28475'), findsNothing);

        // Now test with actual username
        SharedPreferences.setMockInitialValues({
          'auth_behavior': 'independent',
          'username': 'E02114001',
          'jwStudentNo': '28475',
        });

        await tester.pumpWidget(host(AdvancedSettingsScreen(key: UniqueKey())));
        await tester.pumpAndSettle();

        expect(find.text('E02114001'), findsOneWidget);

        // Clean up
        await manager.setBehavior(AuthBehavior.unified);
      },
    );
  });

  group('AppSettingsScreen tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('displays 高级 card and navigates to AdvancedSettingsScreen', (
      tester,
    ) async {
      final manager = AuthManager();
      await manager.setBehavior(AuthBehavior.unified);

      await tester.pumpWidget(host(AppSettingsScreen(onSwitchTab: (_) {})));
      await tester.pump();

      // Check for 高级 card entry and new update section
      expect(find.text('高级'), findsAtLeastNWidgets(1));
      expect(find.text('检查更新'), findsOneWidget);

      // Tap 高级 entry to navigate
      await tester.tap(find.text('高级').last);
      await tester.pumpAndSettle();

      // Verify AdvancedSettingsScreen is pushed
      expect(find.byType(AdvancedSettingsScreen), findsOneWidget);
      expect(find.text('密码认证行为'), findsOneWidget);
    });

    testWidgets('global logout confirms before removing all saved passwords', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'auth_behavior': 'independent',
        'username': 'E02114001',
        'password': 'unifiedPass123',
        'jwapp_password': 'jwappPass456',
        'jw_password': 'jwPass789',
        'finance_password': 'finPass000',
        'savePassword': true,
        'idToken': 'token123',
        'jwStudentNo': '28475',
      });
      await AuthManager().setBehavior(AuthBehavior.independent);

      await tester.pumpWidget(host(AppSettingsScreen(onSwitchTab: (_) {})));
      await tester.pumpAndSettle();

      final logout = find.text('退出所有账号');
      await tester.scrollUntilVisible(
        logout,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      final prefs = await SharedPreferences.getInstance();
      await tester.tap(logout);
      await tester.pumpAndSettle();
      expect(prefs.getString('password'), 'unifiedPass123');
      expect(prefs.getString('jwapp_password'), 'jwappPass456');
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(prefs.getString('idToken'), 'token123');
      expect(prefs.getString('finance_password'), 'finPass000');

      await tester.tap(logout);
      await tester.pumpAndSettle();
      await tester.tap(find.text('退出登录'));
      await tester.pumpAndSettle();
      expect(prefs.containsKey('password'), isFalse);
      expect(prefs.containsKey('jwapp_password'), isFalse);
      expect(prefs.containsKey('jw_password'), isFalse);
      expect(prefs.containsKey('finance_password'), isFalse);
      expect(prefs.containsKey('username'), isFalse);
      expect(prefs.containsKey('idToken'), isFalse);
      expect(prefs.containsKey('jwStudentNo'), isFalse);
      expect(prefs.getBool('savePassword'), isFalse);
      expect(AuthManager().isUnified, isTrue);
      expect(prefs.getString('auth_behavior'), 'unified');
    });
  });
}
