import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/admin_recap_service.dart';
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

  @override
  void initState() {
    super.initState();
    _fetchRecap();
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
    final participantsList = List<dynamic>.from(_recapData!['participants'] ?? []);

    return Column(
      children: [
        _buildHeader(stats),
        const Divider(height: 1, thickness: 1),
        Expanded(
          child: participantsList.isEmpty
              ? const Center(child: Text('Belum ada peserta terdaftar.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: participantsList.length,
                  itemBuilder: (context, index) {
                    final p = Map<String, dynamic>.from(participantsList[index]);
                    return _buildParticipantCard(p);
                  },
                ),
        ),
      ],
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
            Text(
              participant['nama'] ?? 'Tanpa Nama',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              participant['email'] ?? '-',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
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
