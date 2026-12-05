import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Verifies that a payment callback really comes from the gateway (SEC-4).
/// Uses HMAC-SHA256 over the raw body; a gateway with another scheme overrides this check.
class WebhookReceiver {
  WebhookReceiver(this._secret);

  final String _secret;

  bool isSignatureValid(String rawBody, String signatureHex) {
    final expected = Hmac(
      sha256,
      utf8.encode(_secret),
    ).convert(utf8.encode(rawBody)).toString();
    return _constantTimeEquals(expected, signatureHex.toLowerCase());
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
