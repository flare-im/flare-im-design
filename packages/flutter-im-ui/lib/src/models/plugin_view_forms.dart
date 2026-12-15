part of 'plugin_view.dart';

// ── forms ──────────────────────────────────────────────────────────────────

int _codePoints(String s) => s.runes.length;

int? flarePluginMaxLength(FlarePluginInput input) =>
    input.maxLength ??
    switch (input.kind) {
      FlarePluginInputKind.text || FlarePluginInputKind.password => 256,
      FlarePluginInputKind.textarea => 2000,
      FlarePluginInputKind.options => 100,
      _ => null,
    };

/// Most option rows / members of an input.
int flarePluginMaxItems(FlarePluginInput input) =>
    input.max?.toInt() ??
    switch (input.kind) {
      FlarePluginInputKind.options => 50,
      FlarePluginInputKind.members => 500,
      _ => 1,
    };

/// Fewest option rows the editor keeps.
int flarePluginMinRows(FlarePluginInput input) {
  final min = input.min?.toInt() ?? 1;
  return min < 1 ? 1 : min;
}

/// The editable draft of one input: `values[id]`, else its default.
Object? flarePluginDraftValue(
  FlarePluginInput input,
  Map<String, Object?>? values,
) {
  final raw = values != null && values.containsKey(input.id)
      ? values[input.id]
      : input.defaultValue;
  switch (input.kind) {
    case FlarePluginInputKind.file:
    case FlarePluginInputKind.image:
    case FlarePluginInputKind.document:
      return FlarePluginFileValue.fromValue(raw)?.toJson();
    case FlarePluginInputKind.location:
      return FlarePluginLocationValue.of(raw, input.precision)?.toJson();
    case FlarePluginInputKind.money:
      // The draft is the amount as typed; the currency comes from the input.
      if (raw is String) return raw;
      return raw is Map && raw['amount'] is String ? raw['amount'] : '';
    case FlarePluginInputKind.toggle:
      return raw == true;
    case FlarePluginInputKind.options:
      return raw is List
          ? [for (final x in raw) x is String ? x : '${x ?? ''}']
          : List<String>.filled(flarePluginMinRows(input), '', growable: true);
    case FlarePluginInputKind.members:
      return raw is List
          ? [
              for (final x in raw)
                if (x is String) x,
            ]
          : <String>[];
    case FlarePluginInputKind.password:
      return '';
    case FlarePluginInputKind.text:
    case FlarePluginInputKind.textarea:
    case FlarePluginInputKind.select:
      return raw is String ? raw : '';
    case FlarePluginInputKind.number:
    case FlarePluginInputKind.datetime:
      return raw is num && raw.isFinite ? raw : null;
  }
}

Map<String, Object?> flarePluginDraft(
  List<FlarePluginInput> inputs,
  Map<String, Object?>? values,
) {
  final draft = {
    for (final input in inputs) input.id: flarePluginDraftValue(input, values),
  };
  for (final input in inputs) {
    if (!flarePluginInputVisible(input, inputs, draft)) draft.remove(input.id);
  }
  return draft;
}

List<String> _items(Object? value) => [
  for (final x in (value is List ? value : const []))
    if ('${x ?? ''}'.trim().isNotEmpty) '${x ?? ''}'.trim(),
];

/// For forms requiring distinct, nonempty options. Keep original indices:
/// the ordinary option serializer deliberately drops empty rows.
({int index, FlarePluginFormIssue issue})? flarePluginOptionError(
  FlarePluginInput input,
  Object? draft,
) {
  if (draft is! List) return null;
  final limit = flarePluginMaxLength(input);
  final seen = <String>{};
  for (var i = 0; i < draft.length; i++) {
    final value = '${draft[i] ?? ''}'.trim();
    if (value.isEmpty) return (index: i, issue: FlarePluginFormIssue.required);
    if (!seen.add(value))
      return (index: i, issue: FlarePluginFormIssue.duplicateItem);
    if (limit != null && _codePoints(value) > limit) {
      return (index: i, issue: FlarePluginFormIssue.tooLong);
    }
  }
  return null;
}

