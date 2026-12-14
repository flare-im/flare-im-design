import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_link_mismatch.dart';

// DoD 32 —— spec/security-boundary.json 的向量表。每条恶意向量都是攻击者能塞进
// 消息里的字符串;四端跑同一批 id,tooling/check-security-boundary.mjs 会在某一端
// 不再验某条时报红。
void main() {
  const hostile = <String, String>{
    'javascript.plain': 'javascript:alert(1)',
    'javascript.uppercase': 'JaVaScRiPt:alert(1)',
    'javascript.leadingSpace': '   javascript:alert(1)',
    'javascript.embeddedTab': 'java\tscript:alert(1)',
    'javascript.embeddedNewline': 'java\nscript:alert(1)',
    'data.html': 'data:text/html,<script>alert(1)</script>',
    'data.base64': 'data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==',
    'vbscript': 'vbscript:msgbox(1)',
    'file': 'file:///etc/passwd',
    'blob': 'blob:https://evil.example/9b2d',
    'about': 'about:blank',
    'empty': '',
    'whitespace': '   ',
    'notAUrl': 'just some text',
  };

  const allowed = <String, String>{
    'http': 'http://example.com/path?q=1',
    'https': 'https://example.com/path#anchor',
    'schemeless': 'example.com/path',
    'schemelessWithPort': 'example.com:8443/path',
  };

  test('每条恶意向量都被拒', () {
    hostile.forEach((id, input) {
      expect(safeExternalUrl(input), isNull, reason: id);
      expect(isSafeExternalUrl(input), isFalse, reason: id);
    });
  });

  test('普通网址放行', () {
    allowed.forEach((id, input) {
      expect(isSafeExternalUrl(input), isTrue, reason: id);
    });
  });

  test('不带 scheme 的按 https 读,带 scheme 的绝不被救', () {
    expect(safeExternalUrl('example.com'), 'https://example.com');
    expect(safeExternalUrl('javascript:alert(1)'), isNull);
  });

  test('check host labels inside captions without disclosing private URLs', () {
    const url = 'https://user:password@notes.example.com/path?secret=1';
    expect(
      FlareLinkMismatch.check(url, [
        '版本 v1.2 · HTTPS://NOTES.EXAMPLE.COM.:443/',
        'Ann <ann@mail.example.com>',
      ]),
      isNull,
    );
    expect(
      FlareLinkMismatch.check('https://www.example.com/', ['example.com']),
      isNull,
    );
    expect(
      FlareLinkMismatch.check('https://example.com.other.test/', [
        'example.com',
      ])?.destination,
      'example.com.other.test',
    );
    final warning = FlareLinkMismatch.check(url, [
      'Hiking · notes.example.com:9443/details',
    ]);
    expect(warning?.source, 'notes.example.com:9443');
    expect(warning?.destination, 'notes.example.com');
    expect(
      FlareLinkMismatch.check(url, ['来源：（gifts.invalid）'])?.source,
      'gifts.invalid',
    );
  });

  test(
    'file and framework names are not sites, so they never block a link',
    () {
      for (final label in ['Node.js', 'README.md', 'pubspec.yaml', 'main.rs']) {
        expect(
          FlareLinkMismatch.check('https://nodejs.org/en', [label]),
          isNull,
          reason: label,
        );
      }
      expect(
        FlareLinkMismatch.check('https://nodejs.org/en', ['paypal.com']),
        isNotNull,
      );
    },
  );

  test('null 不抛异常', () {
    expect(safeExternalUrl(null), isNull);
    expect(isSafeExternalUrl(null), isFalse);
  });
}
