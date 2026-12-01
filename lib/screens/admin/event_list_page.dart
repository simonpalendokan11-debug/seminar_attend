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

  @override
  void initState() {
    super.initState();
    _eventsStream = EventService.instance.watchEvents();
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
    switch (status) {
      case 'draf':
        return Colors.grey;
      case 'terjadwal':
        return Colors.orange;
      case 'berlangsung':
        return Colors.green;
      case 'selesai':
        return Colors.blue;
      case 'dibatalkan':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Daftar Acara'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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

          final documents = snapshot.data?.docs ?? [];

          if (documents.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.event_busy,
                    size: 64,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Belum ada acara.',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: documents.length,
            itemBuilder: (context, index) {
              final data = documents[index].data();

              final nama = data['namaAcara'] ?? 'Tanpa nama';
              final deskripsi = data['deskripsi'] ?? '';
              final lokasi = data['lokasi'] ?? '-';
              final status = data['status'] ?? 'draf';

              return Card(
                color: Colors.white,
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama.toString(),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Text(
                        deskripsi.toString(),
                        style: const TextStyle(
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(lokasi.toString()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(_formatTanggal(data['tanggal'])),
                        ],
                      ),
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_formatWaktu(data['waktuMulai'])} - '
                                '${_formatWaktu(data['waktuSelesai'])}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Dropdown Status Interaktif
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: _warnaStatus(status.toString()).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _warnaStatus(status.toString()).withValues(alpha: 0.5)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: status.toString(),
                            icon: Icon(Icons.arrow_drop_down, color: _warnaStatus(status.toString())),
                            isExpanded: true,
                            dropdownColor: Colors.white,
                            items: const [
                              DropdownMenuItem(value: 'draf', child: Text('DRAF', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
                              DropdownMenuItem(value: 'terjadwal', child: Text('TERJADWAL', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange))),
                              DropdownMenuItem(value: 'berlangsung', child: Text('BERLANGSUNG', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
                              DropdownMenuItem(value: 'selesai', child: Text('SELESAI', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue))),
                              DropdownMenuItem(value: 'dibatalkan', child: Text('DIBATALKAN', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red))),
                            ],
                            onChanged: (String? newStatus) async {
                              if (newStatus != null && newStatus != status.toString()) {
                                // Tampilkan konfirmasi jika ingin mematikan acara
                                if (newStatus == 'selesai' || newStatus == 'dibatalkan') {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('Konfirmasi'),
                                      content: Text('Apakah Anda yakin ingin mengubah status acara menjadi $newStatus?'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
                                        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yakin')),
                                      ],
                                    ),
                                  );
                                  if (confirm != true) return;
                                }

                                try {
                                  await EventService.instance.updateEvent(documents[index].id, {'status': newStatus});
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Status berhasil diubah menjadi $newStatus'), backgroundColor: Colors.green),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Gagal mengubah status: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => EditEventPage(
                                eventId: documents[index].id,
                                data: data,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.edit),
                        label: const Text('Edit Acara'),
                      ),
                      const SizedBox(height: 8),

                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => QrSessionPage(
                                eventId: documents[index].id,
                                eventName: nama.toString(),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text('Kelola Sesi QR'),
                      ),
                      const SizedBox(height: 8),

                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => AttendanceRecapPage(
                                eventId: documents[index].id,
                                eventName: nama.toString(),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.people_alt_outlined),
                        label: const Text('Rekap Kehadiran'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
