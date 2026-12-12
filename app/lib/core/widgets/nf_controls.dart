import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'nf_icons.dart';

/// NF-40 · Custom 52x32 dp switch (zero stock Material Switch).
class NfSwitch extends StatefulWidget {
  const NfSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.supportingText,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;
  final String? supportingText;
  final String? semanticLabel;

  @override
  State<NfSwitch> createState() => _NfSwitchState();
}

class _NfSwitchState extends State<NfSwitch> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final enabled = widget.onChanged != null;
    final thumbSize = _pressed ? 26.0 : 24.0;

    final track = Semantics(
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label ?? 'Toggle',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                unawaited(NfHaptics.detent());
                widget.onChanged!(!widget.value);
              }
            : null,
        child: SizedBox(
          width: 56,
          height: NfSpace.minTapTarget,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1.0 : 0.4,
              child: AnimatedContainer(
                duration: NfMotion.effective(context, NfMotion.quick),
                curve: NfMotion.standard,
                width: 52,
                height: 32,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: widget.value ? nf.primary : nf.surface3,
                  borderRadius: NfRadius.brPill,
                  border: Border.all(
                    color: widget.value ? nf.primary : nf.borderStrong,
                  ),
                ),
                child: AnimatedAlign(
                  duration: NfMotion.effective(context, NfMotion.quick),
                  curve: NfMotion.standard,
                  alignment: widget.value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: NfMotion.effective(context, NfMotion.instant),
                    width: thumbSize,
                    height: 24,
                    decoration: BoxDecoration(
                      color: widget.value ? nf.onPrimary : nf.textPrimary,
                      borderRadius: NfRadius.brPill,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.label == null) return track;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.label!,
                style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
              ),
              if (widget.supportingText != null) ...[
                const SizedBox(height: NfSpace.xxs),
                Text(
                  widget.supportingText!,
                  style: NfType.bodyS(nf.textSecondary),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: NfSpace.md),
        track,
      ],
    );
  }
}

/// NF-41 · 3-segment pill control for LinkRole (Aggregate | Backup | Off).
@immutable
class NfSegmentOption<T> {
  const NfSegmentOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final NfIconData? icon;
}

