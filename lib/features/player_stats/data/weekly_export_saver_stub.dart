import 'dart:typed_data';

Future<String> saveAndShareWeeklyExport({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  required String subject,
  required String text,
  required bool share,
}) {
  throw UnsupportedError('Export is not supported on this platform.');
}
