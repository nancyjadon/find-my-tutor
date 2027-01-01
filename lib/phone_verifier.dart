import 'dart:math';

/// Sends a code to a mobile number and checks the code the user enters.
///
/// A launch version must send and check codes on a server through an SMS
/// provider. The app itself must never know the code.
abstract interface class PhoneVerifier {
  /// Sends a new code to [phone], replacing any earlier one.
  ///
  /// Returns the code only when it has to be shown on screen because no text
  /// message was sent, as in the preview. Otherwise returns null.
  Future<String?> sendCode(String phone);

  Future<CodeCheck> checkCode(String phone, String code);
}

enum CodeCheck { correct, wrong, expired }

/// Preview stand-in that sends no text message, so it does not prove that the
/// user owns the number.
class DemoPhoneVerifier implements PhoneVerifier {
  static const _validFor = Duration(minutes: 10);
  static const _maximumAttempts = 5;

  final _random = Random.secure();
  String? _phone;
  String? _code;
  DateTime _expiresAt = DateTime(0);
  int _attempts = 0;

  @override
  Future<String?> sendCode(String phone) async {
    _phone = phone;
    _code = _random.nextInt(1000000).toString().padLeft(6, '0');
    _expiresAt = DateTime.now().add(_validFor);
    _attempts = 0;
    return _code;
  }

  @override
  Future<CodeCheck> checkCode(String phone, String code) async {
    if (_code == null ||
        phone != _phone ||
        _attempts >= _maximumAttempts ||
        DateTime.now().isAfter(_expiresAt)) {
      return CodeCheck.expired;
    }
    _attempts++;
    if (code != _code) return CodeCheck.wrong;
    _code = null;
    return CodeCheck.correct;
  }
}