class NfSegmented<T> extends StatelessWidget {
  const NfSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.pending = false,
  });

  final List<NfSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final activeIdx = options
        .indexWhere((o) => o.value == selected)
        .clamp(0, options.length - 1);

    return Opacity(
      opacity: pending ? 0.65 : 1.0,
      child: Container(
        height: NfSpace.minTapTarget,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: nf.isDark ? nf.surface2 : nf.surface3.withValues(alpha: 0.72),
          borderRadius: NfRadius.brPill,
          border: Border.all(color: nf.borderDefault),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotW = constraints.maxWidth / options.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : NfMotion.quick,
                  curve: NfMotion.standard,
                  left: activeIdx * slotW,
                  top: 0,
                  bottom: 0,
                  width: slotW,
                  child: Container(
                    decoration: BoxDecoration(
                      color: nf.isDark ? nf.primaryContainer : nf.surface1,
                      borderRadius: NfRadius.brPill,
                      border: Border.all(
                        color: nf.isDark
                            ? nf.primary.withValues(alpha: 0.75)
                            : nf.primary.withValues(alpha: 0.45),
                      ),
                      boxShadow: nf.isDark
                          ? null
                          : [
                              BoxShadow(
                                color: nf.lightCardShadow,
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final opt in options)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: opt.value == selected,
                          label: opt.label,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onChanged == null
                                ? null
                                : () {
                                    if (opt.value != selected) {
                                      unawaited(NfHaptics.detent());
                                      onChanged!(opt.value);
                                    }
                                  },
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (opt.icon != null) ...[
                                    NfIcon(
                                      opt.icon!,
                                      size: 14,
                                      color: opt.value == selected
                                          ? nf.primary
                                          : nf.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        opt.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textScaler: NfType.clampedNumeralScaler(context),
                                        style: NfType.bodyS(
                                          opt.value == selected
                                              ? nf.primary
                                              : nf.textSecondary,
                                          weight: opt.value == selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// NF-42 · Data budget slider with 100 MB detents, haptics, precision tabular readout,
/// subtle detent ticks, tactile dragging thumb, and optional "No limit" at max.
/// Zero stock Material Slider in the render tree.
class NfSlider extends StatefulWidget {
  const NfSlider({
    super.key,
    required this.valueMb,
    required this.onChanged,
    this.onChangeEnd,
    this.minMb = 100,
    this.maxMb = 5000,
    this.stepMb = 100,
    this.allowNoLimit = true,
    this.label = 'Daily data budget',
    this.showHeader = true,
    this.endLabel,
  });

  /// `null` means "No limit" (far right position when [allowNoLimit] is true).
  final int? valueMb;
  final ValueChanged<int?> onChanged;
  final ValueChanged<int?>? onChangeEnd;
  final int minMb;
  final int maxMb;
  final int stepMb;
  final bool allowNoLimit;
  final String label;
  final bool showHeader;
  final String? endLabel;

  @override
  State<NfSlider> createState() => _NfSliderState();
}

class _NfSliderState extends State<NfSlider> {
  late int _currentStep;
  bool _isDragging = false;
  int get _totalNumericSteps => (widget.maxMb - widget.minMb) ~/ widget.stepMb;
  int get _maxStep => _totalNumericSteps + (widget.allowNoLimit ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _currentStep = _stepFromValue(widget.valueMb);
  }

  @override
  void didUpdateWidget(NfSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging &&
        (oldWidget.valueMb != widget.valueMb ||
            oldWidget.minMb != widget.minMb ||
            oldWidget.maxMb != widget.maxMb ||
            oldWidget.stepMb != widget.stepMb ||
            oldWidget.allowNoLimit != widget.allowNoLimit)) {
      _currentStep = _stepFromValue(widget.valueMb);
    }
  }

  int _stepFromValue(int? mb) {
    if (mb == null && widget.allowNoLimit) return _maxStep;
    final clamped = (mb ?? widget.maxMb).clamp(widget.minMb, widget.maxMb);
    return ((clamped - widget.minMb) / widget.stepMb).round();
  }

  int? _valueFromStep(int step) {
    if (widget.allowNoLimit && step >= _maxStep) return null;
    return widget.minMb + step.clamp(0, _totalNumericSteps) * widget.stepMb;
  }

  void _updateFromLocalX(double localX, double width) {
    if (width <= 0) return;
    final ratio = (localX / width).clamp(0.0, 1.0);
    final nextStep = (ratio * _maxStep).round().clamp(0, _maxStep);
    if (nextStep != _currentStep) {
      final delta = (nextStep - _currentStep).abs();
      setState(() => _currentStep = nextStep);
      for (var i = 0; i < delta; i++) {
        unawaited(NfHaptics.detent());
      }
      widget.onChanged(_valueFromStep(_currentStep));
    }
  }

  void _finishDrag() {
    if (!_isDragging) return;
    setState(() => _isDragging = false);
    widget.onChangeEnd?.call(_valueFromStep(_currentStep));
  }

  String _formatReadout(int? mb) {
    if (mb == null) return 'No limit';
    if (mb >= 1000) {
      final gb = mb / 1000.0;
      return '${gb.toStringAsFixed(gb == gb.roundToDouble() ? 0 : 1)} GB';
    }
    return '$mb MB';
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final mb = _valueFromStep(_currentStep);
    final ratio = _maxStep == 0 ? 0.0 : _currentStep / _maxStep;
    final rightBoundLabel =
        widget.endLabel ??
        (widget.allowNoLimit ? 'No limit' : '${widget.maxMb ~/ 1000} GB');

    return Semantics(
      slider: true,
      label: widget.label,
      value: _formatReadout(mb),
      increasedValue: _formatReadout(
        _valueFromStep((_currentStep + 1).clamp(0, _maxStep)),
      ),
      decreasedValue: _formatReadout(
        _valueFromStep((_currentStep - 1).clamp(0, _maxStep)),
      ),
      onIncrease: () {
        if (_currentStep < _maxStep) {
          setState(() => _currentStep++);
          unawaited(NfHaptics.detent());
          final v = _valueFromStep(_currentStep);
          widget.onChanged(v);
          widget.onChangeEnd?.call(v);
        }
      },
      onDecrease: () {
        if (_currentStep > 0) {
          setState(() => _currentStep--);
          unawaited(NfHaptics.detent());
          final v = _valueFromStep(_currentStep);
          widget.onChanged(v);
          widget.onChangeEnd?.call(v);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showHeader) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NfType.bodyM(
                      nf.textSecondary,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: NfSpace.sm),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      _formatReadout(mb),
                      maxLines: 1,
                      textScaler: NfType.clampedNumeralScaler(context),
                      style: NfType.numberL(
                        mb == null ? nf.primary : nf.textNumeral,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NfSpace.xs),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              const thumbRadius = 12.0;
              final usableW = (constraints.maxWidth - thumbRadius * 2).clamp(
                1.0,
                double.infinity,
              );
              final thumbCenter = thumbRadius + ratio * usableW;
              final thumbDiameter = _isDragging ? 26.0 : 22.0;

              return GestureDetector(
                key: const ValueKey<String>('nf-slider-track'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  _updateFromLocalX(d.localPosition.dx - thumbRadius, usableW);
                  widget.onChangeEnd?.call(_valueFromStep(_currentStep));
                },
                onHorizontalDragStart: (d) {
                  setState(() => _isDragging = true);
                  _updateFromLocalX(d.localPosition.dx - thumbRadius, usableW);
                },
                onHorizontalDragUpdate: (d) => _updateFromLocalX(
                  d.localPosition.dx - thumbRadius,
                  usableW,
                ),
                onHorizontalDragEnd: (_) => _finishDrag(),
                onHorizontalDragCancel: _finishDrag,
                child: SizedBox(
                  height: NfSpace.minTapTarget,
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Recessed instrument track
                      Positioned(
                        left: thumbRadius,
                        right: thumbRadius,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: nf.track,
                            borderRadius: NfRadius.brPill,
                            border: Border.all(color: nf.borderSubtle),
                          ),
                        ),
                      ),
                      // Subtle quarter-stop detent ticks
                      for (final frac in const [0.25, 0.5, 0.75])
                        Positioned(
                          left: thumbRadius + frac * usableW - 1,
                          child: Container(
                            width: 2,
                            height: 6,
                            decoration: BoxDecoration(
                              color: frac < ratio
                                  ? nf.onPrimary.withValues(alpha: 0.28)
                                  : nf.borderHighlight,
                              borderRadius: NfRadius.brPill,
                            ),
                          ),
                        ),
                      // Active filled track
                      Positioned(
                        left: thumbRadius,
                        width: (ratio * usableW).clamp(0.0, usableW),
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: nf.primary,
                            borderRadius: NfRadius.brPill,
                          ),
                        ),
                      ),
                      // Active drag halo
                      if (_isDragging)
                        Positioned(
                          left: thumbCenter - 18,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: nf.primary.withValues(alpha: 0.16),
                            ),
                          ),
                        ),
                      // Tactile machined thumb
                      Positioned(
                        left: thumbCenter - thumbDiameter / 2,
                        child: AnimatedContainer(
                          duration: NfMotion.effective(
                            context,
                            NfMotion.instant,
                          ),
                          curve: NfMotion.standard,
                          width: thumbDiameter,
                          height: thumbDiameter,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: nf.primary,
                            border: Border.all(
                              color: nf.isDark ? nf.textNumeral : nf.onPrimary,
                              width: 2.5,
                            ),
                            boxShadow: nf.isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: nf.primary.withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${widget.minMb} MB',
                style: NfType.labelMono(nf.textTertiary),
              ),
              Text(rightBoundLabel, style: NfType.labelMono(nf.textTertiary)),
            ],
          ),
        ],
      ),
    );
  }
}

/// NF-43 · Radio selection card (64 dp min height) for server regions & failure modes.
class NfRadioCard extends StatelessWidget {
  const NfRadioCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailingMono,
    this.loadFraction,
    this.leadingIcon,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final String? trailingMono;
  final double? loadFraction;
  final NfIconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '$title, $subtitle${trailingMono != null ? ', $trailingMono' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                unawaited(NfHaptics.detent());
                onTap!();
              },
        child: AnimatedContainer(
          duration: NfMotion.effective(context, NfMotion.quick),
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(
            horizontal: NfSpace.lg,
            vertical: NfSpace.md,
          ),
          decoration: BoxDecoration(
            color: selected
                ? (nf.isDark
                      ? nf.surface2
                      : nf.surface3.withValues(alpha: 0.45))
                : nf.surface1,
            borderRadius: NfRadius.brLg,
            border: Border.all(
              color: selected ? nf.primary : nf.borderDefault,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: nf.cardShadows,
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? nf.primary : nf.borderStrong,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: nf.primary,
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: NfSpace.md),
              if (leadingIcon != null) ...[
                NfIcon(
                  leadingIcon!,
                  size: 18,
                  color: selected ? nf.primary : nf.textSecondary,
                ),
                const SizedBox(width: NfSpace.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: NfType.bodyM(
                        nf.textPrimary,
                        weight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: NfType.bodyS(nf.textSecondary)),
                    if (loadFraction != null) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: NfRadius.brPill,
                        child: Container(
                          height: 3,
                          width: 84,
                          color: nf.track,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: loadFraction!.clamp(0.05, 1.0),
                            child: Container(
                              color: loadFraction! > 0.75 ? nf.amber : nf.mint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingMono != null) ...[
                const SizedBox(width: NfSpace.sm),
                Text(
                  trailingMono!,
                  style: NfType.labelMono(
                    selected ? nf.primary : nf.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// NF-44 · Checklist item for onboarding & diagnostics.
enum NfCheckStatus { pending, inProgress, done, attention, failed }

class NfChecklistItem extends StatelessWidget {
  const NfChecklistItem({
    super.key,
    required this.title,
    this.subtitle,
    required this.status,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final NfCheckStatus status;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final Widget indicator = switch (status) {
      NfCheckStatus.pending => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: nf.borderStrong, width: 1.75),
        ),
      ),
      NfCheckStatus.inProgress => SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(nf.violet),
        ),
      ),
      NfCheckStatus.done => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: nf.mint.withValues(alpha: 0.16),
          border: Border.all(color: nf.mint),
        ),
        child: Center(
          child: NfIcon(NfIconData.check, size: 14, color: nf.mint),
        ),
      ),
      NfCheckStatus.attention => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: nf.amber.withValues(alpha: 0.16),
          border: Border.all(color: nf.amber),
        ),
        child: Center(
          child: NfIcon(NfIconData.warning, size: 13, color: nf.amber),
        ),
      ),
      NfCheckStatus.failed => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: nf.coral.withValues(alpha: 0.16),
          border: Border.all(color: nf.coral),
        ),
        child: Center(
          child: NfIcon(NfIconData.close, size: 13, color: nf.coral),
        ),
      ),
    };

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: NfSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          indicator,
          const SizedBox(width: NfSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: NfType.bodyM(nf.textPrimary, weight: FontWeight.w500),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: NfType.bodyS(nf.textSecondary)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: NfSpace.sm),
            trailing!,
          ],
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: '$title, ${status.name}${subtitle != null ? ', $subtitle' : ''}',
        child: row,
      );
    }

    return Semantics(
      button: true,
      label: '$title, ${status.name}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: NfSpace.minTapTarget),
          child: row,
        ),
      ),
    );
  }
}

