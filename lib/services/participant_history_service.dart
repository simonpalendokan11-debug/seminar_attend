import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ParticipantHistoryService {
  ParticipantHistoryService._();

  static final ParticipantHistoryService instance =
      ParticipantHistoryService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<Map<String, dynamic>> getHistory() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return {'success': false, 'message': 'Anda belum login.'};
      }
      final uid = user.uid;

      // 1. Ambil data absensi milik peserta ini
      final attendanceSnapshot = await _firestore
          .collection('attendance')
          .where('userId', isEqualTo: uid)
          .get();

      if (attendanceSnapshot.docs.isEmpty) {
        return {
          'success': true,
          'data': {'history': []}
        };
      }

      // Kumpulkan eventId unik yang pernah dihadiri
      final eventIds = attendanceSnapshot.docs.map((doc) => doc.data()['eventId'] as String).toSet().toList();

      // 2. Ambil detail acara (Event)
      // Catatan: 'in' query di Firestore maksimal 10 elemen. Untuk penyederhanaan prototipe, kita ambil batch pertama
      List<DocumentSnapshot> eventDocs = [];
      if (eventIds.isNotEmpty) {
        final chunks = <List<String>>[];
        for (var i = 0; i < eventIds.length; i += 10) {
          chunks.add(eventIds.sublist(i, i + 10 > eventIds.length ? eventIds.length : i + 10));
        }

        for (var chunk in chunks) {
          final querySnapshot = await _firestore.collection('events').where(FieldPath.documentId, whereIn: chunk).get();
          eventDocs.addAll(querySnapshot.docs);
        }
      }

      // Buat mapping detail acara
      final eventsMap = {
        for (var doc in eventDocs) doc.id: doc.data() as Map<String, dynamic>
      };

      // 3. Gabungkan dan format data
      final List<Map<String, dynamic>> historyData = [];

      for (var doc in attendanceSnapshot.docs) {
        final attData = doc.data();
        final eventId = attData['eventId'];
        final eventDetail = eventsMap[eventId];

        if (eventDetail == null) continue; // Abaikan jika acara dihapus

        String? waktuMasuk;
        String? waktuPulang;
        String status = 'Belum Hadir';

        if (attData['waktuMasuk'] != null) {
          waktuMasuk = (attData['waktuMasuk'] as Timestamp).toDate().toIso8601String();
        }
        if (attData['waktuPulang'] != null) {
          waktuPulang = (attData['waktuPulang'] as Timestamp).toDate().toIso8601String();
        }

        if (waktuMasuk != null && waktuPulang != null) {
          status = 'Kehadiran Lengkap';
        } else if (waktuMasuk != null && waktuPulang == null) {
          status = 'Sudah Masuk, Belum Pulang';
        }

        String? tanggalAcara;
        if (eventDetail['tanggal'] != null) {
            tanggalAcara = (eventDetail['tanggal'] as Timestamp).toDate().toIso8601String();
        }

        historyData.add({
          'eventId': eventId,
          'namaAcara': eventDetail['namaAcara'] ?? 'Tanpa Nama',
          'tanggalAcara': tanggalAcara,
          'waktuMasuk': waktuMasuk,
          'waktuPulang': waktuPulang,
          'status': status,
        });
      }

      // Urutkan dari yang terbaru
      historyData.sort((a, b) {
         final dateA = a['waktuMasuk'] != null ? DateTime.parse(a['waktuMasuk']) : DateTime.fromMillisecondsSinceEpoch(0);
         final dateB = b['waktuMasuk'] != null ? DateTime.parse(b['waktuMasuk']) : DateTime.fromMillisecondsSinceEpoch(0);
         return dateB.compareTo(dateA);
      });

      return {
        'success': true,
        'data': {'history': historyData},
      };

    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil riwayat. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
