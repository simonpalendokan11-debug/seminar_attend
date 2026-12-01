import 'package:cloud_functions/cloud_functions.dart';

class ManualCheckinService {
  ManualCheckinService._();

  static final ManualCheckinService instance = ManualCheckinService._();

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> checkInManual({
    required String eventId,
    required String userId,
    required String jenis,
    required String alasan,
  }) async {
    try {
      final HttpsCallable callable =
          _functions.httpsCallable('adminManualCheckIn');

      final HttpsCallableResult result = await callable.call({
        'eventId': eventId,
        'userId': userId,
        'jenis': jenis,
        'alasan': alasan,
      });

      return {
        'success': true,
        'message': result.data['message'] ?? 'Berhasil dicatat.',
        'data': result.data,
      };
    } on FirebaseFunctionsException catch (e) {
      return {
        'success': false,
        'message': e.message ?? 'Terjadi kesalahan dari server.',
        'code': e.code,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal melakukan check-in manual. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
