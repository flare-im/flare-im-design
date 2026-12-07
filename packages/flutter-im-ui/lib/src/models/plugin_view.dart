import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../tokens/flare_strings.dart';
import 'capability_ui.dart' show flarePaymentAmountText;
import 'display_name.dart';
import 'plugin_layout.dart' show flarePluginShowsCounter;
import '../components/flare_icon.dart' show flareIconNames;
import 'plural.dart';
import 'server_clock.dart';

part 'plugin_view_blocks.dart';
part 'plugin_view_page_blocks.dart';
part 'plugin_view_inputs.dart';
part 'plugin_view_model.dart';
part 'plugin_view_rules.dart';
part 'plugin_view_forms.dart';
part 'plugin_view_formats.dart';

/// Plugin view contracts (spec PluginView / PluginForm / PluginDetailSheet):
/// the core SDK's resolved view (ResolvedPluginView of flare-im-plugin-sdk-protocol)
/// as the kit draws it. Presentation only — the kit reads no paths and
/// evaluates nothing; the pure rules below are tested against
/// spec/plugin-view-vectors.json on every kit.

/// Semantic colour of a status, note or people group.
enum FlarePluginTone { neutral, info, success, warning, danger }

/// How an action key is drawn; secondary when absent.
enum FlarePluginActionStyle { primary, danger }

/// Why a resolved view is unavailable or read-only
/// (ResolvedPluginView.unavailableReason; the wire writes it snake_case).
/// [unboundCopy] is a forged or forwarded copy of a card: the core SDK keeps
/// it available but strips every action, so it draws read-only.
enum FlarePluginUnavailableReason {
  disabled,
  notInstalled,
  noPermission,
  unsupportedPlatform,
  incompatibleVersion,
  catalogUnreachable,
  unboundCopy,

  /// This build cannot draw it; [FlarePluginViewModel.minBuild] names the
  /// first build that can, when known (`FlarePluginUpgradeNotice`).
  upgradeRequired,
}

/// The wire name of [reason] (`not_installed` …).
String flarePluginUnavailableReasonName(FlarePluginUnavailableReason reason) =>
    reason.name.replaceAllMapped(
      RegExp('[A-Z]'),
      (m) => '_${m[0]!.toLowerCase()}',
    );

FlarePluginUnavailableReason? _reasonOf(Object? wire) {
  for (final reason in FlarePluginUnavailableReason.values) {
    if (flarePluginUnavailableReasonName(reason) == wire) return reason;
  }
  return null;
}

/// Where a `FlarePluginView` sits (spec PluginViewInset, rules.inset): none
/// (the host's surface pads it); [sheet] — straight in a kit sheet, spacing md
/// on top, lg at the sides and xl at the bottom, the same as
/// `FlarePluginForm`; [sheetTop] — at the top of a sheet with more under it
/// (a preface above `FlarePluginForm`), md on top, lg at the sides and nothing
/// at the bottom, so the next part's own top inset is the gap. It pads every
/// state: the embedded body, available or not, and a card shell kept in a
/// sheet.
enum FlarePluginViewInset { none, sheet, sheetTop }

/// How a text block is set.
enum FlarePluginTextStyle { body, title, secondary }

/// Form input kinds.
enum FlarePluginInputKind {
  file,
  text,
  password,
  textarea,
  number,
  toggle,
  select,
  datetime,
  options,
  members,

  /// An amount: `{amount: "<decimal>", currency}` (vocabulary 2).
  money,

  /// One picture, uploaded like [file] (vocabulary 2).
  image,

  /// A photo of a document side, uploaded like [file] (vocabulary 2).
  document,

  /// A one-time location the engine writes when the page's locationOnce
  /// action completes: [FlarePluginLocationValue].
  location,
}

/// Inputs whose value is an uploaded file's `{fileId}`: file, image and
/// document.
bool flarePluginIsUpload(FlarePluginInputKind kind) =>
    kind == FlarePluginInputKind.file ||
    kind == FlarePluginInputKind.image ||
    kind == FlarePluginInputKind.document;

