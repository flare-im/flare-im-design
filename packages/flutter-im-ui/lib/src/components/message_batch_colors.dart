import 'package:flutter/widgets.dart';

import '../tokens/flare_tokens.dart';

/// Contrast pairs from client-navigation, 消息多选.
class MessageBatchColors {
  const MessageBatchColors(this.dark);

  factory MessageBatchColors.of(BuildContext context) => MessageBatchColors(
    flareThemeIsDark(
      FlareTheme.maybeOf(context)?.mode ?? FlareThemeMode.system,
      systemDark: flareSystemDark(context),
    ),
  );

  final bool dark;
  Color get surface => Color(dark ? 0xff20232b : 0xffffffff);
  Color get label => Color(dark ? 0xfff2f2f2 : 0xff20232d);
  Color get off => Color(dark ? 0xffaaabb0 : 0xff5c6371);
  Color get focus => Color(dark ? 0xffc4b5fd : 0xff6d28d9);
  Color get danger => Color(dark ? 0xfff87171 : 0xffc62828);
  Color get tint => Color(dark ? 0xff302643 : 0xffeee8fb);
  Color get check => dark ? tint : surface;
}

class MessageBatchTint extends ImplicitlyAnimatedWidget {
  const MessageBatchTint({
    super.key,
    required this.color,
    required bool immediate,
    required this.child,
  }) : super(
         duration: immediate
             ? Duration.zero
             : const Duration(milliseconds: 120),
       );

  final Color color;
  final Widget child;

  @override
  AnimatedWidgetBaseState<MessageBatchTint> createState() =>
      _MessageBatchTintState();
}

class _MessageBatchTintState extends AnimatedWidgetBaseState<MessageBatchTint> {
  ColorTween? _color;

  @override
  void didUpdateWidget(MessageBatchTint oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Select all can leave this row selected halfway through its original tint.
    if (widget.duration == Duration.zero && controller.isAnimating) {
      controller.value = 1;
    }
  }

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _color =
        visitor(
              _color,
              widget.color,
              (value) => ColorTween(begin: value as Color),
            )
            as ColorTween?;
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _color!.evaluate(animation),
      borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
    ),
    child: widget.child,
  );
}
