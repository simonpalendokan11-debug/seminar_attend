import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
  String _selectedEventFilter = 'Sedang Berlangsung';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.event_seat_outlined, size: 22),
            SizedBox(width: 8),
            Text(
              'SeminarAttend',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => selectedIndex = 2);
            },
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'Profil Peserta',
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
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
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

    // Memanggil pemrosesan absensi
    final response = await AttendanceService.instance.validateCheckIn(result);

    // Menutup dialog loading
    if (mounted) {
      Navigator.pop(context);
    }

    if (!mounted) return;

    // Menampilkan notifikasi
    final isSuccess = response['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response['message'] ?? 'Respons tidak dikenal.'),
        backgroundColor: isSuccess ? Colors.green.shade700 : Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // Halaman daftar acara peserta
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

        final allDocuments = snapshot.data?.docs ?? [];
        
        // Filter daftar acara (Fitur Tahap 1)
        final documents = allDocuments.where((doc) {
          final status = (doc.data()['status'] ?? 'draf').toString().toLowerCase();
          if (_selectedEventFilter == 'Sedang Berlangsung') {
            return status == 'berlangsung';
          } else {
            return status == 'terjadwal';
          }
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            await Future.delayed(const Duration(milliseconds: 800));
            setState(() {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              // Header Banner Hero Peserta
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, primaryColor.withValues(alpha: 0.85)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Halo, Peserta! 👋',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Temukan agenda seminar & catat kehadiran Anda secara langsung dengan memindai kode QR.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 18),

                    // Tombol Hero Scan QR
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openQrScanner,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        icon: const Icon(Icons.qr_code_scanner, size: 22),
                        label: const Text(
                          'Scan QR Kehadiran',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              
              // Widget Segmented Filter Event
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Daftar Acara',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedEventFilter,
                      icon: const Icon(Icons.filter_list, size: 18, color: primaryColor),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: primaryColor),
                      items: const [
                        DropdownMenuItem(value: 'Sedang Berlangsung', child: Text('Sedang Berlangsung')),
                        DropdownMenuItem(value: 'Akan Datang', child: Text('Akan Datang (Terjadwal)')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedEventFilter = val);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (documents.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.event_busy, size: 64, color: Colors.grey),
                        SizedBox(height: 12),
                        Text(
                          'Belum ada acara tersedia.',
                          style: TextStyle(color: Colors.grey, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...documents.map((doc) => buildEventCard(doc)),
            ],
          ),
        );
      },
    );
  }

  // Tampilan kartu acara peserta
  Widget buildEventCard(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final namaAcara = data['namaAcara'] ?? 'Tanpa Nama';
    final lokasi = data['lokasi'] ?? '-';
    final status = (data['status'] ?? 'draf').toString().toLowerCase();
    final deskripsi = data['deskripsi'] ?? 'Tidak ada deskripsi.';

    Color statusColor;
    Color statusBgColor;

    switch (status) {
      case 'berlangsung':
        statusColor = Colors.green.shade800;
        statusBgColor = Colors.green.shade50;
        break;
      case 'terjadwal':
        statusColor = Colors.orange.shade900;
        statusBgColor = Colors.orange.shade50;
        break;
      case 'selesai':
        statusColor = Colors.blue.shade800;
        statusBgColor = Colors.blue.shade50;
        break;
      case 'dibatalkan':
        statusColor = Colors.red.shade800;
        statusBgColor = Colors.red.shade50;
        break;
      default:
        statusColor = Colors.grey.shade800;
        statusBgColor = Colors.grey.shade100;
    }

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
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Nama & Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: primaryColor.withValues(alpha: 0.12),
                  child: const Icon(
                    Icons.event,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    namaAcara,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Status Badge Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Wadah Rincian Lokasi & Waktu
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 16, color: primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          lokasi,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.access_time, size: 16, color: primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        '$tanggalTampil, $waktuTampil',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Button Detail
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(namaAcara, style: const TextStyle(fontWeight: FontWeight.bold, color: primaryColor)),
                      content: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Tanggal: $tanggalTampil', style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text('Waktu: $waktuTampil', style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text('Lokasi: $lokasi', style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text('Status: ${status.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 14),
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
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                icon: const Icon(Icons.info_outline, size: 16),
                label: const Text('Detail', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Halaman riwayat kehadiran peserta
  Widget buildHistoryPage() {
    return const _HistoryView();
  }

  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text.split(' ').map((word) {
      if (word.isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  void _showAboutAppDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/seminarattend_logo.png',
                height: 80,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 16),
              const Text(
                'SeminarAttend',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryColor),
              ),
              const SizedBox(height: 4),
              const Text(
                'Versi 1.0.0 (Production)',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 24),
              const Text(
                'SeminarAttend adalah platform manajemen absensi dan acara seminar yang cepat, aman, dan real-time menggunakan teknologi QR Code.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.black87, height: 1.4),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              const Text(
                'Tim Kontributor',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              const Text('Simon Palendokan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primaryColor)),
              const SizedBox(height: 4),
              const Text('Aurelia Relsi Patintingan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primaryColor)),
              const SizedBox(height: 4),
              const Text('Novia Saputri', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primaryColor)),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('TUTUP'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Halaman profil peserta
  Widget buildProfilePage() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Harap login ulang.'));
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
      builder: (context, snapshot) {
        String namaRaw = 'Loading...';
        String email = user.email ?? '-';

        if (snapshot.hasError) {
          namaRaw = 'Gagal memuat nama';
        } else if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          namaRaw = data?['nama'] ?? 'Peserta Tanpa Nama';
        }

        final String namaFormatted = _toTitleCase(namaRaw);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Card Avatar Hero Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryColor, primaryColor.withValues(alpha: 0.85)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: CircleAvatar(
                        radius: 44,
                        backgroundColor: const Color(0xFFE0F2F1),
                        child: Text(
                          namaFormatted.isNotEmpty ? namaFormatted[0].toUpperCase() : 'P',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      namaFormatted,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),

                    // Status Badge Chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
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
                            'Peserta Aktif & Terverifikasi',
                            style: TextStyle(
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Stream Count Total Seminar yang Dihadiri
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('attendance')
                    .where('userId', isEqualTo: user.uid)
                    .snapshots(),
                builder: (context, attSnapshot) {
                  int totalKehadiran = 0;
                  if (attSnapshot.hasData) {
                    totalKehadiran = attSnapshot.data!.docs.length;
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: const [
                              BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: Colors.blue.shade50,
                                child: Icon(Icons.verified, color: Colors.blue.shade700, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$totalKehadiran Seminar',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                                  ),
                                  const Text('Total Kehadiran', style: TextStyle(fontSize: 12, color: Colors.black54)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 20),

              // Group 1: Informasi Personal
              const Text(
                'Informasi Akun',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 10),

              Card(
                elevation: 2,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_outline, color: primaryColor),
                      title: const Text('Nama Lengkap', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      subtitle: Text(namaFormatted, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87)),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit_outlined, color: primaryColor, size: 20),
                        tooltip: 'Edit Nama',
                        onPressed: () {
                          _showEditNamaDialog(context, user.uid, namaRaw);
                        },
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),

                    ListTile(
                      leading: const Icon(Icons.email_outlined, color: primaryColor),
                      title: const Text('Email Terdaftar', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      subtitle: Text(email, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Group 2: Keamanan & Sistem
              const Text(
                'Keamanan & Aplikasi',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 10),

              Card(
                elevation: 2,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_reset_outlined, color: primaryColor),
                      title: const Text('Keamanan Akun', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      subtitle: const Text('Kirim Tautan Reset Kata Sandi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                      onTap: () async {
                        try {
                          await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Tautan reset kata sandi telah dikirim ke email Anda.'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal mengirim email reset: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),

                    ListTile(
                      leading: const Icon(Icons.info_outline, color: primaryColor),
                      title: const Text('Tentang Aplikasi', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      subtitle: const Text('Versi 1.0.0 & Kontributor', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                      onTap: () {
                        _showAboutAppDialog(context);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // Tombol Logout Danger
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Keluar'),
                        content: const Text('Apakah Anda yakin ingin keluar dari akun ini?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: Colors.red),
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Keluar'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
                      }
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar dari Akun', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Dialog untuk Edit Nama Peserta
  void _showEditNamaDialog(BuildContext context, String uid, String currentNama) {
    final TextEditingController editNamaController = TextEditingController(text: currentNama);
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Edit Nama Lengkap'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: editNamaController,
                    textCapitalization: TextCapitalization.words,
                    enabled: !isSaving,
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap Baru',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      focusedBorder: const OutlineInputBorder(
                        borderSide: BorderSide(color: primaryColor, width: 2),
                      ),
                    ),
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
                          final newNama = editNamaController.text.trim();
                          if (newNama.isEmpty || !RegExp(r'[a-zA-Z]').hasMatch(newNama)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Nama lengkap harus diisi dengan benar.')),
                            );
                            return;
                          }

                          setStateDialog(() {
                            isSaving = true;
                          });

                          try {
                            await FirebaseFirestore.instance.collection('users').doc(uid).update({
                              'nama': newNama,
                            });

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nama lengkap berhasil diperbarui.'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } catch (e) {
                            setStateDialog(() {
                              isSaving = false;
                            });
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Gagal memperbarui nama: $e'), backgroundColor: Colors.red),
                            );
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
  final TextEditingController _searchRiwayatController = TextEditingController();

  @override
  void dispose() {
    _searchRiwayatController.dispose();
    super.dispose();
  }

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
                style: FilledButton.styleFrom(backgroundColor: primaryColor),
              ),
            ],
          ),
        ),
      );
    }

    final query = _searchRiwayatController.text.toLowerCase().trim();
    final filteredHistory = _historyList.where((item) {
      final map = Map<String, dynamic>.from(item);
      final nama = (map['namaAcara'] ?? '').toString().toLowerCase();
      return nama.contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Tab & Search Bar
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_toggle_off, color: primaryColor, size: 24),
                  SizedBox(width: 8),
                  Text(
                    'Riwayat Kehadiran',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Daftar seminar & workshop yang pernah Anda ikuti.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 16),

              // Search Bar
              TextField(
                controller: _searchRiwayatController,
                decoration: InputDecoration(
                  hintText: 'Cari riwayat acara...',
                  hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                  prefixIcon: const Icon(Icons.search, size: 20, color: primaryColor),
                  suffixIcon: _searchRiwayatController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchRiwayatController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                  fillColor: Colors.white,
                  isDense: true,
                ),
                onChanged: (value) {
                  setState(() {});
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1),

        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchHistory,
            child: filteredHistory.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 80),
                      Icon(
                        query.isEmpty ? Icons.history_toggle_off : Icons.search_off,
                        size: 64,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        query.isEmpty
                            ? 'Belum ada riwayat kehadiran.'
                            : 'Tidak ditemukan riwayat yang cocok.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, color: Colors.black54),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredHistory.length,
                    itemBuilder: (context, index) {
                      final item = Map<String, dynamic>.from(filteredHistory[index]);
                      return _buildHistoryCard(item);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> item) {
    final status = item['status'] ?? 'Belum Hadir';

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

    return Card(
      elevation: 2,
      shadowColor: Colors.black12,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Nama & Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: primaryColor.withValues(alpha: 0.12),
                  child: const Icon(Icons.event_available, color: primaryColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['namaAcara'] ?? 'Tanpa Nama',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.calendar_month, size: 14, color: Colors.black54),
                          const SizedBox(width: 4),
                          Text(
                            item['tanggalAcara'] != null
                                ? _formatDateTime(item['tanggalAcara'])
                                : '-',
                            style: const TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Top-Right Status Badge Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
            const SizedBox(height: 14),

            // Wadah Jam Masuk & Pulang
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
                              _formatTimeOnly(item['waktuMasuk']),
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
                              _formatTimeOnly(item['waktuPulang']),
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
          ],
        ),
      ),
    );
  }
}
