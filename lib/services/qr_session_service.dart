
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class QrSessionService {
  QrSessionService._();

  static final QrSessionService instance = QrSessionService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ID dokumen untuk setiap jenis sesi acara.
  String _sessionId(String eventId, String jenis) {
    return '${eventId}_$jenis';
  }

  DocumentReference<Map<String, dynamic>> _sessionRef(
      String eventId,
      String jenis,
      ) {
    return _firestore
        .collection('qrSessions')
        .doc(_sessionId(eventId, jenis));
  }

  // Membuat token acak 128-bit.
  String _generateToken() {
    final random = Random.secure();

    final bytes = List<int>.generate(
      16,
          (_) => random.nextInt(256),
    );

    return base64Url.encode(bytes).replaceAll('=', '');
  }

  // Mengambil data sesi QR.
  Future<Map<String, dynamic>?> getSession({
    required String eventId,
    required String jenis,
  }) async {
    final snapshot = await _sessionRef(eventId, jenis).get();

    if (!snapshot.exists) {
      return null;
    }

    return snapshot.data();
  }

  // Membuka sesi QR baru.
  Future<String> openSession({
    required String eventId,
    required String jenis,
  }) async {
    if (jenis != 'masuk' && jenis != 'pulang') {
      throw ArgumentError('Jenis sesi tidak valid.');
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Admin belum login.');
    }

    // Memastikan acara sudah berstatus berlangsung.
    final eventSnapshot = await _firestore
        .collection('events')
        .doc(eventId)
        .get();

    if (!eventSnapshot.exists) {
      throw Exception('Acara tidak ditemukan.');
    }

    final status = eventSnapshot.data()?['status'];

    if (status != 'berlangsung') {
      throw Exception(
        'Status acara harus berlangsung untuk membuka sesi QR.',
      );
    }

    final token = _generateToken();

    final now = DateTime.now();

    await _sessionRef(eventId, jenis).set({
      'sessionId': _sessionId(eventId, jenis),
      'eventId': eventId,
      'jenis': jenis,
      'token': token,
      'tokenSebelumnya': null,
      'issuedAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        now.add(const Duration(seconds: 25)),
      ),
      'status': 'aktif',
      'createdBy': user.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return token;
  }

  // Mengganti token QR setiap 30 detik.
  Future<String> rotateToken({
    required String eventId,
    required String jenis,
  }) async {
    final reference = _sessionRef(eventId, jenis);

    final snapshot = await reference.get();

    if (!snapshot.exists) {
      throw Exception('Sesi QR tidak ditemukan.');
    }

    final data = snapshot.data()!;

    if (data['status'] != 'aktif') {
      throw Exception('Sesi QR sudah ditutup.');
    }

    final tokenLama = data['token'];

    if (tokenLama is! String) {
      throw Exception('Token QR sebelumnya tidak valid.');
    }

    final tokenBaru = _generateToken();

    final now = DateTime.now();

    await reference.update({
      'tokenSebelumnya': tokenLama,
      'token': tokenBaru,
      'issuedAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        now.add(const Duration(seconds: 25)),
      ),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return tokenBaru;
  }

  // Menutup sesi QR.
  Future<void> closeSession({
    required String eventId,
    required String jenis,
  }) async {
    final reference = _sessionRef(eventId, jenis);

    final snapshot = await reference.get();

    if (!snapshot.exists) {
      throw Exception('Sesi QR tidak ditemukan.');
    }

    await reference.update({
      'status': 'ditutup',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
