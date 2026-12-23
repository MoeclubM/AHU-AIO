import 'design/campus_scaffold.dart';
import 'auth/session_recovery.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'globals.dart' as globals;
import 'adaptive_ui.dart';
import 'design/prism_dashboard.dart';
import 'theme_manager.dart';
import 'theme_settings_screen.dart';
import 'widget_settings_screen.dart';
import 'advanced_settings_screen.dart';
import 'auth/auth_manager.dart';
import 'jw/login/jw_login_service.dart';
import 'finance/api/synjones_client.dart';
import 'auth/cas_auth_cache.dart';
import 'miuix/adaptive_top_app_bar.dart';
import 'update/github_update_service.dart';
import 'update/update_dialog.dart';

class AppSettingsScreen extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  const AppSettingsScreen({super.key, required this.onSwitchTab});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  final _themeManager = ThemeManager();
  final _authManager = AuthManager();
  final _synjonesClient = SynjonesClient();
  final _updateService = GitHubUpdateService();

  String _appVersion = '';
  bool _checkingUpdate = false;
  bool _enableAutoUpdateCheck = false;

  @override
  void initState() {
    super.initState();
    _themeManager.addListener(_onThemeChanged);
    _authManager.addListener(_onThemeChanged);
    _loadVersion();
    _loadAutoUpdateSetting();
  }

  Future<void> _loadAutoUpdateSetting() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('enable_auto_update_check') ?? false;
    if (mounted) {
      setState(() => _enableAutoUpdateCheck = enabled);
    }
  }

  Future<void> _toggleAutoUpdateCheck(bool value) async {
    setState(() => _enableAutoUpdateCheck = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('enable_auto_update_check', value);
  }

  Future<void> _loadVersion() async {
    final v = await _updateService.currentVersionString();
    if (mounted) {
      setState(() => _appVersion = v);
    }
  }

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final info = await _updateService.checkForUpdate();
      if (!mounted) return;
      if (info == null) {
        await showUpToDateDialog(context, _appVersion);
        return;
      }
      await showUpdateAvailableDialog(
        context,
        info: info,
        onDismiss: () => _updateService.dismissUpdate(info.tagName),
      );
    } on UpdateException catch (e) {
      if (mounted) {
        await showUpdateErrorDialog(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        await showUpdateErrorDialog(context, '检查更新时出现未知错误');
      }
    } finally {
      if (mounted) {
        setState(() => _checkingUpdate = false);
      }
    }
  }

  @override
  void dispose() {
    _themeManager.removeListener(_onThemeChanged);
    _authManager.removeListener(_onThemeChanged);
    _updateService.dispose();
    super.dispose();
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  void _globalLogout() async {
    final confirmed = await showAdaptiveConfirmDialog(
      context: context,
      title: '退出所有账号',
      content: const Text('将退出微教务、安大教务与一卡通，并清除已保存的登录信息。'),
      confirmText: '退出登录',
      isDanger: true,
    );
    if (confirmed != true || !mounted) return;
    await SessionRecovery.pauseAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('username');
    await prefs.remove('password');
    await prefs.remove('jwapp_password');
    await prefs.remove('jw_password');
    await prefs.remove('finance_password');
    await prefs.setBool('savePassword', false);
    await prefs.remove('idToken');
    await prefs.remove('jwStudentNo');

    await _authManager.clearAllPasswords();
    await _authManager.setBehavior(AuthBehavior.unified);

    globals.username = null;
    globals.idToken = null;
    globals.jwLoggedIn = false;
    globals.jwStudentNo = null;

    await JwLoginService.logout();
    await _synjonesClient.logout();
    await CasAuthCache.clear();

    globals.onLoginStateChanged?.call();
    if (mounted) {
      setState(() {});
    }
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chevron = Icon(Icons.chevron_right, color: scheme.onSurfaceVariant);
    final prism = isPrismUi();
    final appearance = <Widget>[
      const AdaptiveSectionTitle('偏好设置'),
      AdaptiveCard(
        child: Column(
          children: [
            AdaptiveSettingsTile(
              title: '个性化与主题',
              summary:
                  '${_themeManager.currentUiModeName} · ${_themeManager.currentColorModeName}',
              leading: Icon(Icons.palette_outlined, color: scheme.primary),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: _themeManager.colorMode == ColorMode.monet
                          ? scheme.primary
                          : _themeManager.keyColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.outline, width: 1),
                    ),
                  ),
                  const SizedBox(width: 6),
                  chevron,
                ],
              ),
              onTap: () => _open(const ThemeSettingsScreen()),
            ),
            const AdaptiveDivider(),
            AdaptiveSettingsTile(
              title: '控件',
              summary: _themeManager.showAppBarTitle
                  ? '显示页面标题 · 已开启'
                  : '显示页面标题 · 已关闭',
              leading: Icon(Icons.widgets_outlined, color: scheme.primary),
              trailing: chevron,
              onTap: () => _open(const WidgetSettingsScreen()),
            ),
            const AdaptiveDivider(),
            AdaptiveSettingsTile(
              title: '高级',
              summary: '密码认证行为 · ${_authManager.behavior.displayName}',
              leading: Icon(Icons.tune_outlined, color: scheme.primary),
              trailing: chevron,
              onTap: () => _open(const AdvancedSettingsScreen()),
            ),
          ],
        ),
      ),
    ];
    final account = <Widget>[
      const AdaptiveSectionTitle('软件更新'),
      AdaptiveCard(
        child: Column(
          children: [
            AdaptiveSwitchTile(
              title: '启用更新检查',
              summary: '开启后在应用启动时自动检测新版本',
              leading: Icon(
                Icons.notifications_active_outlined,
                color: scheme.primary,
              ),
              value: _enableAutoUpdateCheck,
              onChanged: _toggleAutoUpdateCheck,
            ),
            const AdaptiveDivider(),
            AdaptiveSettingsTile(
              title: '检查更新',
              summary: _appVersion.isEmpty
                  ? '正在读取版本…'
                  : '当前版本 $_appVersion · 来自 GitHub Releases',
              leading: Icon(
                Icons.system_update_outlined,
                color: scheme.primary,
              ),
              trailing: _checkingUpdate
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CampusProgress(strokeWidth: 2),
                    )
                  : chevron,
              onTap: _checkingUpdate ? null : () => _checkUpdate(),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const AdaptiveSectionTitle('账号与登录状态'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: AdaptiveLogoutButton(onPressed: _globalLogout, label: '退出所有账号'),
      ),
    ];
    final content = ListView(
      padding: prism
          ? CampusPrismLayout.padding(context)
          : adaptivePagePadding(
              context,
              top: 8,
              bottom: adaptiveBottomPadding(context, withSubBar: false),
            ),
      children: [
        PrismDashboardPair(
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: appearance,
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: account,
          ),
        ),
      ],
    );
    return CampusScaffold(
      appBar: AdaptiveTopAppBar(title: const Text('系统设置'), centerTitle: !prism),
      body: SafeArea(
        top: false,
        bottom: false,
        left: false,
        right: false,
        child: prism ? PrismPageFrame(child: content) : content,
      ),
    );
  }
}
