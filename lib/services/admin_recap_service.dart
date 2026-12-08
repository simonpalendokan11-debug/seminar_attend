import 'package:cloud_firestore/cloud_firestore.dart';

class AdminRecapService {
  AdminRecapService._();

  static final AdminRecapService instance = AdminRecapService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> getRecap(String eventId) async {
    try {
      // 1. Ambil data Acara
      final eventDoc = await _firestore.collection('events').doc(eventId).get();
      if (!eventDoc.exists) {
        return {'success': false, 'message': 'Acara tidak ditemukan.'};
      }

      // 2. Ambil SEMUA data User yang role-nya "peserta"
      final usersSnapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'peserta')
          .get();

      // 3. Ambil data Absensi untuk acara ini
      final attendanceSnapshot = await _firestore
          .collection('attendance')
          .where('eventId', isEqualTo: eventId)
          .get();

      // Buat mapping absensi berdasarkan userId
      final attendanceMap = <String, Map<String, dynamic>>{};
      for (var doc in attendanceSnapshot.docs) {
        final data = doc.data();
        attendanceMap[data['userId']] = data;
      }

      int sudahMasuk = 0;
      int sudahPulang = 0;
      int belumMasuk = 0;
      int belumPulang = 0;

      final List<Map<String, dynamic>> participantsData = [];

      // 4. Gabungkan Data (Join)
      for (var userDoc in usersSnapshot.docs) {
        final userData = userDoc.data();
        final userId = userDoc.id;
        final attendance = attendanceMap[userId];

        String? waktuMasuk;
        String? waktuPulang;
        String status = 'Belum Hadir';

        if (attendance != null) {
          if (attendance['waktuMasuk'] != null) {
            waktuMasuk = (attendance['waktuMasuk'] as Timestamp).toDate().toIso8601String();
            sudahMasuk++;
          }
          if (attendance['waktuPulang'] != null) {
            waktuPulang = (attendance['waktuPulang'] as Timestamp).toDate().toIso8601String();
            sudahPulang++;
          }
        }

        if (waktuMasuk == null) {
          belumMasuk++;
        }
        if (waktuPulang == null) {
          belumPulang++;
        }

        if (waktuMasuk != null && waktuPulang != null) {
          status = 'Kehadiran Lengkap';
        } else if (waktuMasuk != null && waktuPulang == null) {
          status = 'Sudah Masuk, Belum Pulang';
        }

        participantsData.add({
          'userId': userId,
          'nama': userData['nama'] ?? 'Tanpa Nama',
          'email': userData['email'] ?? '-',
          'waktuMasuk': waktuMasuk,
          'waktuPulang': waktuPulang,
          'status': status,
        });
      }

      return {
        'success': true,
        'data': {
          'statistics': {
            'totalPeserta': usersSnapshot.docs.length,
            'sudahMasuk': sudahMasuk,
            'sudahPulang': sudahPulang,
            'belumMasuk': belumMasuk,
            'belumPulang': belumPulang,
          },
          'participants': participantsData,
        }
      };

    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil rekap. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
