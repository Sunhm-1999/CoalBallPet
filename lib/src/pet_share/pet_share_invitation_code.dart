final class PetShareInvitationCode {
  const PetShareInvitationCode._();

  static final RegExp _codePattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// Extracts the opaque invitation code from the documented QR payload.
  ///
  /// The QR payload must be `furball-home://pet-share?v=1&invitationCode=...`.
  static String? tryParse(String rawValue) {
    final uri = Uri.tryParse(rawValue.trim());
    if (uri == null ||
        uri.scheme != 'furball-home' ||
        uri.host != 'pet-share' ||
        uri.queryParameters['v'] != '1') {
      return null;
    }
    final codes = uri.queryParametersAll['invitationCode'];
    if (codes == null || codes.length != 1) return null;
    final code = codes.single;
    return _codePattern.hasMatch(code) ? code : null;
  }
}