/// The client's light check of one input: required and length.
FlarePluginFormIssue? flarePluginCheckInput(
  FlarePluginInput input,
  Object? draft,
) {
  final limit = flarePluginMaxLength(input);
  switch (input.kind) {
    case FlarePluginInputKind.money:
      return flarePluginCheckMoney(input, draft);
    case FlarePluginInputKind.file:
    case FlarePluginInputKind.image:
    case FlarePluginInputKind.document:
      return draft == null
          ? (input.required ? FlarePluginFormIssue.required : null)
          : FlarePluginFileValue.fromValue(draft) != null
          ? null
          : FlarePluginFormIssue.invalidType;
    case FlarePluginInputKind.location:
      return draft == null
          ? (input.required ? FlarePluginFormIssue.required : null)
          : FlarePluginLocationValue.of(draft, input.precision) != null
          ? null
          : FlarePluginFormIssue.invalidType;
    case FlarePluginInputKind.password:
    case FlarePluginInputKind.text:
    case FlarePluginInputKind.textarea:
      final text = '${draft ?? ''}'.trim();
      if (input.required && text.isEmpty) return FlarePluginFormIssue.required;
      if (limit != null && _codePoints(text) > limit)
        return FlarePluginFormIssue.tooLong;
      return null;
    case FlarePluginInputKind.number:
    case FlarePluginInputKind.datetime:
      return input.required && draft == null
          ? FlarePluginFormIssue.required
          : null;
    case FlarePluginInputKind.select:
      return input.required && (draft == null || draft == '')
          ? FlarePluginFormIssue.required
          : null;
    case FlarePluginInputKind.options:
      final items = _items(draft);
      if (input.required && items.isEmpty) return FlarePluginFormIssue.required;
      if (limit != null && items.any((item) => _codePoints(item) > limit))
        return FlarePluginFormIssue.tooLong;
      return null;
    case FlarePluginInputKind.members:
      return input.required && !(draft is List && draft.isNotEmpty)
          ? FlarePluginFormIssue.required
          : null;
    case FlarePluginInputKind.toggle:
      return null;
  }
}

List<FlarePluginFormError> flarePluginCheckForm(
  List<FlarePluginInput> inputs,
  Map<String, Object?> draft,
) => [
  for (final input in flarePluginVisibleInputs(inputs, draft))
    if (flarePluginCheckInput(input, draft[input.id]) case final issue?)
      FlarePluginFormError(input: input.id, issue: issue),
];

/// What submit hands over: trimmed text, cleaned option rows, only the inputs
/// with a value.
Map<String, Object?> flarePluginFormValues(
  List<FlarePluginInput> inputs,
  Map<String, Object?> draft,
) {
  final out = <String, Object?>{};
  for (final input in flarePluginVisibleInputs(inputs, draft)) {
    final value = draft[input.id];
    switch (input.kind) {
      case FlarePluginInputKind.file:
      case FlarePluginInputKind.image:
      case FlarePluginInputKind.document:
        final file = FlarePluginFileValue.fromValue(value);
        if (file != null) out[input.id] = file.toJson();
      case FlarePluginInputKind.location:
        final fix = FlarePluginLocationValue.of(value, input.precision);
        if (fix != null) out[input.id] = fix.toJson();
      case FlarePluginInputKind.money:
        final amount = flarePluginMoneyAmount(value is String ? value : '');
        final currency = input.money?.currency;
        if (amount.isNotEmpty && currency != null)
          out[input.id] = {'amount': amount, 'currency': currency};
      case FlarePluginInputKind.password:
        final secret = value is String ? value : "";
        if (secret.isNotEmpty) out[input.id] = secret;
      case FlarePluginInputKind.text:
      case FlarePluginInputKind.textarea:
        final text = '${value ?? ''}'.trim();
        if (text.isNotEmpty) out[input.id] = text;
      case FlarePluginInputKind.number:
      case FlarePluginInputKind.datetime:
        if (value is num && value.isFinite) out[input.id] = value;
      case FlarePluginInputKind.toggle:
        out[input.id] = value == true;
      case FlarePluginInputKind.select:
        if (value is String && value.isNotEmpty) out[input.id] = value;
      case FlarePluginInputKind.options:
        final items = _items(value);
        if (items.isNotEmpty) out[input.id] = items;
      case FlarePluginInputKind.members:
        if (value is List && value.isNotEmpty)
          out[input.id] = List<String>.of(value.whereType<String>());
    }
  }
  return out;
}

/// The words for one form error under its input.
String flarePluginIssueText(
  FlarePluginFormIssue issue,
  FlarePluginInput? input,
  FlareStrings strings,
) => switch (issue) {
  FlarePluginFormIssue.required => strings.pluginFormRequired,
  FlarePluginFormIssue.tooLong => strings.pluginFormTooLong,
  FlarePluginFormIssue.outOfRange => strings.pluginFormOutOfRange,
  FlarePluginFormIssue.duplicateItem => strings.pluginFormDuplicateItem,
  FlarePluginFormIssue.tooFewItems => strings.pluginFormTooFewItems.replaceAll(
    '{n}',
    '${input?.min?.toInt() ?? 1}',
  ),
  FlarePluginFormIssue.tooManyItems =>
    strings.pluginFormTooManyItems.replaceAll(
      '{n}',
      '${input == null ? 1 : flarePluginMaxItems(input)}',
    ),
  _ => strings.pluginFormInvalid,
};

/// `{length}/{max}` under a text or textarea.
String? flarePluginCounter(FlarePluginInput input, Object? draft) {
  if (input.kind != FlarePluginInputKind.text &&
      input.kind != FlarePluginInputKind.textarea)
    return null;
  // R6: only a declared limit ≤ 200, and only once something is typed.
  final limit = input.maxLength;
  final length = _codePoints('${draft ?? ''}');
  return flarePluginShowsCounter(limit, length) ? '$length/$limit' : null;
}