/// Which side of a document a document input takes.
enum FlarePluginDocumentSide { front, back, holding }

/// How precise a fix a location input takes.
enum FlarePluginLocationPrecision { coarse, fine }

/// A location input's value (flare-im-plugin-sdk-protocol UiLocationValue): what the
/// engine writes into the input when the viewer's one-time location
/// (locationOnce) completes, already truncated to the input's precision.
@immutable
class FlarePluginLocationValue {
  const FlarePluginLocationValue({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.precision,
  });

  final double latitude;
  final double longitude;
  final int accuracyM;
  final FlarePluginLocationPrecision precision;

  /// [value] as a location of [precision] (UiLocationValue::fits): the same
  /// precision, a point on the globe, at most 2 (coarse) or 5 (fine) decimal
  /// places and a whole accuracy of at least 1000 m or 1 m. Else null.
  static FlarePluginLocationValue? of(
    Object? value,
    FlarePluginLocationPrecision? precision,
  ) {
    if (value is FlarePluginLocationValue) value = value.toJson();
    if (value is! Map || precision == null) return null;
    if (value['precision'] != precision.name) return null;
    final lat = value['latitude'], lng = value['longitude'];
    final accuracy = value['accuracyM'];
    if (lat is! num || lng is! num || accuracy is! num) return null;
    if (!lat.isFinite || !lng.isFinite || !accuracy.isFinite) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    final places = precision == FlarePluginLocationPrecision.coarse ? 2 : 5;
    final floor = precision == FlarePluginLocationPrecision.coarse ? 1000 : 1;
    if (_places(lat) > places || _places(lng) > places) return null;
    if (accuracy != accuracy.roundToDouble() || accuracy < floor) return null;
    return FlarePluginLocationValue(
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      accuracyM: accuracy.toInt(),
      precision: precision,
    );
  }

  static int _places(num n) {
    if (n is int || n == n.roundToDouble()) return 0;
    final text = n.abs().toString();
    if (text.contains('e')) return 99;
    final dot = text.indexOf('.');
    return dot < 0 ? 0 : text.length - dot - 1;
  }

  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracyM': accuracyM,
    'precision': precision.name,
  };

  /// The fix as the input shows it: "31.23°N, 121.47°E".
  String get text {
    String deg(double v) {
      final abs = v.abs();
      return abs == abs.roundToDouble() ? '${abs.toInt()}' : '$abs';
    }

    return '${deg(latitude)}°${latitude < 0 ? 'S' : 'N'}, '
        '${deg(longitude)}°${longitude < 0 ? 'W' : 'E'}';
  }

  @override
  bool operator ==(Object other) =>
      other is FlarePluginLocationValue &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracyM == accuracyM &&
      other.precision == precision;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyM, precision);
}

/// What a location input shows while the host locates: the host's state by
/// input id.
@immutable
class FlarePluginLocationState {
  const FlarePluginLocationState({
    this.value,
    this.locating = false,
    this.error,
  });

  /// The fix the engine wrote (`{kind: "input", input, value}`).
  final FlarePluginLocationValue? value;
  final bool locating;
  final String? error;
}

/// A location input's key: `locate` asks the host to run the page's
/// locationOnce action into this input; `clear` empties it.
enum FlarePluginLocationActionKind { locate, clear }

@immutable
class FlarePluginLocationAction {
  const FlarePluginLocationAction({
    required this.action,
    required this.inputId,
    required this.input,
    required this.formValues,
  });
  final FlarePluginLocationActionKind action;
  final String inputId;
  final FlarePluginInput input;
  final Map<String, Object?> formValues;
}

