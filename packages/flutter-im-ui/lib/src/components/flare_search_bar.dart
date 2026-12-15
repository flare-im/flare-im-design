import 'package:flutter/material.dart';

import '../models/directory_data.dart' show FlareControlSize;
import '../tokens/flare_strings.dart';
import 'flare_icon.dart';
import '../tokens/flare_tokens.dart';

/// Unified search field — the entry to conversation/contact/message search.
/// Spec: General/SearchBar (`FlareSearchBar`).
/// How a [FlareSearchBar] sits on its surface (Vue `appearance`, the same
/// words as [FlareFilterTabsAppearance]).
enum FlareSearchBarAppearance {
  /// The prototype's `.field`: a tertiary-filled, rounded field 44 high with
  /// 15px text and a 2px brand ring while focused. As an entry ([readOnly]
  /// with `onActivate`) it is the 40-high `.searchlink`.
  filled,

  /// No fill and no rounding: the field reads as part of the list it filters
  /// (a contacts or groups list); the glass, the placeholder and the touch
  /// target stay.
  quiet,

  /// A command palette's field (the desktop search panel): no fill, a brand
  /// glass, 17px text and an Esc key in place of 取消 (`onCancel`).
  palette,
}

/// Keeps local results stable while an IME replaces a word. Remote searches
/// treat composition as a clear so that pending results are invalidated.
class FlareSearchController extends TextEditingController {
  FlareSearchController() {
    addListener(() {
      if (!_composing) _committedText = text;
    });
  }

  bool get _composing =>
      value.isComposingRangeValid && !value.composing.isCollapsed;

  String _committedText = '';
  String get committedText => _committedText;
  String get remoteQuery => _composing ? '' : text.trim();
}

class FlareSearchBar extends StatefulWidget {
  const FlareSearchBar({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.loading = false,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
    this.onActivate,
    this.autofocus = false,
    this.onCancel,
    this.dismissesKeyboardOnOutsideTap = false,
    this.appearance = FlareSearchBarAppearance.filled,
    this.size = FlareControlSize.md,
  });

  final FlareSearchBarAppearance appearance;

  /// [FlareControlSize.sm] is the filled field's 34-high form (the emoji
  /// picker's search: radius 9, 13px text, a 16 glyph); the other sizes are
  /// the 44-high field. Only the filled field has sizes.
  final FlareControlSize size;

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? placeholder;
  final bool loading;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Entry mode: the bar shows its value or placeholder but takes no text — no
  /// caret, no text focus, no clear button. With [onActivate] the whole bar is
  /// one button (tap, click, Enter or Space), named by the placeholder; without
  /// it the bar is display-only.
  final bool readOnly;
  final VoidCallback? onActivate;

  /// Focus the field when it first appears (a search page opened to type in).
  final bool autofocus;

  /// Dismisses focus on mouse and touch taps outside the search controls.
  final bool dismissesKeyboardOnOutsideTap;

  /// A text「取消」key beside the field (Vue `searchBar.cancel`), for a search
  /// page or panel the bar closes; absent without it.
  final VoidCallback? onCancel;

  @override
  State<FlareSearchBar> createState() => _FlareSearchBarState();
}

