
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/qr_session_service.dart';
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

  int _remainingSeconds = 30;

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
          _remainingSeconds = 30;
          _lastIssuedAt = null;
          _isLoading = false;
        });

        return;
      }

      final issuedValue = data['issuedAt'];

      final issuedAt = issuedValue is Timestamp
          ? issuedValue.toDate()
          : DateTime.now();

      final elapsed =
          DateTime.now().difference(issuedAt).inSeconds;

      final safeElapsed = elapsed < 0 ? 0 : elapsed;

      setState(() {
        _token = data['token'] as String;
        _isActive = true;
        _lastIssuedAt = issuedAt;
        _remainingSeconds = 30 - (safeElapsed % 30);
        _isLoading = false;
      });

      // Jika halaman dibuka kembali setelah 30 detik,
      // segera perbarui token.
      if (safeElapsed >= 30) {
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
        _remainingSeconds = 30;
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
        _remainingSeconds = 30;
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

    final elapsed = DateTime.now()
        .difference(_lastIssuedAt!)
        .inSeconds;

    if (elapsed >= 30) {
      _rotateToken();
      return;
    }

    final remaining = 30 - elapsed;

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
        _remainingSeconds = 30;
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
        title: const Text('Kelola Sesi QR'),
        backgroundColor: const Color(0xFF008C8C),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nama Acara',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.eventName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'ID Acara: ${widget.eventId}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Pilih Jenis Sesi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'masuk',
                  label: Text('Absen Masuk'),
                  icon: Icon(Icons.login),
                ),
                ButtonSegment(
                  value: 'pulang',
                  label: Text('Absen Pulang'),
                  icon: Icon(Icons.logout),
                ),
              ],
              selected: {_jenis},
              onSelectionChanged: (selection) {
                _changeSession(selection.first);
              },
            ),

            const SizedBox(height: 20),

            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _buildQrContent(),
              ),
            ),
          ],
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
          const Icon(
            Icons.qr_code_2,
            size: 80,
            color: Colors.grey,
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada sesi QR yang aktif.',
            style: TextStyle(fontSize: 15),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _openSession,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Buka Sesi QR'),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.circle,
              color: Colors.green,
              size: 12,
            ),
            const SizedBox(width: 8),
            Text(
              'Sesi ${_jenis == 'masuk' ? 'Masuk' : 'Pulang'} Aktif',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: QrImageView(
            data: _buildQrData(),
            version: QrVersions.auto,
            size: 230,
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
        ),

        const SizedBox(height: 20),

        const Text(
          'QR Code berikutnya akan muncul dalam',
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 8),

        Text(
          '$_remainingSeconds detik',
          style: const TextStyle(
            fontSize: 28,
            color: Color(0xFF008C8C),
            fontWeight: FontWeight.bold,
          ),
        ),

        if (_isRotating)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Memperbarui QR Code...',
              style: TextStyle(color: Colors.grey),
            ),
          ),

        const SizedBox(height: 20),

        const Text(
          'Tampilkan QR ini kepada peserta di lokasi acara.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),

        const SizedBox(height: 20),

        OutlinedButton.icon(
          onPressed: _closeSession,
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Tutup Sesi QR'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
          ),
        ),
      ],
    );
  }
}
