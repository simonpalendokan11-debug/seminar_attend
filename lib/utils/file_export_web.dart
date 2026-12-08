import 'package:flutter/foundation.dart';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<String> saveAndDownloadFile(Uint8List bytes, String fileName) async {
  String mimeType = fileName.endsWith('.csv') ? 'text/csv;charset=utf-8' : 'application/pdf';

  final blob = html.Blob([bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.AnchorElement(href: url)
    ..setAttribute('download', fileName)
    ..click();
  html.Url.revokeObjectUrl(url);
  return 'File $fileName berhasil diunduh ke browser Anda.';
}
