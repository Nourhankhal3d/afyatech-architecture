import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/PaymentModule/External/webhook_receiver.dart';

void main() {
  const secret = 's3cret';
  const body = '{"bookingId":"b1","status":"paid"}';
  final signature = Hmac(
    sha256,
    utf8.encode(secret),
  ).convert(utf8.encode(body)).toString();
  final receiver = WebhookReceiver(secret);

  test('accepts a correctly signed callback', () {
    expect(receiver.isSignatureValid(body, signature), isTrue);
  });

  test('rejects a modified body', () {
    expect(
      receiver.isSignatureValid(
        '{"bookingId":"b1","status":"failed"}',
        signature,
      ),
      isFalse,
    );
  });

  test('rejects a wrong or empty signature', () {
    expect(receiver.isSignatureValid(body, 'abc'), isFalse);
    expect(receiver.isSignatureValid(body, ''), isFalse);
  });
}
