import 'package:flutter/widgets.dart';

import '../flare_content_transition.dart';

/// Reveal only the first decoded frame. Cached images mount at full opacity.
Widget attachmentFrame(
  BuildContext context,
  Widget child,
  int? frame,
  bool synchronous,
) => FlareContentTransition(
  changeKey: frame != null,
  motion: FlareContentMotion.peer,
  child: child,
);
