import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/event_service.dart';
import '../../theme/app_colors.dart';
import 'attendance_recap_page.dart';
import 'edit_event_page.dart';
import 'qr_session_page.dart';

class EventListPage extends StatefulWidget {
  const EventListPage({super.key});

  @override
  State<EventListPage> createState() => _EventListPageState();
}

class _EventListPageState extends State<EventListPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _eventsStream;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _eventsStream = EventService.instance.watchEvents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatTanggal(dynamic value) {
    if (value is! Timestamp) {
      return 'Tanggal tidak tersedia';
    }

    final date = value.toDate().toLocal();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatWaktu(dynamic value) {
    if (value is! Timestamp) {
      return '--:--';
    }

    final time = value.toDate().toLocal();

    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Color _warnaStatus(String status) {
    switch (status.toLowerCase()) {
      case 'draf':
        return Colors.grey.shade700;
      case 'terjadwal':
        return Colors.orange.shade800;
      case 'berlangsung':
        return Colors.green.shade700;
      case 'selesai':
        return Colors.blue.shade700;
      case 'dibatalkan':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  Color _bgWarnaStatus(String status) {
    switch (status.toLowerCase()) {
      case 'draf':
        return Colors.grey.shade100;
      case 'terjadwal':
        return Colors.orange.shade50;
      case 'berlangsung':
        return Colors.green.shade50;
      case 'selesai':
        return Colors.blue.shade50;
      case 'dibatalkan':
        return Colors.red.shade50;
      default:
        return Colors.grey.shade100;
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
          'Daftar & Kelola Acara',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar Top Widget
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Cari nama atau lokasi acara...',
                  hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                  prefixIcon: const Icon(Icons.search, color: primaryColor),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                  isDense: true,
                ),
                onChanged: (value) {
                  setState(() {});
                },
              ),
            ),
            const Divider(height: 1, thickness: 1),

            // Event List View
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _eventsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Gagal mengambil data acara:\n${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  final allDocs = snapshot.data?.docs ?? [];
                  final query = _searchController.text.toLowerCase().trim();

                  final documents = allDocs.where((doc) {
                    final data = doc.data();
                    final nama = (data['namaAcara'] ?? '').toString().toLowerCase();
                    final lokasi = (data['lokasi'] ?? '').toString().toLowerCase();
                    return nama.contains(query) || lokasi.contains(query);
                  }).toList();

                  if (documents.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: () async {
                        await Future.delayed(const Duration(milliseconds: 800));
                        setState(() {});
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 100),
                          Icon(
                            query.isEmpty ? Icons.event_busy : Icons.search_off,
                            size: 64,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            query.isEmpty
                                ? 'Belum ada acara.'
                                : 'Tidak ditemukan acara yang cocok.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      await Future.delayed(const Duration(milliseconds: 800));
                      setState(() {});
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: documents.length,
                      itemBuilder: (context, index) {
                        final doc = documents[index];
                        final data = doc.data();

                        final nama = data['namaAcara'] ?? 'Tanpa nama';
                        final deskripsi = data['deskripsi'] ?? '';
                        final lokasi = data['lokasi'] ?? '-';
                        final status = data['status']?.toString() ?? 'draf';

                        return Card(
                          color: Colors.white,
                          elevation: 2,
                          shadowColor: Colors.black12,
                          margin: const EdgeInsets.only(bottom: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Header: Nama Acara & Compact Status Badge Dropdown
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        nama.toString(),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: primaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Compact Dropdown Status Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _bgWarnaStatus(status),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: _warnaStatus(status).withValues(alpha: 0.4)),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: status.toLowerCase(),
                                          icon: Icon(
                                            Icons.arrow_drop_down,
                                            color: _warnaStatus(status),
                                            size: 20,
                                          ),
                                          isDense: true,
                                          dropdownColor: Colors.white,
                                          items: const [
                                            DropdownMenuItem(value: 'draf', child: Text('DRAF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey))),
                                            DropdownMenuItem(value: 'terjadwal', child: Text('TERJADWAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.orange))),
                                            DropdownMenuItem(value: 'berlangsung', child: Text('BERLANGSUNG', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.green))),
                                            DropdownMenuItem(value: 'selesai', child: Text('SELESAI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.blue))),
                                            DropdownMenuItem(value: 'dibatalkan', child: Text('DIBATALKAN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.red))),
                                          ],
                                          onChanged: (String? newStatus) async {
                                            if (newStatus != null && newStatus != status.toLowerCase()) {
                                              if (newStatus == 'selesai' || newStatus == 'dibatalkan') {
                                                final confirm = await showDialog<bool>(
                                                  context: context,
                                                  builder: (context) => AlertDialog(
                                                    title: const Text('Konfirmasi'),
                                                    content: Text('Apakah Anda yakin ingin mengubah status acara menjadi $newStatus?'),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () => Navigator.pop(context, false),
                                                        child: const Text('Batal'),
                                                      ),
                                                      FilledButton(
                                                        onPressed: () => Navigator.pop(context, true),
                                                        child: const Text('Yakin'),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (confirm != true) return;
                                              }

                                              try {
                                                await EventService.instance.updateEvent(doc.id, {'status': newStatus});
                                                if (!context.mounted) return;
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Status berhasil diubah menjadi ${newStatus.toUpperCase()}'),
                                                    backgroundColor: Colors.green,
                                                  ),
                                                );
                                              } catch (e) {
                                                if (!context.mounted) return;
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Gagal mengubah status: $e'),
                                                    backgroundColor: Colors.red,
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Deskripsi Acara
                                Text(
                                  deskripsi.toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontSize: 13,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Detail Informasi (Lokasi, Tanggal, Jam)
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
                                              lokasi.toString(),
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.calendar_month, size: 16, color: primaryColor),
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatTanggal(data['tanggal']),
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                          const SizedBox(width: 16),
                                          const Icon(Icons.access_time, size: 16, color: primaryColor),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${_formatWaktu(data['waktuMulai'])} - ${_formatWaktu(data['waktuSelesai'])}',
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Action Buttons Row (Aksi Horizontal Berhierarki)
                                Row(
                                  children: [
                                    // Button 1: Kelola Sesi QR (Primary Action)
                                    Expanded(
                                      flex: 5,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => QrSessionPage(
                                                eventId: doc.id,
                                                eventName: nama.toString(),
                                              ),
                                            ),
                                          );
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: primaryColor.withValues(alpha: 0.12),
                                          foregroundColor: primaryColor,
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        icon: const Icon(Icons.qr_code_2, size: 18),
                                        label: const Text('Sesi QR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Button 2: Rekap Kehadiran
                                    Expanded(
                                      flex: 5,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => AttendanceRecapPage(
                                                eventId: doc.id,
                                                eventName: nama.toString(),
                                              ),
                                            ),
                                          );
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.blue.shade50,
                                          foregroundColor: Colors.blue.shade800,
                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        icon: const Icon(Icons.people_alt_outlined, size: 18),
                                        label: const Text('Rekap', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Button 3: Edit Acara (Compact)
                                    OutlinedButton(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => EditEventPage(
                                              eventId: doc.id,
                                              data: data,
                                            ),
                                          ),
                                        );
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        side: BorderSide(color: Colors.grey.shade300),
                                      ),
                                      child: const Icon(Icons.edit, size: 18, color: Colors.black87),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
