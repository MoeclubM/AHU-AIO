import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../globals.dart' as globals;

import '../../auth/cas_auth_cache.dart';
import '../../auth/session_recovery.dart';
import '../finance_balance_sync.dart';
import '../api/synjones_client.dart';
import '../../auth/unified_login_page.dart';
import '../pages/finance_cards_page.dart';
import '../../adaptive_ui.dart';
import '../../design/prism_dashboard.dart';
import '../../miuix/adaptive_top_app_bar.dart';

/// 一卡通首页 — 原生展示余额、一码通入口、电子卡与更多功能。
class FinanceHomePage extends StatefulWidget {
  final bool embed;
  const FinanceHomePage({super.key, this.embed = false});

  @override
  State<FinanceHomePage> createState() => _FinanceHomePageState();
}

class _FinanceHomePageState extends State<FinanceHomePage>
    with AutomaticKeepAliveClientMixin {
  final _client = SynjonesClient();
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _userInfo;
  List<dynamic> _cards = [];
  List<dynamic> _payments = [];
  Map<String, dynamic>? _paymentInfo;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    financeBalanceRefreshRevision.addListener(_onBalanceRefreshed);
    _loadData();
  }

  @override
  void dispose() {
    financeBalanceRefreshRevision.removeListener(_onBalanceRefreshed);
    super.dispose();
  }

  void _onBalanceRefreshed() {
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _client.init();
      final results = await Future.wait([
        _client.fetchUserInfo(),
        _client.getCampusCards(),
        _client.getPaymentInfo(),
      ]);

      if (!mounted) return;
      _userInfo = results[0]['data'] as Map<String, dynamic>?;
      _cards = (results[1]['data']?['card'] as List?) ?? [];
      _payments = (results[2]['data'] as List?) ?? [];
      _paymentInfo = _payments.isNotEmpty
          ? Map<String, dynamic>.from(_payments.first as Map)
          : null;

      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is SessionExpired ? e.toString() : '一卡通数据加载失败，请检查网络后重试';
        _isLoading = false;
      });
    }
  }

  void _logout({bool confirm = false}) async {
    if (confirm) {
      final ok = await showAdaptiveConfirmDialog(
        context: context,
        title: '退出登录',
        content: const Text('将退出微教务、安大教务和一卡通，并停止自动登录。确定退出吗？'),
        confirmText: '退出登录',
        isDanger: true,
      );
      if (ok != true) return;
    }
    await SessionRecovery.pauseAll();
    await _client.logout();
    await CasAuthCache.clear();
    globals.jwLoggedIn = false;
    globals.idToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('idToken');
    globals.onLoginStateChanged?.call();
    if (!mounted) return;
    if (globals.onLoginStateChanged == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const UnifiedLoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final prism = isPrismUi();
    return Scaffold(
      appBar: widget.embed
          ? null
          : AdaptiveTopAppBar(
              title: const Text('一卡通系统'),
              actions: [
                AdaptiveIconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _loadData,
                ),
                AdaptiveIconButton(
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => _logout(confirm: true),
                  tooltip: '退出登录',
                ),
              ],
            ),
      body: _isLoading
          ? const Center(child: CampusProgress())
          : _error != null
          ? _buildError()
          : CampusRefresh(
              onRefresh: _loadData,
              child: prism
                  ? PrismPageFrame(child: _buildDashboard(context))
                  : ListView(
                      padding: adaptivePagePadding(
                        context,
                        horizontal: 16,
                        top: 16,
                      ),
                      children: [
                        _buildUserCard(),
                        const SizedBox(height: 16),
                        _buildBalanceCard(),
                        const SizedBox(height: 16),
                        _buildCardsPreview(),
                      ],
                    ),
            ),
    );
  }

  Widget _buildDashboard(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: CampusPrismLayout.padding(context),
      children: [
        const PrismOverviewCard(
          label: '校园服务',
          title: '一卡通',
          description: '查余额、看卡片，也可切换到一码通或充值缴费。',
          icon: Icons.credit_card_outlined,
        ),
        const SizedBox(height: CampusPrismLayout.gap),
        PrismDashboardPair(
          first: _buildBalanceCard(),
          second: _buildUserCard(),
        ),
        const SizedBox(height: CampusPrismLayout.gap),
        _buildCardsPreview(),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(_error!, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 16),
          AdaptivePrimaryButton(
            minimumSize: const Size(120, 40),
            onPressed: _loadData,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = _userInfo?['name']?.toString() ?? '-';
    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CampusAvatar(
              radius: 28,
              backgroundColor: colors.primaryContainer,
              backgroundImage: _userInfo?['avatar'] != null
                  ? NetworkImage(_userInfo!['avatar'])
                  : null,
              child: _userInfo?['avatar'] == null
                  ? Text(
                      name.isNotEmpty ? name[0] : '?',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: colors.onPrimaryContainer,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '学号: ${_userInfo?['account']?.toString() ?? '-'}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceCard() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    var balanceFen = 0;
    var accountLabel = '';
    if (_paymentInfo != null) {
      balanceFen = (_paymentInfo!['elec_accamt'] as num?)?.toInt() ?? 0;
      accountLabel = _paymentInfo!['name']?.toString() ?? '电子账户';
    } else if (_cards.isNotEmpty) {
      balanceFen = (_cards[0]['elec_accamt'] as num?)?.toInt() ?? 0;
      accountLabel = _cards[0]['cardname']?.toString() ?? '校园卡';
    }
    final balanceYuan = (balanceFen / 100).toStringAsFixed(2);

    return AdaptiveCard(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              accountLabel,
              style: theme.textTheme.titleSmall?.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '¥$balanceYuan',
                maxLines: 1,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: colors.onSecondaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '当前余额',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardsPreview() {
    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '电子卡',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                AdaptiveTextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FinanceCardsPage(initialCards: _cards),
                      ),
                    );
                  },
                  child: const Text('全部'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_cards.isEmpty)
              Text(
                '暂无校园卡',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else
              ..._cards.take(2).map((card) {
                final balance =
                    ((card['elec_accamt'] as num?)?.toInt() ?? 0) / 100;
                return CampusRow(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.credit_card),
                  title: Text(
                    card['name']?.toString() ??
                        card['cardname']?.toString() ??
                        '校园卡',
                  ),
                  subtitle: Text(card['account']?.toString() ?? '-'),
                  trailing: Text('¥${balance.toStringAsFixed(2)}'),
                );
              }),
          ],
        ),
      ),
    );
  }
}
