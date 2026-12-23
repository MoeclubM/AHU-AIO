import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../theme_manager.dart';
import '../miuix/miuix_kit.dart';

// 统一用 Prism 的 24 单位轮廓图标，不引入另一套字体资源。
const _glyphs = [
  Glyph([GlyphPath('M14 2 L4 14 H11 L10 22 L20 9 H13 Z')]),
  Glyph([
    GlyphPath('M2 9 L12 4 L22 9 L12 14 Z'),
    GlyphPath('M6 12 V17 Q12 21 18 17 V12 M22 9 V16', role: GlyphRole.line),
  ]),
  Glyph([
    GlyphBox(2, 5, 22, 19, 4),
    GlyphPath('M3 10 H21 M6 15 H10', role: GlyphRole.detail),
  ]),
  Glyph([
    GlyphPath('M3 7 H7 M13 7 H21 M3 17 H11 M17 17 H21', role: GlyphRole.line),
    GlyphCircle(10, 7, 3),
    GlyphCircle(14, 17, 3),
  ]),
];

/// 主导航与业务页分离，窄屏用底栏，横屏/平板给内容留出整列高度。
class CampusNavigation extends StatefulWidget {
  const CampusNavigation({
    super.key,
    required this.mode,
    required this.selected,
    required this.onSelected,
    required this.child,
  });

  final UiMode mode;
  final int selected;
  final ValueChanged<int> onSelected;
  final Widget child;

  static bool usesWideLayout(Size size) =>
      size.width >= 720 && size.height >= 360;

  @override
  State<CampusNavigation> createState() => _CampusNavigationState();
}

class _CampusNavigationState extends State<CampusNavigation> {
  static const labels = ['微教务', '安大教务', '一卡通', '设置'];
  static const icons = [
    Icons.bolt_outlined,
    Icons.school_outlined,
    Icons.credit_card_outlined,
    Icons.settings_outlined,
  ];
  bool? _expanded;

  void _select(int index) {
    if (index != widget.selected) {
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onSelected(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isPrism = widget.mode == UiMode.prism;
    final wide = CampusNavigation.usesWideLayout(size);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showPrismDock = isPrism && !wide && !keyboard;
    final index = widget.selected;
    final onSelected = _select;
    final extended = _expanded ?? size.width >= 1000;
    if (isPrism) {
      final colors = prism.Theme.of(context).colorScheme;
      final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
      return prism.Surface(
        // Like FlClash's home shell: the page fill, live viewport and dock
        // participate in one paint stack and the fill is inside the glass host.
        color: prism.SurfaceLevel.page.colorOf(colors),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: EdgeInsets.only(bottom: keyboardHeight),
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: FocusTraversalGroup(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    prism.BottomInsetScope(
                      inset: showPrismDock
                          ? prism.NavigationDock.insetOf(context)
                          : 0,
                      child: Builder(
                        // Use the already keyboard-adjusted MediaQuery. Using
                        // the outer context restores viewInsets and nested
                        // Scaffolds subtract the keyboard a second time.
                        builder: (insetContext) => MediaQuery.removePadding(
                          context: insetContext,
                          removeBottom: showPrismDock,
                          child: _contents(
                            wide: wide,
                            isPrism: true,
                            index: index,
                            extended: extended,
                            colors: colors,
                          ),
                        ),
                      ),
                    ),
                    if (showPrismDock)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 0,
                        child: SafeArea(
                          top: false,
                          bottom: false,
                          child: prism.NavigationDock(
                            destinations: [
                              for (final (i, label) in labels.indexed)
                                prism.NavigationDockDestination(
                                  glyph: _glyphs[i],
                                  label: label,
                                ),
                            ],
                            selectedIndex: index,
                            onSelected: onSelected,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: FocusTraversalGroup(
        child: _contents(
          wide: wide,
          isPrism: false,
          index: index,
          extended: extended,
          colors: null,
        ),
      ),
      bottomNavigationBar: wide || keyboard
          ? null
          : MiuixNavigationBar(
              children: [
                for (final (i, label) in labels.indexed)
                  MiuixNavigationBarItem(
                    selected: i == index,
                    onPressed: () => onSelected(i),
                    icon: Icon(icons[i]),
                    label: label,
                  ),
              ],
            ),
    );
  }

  Widget _contents({
    required bool wide,
    required bool isPrism,
    required int index,
    required bool extended,
    required prism.ColorScheme? colors,
  }) {
    final onSelected = _select;
    return Row(
      children: [
        if (wide)
          if (isPrism)
            ColoredBox(
              color: prism.SurfaceLevel.card.colorOf(colors!),
              child: SafeArea(
                right: false,
                child: prism.NavigationSidebar(
                  destinations: [
                    for (final (i, label) in labels.indexed)
                      prism.SidebarDestination(glyph: _glyphs[i], label: label),
                  ],
                  selectedIndex: index,
                  expanded: extended,
                  onSelected: onSelected,
                  onToggle: () => setState(() => _expanded = !extended),
                ),
              ),
            )
          else
            SizedBox(
              width: 192,
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: SafeArea(
                  right: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 16),
                        child: Text(
                          'AHU AIO',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      for (final (i, label) in labels.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Semantics(
                              selected: index == i,
                              child: mx.MiuixBasicComponent(
                                title: label,
                                startAction: Icon(icons[i]),
                                holdDownState: index == i,
                                onClick: () => onSelected(i),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        if (wide && isPrism)
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: colors!.outlineVariant,
          ),
        Expanded(child: widget.child),
      ],
    );
  }
}
