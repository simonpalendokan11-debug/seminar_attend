import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/event_service.dart';
import '../../theme/app_colors.dart';

class EditEventPage extends StatefulWidget {
  final String eventId;
  final Map<String, dynamic> data;

  const EditEventPage({
    super.key,
    required this.eventId,
    required this.data,
  });

  @override
  State<EditEventPage> createState() => _EditEventPageState();
}

class _EditEventPageState extends State<EditEventPage> {
  final _namaController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final _lokasiController = TextEditingController();

  DateTime? _tanggal;
  TimeOfDay? _waktuMulai;
  TimeOfDay? _waktuSelesai;

  String _status = 'terjadwal';
  bool _isSaving = false;

  final List<String> _statusOptions = [
    'draf',
    'terjadwal',
    'berlangsung',
    'selesai',
    'dibatalkan',
  ];

  @override
  void initState() {
    super.initState();

    // Mengisi formulir dengan data acara yang sudah tersimpan.
    _namaController.text =
        widget.data['namaAcara']?.toString() ?? '';

    _deskripsiController.text =
        widget.data['deskripsi']?.toString() ?? '';

    _lokasiController.text =
        widget.data['lokasi']?.toString() ?? '';

    final tanggalData = widget.data['tanggal'];
    final mulaiData = widget.data['waktuMulai'];
    final selesaiData = widget.data['waktuSelesai'];

    if (tanggalData is Timestamp) {
      _tanggal = tanggalData.toDate().toLocal();
    }

    if (mulaiData is Timestamp) {
      final date = mulaiData.toDate().toLocal();
      _waktuMulai = TimeOfDay.fromDateTime(date);
    }

    if (selesaiData is Timestamp) {
      final date = selesaiData.toDate().toLocal();
      _waktuSelesai = TimeOfDay.fromDateTime(date);
    }

    final statusData = widget.data['status'];

    if (_statusOptions.contains(statusData)) {
      _status = statusData;
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _deskripsiController.dispose();
    _lokasiController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _pilihTanggal() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _tanggal ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected != null) {
      setState(() {
        _tanggal = selected;
      });
    }
  }

  Future<void> _pilihWaktuMulai() async {
    final selected = await showTimePicker(
      context: context,
      initialTime:
      _waktuMulai ?? const TimeOfDay(hour: 9, minute: 0),
    );

    if (selected != null) {
      setState(() {
        _waktuMulai = selected;
      });
    }
  }

  Future<void> _pilihWaktuSelesai() async {
    final selected = await showTimePicker(
      context: context,
      initialTime:
      _waktuSelesai ?? const TimeOfDay(hour: 12, minute: 0),
    );

    if (selected != null) {
      setState(() {
        _waktuSelesai = selected;
      });
    }
  }

  Future<void> _simpanPerubahan() async {
    final nama = _namaController.text.trim();
    final deskripsi = _deskripsiController.text.trim();
    final lokasi = _lokasiController.text.trim();

    if (nama.isEmpty || deskripsi.isEmpty || lokasi.isEmpty) {
      _showMessage('Lengkapi semua informasi acara.');
      return;
    }

    if (_tanggal == null ||
        _waktuMulai == null ||
        _waktuSelesai == null) {
      _showMessage('Tanggal dan waktu acara harus dipilih.');
      return;
    }

    final mulai = DateTime(
      _tanggal!.year,
      _tanggal!.month,
      _tanggal!.day,
      _waktuMulai!.hour,
      _waktuMulai!.minute,
    );

    final selesai = DateTime(
      _tanggal!.year,
      _tanggal!.month,
      _tanggal!.day,
      _waktuSelesai!.hour,
      _waktuSelesai!.minute,
    );

    if (!selesai.isAfter(mulai)) {
      _showMessage('Waktu selesai harus setelah waktu mulai.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Memperbarui dokumen acara yang sudah ada.
      await EventService.instance.updateEvent(widget.eventId, {
        'eventId': widget.eventId,
        'namaAcara': nama,
        'deskripsi': deskripsi,
        'lokasi': lokasi,
        'tanggal': Timestamp.fromDate(
          DateTime(
            _tanggal!.year,
            _tanggal!.month,
            _tanggal!.day,
          ),
        ),
        'waktuMulai': Timestamp.fromDate(mulai),
        'waktuSelesai': Timestamp.fromDate(selesai),
        'status': _status,
        'createdBy': widget.data['createdBy'],
      });

      if (!mounted) return;

      _showMessage('Perubahan acara berhasil disimpan.');

      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      _showMessage(
        'Gagal memperbarui acara: ${e.message ?? e.code}',
      );
    } catch (e) {
      _showMessage('Terjadi kesalahan saat memperbarui acara.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String _formatTanggal() {
    if (_tanggal == null) {
      return 'Pilih tanggal acara';
    }

    return '${_tanggal!.day.toString().padLeft(2, '0')}/'
        '${_tanggal!.month.toString().padLeft(2, '0')}/'
        '${_tanggal!.year}';
  }

  String _formatWaktu(TimeOfDay? waktu) {
    if (waktu == null) return '--:--';

    return '${waktu.hour.toString().padLeft(2, '0')}:'
        '${waktu.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Edit Acara'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ubah Informasi Acara',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 20),

              TextField(
                controller: _namaController,
                decoration: const InputDecoration(
                  labelText: 'Nama acara',
                  prefixIcon: Icon(Icons.event),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _deskripsiController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi acara',
                  prefixIcon: Icon(Icons.description_outlined),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _lokasiController,
                decoration: const InputDecoration(
                  labelText: 'Lokasi acara',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 20),

              OutlinedButton.icon(
                onPressed: _pilihTanggal,
                icon: const Icon(Icons.calendar_month),
                label: Text(_formatTanggal()),
              ),
              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _pilihWaktuMulai,
                icon: const Icon(Icons.access_time),
                label: Text(
                  'Waktu mulai: ${_formatWaktu(_waktuMulai)}',
                ),
              ),
              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _pilihWaktuSelesai,
                icon: const Icon(Icons.access_time_filled),
                label: Text(
                  'Waktu selesai: ${_formatWaktu(_waktuSelesai)}',
                ),
              ),
              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Status acara',
                  prefixIcon: Icon(Icons.flag_outlined),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: _statusOptions.map((status) {
                  return DropdownMenuItem<String>(
                    value: status,
                    child: Text(status.toUpperCase()),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _status = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 28),

              FilledButton(
                onPressed:
                _isSaving ? null : _simpanPerubahan,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(
                  color: Colors.white,
                )
                    : const Text('SIMPAN PERUBAHAN'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

