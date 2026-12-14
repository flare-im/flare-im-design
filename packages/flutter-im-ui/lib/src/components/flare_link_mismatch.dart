import 'package:flutter/material.dart';

import '../models/url_safety.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_modal.dart';

/// A sender can supply a site label or link text independently of the URL.
/// Compare whole hosts, including non-default ports. Never echo query strings
/// or credentials in the warning, or send a mismatched URL to the host.
class FlareLinkMismatch {
  const FlareLinkMismatch._(this.source, this.destination);

  final String source;
  final String destination;

  static String _address(Uri uri) => uri
      .replace(userInfo: '', host: uri.host.replaceFirst(RegExp(r'\.$'), ''))
      .authority;

  static final _separator = RegExp(r'''[\s·，。；：、！？（）《》“”<>()"',;|]+''');
  static final _host = RegExp(
    r'^(?:[a-z0-9%-]+\.)+(?:[a-z]{2,}|xn--[a-z0-9-]+|%[a-f0-9%]+)\.?$'
    r'|^(?:\d{1,3}\.){3}\d{1,3}$',
  );
  // A file or framework name ("Node.js", "README.md") is not a site; the
  // warning blocks the link, so it must not fire on these.
  static final _fileName = RegExp(
    r'\.(?:c|cpp|dart|go|h|java|js|json|jsx|kt|md|mjs|py|rb|rs|sh|swift|ts|tsx|txt|ya?ml)$',
    caseSensitive: false,
  );

  // `www.` or another subdomain of the displayed site is the same site;
  // a lookalike such as `example.com.other.test` is not.
  static bool _sameSite(Uri shown, Uri actual) {
    String host(Uri uri) => uri.host.replaceFirst(RegExp(r'\.$'), '');
    final a = host(shown), b = host(actual);
    return (shown.hasPort ? shown.port : null) ==
            (actual.hasPort ? actual.port : null) &&
        (a == b || a.endsWith('.$b') || b.endsWith('.$a'));
  }

  static FlareLinkMismatch? check(String url, Iterable<String?> labels) {
    final target = Uri.parse(url);
    final destination = _address(target);
    // Site labels and link text can include a caption next to the address.
    // Don't treat a version number or an email signature as a site.
    for (final token in labels.whereType<String>().expand(
      (label) => label.split(_separator),
    )) {
      final explicit = token.contains('://');
      if (!explicit && !token.contains('.') && !token.contains(':')) continue;
      if (!explicit && _fileName.hasMatch(token)) continue;
      final normalized = safeExternalUrl(token);
      if (normalized == null) continue;
      final displayed = Uri.parse(normalized);
      if (!explicit &&
          (displayed.userInfo.isNotEmpty ||
              (!_host.hasMatch(displayed.host) &&
                  !displayed.host.contains(':')))) {
        continue;
      }
      if (!_sameSite(displayed, target)) {
        return FlareLinkMismatch._(_address(displayed), destination);
      }
    }
    return null;
  }

  void show(BuildContext context) {
    final strings = FlareAppStrings.of(context);
    final colors = FlareColors.of(context);
    final label = TextStyle(color: colors.textSecondary);
    FlareModal.show<void>(
      context,
      builder: (dialog) => FlareModal(
        title: strings.chatLinkSourceWarning,
        footer: [
          FlareButton(
            label: strings.chatBackToChat,
            onPressed: () => Navigator.of(dialog).pop(),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.chatLinkMismatch),
            const SizedBox(height: FlareSizes.spacingMd),
            Text(strings.chatLinkSource, style: label),
            Text(source, textDirection: TextDirection.ltr),
            const SizedBox(height: FlareSizes.spacingSm),
            Text(strings.chatLinkDestination, style: label),
            Text(destination, textDirection: TextDirection.ltr),
          ],
        ),
      ),
    );
  }
}
