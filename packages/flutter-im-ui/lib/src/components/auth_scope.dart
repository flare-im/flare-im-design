import 'package:flutter/widgets.dart';

import '../tokens/flare_tokens.dart';

/// Layout and field treatment local to a single authentication surface. The
/// dimensions are the space left after safe areas and the keyboard, so a
/// split view and an embedded window respond independently.
class FlareAuthScope extends InheritedWidget {
  const FlareAuthScope({
    super.key,
    required this.viewport,
    required this.scale,
    required this.registering,
    required super.child,
  });

  static FlareAuthScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareAuthScope>();

  final Size viewport;
  final double scale;
  final bool registering;

  static const controlHeight = 50.0;
  static const inputSize = 17.0;

  bool get wide => viewport.width >= FlareSizes.appShellCompactMinWidth * scale;
  bool get centered => viewport.width >= 520;
  bool get short => viewport.height <= 576 * scale;
  bool get _smallRegistration =>
      registering &&
      viewport.width <= 520 * scale &&
      viewport.height <= 800 * scale;
  bool get _wideRegistration =>
      registering && wide && viewport.height <= 736 * scale;

  double get logoGap {
    if (short || _smallRegistration) return 18;
    if (registering) return (viewport.height * .032).clamp(16, 30);
    if (centered) return 34;
    return (viewport.height * .07).clamp(28, 58);
  }

  double get formGap {
    if (_wideRegistration) return 17;
    if (short || _smallRegistration) return 18;
    return registering ? 22 : 30;
  }

  double get labelGap => _smallRegistration || _wideRegistration ? 5 : 7;
  double get fieldGap {
    if (_wideRegistration) return 11;
    if (short || _smallRegistration) return FlareSizes.spacingMd;
    return registering ? FlareSizes.spacing2md : FlareSizes.spacingXl;
  }

  double get submitGap {
    if (_wideRegistration || _smallRegistration && !short) return 18;
    if (short) return FlareSizes.spacingLg;
    return registering ? 22 : 26;
  }

  double get footerGap => short || _smallRegistration || _wideRegistration
      ? FlareSizes.spacing2xs
      : 13;

  EdgeInsets get insets {
    if (wide) {
      return EdgeInsets.symmetric(
        horizontal: 36,
        vertical: viewport.height <= 736 * scale ? FlareSizes.spacingXl : 32,
      );
    }
    final side = viewport.width <= 320 * scale
        ? FlareSizes.spacingLg
        : (viewport.width * .062).clamp(20.0, 36.0);
    final top = short
        ? FlareSizes.spacing2md
        : (viewport.width * .05).clamp(18.0, 36.0);
    return EdgeInsets.fromLTRB(
      side,
      top,
      side,
      short ? FlareSizes.spacing2md : FlareSizes.spacingXl,
    );
  }

  @override
  bool updateShouldNotify(FlareAuthScope oldWidget) =>
      viewport != oldWidget.viewport ||
      scale != oldWidget.scale ||
      registering != oldWidget.registering;
}

/// A text action embedded in a field, e.g. request a verification code.
class FlareAuthInputAction extends InheritedWidget {
  const FlareAuthInputAction({super.key, required super.child});

  static bool active(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareAuthInputAction>() !=
      null;

  @override
  bool updateShouldNotify(FlareAuthInputAction oldWidget) => false;
}

/// Attach the persistent label and validation state to the editor itself,
/// keeping its trailing button a separate accessible control.
class FlareAuthField extends InheritedWidget {
  const FlareAuthField({
    super.key,
    required this.label,
    required this.required,
    required this.error,
    required super.child,
  });

  final String? label;
  final bool required;
  final String? error;

  static FlareAuthField? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareAuthField>();

  @override
  bool updateShouldNotify(FlareAuthField oldWidget) =>
      label != oldWidget.label ||
      required != oldWidget.required ||
      error != oldWidget.error;
}
