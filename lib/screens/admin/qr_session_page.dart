import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/qr_session_service.dart';
import '../../theme/app_colors.dart';
import 'attendance_recap_page.dart';

class QrSessionPage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const QrSessionPage({
    super.key,
    required this.eventId,
    required this.eventName,
  });

  @override
  State<QrSessionPage> createState() => _QrSessionPageState();
}

class _QrSessionPageState extends State<QrSessionPage> {
  String _jenis = 'masuk';
  String? _token;

  bool _isActive = false;
  bool _isLoading = true;
  bool _isRotating = false;

  int _remainingSeconds = 15;

  DateTime? _lastIssuedAt;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _loadSession();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateCountdown(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Mengambil sesi QR yang sebelumnya tersimpan di Firestore.
  Future<void> _loadSession() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final data = await QrSessionService.instance.getSession(
        eventId: widget.eventId,
        jenis: _jenis,
      );

      if (!mounted) return;

      if (data == null ||
          data['status'] != 'aktif' ||
          data['token'] is! String) {
        setState(() {
          _token = null;
          _isActive = false;
          _remainingSeconds = 15;
          _lastIssuedAt = null;
          _isLoading = false;
        });

        return;
      }

      final issuedValue = data['issuedAt'];

      final issuedAt = issuedValue is Timestamp
          ? issuedValue.toDate()
          : DateTime.now();

      final elapsed = DateTime.now().difference(issuedAt).inSeconds;

      final safeElapsed = elapsed < 0 ? 0 : elapsed;

      setState(() {
        _token = data['token'] as String;
        _isActive = true;
        _lastIssuedAt = issuedAt;
        _remainingSeconds = 15 - (safeElapsed % 15);
        _isLoading = false;
      });

      // Jika halaman dibuka kembali setelah 30 detik, segera perbarui token.
      if (safeElapsed >= 15) {
        _rotateToken();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _isActive = false;
      });

