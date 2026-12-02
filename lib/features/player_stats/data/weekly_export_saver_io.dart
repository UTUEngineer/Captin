import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<String> saveAndShareWeeklyExport({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
  required String subject,
  required String text,
  required bool share,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final exportDir = Directory('${dir.path}/weekly_exports');
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }
  final file = File('${exportDir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);

  if (share) {
    await Share.shareXFiles(
      [XFile(file.path, mimeType: mimeType, name: fileName)],
      subject: subject,
      text: text,
    );
  }
  return file.path;
}
