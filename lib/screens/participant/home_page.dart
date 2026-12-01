import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/attendance_service.dart';
import '../../services/event_service.dart';
import '../../services/participant_history_service.dart';
import '../../theme/app_colors.dart';
import 'qr_scan_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text(
          'SeminarAttend',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => selectedIndex = 2);
            },
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'Profil',
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: selectedIndex,
          children: [
            buildEventsPage(),
            buildHistoryPage(),
            buildProfilePage(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Acara',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  // Fungsi untuk membuka pemindai QR
  Future<void> _openQrScanner() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => const QrScanPage(),
      ),
    );

    if (!mounted || result == null) return;

    // Menampilkan dialog loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    // Memanggil Cloud Function melalui AttendanceService
    final response = await AttendanceService.instance.validateCheckIn(result);

    // Menutup dialog loading
    if (mounted) {
      Navigator.pop(context);
    }

    if (!mounted) return;

    // Menampilkan notifikasi berdasarkan respons dari server
    final isSuccess = response['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response['message'] ?? 'Respons tidak dikenal.'),
        backgroundColor: isSuccess ? Colors.green.shade700 : Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // Halaman daftar acara
  Widget buildEventsPage() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: EventService.instance.watchEvents(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Gagal memuat acara: ${snapshot.error}'),
          );
        }

        final documents = snapshot.data?.docs ?? [];

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Halo, Peserta!',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Temukan acara dan catat kehadiran Anda.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // Tombol Scan QR
            FilledButton.icon(
              onPressed: _openQrScanner,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan QR Kehadiran'),
            ),

            const SizedBox(height: 24),
            const Text(
              'Acara Tersedia',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (documents.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Center(
                  child: Text(
                    'Belum ada acara tersedia.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...documents.map((doc) => buildEventCard(doc)),
          ],
        );
      },
    );
  }

  // Tampilan kartu acara
  Widget buildEventCard(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final namaAcara = data['namaAcara'] ?? 'Tanpa Nama';
    final lokasi = data['lokasi'] ?? '-';
    final status = data['status'] ?? 'draf';
    final deskripsi = data['deskripsi'] ?? 'Tidak ada deskripsi.';
    
    final bool ongoing = status == 'berlangsung';

    String waktuTampil = '-';
    String tanggalTampil = '-';
    
    if (data['tanggal'] is Timestamp) {
      final date = (data['tanggal'] as Timestamp).toDate().toLocal();
      tanggalTampil = DateFormat('dd MMM yyyy').format(date);
    }
    
    if (data['waktuMulai'] is Timestamp && data['waktuSelesai'] is Timestamp) {
      final start = (data['waktuMulai'] as Timestamp).toDate().toLocal();
      final end = (data['waktuSelesai'] as Timestamp).toDate().toLocal();
      waktuTampil = '${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}';
    }

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFE0F2F1),
                  child: Icon(
                    Icons.event,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    namaAcara,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: Colors.black54,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(lokasi)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.access_time,
                  size: 18,
                  color: Colors.black54,
                ),
                const SizedBox(width: 8),
                Text('$tanggalTampil, $waktuTampil'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ongoing
                        ? const Color(0xFFE0F2F1)
                        : const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toString().toUpperCase(),
                    style: TextStyle(
                      color: ongoing
                          ? primaryColor
                          : Colors.orange.shade900,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(namaAcara),
                        content: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Tanggal: $tanggalTampil', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('Waktu: $waktuTampil', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('Lokasi: $lokasi', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('Status: ${status.toString().toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              const Text('Deskripsi:', style: TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(deskripsi),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Tutup'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text('Detail'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Halaman riwayat kehadiran
  Widget buildHistoryPage() {
    return const _HistoryView();
  }

  // Halaman profil peserta
  Widget buildProfilePage() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 40,
              backgroundColor: Color(0xFFE0F2F1),
              child: Icon(
                Icons.person,
                size: 48,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Profil Peserta',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Informasi akun akan tersedia '
                  'setelah autentikasi dibuat.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/login',
                      (route) => false,
                );
              },
              icon: const Icon(Icons.logout),
              label: const Text('Kembali ke Login'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryView extends StatefulWidget {
  const _HistoryView();

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _historyList = [];

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await ParticipantHistoryService.instance.getHistory();

    if (!mounted) return;

    if (result['success'] == true) {
      setState(() {
        _historyList = List<dynamic>.from(result['data']['history'] ?? []);
        _isLoading = false;
      });
    } else {
      setState(() {
        _errorMessage = result['message'];
        _isLoading = false;
      });
    }
  }

  String _formatDateTime(String? isoString) {
    if (isoString == null || isoString.isEmpty) return '-';
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('dd MMM yyyy, HH:mm').format(date);
    } catch (_) {
      return '-';
    }
  }
  
  String _formatTimeOnly(String? isoString) {
    if (isoString == null || isoString.isEmpty) return '-';
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('HH:mm:ss').format(date);
    } catch (_) {
      return '-';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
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
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _fetchHistory,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_historyList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchHistory,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 100),
            Icon(Icons.history_toggle_off, size: 80, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Belum ada riwayat kehadiran.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.black54),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchHistory,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _historyList.length,
        itemBuilder: (context, index) {
          final item = Map<String, dynamic>.from(_historyList[index]);
          return _buildHistoryCard(item);
        },
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> item) {
    final status = item['status'] ?? 'Belum Hadir';
    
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
            Text(
              item['namaAcara'] ?? 'Tanpa Nama',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 14, color: Colors.black54),
                const SizedBox(width: 4),
                Text(
                  item['tanggalAcara'] != null 
                    ? _formatDateTime(item['tanggalAcara'])
                    : '-',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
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
                        _formatTimeOnly(item['waktuMasuk']),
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
                        _formatTimeOnly(item['waktuPulang']),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
