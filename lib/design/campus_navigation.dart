import 'package:flutter/material.dart';
import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../theme_manager.dart';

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
  static const active = [
    Icons.bolt,
    Icons.school,
    Icons.credit_card,
    Icons.settings,
  ];
  bool? _expanded;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isPrism = widget.mode == UiMode.prism;
    final wide = size.width >= (isPrism ? 720 : 600) && size.height >= 360;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final index = widget.selected;
    final onSelected = widget.onSelected;
    final extended = _expanded ?? size.width >= 1000;
    final colors = isPrism ? prism.Theme.of(context).colorScheme : null;
    return Scaffold(
      backgroundColor: colors == null
          ? null
          : prism.SurfaceLevel.page.colorOf(colors),
      body: FocusTraversalGroup(
        child: Row(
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
                          prism.SidebarDestination(
                            glyph: _glyphs[i],
                            label: label,
                          ),
                      ],
                      selectedIndex: index,
                      expanded: extended,
                      onSelected: onSelected,
                      onToggle: () => setState(() => _expanded = !extended),
                    ),
                  ),
                )
              else
                NavigationRail(
                  extended: size.width >= 1000,
                  scrollable: true,
                  labelType: size.width >= 1000
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  selectedIndex: index,
                  onDestinationSelected: onSelected,
                  destinations: [
                    for (final (i, label) in labels.indexed)
                      NavigationRailDestination(
                        icon: Icon(icons[i]),
                        selectedIcon: Icon(active[i]),
                        label: Text(label),
                      ),
                  ],
                ),
            if (wide && isPrism)
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: colors!.outlineVariant,
              ),
            Expanded(child: widget.child),
          ],
        ),
      ),
      bottomNavigationBar: wide || keyboard
          ? null
          : isPrism
          ? prism.NavigationDock(
              destinations: [
                for (final (i, label) in labels.indexed)
                  prism.NavigationDockDestination(
                    glyph: _glyphs[i],
                    label: label,
                  ),
              ],
              selectedIndex: index,
              onSelected: onSelected,
            )
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: onSelected,
              labelBehavior:
                  size.width < 350 ||
                      MediaQuery.textScalerOf(context).scale(12) > 15
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                for (final (i, label) in labels.indexed)
                  NavigationDestination(
                    icon: Icon(icons[i]),
                    selectedIcon: Icon(active[i]),
                    label: label,
                  ),
              ],
            ),
    );
  }
}
