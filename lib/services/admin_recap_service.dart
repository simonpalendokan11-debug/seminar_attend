import 'package:cloud_functions/cloud_functions.dart';

class AdminRecapService {
  AdminRecapService._();

  static final AdminRecapService instance = AdminRecapService._();

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> getRecap(String eventId) async {
    try {
      final HttpsCallable callable =
          _functions.httpsCallable('getAdminAttendanceRecap');

      final HttpsCallableResult result = await callable.call(<String, dynamic>{
        'eventId': eventId,
      });

      return {
        'success': true,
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
        'message': 'Gagal mengambil rekap. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
