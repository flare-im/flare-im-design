import 'dart:js_interop';

@JS('matchMedia')
external _Query _matchMedia(JSString query);

extension type _Query(JSObject _) implements JSObject {
  external bool get matches;
}

bool get reduceTransparency =>
    _matchMedia('(prefers-reduced-transparency: reduce)'.toJS).matches;
