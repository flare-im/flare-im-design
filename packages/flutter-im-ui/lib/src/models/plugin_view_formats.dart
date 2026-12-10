part of 'plugin_view.dart';

// ── vocabulary 2: formats, blocks and the upgrade notice ───────────────────
// spec/plugin-view-vectors.json → formats2, blocks2, moneyInput, upgradeNotice.

/// A count written compact (formats2): the largest unit of [units]
/// (`4:万|8:亿`, `3:K|6:M|9:B`: exponent and suffix pairs) the count reaches,
/// one decimal cut (never rounded up) and a trailing `.0` dropped; below
/// every unit, the count itself.
String flarePluginCompactCount(num count, String units) {
  final whole = count.truncate();
  final sign = whole < 0 ? '-' : '';
  final n = whole.abs();
  final parsed = <({int exponent, String suffix})>[];
  for (final pair in units.split('|')) {
    final at = pair.indexOf(':');
    if (at <= 0) continue;
    final exponent = int.tryParse(pair.substring(0, at));
    final suffix = pair.substring(at + 1);
    if (exponent != null && exponent > 0 && suffix.isNotEmpty) {
      parsed.add((exponent: exponent, suffix: suffix));
    }
  }
  parsed.sort((a, b) => b.exponent.compareTo(a.exponent));
  for (final unit in parsed) {
    final base = BigInt.from(10).pow(unit.exponent);
    if (BigInt.from(n) < base) continue;
    final tenths = (BigInt.from(n) * BigInt.from(10)) ~/ base;
    final text = tenths % BigInt.from(10) == BigInt.zero
        ? '${tenths ~/ BigInt.from(10)}'
        : '${tenths ~/ BigInt.from(10)}.${tenths % BigInt.from(10)}';
    return '$sign$text${unit.suffix}';
  }
  return '$sign$n';
}

/// A duration in the viewer's words (formats2): whole seconds; under a minute
/// the seconds alone, else the largest non-zero unit and, when it is not
/// zero, the next one ("2 小时 5 分钟", "1 天").
String flarePluginDurationText(
  int ms, {
  required String days,
  required String hours,
  required String minutes,
  required String seconds,
}) {
  final total = (ms < 0 ? 0 : ms) ~/ 1000;
  String unit(String template, int n) => template.replaceAll('{n}', '$n');
  if (total < 60) return unit(seconds, total);
  final parts = <(int, String)>[
    (total ~/ 86400, days),
    ((total % 86400) ~/ 3600, hours),
    ((total % 3600) ~/ 60, minutes),
    (total % 60, seconds),
  ];
  final first = parts.indexWhere((part) => part.$1 > 0);
  final next = first + 1 < parts.length ? parts[first + 1] : null;
  return unit(parts[first].$2, parts[first].$1) +
      (next != null && next.$1 > 0 ? ' ${unit(next.$2, next.$1)}' : '');
}

/// The currency symbols the kit writes before an amount (R10); any other
/// code goes after the number ("3 LABPOINT"). One table for every amount.
const Map<String, String> flareCurrencyPrefix = {
  'CNY': '¥',
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'JPY': 'JP¥',
  'HKD': r'HK$',
};
final _plainDecimal = RegExp(r'^(\d+)(?:\.(\d{1,18}))?$');

/// Formats a non-negative decimal with grouped digits and a currency symbol
/// or code. Preserves the fraction as given. Returns null for invalid input.
String? flareCurrencyAmountText(String amount, String currency) {
  final match = _plainDecimal.firstMatch(amount);
  if (match == null) return null;
  final digits = match.group(1)!;
  final whole = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) whole.write(',');
    whole.write(digits[i]);
  }
  final fraction = match.group(2);
  final number = fraction == null ? '$whole' : '$whole.$fraction';
  final code = currency.trim().toUpperCase();
  final prefix = flareCurrencyPrefix[code];
  if (prefix != null) return '$prefix$number';
  return code.isEmpty ? number : '$number $code';
}

/// Applies locale-aware count and duration formats, or a currency format.
/// For other formats, returns the plain text supplied by the engine.
String flarePluginFormatText(
  String text,
  Map<String, Object?>? format,
  FlareStrings strings,
) {
  switch (format?['kind']) {
    case 'money':
      // With a scale the core SDK already wrote the decimal ("-5.00").
      final currency = format!['currency'];
      if (currency is! String || currency.isEmpty || format['scale'] is! num) {
        return text;
      }
      // A leading minus, or the explicit plus of money in, stays in front.
      final sign = text.startsWith('-') || text.startsWith('+') ? text[0] : '';
      final amount = flareCurrencyAmountText(
        text.substring(sign.length),
        currency,
      );
      return amount == null ? text : '$sign$amount';
    case 'count':
      final count = format!['count'];
      return count is num && count.isFinite
          ? flarePluginCompactCount(count, strings.pluginFormatCountUnits)
          : text;
    case 'duration':
      final ms = format!['ms'];
      return ms is num && ms.isFinite
          ? flarePluginDurationText(
              ms.toInt(),
              days: strings.myInviteUnitDays,
              hours: strings.myInviteUnitHours,
              minutes: strings.myInviteUnitMinutes,
              seconds: strings.pluginFormatSeconds,
            )
          : text;
    default:
      return text;
  }
}

/// A step's state as drawn: one of the four, anything else pending.
FlarePluginStepState flarePluginStepState(Object? state) =>
    _enum(FlarePluginStepState.values, state) ?? FlarePluginStepState.pending;