      _showMessage('Gagal mengambil sesi QR: $e');
    }
  }

  // Membuka sesi QR baru.
  Future<void> _openSession() async {
    final jenis = _jenis;

    setState(() {
      _isLoading = true;
    });

    try {
      final token = await QrSessionService.instance.openSession(
        eventId: widget.eventId,
        jenis: jenis,
      );

      if (!mounted) return;

      setState(() {
        _token = token;
        _isActive = true;
        _isLoading = false;
        _remainingSeconds = 15;
        _lastIssuedAt = DateTime.now();
      });

      _showMessage(
        'Sesi ${jenis == 'masuk' ? 'masuk' : 'pulang'} berhasil dibuka.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Gagal membuka sesi QR: $e');
    }
  }

  // Memperbarui token QR setiap 30 detik.
  Future<void> _rotateToken() async {
    if (!_isActive || _isRotating) return;

    final jenis = _jenis;

    setState(() {
      _isRotating = true;
    });

    try {
      final token = await QrSessionService.instance.rotateToken(
        eventId: widget.eventId,
        jenis: jenis,
      );

      if (!mounted || jenis != _jenis) return;

      setState(() {
        _token = token;
        _lastIssuedAt = DateTime.now();
        _remainingSeconds = 15;
        _isActive = true;
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage('Gagal memperbarui QR: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isRotating = false;
        });
      }
    }
  }

  // Menghitung mundur dan memanggil rotasi token.
  void _updateCountdown() {
    if (!_isActive || _isRotating || _lastIssuedAt == null) {
      return;
    }

    final elapsed = DateTime.now().difference(_lastIssuedAt!).inSeconds;

    if (elapsed >= 15) {
      _rotateToken();
      return;
    }

    final remaining = 15 - elapsed;

    if (mounted) {
      setState(() {
        _remainingSeconds = remaining;
      });
    }
  }

  // Menutup sesi QR setelah admin mengonfirmasi.
  Future<void> _closeSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tutup Sesi QR?'),
        content: const Text(
          'QR Code tidak dapat digunakan lagi setelah sesi ditutup. '
          'Apakah Anda yakin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tutup Sesi'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final jenis = _jenis;

    setState(() {
      _isLoading = true;
    });

    try {
      await QrSessionService.instance.closeSession(
        eventId: widget.eventId,
        jenis: jenis,
      );

      if (!mounted) return;

      setState(() {
        _token = null;
        _isActive = false;
        _isLoading = false;
        _remainingSeconds = 15;
        _lastIssuedAt = null;
      });

      _showMessage('Sesi QR berhasil ditutup.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Gagal menutup sesi QR: $e');
    }
  }

  // Memilih sesi masuk atau pulang.
  Future<void> _changeSession(String jenis) async {
    if (_jenis == jenis) return;

    setState(() {
      _jenis = jenis;
      _token = null;
      _isActive = false;
      _isLoading = true;
      _remainingSeconds = 30;
      _lastIssuedAt = null;
    });

    await _loadSession();
  }

  // Membentuk isi QR Code.
  String _buildQrData() {
    return jsonEncode({
      'app': 'SeminarAttend',
      'eventId': widget.eventId,
      'sessionId': '${widget.eventId}_$_jenis',
      'jenis': _jenis,
      'token': _token,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        elevation: 0,
        title: const Text('Kelola Sesi QR', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.people_alt_outlined),
            tooltip: 'Rekap Kehadiran',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AttendanceRecapPage(
                    eventId: widget.eventId,
                    eventName: widget.eventName,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Kartu Informasi Acara Ringkas
                  Card(
                    color: Colors.white,
                    elevation: 2,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event, color: primaryColor, size: 20),
                              const SizedBox(width: 8),
                              const Text(
                                'Nama Acara',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.eventName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'ID Acara: ${widget.eventId}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                                color: Colors.black54,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Segmented Button Pemilih Jenis Sesi
                  const Text(
                    'Pilih Jenis Sesi Absensi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),

                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'masuk',
                        label: Text('Absen Masuk', style: TextStyle(fontWeight: FontWeight.bold)),
                        icon: Icon(Icons.login),
                      ),
                      ButtonSegment(
                        value: 'pulang',
                        label: Text('Absen Pulang', style: TextStyle(fontWeight: FontWeight.bold)),
                        icon: Icon(Icons.logout),
                      ),
                    ],
                    selected: {_jenis},
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return primaryColor.withValues(alpha: 0.15);
                        }
                        return Colors.white;
                      }),
                      foregroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return primaryColor;
                        }
                        return Colors.black54;
                      }),
                    ),
                    onSelectionChanged: (selection) {
                      _changeSession(selection.first);
                    },
                  ),

                  const SizedBox(height: 24),

                  // Area Utama QR Code
                  Card(
                    color: Colors.white,
                    elevation: 3,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: _buildQrContent(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrContent() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!_isActive || _token == null) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.qr_code_2,
              size: 80,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum ada sesi QR yang aktif.',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            'Tekan tombol di bawah untuk membuka sesi QR dan menampilkan kode absen bagi peserta.',
            style: TextStyle(fontSize: 13, color: Colors.black54),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _openSession,
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.play_arrow),
            label: Text('Buka Sesi QR ${_jenis == 'masuk' ? 'Masuk' : 'Pulang'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ],
      );
    }

    // Hitung progress 0.0 - 1.0 untuk countdown bar
    final progress = _remainingSeconds / 15.0;

    return Column(
      children: [
        // Lencana Status Aktif (Active Badge)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.green.shade300),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Sesi ${_jenis == 'masuk' ? 'Masuk' : 'Pulang'} Aktif',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Frame QR Code Premium
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: QrImageView(
            data: _buildQrData(),
            version: QrVersions.auto,
            size: 230,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
        ),

        const SizedBox(height: 24),

        // Countdown Meter & Visual Progress Bar
        const Text(
          'QR Code otomatis diperbarui dalam:',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),

        const SizedBox(height: 6),

        Text(
          '$_remainingSeconds detik',
          style: const TextStyle(
            fontSize: 30,
            color: primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),

        // Progress Bar Hitung Mundur
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 8,
            width: 220,
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(
                _remainingSeconds <= 3 ? Colors.red : primaryColor,
              ),
            ),
          ),
        ),

        if (_isRotating)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Memperbarui kode QR...',
              style: TextStyle(color: primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),

        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.black54),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Tampilkan QR ini kepada peserta di lokasi acara.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Tombol Tutup Sesi QR (Danger Button)
        OutlinedButton.icon(
          onPressed: _closeSession,
          icon: const Icon(Icons.stop_circle_outlined, size: 18),
          label: const Text('Tutup Sesi QR', style: TextStyle(fontWeight: FontWeight.bold)),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Colors.red),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }
}