/// The amount rules of a money input, read by the core SDK: no paths left.
@immutable
class FlarePluginMoneyRules {
  const FlarePluginMoneyRules({this.currency, this.scale, this.min, this.max});
  factory FlarePluginMoneyRules.fromJson(Map<String, Object?> json) =>
      FlarePluginMoneyRules(
        currency: _optString(json['currency']),
        scale: _optInt(json['scale']),
        min: _optString(json['min']),
        max: _optString(json['max']),
      );
  final String? currency;

  /// Fraction digits the amount may have; 2 when null.
  final int? scale;

  /// Bounds as decimal strings.
  final String? min;
  final String? max;
}

enum FlarePluginFormIssue {
  required,
  unknown,
  invalidType,
  tooLong,
  outOfRange,
  notAChoice,
  tooFewItems,
  tooManyItems,
  invalidItem,
  duplicateItem,
}

T? _enum<T extends Enum>(List<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}

String _string(Object? value) => value is String ? value : '';
double? _optDouble(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : null;
Map<String, Object?>? _optMap(Object? value) =>
    value is Map ? value.cast<String, Object?>() : null;
String? _optString(Object? value) => value is String ? value : null;
int _int(Object? value) => value is num ? value.toInt() : 0;
int? _optInt(Object? value) => value is num ? value.toInt() : null;

/// The widest instant a kit draws, in ms either side of the epoch (the
/// ECMAScript `Date` range, spec blocks2.instants).
const flarePluginMaxInstantMs = 8640000000000000;

/// An instant in plugin data, or null when it is absent or outside
/// ±[flarePluginMaxInstantMs]: a view never asks `DateTime` for one it cannot
/// hold.
int? flarePluginInstant(Object? value) =>
    value is num && value.isFinite && value.abs() <= flarePluginMaxInstantMs
    ? value.toInt()
    : null;
bool _bool(Object? value) => value == true;
List<Map<String, Object?>> _maps(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is Map) item.cast<String, Object?>(),
      ]
    : const [];

@immutable
class FlarePluginField {
  const FlarePluginField({
    required this.label,
    required this.value,
    this.format,
    this.tone,
    this.unmapped = false,
  });
  factory FlarePluginField.fromJson(Map<String, Object?> json) =>
      FlarePluginField(
        label: _string(json['label']),
        value: _string(json['value']),
        format: _optMap(json['format']),
        tone: json['tone'] == null ? null : flarePluginBadgeTone(json['tone']),
        unmapped: _bool(json['unmapped']),
      );
  final String label;
  final String value;

  /// What the resolved format adds to [value] (ResolvedUiFormat, as JSON);
  /// read through [flarePluginFormatText]. The text alone is always right.
  final Map<String, Object?>? format;

  /// The tone its value label declares: drawn as the kit tag
  /// (rules.statusValues); null draws the text.
  final FlarePluginTone? tone;

  /// The plugin declared values and this one is not among them: drawn as
  /// pluginView.unknownStatus, never the raw value.
  final bool unmapped;

  /// A `format: reference` field (an order or proof id): folded under
  /// pluginView.references (rules.references).
  bool get isReference => format?['kind'] == 'reference';
}

/// A resolved action. Its target and input stay with the core SDK; the kit
/// hands [id] back in `onAction`.
@immutable
class FlarePluginAction {
  const FlarePluginAction({
    required this.id,
    required this.label,
    this.style,
    this.confirm,
    this.form = const [],
    this.target,
    this.group,
    this.icon,
    this.disabledReason,
  });
  factory FlarePluginAction.fromJson(Map<String, Object?> json) =>
      FlarePluginAction(
        id: _string(json['id']),
        label: _string(json['label']),
        style: _enum(FlarePluginActionStyle.values, json['style']),
        group: _optString(json['group']),
        icon: _optString(json['icon']),
        disabledReason: _optString(json['disabledReason']),
        confirm: _optString(json['confirm']),
        form: [
          for (final id
              in (json['form'] is List ? json['form'] as List : const []))
            if (id is String) id,
        ],
        target: switch (_optMap(json['target'])) {
          final target? => FlarePluginActionTarget.fromJson(target),
          null => null,
        },
      );
  final String id;
  final String label;
  final FlarePluginActionStyle? style;