class _FlareSearchBarState extends State<FlareSearchBar> {
  String get _placeholder =>
      widget.placeholder ?? FlareStrings.of(context).search;
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  bool _own = false;
  // The field's own edge shows its focus (Vue `.flare-search:focus-within`).
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _own = widget.controller == null;
    _controller.addListener(_onChange);
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void didUpdateWidget(FlareSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  void _onChange() {
    widget.onChanged?.call(_controller.text);
    setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    if (_own) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final readOnly = widget.readOnly;
    final appearance = widget.appearance;
    final filled = appearance == FlareSearchBarAppearance.filled;
    final palette = appearance == FlareSearchBarAppearance.palette;
    final entry = readOnly && widget.onActivate != null;
    final small = filled && widget.size == FlareControlSize.sm;
    final radius = BorderRadius.circular(small ? 9 : FlareSizes.radiusLg);
    final fontSize = palette
        ? 17.0
        : small
        ? FlareSizes.fontSizeMd
        : filled
        ? FlareSizes.fontSizeXl
        : FlareSizes.fontSizeLg;
    final row = Row(
      children: [
        Icon(
          Icons.search_rounded,
          // Prototype glyphs: 16 in an entry, 18 in a field, 20 in a palette.
          size: palette
              ? FlareSizes.iconSizeMd
              : filled
              ? (entry || small ? FlareSizes.iconSizeSm : 18)
              : FlareSizes.iconSizeMd,
          color: palette ? colors.primary : colors.textSecondary,
        ),
        SizedBox(
          width: palette
              ? FlareSizes.spacing2sm
              : filled
              ? (entry ? 7 : (small ? FlareSizes.spacingSm : 9))
              : FlareSizes.spacingSm,
        ),
        Expanded(
          child: readOnly
              ? Text(
                  _controller.text.isEmpty ? _placeholder : _controller.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _controller.text.isEmpty
                        ? colors.textSecondary
                        : colors.textPrimary,
                    fontSize: fontSize,
                  ),
                )
              : TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  onSubmitted: (value) {
                    if (widget.dismissesKeyboardOnOutsideTap) _focus.unfocus();
                    widget.onSubmitted?.call(value);
                  },
                  onTapOutside: widget.dismissesKeyboardOnOutsideTap
                      ? (_) => _focus.unfocus()
                      : null,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: fontSize,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: _placeholder,
                    hintStyle: TextStyle(color: colors.textSecondary),
                  ),
                ),
        ),
        if (widget.loading && !reduceMotion)
          SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.textTertiary,
              backgroundColor: colors.borderPrimary,
            ),
          )
        else if (widget.loading)
          Semantics(
            label: FlareStrings.of(context).loading,
            liveRegion: true,
            child: Icon(
              Icons.schedule_outlined,
              size: FlareSizes.iconSizeSm,
              color: colors.textTertiary,
            ),
          )
        else if (_controller.text.isNotEmpty && !readOnly)
          IconButton(
            onPressed: () => _controller.clear(),
            tooltip: FlareStrings.of(context).clear,
            padding: EdgeInsets.zero,
            // The small field is 34 high: its clear key keeps the full width.
            constraints: BoxConstraints(
              minWidth: FlareSizes.touchTargetMin,
              minHeight: small ? 34 : FlareSizes.touchTargetMin,
            ),
            icon: FlareIcon(
              'close',
              size: FlareSizes.iconSizeSm,
              color: colors.textSecondary,
            ),
          ),
      ],
    );
    // Vue `.flare-search`: one touch-target-high row; the clear key runs to
    // the field's end edge.
    final clearShown =
        !widget.loading && _controller.text.isNotEmpty && !readOnly;
    final quiet = appearance == FlareSearchBarAppearance.quiet;
    final padding = palette
        ? const EdgeInsetsDirectional.fromSTEB(20, 9, 14, 5)
        : EdgeInsetsDirectional.only(
            start: quiet ? FlareSizes.spacingSm : (small ? 12 : 13),
            end: clearShown
                ? 0
                : (quiet ? FlareSizes.spacingSm : (small ? 12 : 13)),
          );
    final decoration = BoxDecoration(
      color: filled ? colors.bgTertiary : Colors.transparent,
      borderRadius: filled ? radius : BorderRadius.zero,
      border: quiet
          ? Border.all(
              color: !readOnly && _focus.hasFocus
                  ? colors.borderSelected
                  : Colors.transparent,
            )
          : null,
    );
    final activate = widget.onActivate;
    if (!readOnly || activate == null) {
      final field = Container(
        constraints: BoxConstraints(
          minHeight: small
              ? 34
              : filled
              ? FlareSizes.touchTargetMin
              : FlareSizes.touchTarget,
        ),
        decoration: decoration,
        // The filled field's focus is a 2px brand ring drawn inside its edge;
        // the box is always there so focusing does not remount the field.
        foregroundDecoration: filled
            ? BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: !readOnly && _focus.hasFocus
                      ? colors.borderSelected
                      : Colors.transparent,
                  width: 2,
                ),
              )
            : null,
        padding: padding,
        child: row,
      );
      final cancel = widget.onCancel;
      final search = widget.dismissesKeyboardOnOutsideTap
          ? TextFieldTapRegion(child: field)
          : field;
      if (cancel == null) return search;
      if (palette) {
        // The palette closes with Esc; the key says so.
        return Row(
          children: [
            Expanded(child: search),
            Semantics(
              button: true,
              label: FlareStrings.of(context).close,
              excludeSemantics: true,
              child: TextButton(
                onPressed: cancel,
                style: TextButton.styleFrom(
                  minimumSize: const Size(30, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  foregroundColor: colors.textSecondary,
                ),
                child: const Text(
                  'Esc',
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeSm,
                    fontWeight: FontWeight.w500,
                    letterSpacing: .24,
                  ),
                ),
              ),
            ),
            const SizedBox(width: FlareSizes.spacing2md),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: search),
          // Vue `.flare-search__cancel`: a primary-tinted word beside the field.
          TextButton(
            onPressed: cancel,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, FlareSizes.touchTargetMin),
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingSm,
              ),
            ),
            child: Text(
              FlareStrings.of(context).cancel,
              style: TextStyle(
                color: colors.primaryText,
                fontSize: FlareSizes.fontSizeLg,
              ),
            ),
          ),
        ],
      );
    }
    // As a button: a filled entry draws 40 high inside a 44 hit area; the
    // other looks are a full touch target.
    final drawn = filled ? 40.0 : FlareSizes.touchTarget;
    final hitInset = filled ? (FlareSizes.touchTargetMin - drawn) / 2 : 0.0;
    return Semantics(
      container: true,
      button: true,
      label: _placeholder,
      onTap: activate,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: activate,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: hitInset),
          child: Material(
            type: MaterialType.transparency,
            child: Ink(
              decoration: decoration,
              child: InkWell(
                onTap: activate,
                borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
                hoverColor: colors.bgHover,
                highlightColor: colors.bgHover,
                focusColor: colors.focusRing,
                child: Padding(
                  padding: padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: drawn - padding.vertical,
                    ),
                    child: row,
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
