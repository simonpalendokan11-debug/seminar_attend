import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/admin_recap_service.dart';
import '../../services/manual_checkin_service.dart';
import '../../theme/app_colors.dart';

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

  String _formatTime(String? isoString) {
    if (isoString == null || isoString.isEmpty) return '-';
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('HH:mm:ss').format(date);
    } catch (_) {
      return '-';
    }
  }

  Future<void> _showManualCheckinDialog(Map<String, dynamic> participant) async {
    final TextEditingController alasanController = TextEditingController();
    String jenisTerpilih = 'masuk'; // Default
    bool isSaving = false;

    // Tentukan opsi yang masuk akal berdasarkan status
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
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Rekap Kehadiran'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Perbarui Data',
            onPressed: _isLoading ? null : _fetchRecap,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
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
    final allParticipants = List<dynamic>.from(_recapData!['participants'] ?? []);

    // Proses Filtering dan Searching (S3)
    final String query = _searchController.text.toLowerCase();
    
    final filteredParticipants = allParticipants.where((p) {
      final participantMap = Map<String, dynamic>.from(p);
      final nama = (participantMap['nama'] ?? '').toString().toLowerCase();
      final email = (participantMap['email'] ?? '').toString().toLowerCase();
      final status = participantMap['status'] ?? 'Belum Hadir';
      
      // Filter teks pencarian (nama atau email)
      final matchesSearch = nama.contains(query) || email.contains(query);
      
      // Filter dropdown status
      bool matchesStatus = true;
      if (_selectedFilter != 'Semua') {
        matchesStatus = status == _selectedFilter;
      }
      
      return matchesSearch && matchesStatus;
    }).toList();

    return Column(
      children: [
        _buildHeader(stats),
        _buildFilterBar(), // Tampilkan bar pencarian & filter
        const Divider(height: 1, thickness: 1),
        Expanded(
          child: filteredParticipants.isEmpty
              ? const Center(child: Text('Tidak ada peserta yang cocok.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredParticipants.length,
                  itemBuilder: (context, index) {
                    final p = Map<String, dynamic>.from(filteredParticipants[index]);
                    return _buildParticipantCard(p);
                  },
                ),
        ),
      ],
    );
  }

  // Komponen UI Search & Filter (S3)
  Widget _buildFilterBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama/email...',
                prefixIcon: const Icon(Icons.search, size: 20),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              onChanged: (value) {
                // Memicu rebuild agar filter berjalan langsung saat mengetik
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedFilter,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              isExpanded: true,
              style: const TextStyle(fontSize: 13, color: Colors.black),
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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.eventName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('Total', stats['totalPeserta'] ?? 0, Colors.blue),
              _buildStatItem('Masuk', stats['sudahMasuk'] ?? 0, Colors.green),
              _buildStatItem('Pulang', stats['sudahPulang'] ?? 0, Colors.orange),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('Belum Masuk', stats['belumMasuk'] ?? 0, Colors.red),
              _buildStatItem('Belum Pulang', stats['belumPulang'] ?? 0, Colors.redAccent),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantCard(Map<String, dynamic> participant) {
    final status = participant['status'] ?? '-';

    Color statusColor;
    if (status == 'Kehadiran Lengkap') {
      statusColor = Colors.green;
    } else if (status == 'Sudah Masuk, Belum Pulang') {
      statusColor = Colors.orange;
    } else {
      statusColor = Colors.red;
    }

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        participant['nama'] ?? 'Tanpa Nama',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        participant['email'] ?? '-',
                        style: const TextStyle(fontSize: 13, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showManualCheckinDialog(participant),
                  icon: const Icon(Icons.how_to_reg, color: primaryColor),
                  tooltip: 'Check-in Manual',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Jam Masuk', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      Text(
                        _formatTime(participant['waktuMasuk']),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Jam Pulang', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      Text(
                        _formatTime(participant['waktuPulang']),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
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
