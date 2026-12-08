import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AttendanceService {
  AttendanceService._();

  static final AttendanceService instance = AttendanceService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<Map<String, dynamic>> validateCheckIn(Map<String, dynamic> payload) async {
    try {
      final String? eventId = payload['eventId'];
      final String? jenis = payload['jenis']; // 'masuk' atau 'pulang'
      final String? token = payload['token'];
      final String? uid = _auth.currentUser?.uid;

      if (uid == null) {
        return {'success': false, 'message': 'Anda belum login.'};
      }
      
      if (eventId == null || jenis == null || token == null) {
        return {'success': false, 'message': 'Data QR Code tidak valid.'};
      }

      // 1. Validasi Event (Apakah sedang berlangsung?)
      final eventDoc = await _firestore.collection('events').doc(eventId).get();
      if (!eventDoc.exists) {
        return {'success': false, 'message': 'Acara tidak ditemukan.'};
      }
      if (eventDoc.data()?['status'] != 'berlangsung') {
        return {'success': false, 'message': 'Acara sedang tidak berlangsung. Absensi ditutup.'};
      }

      // 2. Validasi Sesi QR & Token
      final sessionId = '${eventId}_$jenis';
      final sessionDoc = await _firestore.collection('qrSessions').doc(sessionId).get();
      if (!sessionDoc.exists || sessionDoc.data()?['status'] != 'aktif') {
        return {'success': false, 'message': 'Sesi QR $jenis ini belum dibuka atau sudah ditutup.'};
      }

      final sessionData = sessionDoc.data()!;
      if (sessionData['token'] != token && sessionData['tokenSebelumnya'] != token) {
        return {'success': false, 'message': 'QR Code kedaluwarsa. Silakan scan QR Code terbaru di layar depan.'};
      }

      // 3. Proses Penulisan Absensi ke Firestore (Client-side)
      final attendanceId = '${eventId}_$uid';
      final attendanceRef = _firestore.collection('attendance').doc(attendanceId);
      final attendanceDoc = await attendanceRef.get();

      final now = FieldValue.serverTimestamp();

      if (jenis == 'masuk') {
        if (attendanceDoc.exists && attendanceDoc.data()?['waktuMasuk'] != null) {
          return {'success': false, 'message': 'Anda sudah absen masuk sebelumnya.'};
        }
        await attendanceRef.set({
          'attendanceId': attendanceId,
          'eventId': eventId,
          'userId': uid,
          'waktuMasuk': now,
          'waktuPulang': null,
          'metode': 'qr',
          'lastUpdated': now,
        }, SetOptions(merge: true));
        return {'success': true, 'message': 'Absen MASUK berhasil dicatat!'};
      } 
      else if (jenis == 'pulang') {
        if (!attendanceDoc.exists || attendanceDoc.data()?['waktuMasuk'] == null) {
          return {'success': false, 'message': 'Anda belum absen masuk. Tidak bisa absen pulang.'};
        }
        if (attendanceDoc.data()?['waktuPulang'] != null) {
          return {'success': false, 'message': 'Anda sudah absen pulang sebelumnya.'};
        }
        await attendanceRef.update({
          'waktuPulang': now,
          'lastUpdated': now,
        });
        return {'success': true, 'message': 'Absen PULANG berhasil dicatat!'};
      }

      return {'success': false, 'message': 'Jenis absensi tidak valid.'};

    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal memproses absensi: $e',
        'error': e.toString(),
      };
    }
  }
}
