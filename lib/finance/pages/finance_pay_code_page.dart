import '../../design/campus_scaffold.dart';
import '../../design/campus_status_panel.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../finance_balance_sync.dart';
import '../api/synjones_client.dart';
import '../api/synjones_offline_code.dart';
import '../../adaptive_ui.dart';
import '../../adaptive_dropdown.dart';
import '../../miuix/adaptive_top_app_bar.dart';

class FinancePayCodePage extends StatefulWidget {
  final bool embed;
  const FinancePayCodePage({super.key, this.embed = false});

  @override
  State<FinancePayCodePage> createState() => _FinancePayCodePageState();
}

class _FinancePayCodePageState extends State<FinancePayCodePage>
    with AutomaticKeepAliveClientMixin {
  final _client = SynjonesClient();

  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  String? _oneCode;
  String? _barcode;
  int? _expires;
  DateTime? _generatedAt;
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _payment;
  List<Map<String, dynamic>> _payments = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _client.init();
      final userResp = await _client.fetchUserInfo();
      final paymentResp = await _client.getPaymentInfo();
      _user = userResp['data'] as Map<String, dynamic>?;
      _payments = ((paymentResp['data'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (_payments.isEmpty) {
        throw StateError('当前账号没有可用付款方式');
      }
      _payment = _payments.firstWhere(
        (payment) => payment['status'] == 1 || payment['status'] == '1',
        orElse: () => _payments.first,
      );
      final code = await _fetchOneCode(_payment!);
      if (!mounted) return;
      setState(() {
        _oneCode = code.code;
        _barcode = code.barcode;
        _expires = code.expires;
        _generatedAt = DateTime.now();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<_OneCodeData> _fetchOneCode(Map<String, dynamic> payment) async {
    if (payment['voucherStatus'] != 1 && payment['voucherStatus'] != '1') {
      throw StateError('当前付款方式未开通离线一码通参数，无法生成真实一码通二维码');
    }
    final barcodeResp = await _client.generateBarcode(
      account: payment['account'].toString(),
      payacc: payment['payacc'].toString(),
      paytype: payment['paytype'].toString(),
    );
    final barcodeData = barcodeResp['data'] as Map?;
    final barcodes = (barcodeData?['barcode'] as List?) ?? [];
    if (barcodes.isEmpty) {
      throw StateError(barcodeResp['msg']?.toString() ?? '一码通接口未返回码值');
    }
    final barcode = barcodes.first.toString();
    final frontInfo = await _client.getFrontInfo();
    final frontConfig = _frontConfig(frontInfo);
    final privateKey = frontConfig['privateKey']?.toString();
    if (privateKey == null || privateKey.isEmpty) {
      throw StateError('一卡通前端配置缺少离线码私钥');
    }
    final offlineParams = await _client.getOfflinePayParams(
      payacc: payment['payacc'].toString(),
      paytype: payment['paytype'].toString(),
      voucher: payment['voucher'].toString(),
    );
    final offlineData = offlineParams['data'] as Map?;
    if (offlineData == null) {
      throw StateError(offlineParams['msg']?.toString() ?? '离线一码通参数为空');
    }
    final code = SynjonesOfflineCode.build(
      barcode: barcode,
      payment: payment,
      offlineParams: Map<String, dynamic>.from(offlineData),
      privateKey: privateKey,
    );
    if (!RegExp(r'^\d{20}SP[A-Za-z0-9+/]+=*$').hasMatch(code)) {
      throw StateError('生成的一码通内容格式异常');
    }
    return _OneCodeData(
      code: code,
      barcode: barcode,
      expires: (barcodeData?['expires'] as num?)?.toInt(),
    );
  }

  Future<void> _refreshCode() async {
    final selectedPayment = _payment;
    if (selectedPayment == null) {
      await _load();
      return;
    }
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      final paymentResp = await _client.getPaymentInfo();
      final payments = ((paymentResp['data'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (payments.isEmpty) {
        throw StateError('当前账号没有可用付款方式');
      }
      notifyFinanceBalanceRefreshed();
      Map<String, dynamic>? payment;
      for (final item in payments) {
        if (_samePayment(item, selectedPayment)) {
          payment = item;
          break;
        }
      }
      if (payment == null) {
        throw StateError('当前付款方式已变化，请重新选择付款方式');
      }
      final code = await _fetchOneCode(payment);
      if (!mounted) return;
      setState(() {
        _payments = payments;
        _payment = payment;
        _oneCode = code.code;
        _barcode = code.barcode;
        _expires = code.expires;
        _generatedAt = DateTime.now();
        _refreshing = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _refreshing = false;
      });
    }
  }

  bool _samePayment(Map<String, dynamic> a, Map<String, dynamic> b) {
    final aId = a['id']?.toString();
    final bId = b['id']?.toString();
    if (aId != null && bId != null) return aId == bId;
    return a['payacc']?.toString() == b['payacc']?.toString() &&
        a['paytype']?.toString() == b['paytype']?.toString();
  }

  Map<String, dynamic> _frontConfig(Map<String, dynamic> resp) {
    final raw = resp['data']?['getFrontConfig'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }
    throw StateError('一卡通前端配置为空');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CampusScaffold(
      appBar: widget.embed ? null : AdaptiveTopAppBar(title: const Text('一码通')),
      body: FinancePayCodeFrame(
        loading: _loading,
        code: _oneCode,
        error: _error,
        onRetry: _load,
        ready: (context) => CampusRefresh(
              onRefresh: _refreshCode,
              child: ListView(
                padding: adaptivePagePadding(context, horizontal: 16, top: 12),
                children: [
                  _buildOneCodeCard(),
                  if (_payments.length > 1) ...[
                    const SizedBox(height: 16),
                    _buildPaymentCard(),
                  ],
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildPaymentCard() {
    final selectedIndex = _payments.indexWhere(
      (payment) => payment['id'] == _payment?['id'],
    );
    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AdaptiveDropdownFormField<int>(
          value: selectedIndex < 0 ? 0 : selectedIndex,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: '付款方式',
          ),
          items: <AdaptiveDropdownItem<int>>[
            for (var i = 0; i < _payments.length; i++)
              AdaptiveDropdownItem<int>(
                value: i,
                label: _paymentTitle(_payments[i]),
              ),
          ],
          onChanged: _refreshing
              ? null
              : (value) async {
                  _payment = _payments[value!];
                  await _refreshCode();
                },
        ),
      ),
    );
  }

  Widget _buildOneCodeCard() {
    final colorScheme = Theme.of(context).colorScheme;
    final user = _user ?? {};
    final payment = _payment ?? {};
    final name = _maskedName(user['name']?.toString());
    final account =
        user['sno']?.toString() ?? user['account']?.toString() ?? '';
    final avatar = user['avatar']?.toString();
    final headImage = _headImage(avatar);
    final bool miuix = isMiuixUi();
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.primary,
        borderRadius: BorderRadius.circular(28),
        boxShadow: miuix
            ? null
            : [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 14),
                ),
              ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              CampusAvatar(
                radius: 28,
                backgroundColor: colorScheme.surface,
                child: CampusAvatar(
                  radius: 24,
                  backgroundImage: headImage,
                  child: headImage == null
                      ? Icon(Icons.person, color: colorScheme.primary)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: colorScheme.onPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (account.isNotEmpty)
                      Text(
                        account,
                        style: TextStyle(
                          color: colorScheme.onPrimary.withValues(alpha: 0.78),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  _refreshing ? '刷新中' : '付款码',
                  style: TextStyle(
                    color: colorScheme.onPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                FinanceQrDisplay(code: _oneCode),
                if (_oneCode != null && _error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '没能刷新付款码，请重试。上次生成的码可能已过期。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colorScheme.error, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  _timeText(),
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                _buildBalancePanel(payment),
                if (_barcode != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '在线码：$_barcode',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AdaptivePrimaryButton(
                        minimumSize: const Size(120, 40),
                        onPressed: _refreshing ? null : _refreshCode,
                        icon: const Icon(Icons.refresh),
                        child: Text(_refreshing ? '刷新中' : '刷新码和余额'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    AdaptiveIconButton(
                      onPressed: _oneCode == null
                          ? null
                          : () async {
                              await Clipboard.setData(
                                ClipboardData(text: _oneCode!),
                              );
                              if (!mounted) return;
                              campusNotice(context, '一码通内容已复制');
                            },
                      icon: const Icon(Icons.copy),
                      tooltip: '复制二维码内容',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalancePanel(Map<String, dynamic> payment) {
    final colorScheme = Theme.of(context).colorScheme;
    final title = _paymentTitle(payment);
    final balance =
        payment['elec_accamt'] ??
        payment['accinfo_balance'] ??
        payment['balance'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? '当前付款账户' : title,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '￥${_money(balance)}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider? _headImage(String? value) {
    if (value == null || value.isEmpty) return null;
    return NetworkImage(value);
  }

  String _paymentTitle(Map<String, dynamic> payment) {
    final name = payment['name']?.toString();
    final code = payment['code']?.toString();
    return [name, code].where((e) => e != null && e.isNotEmpty).join(' · ');
  }

  String _money(dynamic value) {
    if (value is num) return (value / 100).toStringAsFixed(2);
    final parsed = num.tryParse(value?.toString() ?? '');
    return parsed == null ? '-' : (parsed / 100).toStringAsFixed(2);
  }

  String _timeText() {
    final time = _generatedAt;
    if (time == null) return '';
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    final s = time.second.toString().padLeft(2, '0');
    final expires = _expires == null ? '' : '有效期：${_expires}s · ';
    return '$expires生成时间：$h:$m:$s';
  }

  String _maskedName(String? value) {
    if (value == null || value.isEmpty) return '-';
    if (value.length == 2) return '${value.substring(0, 1)} *';
    if (value.length == 3) {
      return '${value.substring(0, 1)} * ${value.substring(2, 3)}';
    }
    return '${value.substring(0, 1)} * * ${value.substring(3)}';
  }
}

class _OneCodeData {
  final String code;
  final String barcode;
  final int? expires;

  const _OneCodeData({
    required this.code,
    required this.barcode,
    required this.expires,
  });
}

/// Separates retry and pending states from the QR canvas and payment summary.
class FinancePayCodeFrame extends StatelessWidget {
  const FinancePayCodeFrame({
    super.key,
    required this.loading,
    required this.code,
    required this.error,
    required this.onRetry,
    required this.ready,
  });

  final bool loading;
  final String? code;
  final String? error;
  final VoidCallback onRetry;
  final WidgetBuilder ready;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CampusProgress());
    if (code == null && error != null) {
      return CampusStatusPanel(
        title: '没能加载一码通',
        detail: '请检查网络，或稍后重试。未生成付款码。',
        isError: true,
        onRetry: onRetry,
      );
    }
    return ready(context);
  }
}

/// Retains an equal-sided QR surface even when the parent is narrower than
/// the usual 260dp presentation. The white quiet zone works in both themes.
class FinanceQrDisplay extends StatelessWidget {
  const FinanceQrDisplay({super.key, required this.code});

  final String? code;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: AspectRatio(
        aspectRatio: 1,
        child: code == null
            ? const Center(child: CampusProgress())
            : DecoratedBox(
                key: const Key('finance-qr-surface'),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: isMiuixUi()
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: QrImageView(
                    data: code!,
                    version: QrVersions.auto,
                    errorCorrectionLevel: QrErrorCorrectLevel.L,
                    backgroundColor: Colors.white,
                    errorStateBuilder: (_, _) =>
                        const Center(child: Text('二维码生成失败，请刷新')),
                  ),
                ),
              ),
      ),
    ),
  );
}
