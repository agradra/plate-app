import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// 백업 JSON 파일을 기기 저장소에 저장하거나 불러오는 추상화
abstract class BackupFileStorage {
  const BackupFileStorage();

  /// [fileName]으로 [content]를 저장하고 저장된 경로/식별자를 반환한다. 취소 시 `null`.
  Future<String?> saveJsonFile({
    required String fileName,
    required String content,
  });

  /// 사용자가 선택한 JSON 파일의 UTF-8 문자열을 반환한다. 취소 시 `null`.
  Future<String?> pickJsonFile();
}

/// `file_picker` 기반 기기 파일 저장/불러오기 구현
class FilePickerBackupStorage extends BackupFileStorage {
  const FilePickerBackupStorage();

  @override
  Future<String?> saveJsonFile({
    required String fileName,
    required String content,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final outputUri = await FilePicker.saveFile(
      dialogTitle: '백업 파일 저장',
      fileName: fileName,
      bytes: bytes,
    );

    if (outputUri == null) return null;

    if (!kIsWeb &&
        (Platform.isWindows || Platform.isMacOS || Platform.isLinux) &&
        outputUri.isScheme('file')) {
      final file = File.fromUri(outputUri);
      await file.writeAsBytes(bytes, flush: true);
    }

    return outputUri.toString();
  }

  @override
  Future<String?> pickJsonFile() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: '백업 파일 선택',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );

    if (files.isEmpty) return null;

    final file = files.first;
    final bytes = await file.readAsBytes();
    final decoded = utf8.decode(bytes);
    return decoded.startsWith('\uFEFF') ? decoded.substring(1) : decoded;
  }
}
