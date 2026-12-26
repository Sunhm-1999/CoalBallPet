import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'pet_share_invitation_code.dart';
import 'pet_share_scanner.dart';

/// Production scanner that reads the documented pet-share QR payload.
final class MobileScannerPetShareScannerBuilder
    implements PetShareScannerBuilder {
  const MobileScannerPetShareScannerBuilder();

  @override
  Widget build(ValueChanged<String> onInvitation) {
    return _MobileScannerPetShareScanner(onInvitation: onInvitation);
  }
}

class _MobileScannerPetShareScanner extends StatefulWidget {
  const _MobileScannerPetShareScanner({required this.onInvitation});

  final ValueChanged<String> onInvitation;

  @override
  State<_MobileScannerPetShareScanner> createState() =>
      _MobileScannerPetShareScannerState();
}

class _MobileScannerPetShareScannerState
    extends State<_MobileScannerPetShareScanner> {
  bool _handled = false;

  void _handleDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;
      if (rawValue == null) continue;
      final invitationCode = PetShareInvitationCode.tryParse(rawValue);
      if (invitationCode == null) continue;
      _handled = true;
      widget.onInvitation(invitationCode);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      fit: BoxFit.cover,
      onDetect: _handleDetect,
      placeholderBuilder: (_) => const ColoredBox(color: Color(0xFF080808)),
      errorBuilder: (_, _) => const ColoredBox(color: Color(0xFF080808)),
    );
  }
}
