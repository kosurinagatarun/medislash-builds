import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:medislashapk/core/api/api_client.dart';

final class PickedUploadFile {
  const PickedUploadFile({required this.path, required this.name, this.size});

  final String path;
  final String name;
  final int? size;
}

enum _Source { camera, photos, files }

abstract final class FilePickerService {
  /// Asks where the file is: camera, photo library or files. On iPhone the file chooser alone cannot
  /// reach photos. Photos are saved as JPEG. Throws [ApiException] when the camera is not allowed.
  static Future<List<PickedUploadFile>> pick(
    BuildContext context, {
    required List<String> extensions,
    bool allowMultiple = false,
  }) async {
    final source = await showModalBottomSheet<_Source>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, _Source.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from photos'), onTap: () => Navigator.pop(ctx, _Source.photos)),
          ListTile(leading: const Icon(Icons.folder_outlined), title: const Text('Choose a file (PDF)'), onTap: () => Navigator.pop(ctx, _Source.files)),
        ]),
      ),
    );
    if (source == null) return const [];
    if (source == _Source.files) {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: allowMultiple,
        type: FileType.custom,
        allowedExtensions: extensions,
        withReadStream: false,
      );
      return [
        for (final file in result?.files ?? const <PlatformFile>[])
          if (file.path != null) PickedUploadFile(path: file.path!, name: file.name, size: file.size),
      ];
    }
    try {
      final picker = ImagePicker();
      final images = source == _Source.photos && allowMultiple
          ? await picker.pickMultiImage(imageQuality: 85, maxWidth: 2400, maxHeight: 2400)
          : [
              await picker.pickImage(
                source: source == _Source.camera ? ImageSource.camera : ImageSource.gallery,
                imageQuality: 85,
                maxWidth: 2400,
                maxHeight: 2400,
              ),
            ].nonNulls.toList();
      return [
        for (final image in images) PickedUploadFile(path: image.path, name: image.name, size: await image.length()),
      ];
    } on PlatformException catch (_) {
      throw ApiException('Could not open the camera or photos. Allow access in your phone settings.');
    }
  }

  /// Attachments for second opinion and home care: what the server accepts, up to 10 MB each.
  static Future<List<PickedUploadFile>> pickDocuments(BuildContext context, {bool allowMultiple = true}) async {
    final picked = await pick(context, extensions: kRequestFileTypes, allowMultiple: allowMultiple);
    for (final file in picked) {
      final refusal = requestFileRefusal(file.name, file.size);
      if (refusal != null) throw ApiException(refusal);
    }
    return picked;
  }
}

const kRequestFileTypes = ['pdf', 'jpg', 'jpeg', 'png'];
const kRequestFileMaxBytes = 10 * 1024 * 1024;

String? requestFileRefusal(String name, int? size) {
  final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (!kRequestFileTypes.contains(extension)) return 'Choose a PDF or a photo (JPG or PNG).';
  if (size != null && size > kRequestFileMaxBytes) return 'Each file must be 10 MB or smaller.';
  return null;
}
