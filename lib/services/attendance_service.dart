import 'package:cloud_functions/cloud_functions.dart';

class AttendanceService {
  AttendanceService._();

  static final AttendanceService instance = AttendanceService._();

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> validateCheckIn(Map<String, dynamic> payload) async {
    try {
      final HttpsCallable callable = _functions.httpsCallable('validateCheckIn');

      final HttpsCallableResult result = await callable.call(payload);

      return {
        'success': true,
        'message': result.data['message'] ?? 'Absensi berhasil dicatat.',
        'data': result.data,
      };
    } on FirebaseFunctionsException catch (e) {
      return {
        'success': false,
        'message': e.message ?? 'Terjadi kesalahan pada server.',
        'code': e.code,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal menghubungi server. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
