import 'package:cloud_functions/cloud_functions.dart';

class ParticipantHistoryService {
  ParticipantHistoryService._();

  static final ParticipantHistoryService instance =
      ParticipantHistoryService._();

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> getHistory() async {
    try {
      final HttpsCallable callable =
          _functions.httpsCallable('getParticipantHistory');

      // Memanggil fungsi tanpa argumen UID (karena diambil otomatis via request.auth)
      final HttpsCallableResult result = await callable.call();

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
        'message': 'Gagal mengambil riwayat. Periksa koneksi Anda.',
        'error': e.toString(),
      };
    }
  }
}
