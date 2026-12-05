import 'package:file_picker/file_picker.dart';

final class PickedUploadFile {
  const PickedUploadFile({required this.path, required this.name, this.size});

  final String path;
  final String name;
  final int? size;
}

abstract final class FilePickerService {
  static Future<List<PickedUploadFile>> pickDocuments({bool allowMultiple = true}) async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: allowMultiple,
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'doc', 'docx'],
      withReadStream: false,
    );
    if (result == null) return const [];
    return [
      for (final file in result.files)
        if (file.path != null)
          PickedUploadFile(path: file.path!, name: file.name, size: file.size),
    ];
  }
}
