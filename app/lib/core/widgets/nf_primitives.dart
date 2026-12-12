import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'nf_icons.dart';

/// NF-01 · Round icon button (40 dp visible circle inside a 48 dp touch target).
class NfIconButton extends StatefulWidget {
  const NfIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.showBadge = false,
    this.iconColor,
    this.backgroundColor,
    this.tooltip,
  });

  final NfIconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final bool showBadge;
  final Color? iconColor;
  final Color? backgroundColor;
  final String? tooltip;

  @override
  State<NfIconButton> createState() => _NfIconButtonState();
}

class _NfIconButtonState extends State<NfIconButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final enabled = widget.onPressed != null;
    final fill = widget.backgroundColor ??
        (_pressed ? nf.surface3 : nf.surface5);

    final button = Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: Focus(
        onFocusChange: (f) => setState(() => _focused = f),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: widget.onPressed,
          child: SizedBox(
            width: NfSpace.minTapTarget,
            height: NfSpace.minTapTarget,
            child: Center(
              child: AnimatedScale(
                scale: _pressed ? 0.96 : 1.0,
                duration: NfMotion.effective(context, NfMotion.instant),
                curve: NfMotion.linear,
                child: Opacity(
                  opacity: enabled ? 1.0 : 0.4,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: fill,
                          border: Border.all(
                            color: _focused ? nf.primary : nf.borderDefault,
                            width: _focused ? 2 : 1,
                          ),
                          boxShadow: nf.isDark ? null : nf.cardShadows,
                        ),
                        child: Center(
                          child: NfIcon(
                            widget.icon,
                            size: 20,
                            color: widget.iconColor ?? nf.textPrimary,
                          ),
                        ),
                      ),
                      if (widget.showBadge)
                        Positioned(
                          right: 1,
                          top: 1,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: nf.primary,
                              border: Border.all(color: nf.canvas, width: 1.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// NF-02 · NetFuse button variants & sizes (zero stock Material ElevatedButton/TextButton).
enum NfButtonVariant { primary, tonal, ghost, destructive, pillAction }

enum NfButtonSize { large, medium, small }

class NfButton extends StatefulWidget {
  const NfButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NfButtonVariant.primary,
    this.size = NfButtonSize.medium,
    this.leadingIcon,
    this.trailingIcon,
    this.loading = false,
    this.expand = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final NfButtonVariant variant;
  final NfButtonSize size;
  final NfIconData? leadingIcon;
  final NfIconData? trailingIcon;
  final bool loading;
  final bool expand;
  final String? semanticLabel;

  @override
  State<NfButton> createState() => _NfButtonState();
}

class _NfButtonState extends State<NfButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final enabled = widget.onPressed != null && !widget.loading;

    final double visualHeight = switch (widget.size) {
      NfButtonSize.large => 56,
      NfButtonSize.medium => 48,
      NfButtonSize.small => 40,
    };

    final (Color bg, Color fg, Color? border, bool sheen) = switch (widget.variant) {
      NfButtonVariant.primary || NfButtonVariant.pillAction => (
          _pressed ? nf.primaryPressed : nf.primary,
          nf.onPrimary,
          null,
          true,
        ),
      NfButtonVariant.tonal => (
          nf.primaryContainer,
          nf.primary,
          nf.primary.withValues(alpha: 0.25),
          false,
        ),
      NfButtonVariant.ghost => (
          NfColors.transparent,
          nf.primary,
          null,
          false,
        ),
      NfButtonVariant.destructive => (
          nf.dangerFill,
          NfColors.pureWhite,
          null,
          false,
        ),
    };

    final trailing = widget.trailingIcon ??
        (widget.variant == NfButtonVariant.pillAction
            ? NfIconData.chevronRight
            : null);

    // Build label row once and keep it invisible during loading so width stays locked (DS NF-02).
    final contentRow = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.leadingIcon != null) ...[
          NfIcon(widget.leadingIcon!, size: 18, color: fg),
          const SizedBox(width: NfSpace.sm),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: NfType.button(fg),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: NfSpace.sm),
          NfIcon(trailing, size: 18, color: fg),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      child: Focus(
        onFocusChange: (f) => setState(() => _focused = f),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled ? widget.onPressed : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: NfSpace.minTapTarget,
              minWidth: NfSpace.minTapTarget,
            ),
            child: Center(
              widthFactor: widget.expand ? null : 1.0,
              heightFactor: 1.0,
              child: AnimatedScale(
                scale: _pressed ? 0.96 : 1.0,
                duration: NfMotion.effective(context, NfMotion.instant),
                curve: NfMotion.linear,
                child: Opacity(
                  opacity: widget.onPressed == null ? 0.4 : 1.0,
                  child: Container(
                    height: visualHeight,
                    width: widget.expand ? double.infinity : null,
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.size == NfButtonSize.large
                          ? NfSpace.xl
                          : NfSpace.lg,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: NfRadius.brPill,
                      gradient: sheen
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(bg, NfColors.pureWhite, 0.08)!,
                                bg,
                              ],
                            )
                          : null,
                      border: _focused
                          ? Border.all(color: nf.primary, width: 2)
                          : (border != null ? Border.all(color: border) : null),
                      boxShadow: (!nf.isDark && sheen)
                          ? [
                              BoxShadow(
                                color: nf.primary.withValues(alpha: 0.22),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: widget.loading ? 0.0 : 1.0,
                          child: contentRow,
                        ),
                        if (widget.loading)
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(fg),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// NF-03 · Status pill and inline monospace chip.
enum NfPillTone { bonded, degraded, failed, info, connecting, neutral }

class NfPill extends StatelessWidget {
  const NfPill({
    super.key,
    required this.label,
    this.tone = NfPillTone.neutral,
    this.showDot = true,
    this.inline = false,
    this.onTap,
    this.semanticLabel,
  });

  final String label;
  final NfPillTone tone;
  final bool showDot;
  final bool inline;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final Color accent = switch (tone) {
      NfPillTone.bonded => nf.mint,
      NfPillTone.degraded => nf.amber,
      NfPillTone.failed => nf.coral,
      NfPillTone.info => nf.sky,
      NfPillTone.connecting => nf.violet,
      NfPillTone.neutral => nf.textSecondary,
    };

    final Color bg = tone == NfPillTone.neutral
        ? (nf.isDark ? nf.surface3.withValues(alpha: 0.85) : nf.surface3)
        : accent.withValues(alpha: nf.isDark ? 0.14 : 0.12);

    final pill = Container(
      constraints: BoxConstraints(minHeight: inline ? 22 : 26),
      padding: EdgeInsets.symmetric(
        horizontal: inline ? NfSpace.sm : 10,
        vertical: NfSpace.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: NfRadius.brPill,
        border: Border.all(
          color: tone == NfPillTone.neutral
              ? nf.borderDefault
              : accent.withValues(alpha: nf.isDark ? 0.35 : 0.40),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot && !inline) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NfType.chipMono(
                tone == NfPillTone.neutral ? nf.textPrimary : accent,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: semanticLabel ?? label,
        child: pill,
      );
    }

    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: inline ? 28 : NfSpace.minTapTarget,
            minWidth: inline ? 28 : NfSpace.minTapTarget,
          ),
          child: Center(widthFactor: 1.0, heightFactor: 1.0, child: pill),
        ),
      ),
    );
  }
}

/// NF-05 · Floating 4-tab pill bar with sliding glowing top notch + >=600 dp navigation rail.
@immutable
class NfTabItem {
  const NfTabItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.showBadge = false,
  });

  final String label;
  final NfIconData icon;
  final NfIconData activeIcon;
  final bool showBadge;
}

class NfTabBar extends StatelessWidget {
  const NfTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    this.onRetapActive,
  });

  final List<NfTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<int>? onRetapActive;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final compactLabels = textScale >= 1.8;

    final sideMargin = items.length >= 5 ? NfSpace.md : NfSpace.tabBarSideMargin;
    final pillInset = items.length >= 5 ? 4.0 : 6.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        sideMargin,
        0,
        sideMargin,
        NfSpace.tabBarBottomMargin,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: NfSpace.tabBarHeight,
          decoration: BoxDecoration(
            color: nf.tabBarBg,
            borderRadius: NfRadius.brPill,
            border: Border.all(
              color: nf.isDark ? nf.borderHighlight : nf.tabBarBorder,
            ),
            boxShadow: nf.isDark
                ? null
                : [
                    BoxShadow(
                      color: NfColors.pureInk.withValues(alpha: 0.16),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slotWidth = constraints.maxWidth / items.length;
              final activeColor = nf.isDark ? nf.primary : NfColors.obsidian.primary;
              final activePlateFill = nf.isDark
                  ? nf.primaryContainer
                  : activeColor.withValues(alpha: 0.16);

              return Stack(
                children: [
                  if (nf.isDark)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: nf.glassTopHighlight),
                        ),
                      ),
                    ),
                  // Machined sliding active pill plate (non-AI hardware craft, zero spotlight cone)
                  AnimatedPositioned(
                    duration: reduce ? Duration.zero : NfMotion.base,
                    curve: NfMotion.standard,
                    left: currentIndex * slotWidth + pillInset,
                    top: 6,
                    bottom: 6,
                    width: (slotWidth - pillInset * 2).clamp(24.0, double.infinity),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: activePlateFill,
                        borderRadius: NfRadius.brPill,
                        border: Border.all(
                          color: activeColor.withValues(alpha: 0.28),
                        ),
                      ),
                    ),
                  ),
                  // Crisp 14x2 dp top registration mark aligned above active pill
                  AnimatedPositioned(
                    duration: reduce ? Duration.zero : NfMotion.base,
                    curve: NfMotion.standard,
                    left: currentIndex * slotWidth + (slotWidth - 16) / 2,
                    top: 0,
                    child: Container(
                      width: 16,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _TabSlot(
                            item: items[i],
                            selected: i == currentIndex,
                            activeColor: activeColor,
                            inactiveColor: nf.tabBarInactive,
                            hideLabel: compactLabels && i != currentIndex,
                            onTap: () {
                              unawaited(NfHaptics.detent());
                              if (i == currentIndex) {
                                onRetapActive?.call(i);
                              } else {
                                onSelect(i);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TabSlot extends StatefulWidget {
  const _TabSlot({
    required this.item,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.hideLabel,
    required this.onTap,
  });

  final NfTabItem item;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final bool hideLabel;
  final VoidCallback onTap;

  @override
  State<_TabSlot> createState() => _TabSlotState();
}

class _TabSlotState extends State<_TabSlot> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final activeTextColor = nf.isDark ? nf.textPrimary : NfColors.pureWhite;
    final iconColor = widget.selected ? widget.activeColor : widget.inactiveColor;
    final labelColor = widget.selected ? activeTextColor : widget.inactiveColor;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.item.showBadge ? '${widget.item.label}, needs attention' : widget.item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: SizedBox(
          height: NfSpace.tabBarHeight,
          child: AnimatedScale(
            scale: _pressed ? 0.94 : 1.0,
            duration: NfMotion.effective(context, NfMotion.instant),
            curve: NfMotion.standard,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    NfIcon(
                      widget.selected ? widget.item.activeIcon : widget.item.icon,
                      size: 21,
                      color: iconColor,
                    ),
                    if (widget.item.showBadge)
                      Positioned(
                        right: -4,
                        top: -2,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.activeColor,
                          ),
                        ),
                      ),
                  ],
                ),
                if (!widget.hideLabel) ...[
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: NfType.clampedNumeralScaler(context),
                        style: NfType.bodyS(
                          labelColor,
                          weight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                        ).copyWith(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Adaptive Navigation Rail variant for >=600 dp screens (DS §3.1, NAV §8).
class NfNavRail extends StatelessWidget {
  const NfNavRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
  });

  final List<NfTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final activeColor = nf.isDark ? nf.primary : NfColors.obsidian.primary;
    return Container(
      width: 80,
      margin: const EdgeInsets.all(NfSpace.md),
      decoration: BoxDecoration(
        color: nf.tabBarBg,
        borderRadius: NfRadius.brXl,
        border: Border.all(color: nf.tabBarBorder),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: NfSpace.md),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const NfLogoMark(size: 30),
              const SizedBox(height: NfSpace.xxl),
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: NfSpace.xs),
                  child: _TabSlot(
                    item: items[i],
                    selected: i == currentIndex,
                    activeColor: activeColor,
                    inactiveColor: nf.tabBarInactive,
                    hideLabel: false,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-06 · NetFuse App Bar (Home variant & Title variant, transparent over glow).
class NfAppBar extends StatelessWidget {
  const NfAppBar.title({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.titleOpacity = 1.0,
  })  : subtitle = null,
        isHome = false,
        actions = null;

  const NfAppBar.home({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
  })  : isHome = true,
        onBack = null,
        trailing = null,
        titleOpacity = 1.0;

  final String title;
  final String? subtitle;
  final bool isHome;
  final VoidCallback? onBack;
  final Widget? trailing;
  final List<Widget>? actions;
  final double titleOpacity;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.md,
            vertical: NfSpace.xs,
          ),
          child: isHome
              ? Row(
                  children: [
                    const NfLogoMark(size: 26),
                    const SizedBox(width: NfSpace.sm),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: NfType.titleM(nf.textPrimary),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NfType.bodyS(nf.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    ...?actions,
                  ],
                )
              : Row(
                  children: [
                    if (onBack != null)
                      NfIconButton(
                        icon: NfIconData.back,
                        semanticLabel: 'Back',
                        onPressed: onBack,
                      )
                    else
                      const SizedBox(width: NfSpace.minTapTarget),
                    Expanded(
                      child: AnimatedOpacity(
                        duration: NfMotion.effective(context, NfMotion.quick),
                        opacity: titleOpacity.clamp(0.0, 1.0),
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NfType.titleM(nf.textPrimary),
                        ),
                      ),
                    ),
                    if (trailing != null)
                      trailing!
                    else
                      const SizedBox(width: NfSpace.minTapTarget),
                  ],
                ),
        ),
      ),
    );
  }
}
