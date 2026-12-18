import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Strict centered modal container enforcing the prototype's hard constraints:
/// - Vertically centered
/// - max-height <= 60% of stage height
/// - max-width <= 394
/// - Fixed header and footer, scrollable middle body
/// - Static scrim so the game behind the dialog needs no blur pass.
class CenteredSheet extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget body;
  final Widget? footer;
  final VoidCallback? onClose;
  final bool closeOnMask;
  final bool disableCloseButton;
  final Widget? leading;
  final Key? sheetCardKey;

  const CenteredSheet({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.body,
    this.footer,
    this.onClose,
    this.closeOnMask = true,
    this.disableCloseButton = false,
    this.leading,
    this.sheetCardKey,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxHeight < 650 || constraints.maxWidth < 360;
      final inset = compact ? 11.0 : 16.0;
      return Stack(fit: StackFit.expand, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: (closeOnMask && !disableCloseButton) ? onClose : null,
          child: const ColoredBox(color: Color(0xd9021016)),
        ),
        Center(
            child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 18),
          child: ConstrainedBox(
            key: sheetCardKey,
            constraints: BoxConstraints(
                maxWidth: 394, maxHeight: constraints.maxHeight * .60),
            child: Material(
              type: MaterialType.transparency,
              child: GoldFrame(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: inset, vertical: compact ? 7 : 12),
                  child: Row(children: [
                    if (leading != null) ...[
                      SizedBox.square(
                          dimension: compact ? 36 : 47, child: leading),
                      const SizedBox(width: 9),
                    ],
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(eyebrow.toUpperCase(),
                                  style: AppTypography.eyebrow.copyWith(
                                      letterSpacing: 1.7, fontSize: 10))),
                          const SizedBox(height: 2),
                          Text(title,
                              style: TextStyle(
                                  fontSize: compact ? 17 : 20,
                                  height: 1.15,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.tx)),
                        ])),
                    const SizedBox(width: 6),
                    GlassIconButton(
                        round: true,
                        tooltip: 'Close',
                        onPressed: disableCloseButton ? null : onClose,
                        icon: const Icon(Icons.close_rounded,
                            size: 20, color: AppColors.tx)),
                  ]),
                ),
                const Divider(height: 1, color: Color(0x5553cfcb)),
                Flexible(
                    child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                      horizontal: inset, vertical: compact ? 9 : 13),
                  child: body,
                )),
                if (footer != null) ...[
                  const Divider(height: 1, color: Color(0x5553cfcb)),
                  Padding(
                      padding: EdgeInsets.fromLTRB(
                          inset, compact ? 9 : 12, inset, compact ? 11 : 16),
                      child: footer),
                ],
              ])),
            ),
          ),
        )),
      ]);
    });
  }
}

class SheetSegmentedControl extends StatelessWidget {
  final List<(String, String)> tabs;
  final String activeKey;
  final ValueChanged<String> onSelect;

  const SheetSegmentedControl({
    super.key,
    required this.tabs,
    required this.activeKey,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xAA051B25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: tabs.map((t) {
          final active = t.$1 == activeKey;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(t.$1),
              child: AnimatedContainer(
                duration: uiDuration(context, 140),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: active ? AppColors.keyFace : null,
                  border: active
                      ? Border.all(color: AppColors.cy.withValues(alpha: 0.5))
                      : null,
                ),
                alignment: Alignment.center,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t.$2.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .6,
                        color: active ? AppColors.cy2 : AppColors.mut,
                      ),
                    )),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
