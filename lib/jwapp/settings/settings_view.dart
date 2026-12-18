import '../../design/campus_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../adaptive_ui.dart';
import '../../auth/unified_login_page.dart';
import '../../globals.dart' as globals;
import '../../miuix/adaptive_top_app_bar.dart';
import '../../theme_manager.dart';
import '../api/getuserinfo_extended.dart';
import '../api/unauthorized_exception.dart';
import '../../auth/session_recovery.dart';
import '../api/sendrequest.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ThemeManager _themeManager = ThemeManager();

  @override
  void initState() {
    super.initState();
    // 监听主题管理器的变化
    _themeManager.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    // 移除监听器
    _themeManager.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _setColorMode(ColorMode mode) async {
    await _themeManager.setColorMode(mode);
  }

  ColorMode get _currentColorMode => _themeManager.colorMode;

  Future<Map<String, dynamic>?> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    var token = prefs.getString('idToken');
    if (token == null || token.isEmpty) {
      if (!await restoreMicroLogin()) throw UnauthorizedException();
      token = globals.idToken;
    }
    if (token == null) throw UnauthorizedException();
    try {
      return await UserInfoExtendedApi.getUserInfo(token);
    } catch (e) {
      if (e.toString().contains('Unauthorized')) throw UnauthorizedException();
      rethrow;
    }
  }

  Future<void> _logout(BuildContext context) async {
    await SessionRecovery.micro.pause();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('idToken');
    globals.idToken = null;
    globals.onLoginStateChanged?.call();

    if (!context.mounted) return;

    if (globals.onLoginStateChanged == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const UnifiedLoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return CampusScaffold(
      appBar: AdaptiveTopAppBar(title: const Text('设置')),
      body: FutureBuilder(
        future: _loadUserInfo(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CampusProgress(),
                  SizedBox(height: 16),
                  Text('加载用户信息中...'),
                ],
              ),
            );
          }

          if (snapshot.hasError || snapshot.data == null) {
            final isAuthError = snapshot.error is UnauthorizedException;
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isAuthError ? Icons.lock_outline : Icons.error_outline,
                    size: 48,
                  ),
                  const SizedBox(height: 16),
                  Text(isAuthError ? '微教务登录已过期，请检查保存的密码' : '无法获取用户信息'),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildUserInfo(snapshot.data!),
                const SizedBox(height: 16),
                _buildThemeModeSelector(context),
                const SizedBox(height: 16),
                _buildLogoutButton(context),
                const SizedBox(height: 16),
                _buildAppInfo(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildThemeModeSelector(BuildContext context) {
    const choices = [
      AdaptiveChoice(value: ColorMode.system, label: '跟随系统'),
      AdaptiveChoice(value: ColorMode.light, label: '浅色模式'),
      AdaptiveChoice(value: ColorMode.dark, label: '深色模式'),
      AdaptiveChoice(value: ColorMode.amoled, label: 'AMOLED 纯黑'),
      AdaptiveChoice(value: ColorMode.monet, label: '动态壁纸取色'),
    ];
    return AdaptiveSettingsGroup(
      children: [
        AdaptiveSettingsTile(
          title: '主题模式',
          summary: choices
              .firstWhere((item) => item.value == _currentColorMode)
              .label,
          onTap: () async {
            final mode = await showAdaptiveChoiceDialog<ColorMode>(
              context: context,
              title: '主题模式',
              current: _currentColorMode,
              options: choices,
            );
            if (mounted && mode != null) _setColorMode(mode);
          },
        ),
      ],
    );
  }

  Widget _buildUserInfo(Map<String, dynamic> userInfo) {
    final theme = Theme.of(context);

    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('个人信息', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            CampusRow(
              title: const Text('姓名'),
              subtitle: Text(userInfo['user']['nameZh'] ?? '未知'),
              contentPadding: EdgeInsets.zero,
            ),
            CampusRow(
              title: const Text('学号'),
              subtitle: Text(userInfo['account'] ?? '未知'),
              contentPadding: EdgeInsets.zero,
            ),
            CampusRow(
              title: const Text('性别'),
              subtitle: Text(userInfo['gender']['nameZh'] ?? '未知'),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AdaptiveLogoutButton(onPressed: () => _showLogoutDialog(context)),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showAdaptiveAppDialog(
      context: context,
      builder: (BuildContext context) {
        return AdaptiveAlertDialog(
          title: const Text('退出登录'),
          content: const Text('您确定要退出登录吗？'),
          actions: [
            AdaptiveTextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            AdaptiveDangerButton(
              minimumSize: const Size(100, 38),
              onPressed: () {
                Navigator.of(context).pop();
                _logout(context);
              },
              child: const Text('退出登录'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAppInfo() {
    final theme = Theme.of(context);

    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('关于应用', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _buildInfoItem('应用名称', 'AHU-AIO'),
            const SizedBox(height: 8),
            _buildInfoItem('版本', '1.0.0'),
            const SizedBox(height: 8),
            _buildInfoItem('开发者', 'MoeCaa'),
            const SizedBox(height: 8),
            _buildInfoItem('许可证', 'MIT License'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
