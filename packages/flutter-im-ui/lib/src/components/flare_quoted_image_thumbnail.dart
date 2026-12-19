import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/image_copy.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_action_menu.dart';
import 'flare_icon.dart';
import 'flare_route_scope.dart';

/// The image inside a quote, with an action menu separate from the summary.
class FlareQuotedImageThumbnail extends StatefulWidget {
  const FlareQuotedImageThumbnail({
    required this.image,
    required this.source,
    required this.locate,
    super.key,
  });

  final FlareQuotedImagePreview image;
  final FlareImageCopySource? source;
  final VoidCallback? locate;

  @override
  State<FlareQuotedImageThumbnail> createState() =>
      _FlareQuotedImageThumbnailState();
}

class _FlareQuotedImageThumbnailState extends State<FlareQuotedImageThumbnail> {
  FlareRouteScope? _menu;
  final _menuItems = ValueNotifier<List<FlareActionItem>>(const []);

  @override
  void initState() {
    super.initState();
    widget.source?.updates?.addListener(_refreshActions);
  }

  @override
  void didUpdateWidget(FlareQuotedImageThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.source?.updates;
    final after = widget.source?.updates;
    if (!identical(before, after)) {
      before?.removeListener(_refreshActions);
      after?.addListener(_refreshActions);
    }
    if (widget.image.target != oldWidget.image.target) {
      _menu?.revoke();
    } else if (_menu != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshMenuItems();
      });
    }
  }

  @override
  void dispose() {
    widget.source?.updates?.removeListener(_refreshActions);
    _menu?.revoke();
    _menuItems.dispose();
    super.dispose();
  }

  void _refreshActions() {
    setState(() {});
    _refreshMenuItems();
  }

  void _refreshMenuItems() {
    final menu = _menu;
    if (menu == null || menu.revoked) return;
    final items = _items(widget.image.target);
    if (items.isEmpty) {
      menu.revoke();
    } else {
      _menuItems.value = items;
    }
  }

  List<FlareActionItem> _items(FlareCopyImageTarget target) {
    final strings = FlareStrings.of(context);
    final state = widget.source?.stateFor(target);
    return [
      if (state == FlareImageCopyState.available ||
          state == FlareImageCopyState.preparing)
        FlareActionItem(
          id: 'copyImage',
          icon: 'copy',
          label: state == FlareImageCopyState.available
              ? strings.messageActionCopy
              : strings.mediaImageCopyPreparing,
          enabled: state == FlareImageCopyState.available,
        ),
      if (widget.source?.onSaveQuotedImage != null)
        FlareActionItem(
          id: 'save',
          icon: 'download',
          label: strings.messageActionSave,
        ),
      if (widget.locate != null)
        FlareActionItem(
          id: 'locate',
          icon: 'locate',
          label: strings.mediaLocateQuotedImage,
        ),
    ];
  }

  Future<void> _openMenu({Offset? position}) async {
    if (_menu != null) return;
    final target = widget.image.target;
    final items = _items(target);
    if (items.isEmpty) return;
    final box = context.findRenderObject() as RenderBox?;
    final anchor = position != null
        ? position & Size.zero
        : box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final scope = FlareRouteScope();
    _menu = scope;
    _menuItems.value = items;
    final action = await FlareActionMenu.show(
      context,
      items: items,
      updates: _menuItems,
      label: FlareStrings.of(context).mediaQuotedImage,
      anchor: anchor,
      scope: scope,
    );
    _menu = null;
    if (!mounted || scope.revoked || widget.image.target != target) return;
    final source = widget.source;
    switch (action) {
      case 'copyImage':
        if (source?.stateFor(target) == FlareImageCopyState.available) {
          source?.onCopyImage(target);
        }
      case 'save':
        source?.onSaveQuotedImage?.call(target);
      case 'locate':
        widget.locate?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.image.target;
    final open = widget.source?.onOpenQuotedImage;
    final hasMenu = _items(target).isNotEmpty;
    final colors = FlareColors.of(context);
    const fallback = Center(child: FlareIcon('image'));
    return CallbackShortcuts(
      bindings: hasMenu
          ? {
              const SingleActivator(LogicalKeyboardKey.contextMenu): _openMenu,
              const SingleActivator(LogicalKeyboardKey.f10, shift: true):
                  _openMenu,
            }
          : const {},
      child: Semantics(
        container: true,
        label: FlareStrings.of(context).mediaQuotedImage,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
          onTap: open == null
              ? (hasMenu ? _openMenu : null)
              : () => open(target),
          onLongPress: hasMenu ? _openMenu : null,
          onSecondaryTapUp: hasMenu
              ? (event) => _openMenu(position: event.globalPosition)
              : null,
          child: SizedBox.square(
            dimension: FlareSizes.touchTarget,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
                  child: widget.image.preview == null
                      ? fallback
                      : Image(
                          image: widget.image.preview!,
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => fallback,
                        ),
                ),
                if (widget.image.additionalImages > 0)
                  Align(
                    alignment: AlignmentDirectional.bottomEnd,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.mediaStage,
                        borderRadius: BorderRadius.circular(
                          FlareSizes.radiusSm,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: FlareSizes.spacingXs,
                        ),
                        child: Text(
                          '+${widget.image.additionalImages}',
                          style: TextStyle(
                            color: colors.mediaOnStage,
                            fontSize: FlareSizes.fontSizeXs,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
