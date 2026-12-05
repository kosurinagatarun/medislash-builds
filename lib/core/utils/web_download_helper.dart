import "dart:io";

import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:path_provider/path_provider.dart";

/// Saves WebView-triggered downloads to app storage and surfaces the saved path.
final class WebDownloadHelper {
  WebDownloadHelper._({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  static final WebDownloadHelper instance = WebDownloadHelper._();

  Future<File?> saveFromRequest(DownloadStartRequest request) async {
    final uri = Uri.parse(request.url.toString());

    try {
      final dir = await getApplicationDocumentsDirectory();
      final name =
          request.suggestedFilename ?? _fileNameFromUrl(uri) ?? 'medislash_download';
      final path = '${dir.path}/$name';

      await _dio.downloadUri(uri, path);
      debugPrint('WebDownloadHelper: saved to $path');
      return File(path);
    } catch (e, st) {
      debugPrint('WebDownloadHelper: failed $e');
      debugPrint('$st');
      return null;
    }
  }

  String? _fileNameFromUrl(Uri url) {
    final segment = url.pathSegments.isEmpty ? '' : url.pathSegments.last;
    if (segment.isEmpty) return null;
    return segment;
  }
}