/// A trend's direction as drawn: up, down, anything else flat.
FlarePluginTrendDirection flarePluginTrendDirection(Object? direction) =>
    _enum(FlarePluginTrendDirection.values, direction) ??
    FlarePluginTrendDirection.flat;

/// A banner's tone as drawn: one of the four, anything else info.
FlarePluginBannerTone flarePluginBannerTone(Object? tone) =>
    _enum(FlarePluginBannerTone.values, tone) ?? FlarePluginBannerTone.info;

/// A hero's tone as drawn: one of the four, anything else neutral.
FlarePluginHeroTone flarePluginHeroTone(Object? tone) =>
    _enum(FlarePluginHeroTone.values, tone) ?? FlarePluginHeroTone.neutral;

/// Width over height of an image block's aspect; an unknown one is square.
double flarePluginImageRatio(String aspect) => switch (aspect) {
  '4:3' => 4 / 3,
  '16:9' => 16 / 9,
  '3:4' => 3 / 4,
  _ => 1,
};

/// Whether a QR code has expired: it names an expiry and that instant came.
bool flarePluginQrExpired(int? expiresAtMs, int nowMs) =>
    expiresAtMs != null && expiresAtMs <= nowMs;

/// How long until the code expires; null without an expiry or once expired.
int? flarePluginQrRefreshMs(int? expiresAtMs, int nowMs) =>
    expiresAtMs != null && expiresAtMs > nowMs ? expiresAtMs - nowMs : null;

/// A donut's slices: every point with a positive value, its start and sweep
/// as fractions of the sum of those values, in point order.
List<({int index, double start, double sweep})> flarePluginDonutSlices(
  List<double> values,
) {
  final shown = [
    for (var i = 0; i < values.length; i += 1)
      if (values[i].isFinite && values[i] > 0) (index: i, value: values[i]),
  ];
  final total = shown.fold<double>(0, (sum, point) => sum + point.value);
  if (!(total > 0)) return const [];
  var start = 0.0;
  return [
    for (final point in shown)
      () {
        final slice = (
          index: point.index,
          start: start,
          sweep: point.value / total,
        );
        start += slice.sweep;
        return slice;
      }(),
  ];
}

/// Whether a chart has anything to draw: some series has a point.
bool flarePluginChartHasPoints(List<FlarePluginChartSeries> series) =>
    series.any((s) => s.points.isNotEmpty);

/// The value range a bar or line chart shows (the same rule as the Vue kit's
/// chart geometry): it always holds 0, and its ends are 1, 2, 2.5 or 5 × 10ⁿ.
({double min, double max, bool flat}) flarePluginChartDomain(
  Iterable<double> values,
) {
  double nice(double value) {
    if (!(value > 0) || !value.isFinite) return 0;
    final magnitude = math.pow(10, (math.log(value) / math.ln10).floor());
    final fraction = ((value / magnitude) * 1e9).round() / 1e9;
    final step = fraction <= 1
        ? 1
        : fraction <= 2
        ? 2
        : fraction <= 2.5
        ? 2.5
        : fraction <= 5
        ? 5
        : 10;
    return (step * magnitude).toDouble();
  }

  var high = 0.0, low = 0.0;
  for (final value in values) {
    if (!value.isFinite) continue;
    if (value > high) high = value;
    if (value < low) low = value;
  }
  final max = nice(high);
  final min = low < 0 ? -nice(-low) : 0.0;
  if (max == min) return (min: 0.0, max: 1.0, flat: true);
  return (min: min, max: max, flat: false);
}

/// The blocks in reading order with every section's children after it
/// (blocks2.flatten); [section] is the index of the heading a child belongs
/// to.
List<({FlarePluginBlock block, int? section})> flarePluginFlatBlocks(
  List<FlarePluginBlock> blocks,
) {
  final out = <({FlarePluginBlock block, int? section})>[];
  for (final block in blocks) {
    out.add((block: block, section: null));
    if (block is FlarePluginSectionBlock) {
      final at = out.length - 1;
      for (final child in block.blocks) {
        if (child is! FlarePluginSectionBlock) {
          out.add((block: child, section: at));
        }
      }
    }
  }
  return out;
}

/// What the engine's update.plugin_upgrade_status answers for a
/// placeholder's minBuild.
@immutable
class FlarePluginUpgradeStatus {
  const FlarePluginUpgradeStatus({required this.available, this.build});
  factory FlarePluginUpgradeStatus.fromJson(Map<String, Object?> json) =>
      FlarePluginUpgradeStatus(
        available: _bool(json['available']),
        build: _optInt(json['build']),
      );

  /// A build at least minBuild is offered to this device.
  final bool available;
  final int? build;
}

/// Where an upgrade notice sits.
enum FlarePluginUpgradeVariant { card, entry, page }

/// What an upgrade notice offers (upgradeNotice).
enum FlarePluginUpgradeMode { update, notAvailable, description }

/// [FlarePluginUpgradeMode.update] when a newer build is offered and the host
/// has an update handler; [FlarePluginUpgradeMode.notAvailable] when the
/// status says no build for this device; otherwise
/// [FlarePluginUpgradeMode.description].
FlarePluginUpgradeMode flarePluginUpgradeMode(
  FlarePluginUpgradeStatus? status, {
  required bool canUpdate,
}) {
  if (status?.available == true) {
    return canUpdate
        ? FlarePluginUpgradeMode.update
        : FlarePluginUpgradeMode.description;
  }
  return status == null
      ? FlarePluginUpgradeMode.description
      : FlarePluginUpgradeMode.notAvailable;
}