  /// The list group a destination joins on an overview page: `common` or
  /// `records` (rules.actionRoles); null joins common.
  final String? group;

  /// A kit icon name drawn in the action's list row (none leaves no gap).
  final String? icon;

  /// Why the action cannot run now (R2.5; the core resolves disabledWhen and
  /// sends the translated reason): its key is disabled, not hidden, and the
  /// reason is written under it.
  final String? disabledReason;

  /// Asked first in the kit DangerConfirm.
  final String? confirm;

  /// Input ids collected first in [FlarePluginForm].
  final List<String> form;

  /// Where the action goes, as the view gives it. The kit reads a native
  /// target's `into`: a page action writing into one of the form's own
  /// inputs runs through that input's key ([flarePluginNativeIntoKey]), so
  /// the host's answer lands in the form's current scope.
  final FlarePluginActionTarget? target;
}

/// An action's target (flare-im-plugin-sdk-protocol UiActionTarget): `native`
/// ([capability], [params], [into]), `operation` or `page`. The kit only
/// reads a native one.
class FlarePluginActionTarget {
  const FlarePluginActionTarget({
    required this.kind,
    this.capability,
    this.params,
    this.into,
  });
  factory FlarePluginActionTarget.fromJson(Map<String, Object?> json) =>
      FlarePluginActionTarget(
        kind: _string(json['kind']),
        capability: _optString(json['capability']),
        params: _optMap(json['params']),
        into: _optString(json['into']),
      );
  final String kind;
  final String? capability;
  final Map<String, Object?>? params;

  /// The page input the native capability writes into.
  final String? into;
}

/// Host capabilities that write a file into an upload input.
const flarePluginUploadCapabilities = [
  'documentCapture',
  'selectImage',
  'camera',
  'selectFile',
];

/// Which key of [input] a native action [target] runs through when it names
/// that input as `into` (spec/plugin-native-into-vectors.json): `file` (the
/// input's own choose, or replace when it holds a file) for an upload
/// capability into an upload input, `location` (its locate key) for
/// `locationOnce` into a location input, null otherwise (the action goes out
/// as itself).
String? flarePluginNativeIntoKey(
  FlarePluginActionTarget? target,
  FlarePluginInput input,
) {
  if (target == null ||
      target.kind != 'native' ||
      target.into == null ||
      target.into != input.id) {
    return null;
  }
  if (target.capability == 'locationOnce') {
    return input.kind == FlarePluginInputKind.location ? 'location' : null;
  }
  return flarePluginUploadCapabilities.contains(target.capability) &&
          flarePluginIsUpload(input.kind)
      ? 'file'
      : null;
}

/// An entry's or a row's enumerated value as words and a tone (the plugin's
/// valueLabels), such as a ledger line's kind; drawn as the kit tag
/// (spec/plugin-view-vectors.json rules.badge).
@immutable
class FlarePluginBadge {
  const FlarePluginBadge({
    required this.text,
    this.tone = FlarePluginTone.neutral,
    this.unmapped = false,
  });
  static FlarePluginBadge? fromJson(Object? json) => json is Map
      ? FlarePluginBadge(
          text: _string(json['text']),
          tone: flarePluginBadgeTone(json['tone']),
          unmapped: _bool(json['unmapped']),
        )
      : null;

  /// The words, translated; an unmapped value as the plugin sent it.
  final String text;
  final FlarePluginTone tone;

  /// Not among the plugin's declared values: drawn as
  /// pluginView.unknownStatus (rules.statusValues).
  final bool unmapped;
}

/// A badge's tone as drawn: one of [FlarePluginTone], brand as info,
/// anything else neutral (a tone from a newer protocol).
FlarePluginTone flarePluginBadgeTone(Object? tone) => tone == 'brand'
    ? FlarePluginTone.info
    : _enum(FlarePluginTone.values, tone) ?? FlarePluginTone.neutral;
