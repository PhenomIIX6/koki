import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class Security {
  static String newSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hashPin(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt|$pin')).toString();

  static bool verifyPin(String pin, String salt, String hash) =>
      hashPin(pin, salt) == hash;
}
