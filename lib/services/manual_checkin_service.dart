import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ManualCheckinService {
  ManualCheckinService._();

  static final ManualCheckinService instance = ManualCheckinService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> checkInManual({
    required String eventId,
    required String userId,
    required String jenis,
    required String alasan,
  }) async {
    try {
      // Pastikan yang melakukan ini adalah admin (meski rules sudah cover)
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
         return {'success': false, 'message': 'Anda belum login.'};
      }

      final attendanceId = '${eventId}_$userId';
      final attendanceRef = _firestore.collection('attendance').doc(attendanceId);
      final attendanceDoc = await attendanceRef.get();

      final now = FieldValue.serverTimestamp();

      if (jenis == 'masuk') {
        if (attendanceDoc.exists && attendanceDoc.data()?['waktuMasuk'] != null) {
          return {'success': false, 'message': 'Peserta sudah absen masuk sebelumnya.'};
        }
        await attendanceRef.set({
          'attendanceId': attendanceId,
          'eventId': eventId,
          'userId': userId,
          'waktuMasuk': now,
          'waktuPulang': null,
          'metode': 'manual',
          'alasanManualMasuk': alasan,
          'lastUpdated': now,
        }, SetOptions(merge: true));
        return {'success': true, 'message': 'Absen MASUK manual berhasil dicatat.'};
      } 
      else if (jenis == 'pulang') {
        if (!attendanceDoc.exists || attendanceDoc.data()?['waktuMasuk'] == null) {
          return {'success': false, 'message': 'Peserta belum absen masuk. Tidak bisa absen pulang manual.'};
        }
        if (attendanceDoc.data()?['waktuPulang'] != null) {
          return {'success': false, 'message': 'Peserta sudah absen pulang sebelumnya.'};
        }
        await attendanceRef.update({
          'waktuPulang': now,
          'metodePulang': 'manual',
          'alasanManualPulang': alasan,
          'lastUpdated': now,
        });
        return {'success': true, 'message': 'Absen PULANG manual berhasil dicatat.'};
      }

      return {'success': false, 'message': 'Jenis absensi tidak valid.'};

    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal melakukan check-in manual. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