// ── money input (moneyInput) ───────────────────────────────────────────────

/// Fraction digits of a money input: its scale, 2 when absent.
int flarePluginMoneyScale(FlarePluginInput input) {
  final scale = input.money?.scale;
  return scale != null && scale >= 0 && scale <= 18 ? scale : 2;
}

/// What a money field holds once typed (spec moneyInput.typed): the locale's
/// decimal separator, when it is not ".", becomes "." so a comma-decimal
/// keypad (de_DE, fr_FR) enters fractions; the protocol only reads ".".
String flarePluginMoneyTyped(String text, String decimalSeparator) =>
    decimalSeparator.isEmpty || decimalSeparator == '.'
    ? text
    : text.replaceAll(decimalSeparator, '.');

/// Languages that write a decimal comma (CLDR), Switzerland aside.
const _decimalCommaLanguages = {
  'af', 'az', 'be', 'bg', 'bs', 'ca', 'cs', 'da', 'de', 'el', 'es', 'et', //
  'eu', 'fi', 'fo', 'fr', 'gl', 'hr', 'hu', 'hy', 'id', 'is', 'it', 'ka', //
  'kk', 'ky', 'lt', 'lv', 'mk', 'mn', 'nb', 'nl', 'nn', 'no', 'pl', 'pt', //
  'ro', 'ru', 'sk', 'sl', 'sq', 'sr', 'sv', 'tr', 'uk', 'uz', 'vi',
};

/// The decimal separator of a locale ("." when unknown): what a money field
/// maps to "." ([flarePluginMoneyTyped]).
String flarePluginDecimalSeparator(
  String? languageCode, [
  String? countryCode,
]) {
  if (languageCode == null || countryCode == 'CH') return '.';
  return _decimalCommaLanguages.contains(languageCode) ? ',' : '.';
}

/// The amount typed, as the protocol writes decimals: spaces gone, leading
/// zeros of the whole part dropped (one kept), a leading `.` gets a `0`, a
/// trailing `.` goes. Anything else is left for the check to refuse.
String flarePluginMoneyAmount(String typed) {
  var text = typed.replaceAll(RegExp(r'\s+'), '');
  if (text.startsWith('.')) text = '0$text';
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  final at = text.indexOf('.');
  final whole = at < 0 ? text : text.substring(0, at);
  final rest = at < 0 ? '' : text.substring(at);
  final trimmed = RegExp(r'^\d+$').hasMatch(whole)
      ? whole.replaceFirst(RegExp(r'^0+(?=\d)'), '')
      : whole;
  return '$trimmed$rest';
}

/// A decimal the protocol accepts: no sign or exponent, no leading zero, at
/// most 30 whole and [scale] fraction digits.
bool flarePluginIsDecimal(String amount, int scale) {
  final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(amount);
  if (match == null) return false;
  final whole = match.group(1)!;
  final fraction = match.group(2);
  return whole.length <= 30 &&
      (whole == '0' || !whole.startsWith('0')) &&
      (fraction == null || fraction.length <= scale);
}

/// The order of two decimals [flarePluginIsDecimal] accepts: -1, 0 or 1.
int flarePluginCompareDecimal(String a, String b) {
  (String, String) split(String s) {
    final at = s.indexOf('.');
    return at < 0
        ? (s, '')
        : (
            s.substring(0, at),
            s.substring(at + 1).replaceFirst(RegExp(r'0+$'), ''),
          );
  }

  final (aw, af) = split(a);
  final (bw, bf) = split(b);
  if (aw.length != bw.length) return aw.length < bw.length ? -1 : 1;
  final whole = aw.compareTo(bw);
  if (whole != 0) return whole.sign;
  final width = af.length > bf.length ? af.length : bf.length;
  return af.padRight(width, '0').compareTo(bf.padRight(width, '0')).sign;
}

/// The light check of a money draft: what the core SDK will say.
FlarePluginFormIssue? flarePluginCheckMoney(
  FlarePluginInput input,
  Object? draft,
) {
  final amount = flarePluginMoneyAmount(draft is String ? draft : '');
  if (amount.isEmpty) {
    return input.required ? FlarePluginFormIssue.required : null;
  }
  final rules = input.money;
  if (!flarePluginIsDecimal(amount, flarePluginMoneyScale(input)) ||
      rules?.currency == null) {
    return FlarePluginFormIssue.invalidType;
  }
  if (rules!.min != null && flarePluginCompareDecimal(amount, rules.min!) < 0) {
    return FlarePluginFormIssue.outOfRange;
  }
  if (rules.max != null && flarePluginCompareDecimal(amount, rules.max!) > 0) {
    return FlarePluginFormIssue.outOfRange;
  }
  return null;
}
