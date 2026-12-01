import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/event_service.dart';
import '../../theme/app_colors.dart';

class AddEventPage extends StatefulWidget {
  const AddEventPage({super.key});

  @override
  State<AddEventPage> createState() => _AddEventPageState();
}

class _AddEventPageState extends State<AddEventPage> {
  final _namaController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final _lokasiController = TextEditingController();

  DateTime? _tanggal;
  TimeOfDay? _waktuMulai;
  TimeOfDay? _waktuSelesai;

  bool _isSaving = false;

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
      firstDate: DateTime(2020),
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
      initialTime: _waktuMulai ?? const TimeOfDay(hour: 9, minute: 0),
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
      initialTime: _waktuSelesai ?? const TimeOfDay(hour: 12, minute: 0),
    );

    if (selected != null) {
      setState(() {
        _waktuSelesai = selected;
      });
    }
  }

  Future<void> _simpanAcara() async {
    final nama = _namaController.text.trim();
    final deskripsi = _deskripsiController.text.trim();
    final lokasi = _lokasiController.text.trim();

    if (nama.isEmpty || deskripsi.isEmpty || lokasi.isEmpty) {
      _showMessage('Lengkapi semua informasi acara.');
      return;
    }

    if (!RegExp(r'[a-zA-Z]').hasMatch(nama)) {
      _showMessage('Nama acara harus mengandung setidaknya satu huruf (tidak boleh hanya angka/simbol).');
      return;
    }

    if (!RegExp(r'[a-zA-Z]').hasMatch(deskripsi)) {
      _showMessage('Deskripsi acara harus mengandung setidaknya satu huruf.');
      return;
    }

    if (_tanggal == null ||
        _waktuMulai == null ||
        _waktuSelesai == null) {
      _showMessage('Pilih tanggal dan waktu acara.');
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

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Silakan login kembali.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await EventService.instance.addEvent({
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
        'status': 'terjadwal',
        'createdBy': user.uid,
      });

      if (!mounted) return;

      _showMessage('Acara berhasil disimpan.');

      Navigator.pop(context, true);
    } on FirebaseException catch (e) {
      _showMessage('Gagal menyimpan acara: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Terjadi kesalahan saat menyimpan acara.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Tambah Acara'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Informasi Acara',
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
                label: Text(
                  _tanggal == null
                      ? 'Pilih tanggal acara'
                      : '${_tanggal!.day}/${_tanggal!.month}/${_tanggal!.year}',
                ),
              ),
              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _pilihWaktuMulai,
                icon: const Icon(Icons.access_time),
                label: Text(
                  _waktuMulai == null
                      ? 'Pilih waktu mulai'
                      : 'Mulai: ${_waktuMulai!.format(context)}',
                ),
              ),
              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _pilihWaktuSelesai,
                icon: const Icon(Icons.access_time_filled),
                label: Text(
                  _waktuSelesai == null
                      ? 'Pilih waktu selesai'
                      : 'Selesai: ${_waktuSelesai!.format(context)}',
                ),
              ),
              const SizedBox(height: 28),

              FilledButton(
                onPressed: _isSaving ? null : _simpanAcara,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(
                  color: Colors.white,
                )
                    : const Text('SIMPAN ACARA'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
