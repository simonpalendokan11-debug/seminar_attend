import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

Future<String> saveAndDownloadFile(Uint8List bytes, String fileName) async {
  Directory? directory;
  if (Platform.isAndroid) {
    directory = Directory('/storage/emulated/0/Download');
    if (!await directory.exists()) {
      directory = await getExternalStorageDirectory();
    }
  } else {
    directory = await getApplicationDocumentsDirectory();
  }

  final String path = '${directory?.path}/$fileName';
  final File file = File(path);
  await file.writeAsBytes(bytes);
  return 'Berhasil diekspor ke: $path';
}
