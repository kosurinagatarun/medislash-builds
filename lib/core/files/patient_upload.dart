
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/files/file_picker_service.dart';

/// Limits match the server: PDF or photo, up to 8 MB.
const kPatientFileTypes = ['pdf', 'jpg', 'jpeg', 'png', 'webp'];
const kPatientFileMaxBytes = 8 * 1024 * 1024;

/// Why a chosen file cannot be sent, or null when it can.
String? patientFileRefusal(String name, int? size) {
  final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (!kPatientFileTypes.contains(extension)) return 'Choose a PDF or a photo (JPG, PNG or WEBP).';
  if (size != null && size > kPatientFileMaxBytes) return 'The file is larger than 8 MB.';
  return null;
}

/// Opens the file chooser. Throws [ApiException] for a file the server would refuse.
Future<PickedUploadFile?> pickPatientFile() async {
  final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: kPatientFileTypes);
  final file = result?.files.firstOrNull;
  if (file == null || file.path == null) return null;
  final refusal = patientFileRefusal(file.name, file.size);
  if (refusal != null) throw ApiException(refusal);
  return PickedUploadFile(path: file.path!, name: file.name, size: file.size);
}

typedef PatientUpload = Future<void> Function(String endpoint, PickedUploadFile file, Map<String, dynamic> fields);

final patientUploadProvider = Provider<PatientUpload>((ref) {
  return (endpoint, file, fields) async {
    final res = await ref.read(apiClientProvider).postMultipart(
      endpoint,
      fields: {'file_name': file.name.length > 120 ? file.name.substring(file.name.length - 120) : file.name, ...fields},
      files: {'file': await MultipartFile.fromFile(file.path, filename: file.name)},
    );
    if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not upload the file');
  };
});
