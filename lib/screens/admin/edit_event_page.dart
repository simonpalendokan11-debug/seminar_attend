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

  @override
  void initState() {
    super.initState();

    _namaController.text = widget.data['namaAcara']?.toString() ?? '';
    _deskripsiController.text = widget.data['deskripsi']?.toString() ?? '';
    _lokasiController.text = widget.data['lokasi']?.toString() ?? '';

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
    if (statusData != null) {
      _status = statusData.toString();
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

  Future<void> _simpanPerubahan() async {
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
      _showMessage('Gagal memperbarui acara: ${e.message ?? e.code}');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text(
          'Edit Informasi Acara',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Card(
                elevation: 3,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Seksi 1: Informasi Utama
                      _buildSectionTitle(
                        icon: Icons.edit_note_outlined,
                        title: 'Ubah Detail Informasi Acara',
                      ),
                      const SizedBox(height: 20),

                      // Input Nama Acara
                      TextField(
                        controller: _namaController,
                        decoration: _buildInputDecoration(
                          labelText: 'Nama Acara',
                          hintText: 'Masukkan nama acara...',
                          prefixIcon: Icons.event,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Input Deskripsi
                      TextField(
                        controller: _deskripsiController,
                        maxLines: 3,
                        decoration: _buildInputDecoration(
                          labelText: 'Deskripsi Acara',
                          hintText: 'Jelaskan topik atau deskripsi acara...',
                          prefixIcon: Icons.description_outlined,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Input Lokasi
                      TextField(
                        controller: _lokasiController,
                        decoration: _buildInputDecoration(
                          labelText: 'Lokasi Acara',
                          hintText: 'Masukkan lokasi tempat acara...',
                          prefixIcon: Icons.location_on_outlined,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Header Seksi 2: Waktu & Tanggal
                      _buildSectionTitle(
                        icon: Icons.calendar_today_outlined,
                        title: 'Jadwal & Waktu Pelaksanaan',
                      ),
                      const SizedBox(height: 20),

                      // Picker Tile: Tanggal Acara
                      _buildPickerTile(
                        label: 'Tanggal Acara',
                        valueText: _tanggal == null
                            ? 'Pilih tanggal acara'
                            : '${_tanggal!.day.toString().padLeft(2, '0')}/${_tanggal!.month.toString().padLeft(2, '0')}/${_tanggal!.year}',
                        icon: Icons.calendar_month_outlined,
                        isSelected: _tanggal != null,
                        onTap: _pilihTanggal,
                      ),
                      const SizedBox(height: 16),

                      // Picker Tiles: Waktu Mulai & Waktu Selesai (2 Kolom)
                      Row(
                        children: [
                          Expanded(
                            child: _buildPickerTile(
                              label: 'Waktu Mulai',
                              valueText: _waktuMulai == null
                                  ? '--:--'
                                  : _waktuMulai!.format(context),
                              icon: Icons.access_time,
                              isSelected: _waktuMulai != null,
                              onTap: _pilihWaktuMulai,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildPickerTile(
                              label: 'Waktu Selesai',
                              valueText: _waktuSelesai == null
                                  ? '--:--'
                                  : _waktuSelesai!.format(context),
                              icon: Icons.access_time_filled_outlined,
                              isSelected: _waktuSelesai != null,
                              onTap: _pilihWaktuSelesai,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),

                      // Tombol Simpan Perubahan
                      FilledButton.icon(
                        onPressed: _isSaving ? null : _simpanPerubahan,
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: _isSaving
                            ? const SizedBox.shrink()
                            : const Icon(Icons.save_outlined, size: 22),
                        label: _isSaving
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'SIMPAN PERUBAHAN',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle({required IconData icon, required String title}) {
    return Row(
      children: [
        Icon(icon, color: primaryColor, size: 22),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
      ],
    );
  }

  InputDecoration _buildInputDecoration({
    required String labelText,
    required String hintText,
    required IconData prefixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
      prefixIcon: Icon(prefixIcon, color: primaryColor),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
      filled: true,
      fillColor: Colors.grey.shade50,
    );
  }

  Widget _buildPickerTile({
    required String label,
    required String valueText,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withValues(alpha: 0.06) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primaryColor : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? primaryColor : Colors.grey.shade600,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? primaryColor : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              color: isSelected ? primaryColor : Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }
}
