import 'dart:ffi';
import 'dart:io';

// Flutter's AccessibilityFeatures does not expose the iOS transparency switch.
@Native<Bool Function()>(symbol: 'UIAccessibilityIsReduceTransparencyEnabled')
external bool _reduceTransparency();

bool get reduceTransparency => Platform.isIOS && _reduceTransparency();
