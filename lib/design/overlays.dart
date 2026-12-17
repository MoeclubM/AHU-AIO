import 'dart:async';

import 'package:flutter/cupertino.dart'
    show CupertinoDatePicker, CupertinoDatePickerMode;
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:prism_ui/prism_ui.dart' as p;

import '../theme_manager.dart';

/// 所有弹层沿用调用方的 Navigator。Miuix 自带独立窗口和入场弹簧，
/// 此处的空路由仅负责系统返回与异步结果，避免重复绘制遮罩。
Future<T?> showCampusSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) {
  switch (ThemeManager().uiMode) {
    case UiMode.prism:
      return p.showSheet<T>(context: context, builder: builder);
    case UiMode.material3:
      return showModalBottomSheet<T>(
        context: context,
        builder: builder,
        useSafeArea: true,
        showDragHandle: true,
        isScrollControlled: isScrollControlled,
      );
    case UiMode.miuix:
      return showGeneralDialog<T>(
        context: context,
        barrierColor: Colors.transparent,
        transitionDuration: Duration.zero,
        pageBuilder: (ctx, _, _) => mx.MiuixWindowBottomSheet(
          show: true,
          insideMargin: Size.zero,
          defaultWindowInsetsPadding: false,
          onDismissRequest: () => Navigator.of(ctx).pop(),
          content: Builder(builder: builder),
        ),
      );
  }
}

Future<DateTime?> showCampusDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  final first = DateUtils.dateOnly(firstDate);
  final last = DateUtils.dateOnly(lastDate);
  var date = DateUtils.dateOnly(initialDate);
  if (date.isBefore(first)) date = first;
  if (date.isAfter(last)) date = last;
  if (ThemeManager().isMaterial3) {
    return showDatePicker(
      context: context,
      initialDate: date,
      firstDate: first,
      lastDate: last,
    );
  }
  return showCampusSheet<DateTime>(
    context: context,
    builder: (ctx) {
      void selected(DateTime value) {
        date = DateUtils.dateOnly(value);
      }

      void submit() => Navigator.of(ctx).pop(date);
      final miuix = ThemeManager().isMiuix;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (miuix)
                mx.MiuixDatePicker(
                  initialDate: date,
                  firstDate: first,
                  lastDate: last,
                  onDateChanged: selected,
                )
              else
                SizedBox(
                  height: 218,
                  child: CupertinoDatePicker(
                    initialDateTime: date,
                    minimumDate: first,
                    maximumDate: last,
                    mode: CupertinoDatePickerMode.date,
                    onDateTimeChanged: selected,
                  ),
                ),
              const SizedBox(height: 12),
              if (miuix)
                mx.MiuixButton(onPressed: submit, child: const Text('确定'))
              else
                p.FilledButton(onPressed: submit, child: const Text('确定')),
            ],
          ),
        ),
      );
    },
  );
}

/// 提示由当前导航器的 Overlay 管理；换页和切换风格时可安全释放，
/// 不让 Material SnackBar 的样式出现在另两种模式里。
void campusNotice(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 4),
}) {
  final mode = ThemeManager().uiMode;
  if (mode == UiMode.material3) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: duration));
    return;
  }
  final overlay = Overlay.of(context);
  _notices[overlay]?.remove();
  _notices[overlay]?.dispose();
  late final OverlayEntry entry;
  void close() {
    if (_notices[overlay] != entry) return;
    _notices[overlay] = null;
    entry.remove();
    entry.dispose();
  }

  entry = OverlayEntry(
    builder: (ctx) {
      final keyboard = MediaQuery.viewInsetsOf(ctx).bottom;
      return Positioned(
        bottom: keyboard > 0 ? keyboard + 12 : 104,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Semantics(
                  liveRegion: true,
                  child: _TimedNotice(
                    duration: duration,
                    onEnd: close,
                    child: mode == UiMode.miuix
                        ? mx.MiuixSnackbar(data: _NoticeData(message, close))
                        : p.Card(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            child: Text(
                              message,
                              textAlign: TextAlign.center,
                              style: p.AppTextStyle.body.of(ctx),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  _notices[overlay] = entry;
  overlay.insert(entry);
}

final _notices = Expando<OverlayEntry>();

class _NoticeData implements mx.MiuixSnackbarData {
  _NoticeData(String message, this.close)
    : visuals = mx.MiuixSnackbarVisuals(message: message);
  final VoidCallback close;
  @override
  final mx.MiuixSnackbarVisuals visuals;
  @override
  Future<void> dismiss() async => close();
  @override
  Future<void> performAction() async => close();
}

class _TimedNotice extends StatefulWidget {
  const _TimedNotice({
    required this.duration,
    required this.onEnd,
    required this.child,
  });
  final Duration duration;
  final VoidCallback onEnd;
  final Widget child;
  @override
  State<_TimedNotice> createState() => _TimedNoticeState();
}

class _TimedNoticeState extends State<_TimedNotice> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onEnd);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: widget.child,
    );
  }
}
