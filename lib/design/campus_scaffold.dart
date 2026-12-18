import 'package:flutter/material.dart';

/// Page-level viewport policy shared by Prism and Miuix. The shell and the
/// scanner retain their own full-window layout. Data grids can request a
/// wider canvas without changing keyboard avoidance or system insets.
class CampusScaffold extends StatelessWidget {
  const CampusScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.backgroundColor,
    this.floatingActionButton,
    this.wide = false,
    this.edgeToEdge = false,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final bool wide;
  final bool edgeToEdge;

  static const readingWidth = 1040.0;
  static const dataWidth = 1480.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      backgroundColor: backgroundColor,
      floatingActionButton: floatingActionButton,
      body: edgeToEdge
          ? body
          : SafeArea(
              top: false,
              bottom: false,
              child: FocusTraversalGroup(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide ? dataWidth : readingWidth,
                    ),
                    child: SizedBox(width: double.infinity, child: body),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Compose the app preference with the system scaler without converting a
/// nonlinear Android accessibility setting to a single multiplier.
class CampusTextScaler extends TextScaler {
  const CampusTextScaler(this.system, this.multiplier);

  final TextScaler system;
  final double multiplier;

  @override
  double scale(double fontSize) => system.scale(fontSize) * multiplier;

  @override
  double get textScaleFactor => scale(1);

  @override
  bool operator ==(Object other) =>
      other is CampusTextScaler &&
      other.system == system &&
      other.multiplier == multiplier;

  @override
  int get hashCode => Object.hash(system, multiplier);
}
