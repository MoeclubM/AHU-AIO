import 'package:flutter/material.dart';

import '../../globals.dart' as globals;
import '../api/sendrequest.dart';

/// 微教务的失效不能强制整个应用登出，也不能切走当前的一卡通页面。
class MainPageService {
  static Future<void> checkTokenAndNavigate(BuildContext context) async {
    if (globals.idToken?.isNotEmpty == true) return;
    await restoreMicroLogin();
  }
}
