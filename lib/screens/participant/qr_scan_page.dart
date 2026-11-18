
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  late final MobileScannerController _scannerController;

  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [
        BarcodeFormat.qrCode,
      ],
    );
  }

  @override
  void dispose() {
    unawaited(_scannerController.dispose());
    super.dispose();
  }

  // Membaca hasil pemindaian QR.
  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;

      if (rawValue == null || rawValue.isEmpty) {
        continue;
      }

      _processQrCode(rawValue);
      break;
    }
  }

  // Memeriksa format QR SeminarAttend.
  void _processQrCode(String rawValue) {
    try {
      final decoded = jsonDecode(rawValue);

      if (decoded is! Map) {
        throw const FormatException(
          'Format QR tidak valid.',
        );
      }

      final payload = Map<String, dynamic>.from(decoded);

      final app = payload['app'];
      final eventId = payload['eventId'];
      final sessionId = payload['sessionId'];
      final jenis = payload['jenis'];
      final token = payload['token'];

      // Memeriksa identitas aplikasi.
      if (app != 'SeminarAttend') {
        throw const FormatException(
          'QR bukan milik aplikasi SeminarAttend.',
        );
      }

      // Memeriksa kelengkapan data.
      if (eventId is! String ||
          eventId.isEmpty ||
          sessionId is! String ||
          jenis is! String ||
          token is! String) {
        throw const FormatException(
          'Informasi QR tidak lengkap.',
        );
      }

      // Memeriksa jenis sesi.
      if (jenis != 'masuk' && jenis != 'pulang') {
        throw const FormatException(
          'Jenis sesi QR tidak dikenal.',
        );
      }

      // Memastikan ID sesi sesuai dengan acara.
      if (sessionId != '${eventId}_$jenis') {
        throw const FormatException(
          'ID sesi QR tidak sesuai.',
        );
      }

      // Token yang dibuat pada F05 memiliki panjang 22 karakter.
      if (token.length != 22) {
        throw const FormatException(
          'Token QR tidak valid.',
        );
      }

      if (!mounted) return;

      setState(() {
        _isProcessing = true;
        _errorMessage = null;
      });

      // Mengirim data QR ke halaman sebelumnya.
      // Validasi keabsahan token akan dikerjakan pada F07.
      Navigator.pop<Map<String, dynamic>>(
        context,
        payload,
      );
    } on FormatException catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Terjadi kesalahan saat membaca QR.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Pindai QR Code'),
        backgroundColor: const Color(0xFF008C8C),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              _scannerController.toggleTorch();
            },
            icon: const Icon(Icons.flash_on),
            tooltip: 'Lampu kilat',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Tampilan kamera.
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
          ),

          // Bingkai pemindaian.
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFF00D6C8),
                  width: 4,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          // Instruksi pemindaian.
          Positioned(
            left: 20,
            right: 20,
            bottom: 45,
            child: Column(
              children: [
                if (_errorMessage != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade700,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                      ),
                    ),
                  ),

                const Text(
                  'Arahkan kamera ke QR Code SeminarAttend',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Pastikan QR Code terlihat jelas di dalam bingkai.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