/// NF-45 · Custom NetFuse text input (56 dp, surface3, borderStrong, zero stock TextField).
class NfTextField extends StatefulWidget {
  const NfTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.errorText,
    this.onChanged,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  @override
  State<NfTextField> createState() => _NfTextFieldState();
}

class _NfTextFieldState extends State<NfTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) setState(() => _focused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final borderColor = hasError
        ? nf.coral
        : (_focused ? nf.primary : nf.borderStrong);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: NfType.bodyS(nf.textSecondary, weight: FontWeight.w500),
        ),
        const SizedBox(height: NfSpace.xs),
        GestureDetector(
          onTap: widget.enabled ? _focusNode.requestFocus : null,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: NfSpace.lg),
            decoration: BoxDecoration(
              color: nf.surface3,
              borderRadius: NfRadius.brSm,
              border: Border.all(color: borderColor, width: _focused ? 1.5 : 1),
            ),
            alignment: Alignment.centerLeft,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (widget.hint != null && widget.controller.text.isEmpty)
                  Text(widget.hint!, style: NfType.bodyM(nf.textTertiary)),
                EditableText(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  style: NfType.bodyM(nf.textPrimary),
                  cursorColor: nf.primary,
                  backgroundCursorColor: nf.surface4,
                  readOnly: !widget.enabled,
                  onChanged: (v) {
                    setState(() {});
                    widget.onChanged?.call(v);
                  },
                ),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: NfSpace.xs),
          Row(
            children: [
              NfIcon(NfIconData.warning, size: 14, color: nf.coral),
              const SizedBox(width: 4),
              Expanded(
                child: Text(widget.errorText!, style: NfType.bodyS(nf.coral)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
