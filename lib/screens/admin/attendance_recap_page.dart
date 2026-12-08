import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../services/admin_recap_service.dart';
import '../../services/manual_checkin_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/file_export_helper.dart';

class AttendanceRecapPage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const AttendanceRecapPage({
    super.key,
    required this.eventId,
    required this.eventName,
  });

  @override
  State<AttendanceRecapPage> createState() => _AttendanceRecapPageState();
}

class _AttendanceRecapPageState extends State<AttendanceRecapPage> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _recapData;

  // Variabel untuk Search dan Filter (S3)
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    _fetchRecap();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchRecap() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await AdminRecapService.instance.getRecap(widget.eventId);

    if (!mounted) return;

    if (result['success'] == true) {
      setState(() {
        _recapData = Map<String, dynamic>.from(result['data']);
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = result['message'];
        _isLoading = false;
      });
    }
  }

  Future<void> _exportToCsv(List<dynamic> filteredParticipants) async {
    try {
      if (filteredParticipants.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data untuk diekspor.')),
        );
        return;
      }

      // 1. Siapkan header CSV
      List<List<dynamic>> rows = [];
      rows.add([
        'Nama Peserta',
        'Email',
        'Jam Masuk',
        'Jam Pulang',
        'Status Kehadiran'
      ]);

      // 2. Masukkan data ke dalam baris
      for (var p in filteredParticipants) {
        final participant = Map<String, dynamic>.from(p);
        rows.add([
          participant['nama'] ?? '-',
          participant['email'] ?? '-',
          _formatTime(participant['waktuMasuk']),
          _formatTime(participant['waktuPulang']),
          participant['status'] ?? '-',
        ]);
      }

      // 3. Konversi menjadi string CSV dengan delimiter titik-koma (;) agar Microsoft Excel memisahkan kolom secara otomatis
      String rawCsv = const CsvEncoder(fieldDelimiter: ';').convert(rows);
      String csvData = 'sep=;\n\uFEFF$rawCsv';

      // 4. Panggil helper ekspor CSV (Mendukung Android & Web Browser)
      final fileName = 'Rekap_${widget.eventName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.csv';
      // Mengubah string CSV ke bytes agar kompatibel dengan File Export Helper Universal
      final bytes = Uint8List.fromList(csvData.codeUnits);
      final message = await saveAndDownloadFile(bytes, fileName);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatTime(String? isoString) {
    if (isoString == null || isoString.isEmpty) return '-';
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('HH:mm:ss').format(date);
    } catch (_) {
      return '-';
    }
  }

  Future<void> _exportToPdf(List<dynamic> filteredParticipants) async {
    try {
      if (filteredParticipants.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data untuk diekspor.')),
        );
        return;
      }

      setState(() {
        _isLoading = true;
      });

      final pdf = pw.Document();

      // Menyiapkan Data Tabel
      final headers = ['No', 'Nama Peserta', 'Email', 'Jam Masuk', 'Jam Pulang', 'Status Kehadiran'];
      final data = <List<String>>[];
      
      for (var i = 0; i < filteredParticipants.length; i++) {
        final p = Map<String, dynamic>.from(filteredParticipants[i]);
        data.add([
          (i + 1).toString(),
          p['nama']?.toString() ?? '-',
          p['email']?.toString() ?? '-',
          _formatTime(p['waktuMasuk']),
          _formatTime(p['waktuPulang']),
          p['status']?.toString() ?? '-',
        ]);
      }

      // Menggambar Halaman PDF
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (context) {
            return [
              // Header Laporan
              pw.Header(
                level: 0,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Laporan Rekapitulasi Kehadiran', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text('Acara: ${widget.eventName}', style: const pw.TextStyle(fontSize: 16)),
                    pw.Text('Dicetak pada: ${DateFormat('dd MMMM yyyy, HH:mm').format(DateTime.now())}', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              
              // Tabel Laporan
              pw.TableHelper.fromTextArray(
                headers: headers,
                data: data,
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
                rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
                cellAlignments: {
                  0: pw.Alignment.center, // No
                  1: pw.Alignment.centerLeft, // Nama
                  2: pw.Alignment.centerLeft, // Email
                  3: pw.Alignment.center, // Jam Masuk
                  4: pw.Alignment.center, // Jam Pulang
                  5: pw.Alignment.center, // Status
                },
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                cellStyle: const pw.TextStyle(fontSize: 10),
              ),
            ];
          },
        ),
      );

      // Simpan PDF menggunakan File Export Helper
      final bytes = await pdf.save();
      final fileName = 'Rekap_${widget.eventName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final message = await saveAndDownloadFile(bytes, fileName);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showManualCheckinDialog(Map<String, dynamic> participant) async {
    final TextEditingController alasanController = TextEditingController();
    String jenisTerpilih = 'masuk'; // Default
    bool isSaving = false;

    if (participant['waktuMasuk'] != null && participant['waktuPulang'] == null) {
      jenisTerpilih = 'pulang';
    } else if (participant['waktuMasuk'] != null && participant['waktuPulang'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kehadiran peserta ini sudah lengkap.')),
      );
      return;
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Check-in Manual'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Peserta: ${participant['nama']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const Text('Jenis Absensi:'),
                  DropdownButton<String>(
                    value: jenisTerpilih,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 'masuk', child: Text('Masuk')),
                      DropdownMenuItem(value: 'pulang', child: Text('Pulang')),
                    ],
                    onChanged: isSaving
                        ? null
                        : (val) {
                            if (val != null) {
                              setStateDialog(() => jenisTerpilih = val);
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: alasanController,
                    enabled: !isSaving,
                    decoration: const InputDecoration(
                      labelText: 'Alasan Manual (Contoh: Kamera rusak)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: primaryColor),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final alasan = alasanController.text.trim();
                          if (alasan.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Alasan wajib diisi.')),
                            );
                            return;
                          }

                          setStateDialog(() {
                            isSaving = true;
                          });

                          final response = await ManualCheckinService.instance.checkInManual(
                            eventId: widget.eventId,
                            userId: participant['userId'],
                            jenis: jenisTerpilih,
                            alasan: alasan,
                          );

                          if (!context.mounted) return;

                          Navigator.pop(context); // Tutup dialog

                          final isSuccess = response['success'] == true;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(response['message'] ?? ''),
                              backgroundColor: isSuccess ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          );

                          if (isSuccess) {
                            _fetchRecap(); // Muat ulang data
                          }
                        },
                  child: Text(isSaving ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    List<dynamic> filteredParticipantsForExport = [];
    if (_recapData != null) {
      final allParticipants = List<dynamic>.from(_recapData!['participants'] ?? []);
      final String query = _searchController.text.toLowerCase().trim();
      filteredParticipantsForExport = allParticipants.where((p) {
        final participantMap = Map<String, dynamic>.from(p);
        final nama = (participantMap['nama'] ?? '').toString().toLowerCase();
        final email = (participantMap['email'] ?? '').toString().toLowerCase();
        final status = participantMap['status'] ?? 'Belum Hadir';
        final matchesSearch = nama.contains(query) || email.contains(query);
        bool matchesStatus = true;
        if (_selectedFilter != 'Semua') {
          matchesStatus = status == _selectedFilter;
        }
        return matchesSearch && matchesStatus;
      }).toList();
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Rekap Kehadiran', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Ekspor Laporan',
            onSelected: (value) {
              if (value == 'csv') {
                _exportToCsv(filteredParticipantsForExport);
              } else if (value == 'pdf') {
                _exportToPdf(filteredParticipantsForExport);
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'csv',
                child: Row(
                  children: [
                    Icon(Icons.table_chart, color: Colors.green, size: 20),
                    SizedBox(width: 8),
                    Text('Ekspor ke CSV (Excel)'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'pdf',
                child: Row(
                  children: [
                    Icon(Icons.picture_as_pdf, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Text('Ekspor ke PDF'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Perbarui Data',
            onPressed: _isLoading ? null : _fetchRecap,
          ),
        ],
      ),
      body: _buildBody(filteredParticipantsForExport),
    );
  }

  Widget _buildBody(List<dynamic> filteredParticipants) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _fetchRecap,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
                style: FilledButton.styleFrom(backgroundColor: primaryColor),
              ),
            ],
          ),
        ),
      );
    }

    if (_recapData == null) {
      return const Center(child: Text('Tidak ada data yang tersedia.'));
    }

    final stats = Map<String, dynamic>.from(_recapData!['statistics'] ?? {});

    return Column(
      children: [
        _buildHeader(stats),
        _buildFilterBar(),
        const Divider(height: 1, thickness: 1),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchRecap,
            child: filteredParticipants.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      Icon(Icons.person_search, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Tidak ada peserta yang cocok.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredParticipants.length,
                    itemBuilder: (context, index) {
                      final p = Map<String, dynamic>.from(filteredParticipants[index]);
                      return _buildParticipantCard(p);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // Komponen UI Search & Filter (S3)
  Widget _buildFilterBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama/email...',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                prefixIcon: const Icon(Icons.search, size: 20, color: primaryColor),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: primaryColor, width: 1.5),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
                isDense: true,
              ),
              onChanged: (value) {
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedFilter,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
                isDense: true,
              ),
              isExpanded: true,
              style: const TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w600),
              items: const [
                DropdownMenuItem(value: 'Semua', child: Text('Semua')),
                DropdownMenuItem(value: 'Kehadiran Lengkap', child: Text('Hadir Lengkap')),
                DropdownMenuItem(value: 'Sudah Masuk, Belum Pulang', child: Text('Masuk Saja')),
                DropdownMenuItem(value: 'Belum Hadir', child: Text('Belum Hadir')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedFilter = value;
                  });
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(Map<String, dynamic> stats) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note, color: primaryColor, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.eventName,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Metrik Ringkasan Statistik
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  'Total',
                  (stats['totalPeserta'] ?? 0).toString(),
                  Icons.people_alt,
                  Colors.blue.shade700,
                  Colors.blue.shade50,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricCard(
                  'Masuk',
                  (stats['sudahMasuk'] ?? 0).toString(),
                  Icons.login,
                  Colors.green.shade700,
                  Colors.green.shade50,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricCard(
                  'Pulang',
                  (stats['sudahPulang'] ?? 0).toString(),
                  Icons.logout,
                  Colors.orange.shade800,
                  Colors.orange.shade50,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricCard(
                  'Belum',
                  (stats['belumMasuk'] ?? 0).toString(),
                  Icons.person_off,
                  Colors.red.shade700,
                  Colors.red.shade50,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String label, String count, IconData icon, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            count,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.black.withValues(alpha: 0.6),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantCard(Map<String, dynamic> participant) {
    final status = participant['status'] ?? '-';
    final nama = participant['nama'] ?? 'Tanpa Nama';
    final email = participant['email'] ?? '-';

    Color statusColor;
    Color statusBgColor;
    if (status == 'Kehadiran Lengkap') {
      statusColor = Colors.green.shade800;
      statusBgColor = Colors.green.shade50;
    } else if (status == 'Sudah Masuk, Belum Pulang') {
      statusColor = Colors.orange.shade900;
      statusBgColor = Colors.orange.shade50;
    } else {
      statusColor = Colors.red.shade800;
      statusBgColor = Colors.red.shade50;
    }

    final initial = nama.isNotEmpty ? nama[0].toUpperCase() : 'P';

    return Card(
      elevation: 2,
      shadowColor: Colors.black12,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Peserta dengan Avatar Inisial & Tombol Manual Check-in
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: primaryColor.withValues(alpha: 0.12),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showManualCheckinDialog(participant),
                  style: IconButton.styleFrom(
                    backgroundColor: primaryColor.withValues(alpha: 0.08),
                  ),
                  icon: const Icon(Icons.how_to_reg, color: primaryColor, size: 20),
                  tooltip: 'Check-in Manual',
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Wadah Jam Absen (Masuk & Pulang)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.login, size: 16, color: Colors.green),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Jam Masuk', style: TextStyle(fontSize: 11, color: Colors.black54)),
                            Text(
                              _formatTime(participant['waktuMasuk']),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.logout, size: 16, color: Colors.orange),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Jam Pulang', style: TextStyle(fontSize: 11, color: Colors.black54)),
                            Text(
                              _formatTime(participant['waktuPulang']),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusBgColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor.withValues(alpha: 0.3)),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
