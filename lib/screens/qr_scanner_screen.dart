import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/app_icons.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.scanMerchantCode),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              if (barcodes.isNotEmpty) {
                final String? code = barcodes.first.rawValue;
                if (code != null) {
                  // Nettoyer pour s'assurer que c'est un code marchand valide (ex: chiffres uniquement)
                  String cleanCode = code.replaceAll(RegExp(r'\D'), '');
                  if (cleanCode.isNotEmpty) {
                    Navigator.of(context).pop(cleanCode);
                  } else {
                    Navigator.of(context).pop(code);
                  }
                }
              }
            },
          ),
          // PALETTE VOLONTAIREMENT FIGÉE (règle 5) : la surimpression de scan
          // est posée sur le flux caméra, pas sur une surface du thème. Le
          // blanc et le noir translucide restent le seul couple lisible quelle
          // que soit l'image filmée ; les jetons clair/sombre n'ont aucun sens
          // ici et rendraient le cadre invisible sur une scène claire.
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(AppIcons.qrScan, color: Colors.white54, size: 60),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: AppSpacing.xxl,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Text(
                  l10n.placeQrCodeInFrame,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
