import 'package:medislashapk/core/files/share_origin.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';

final _generatedPdf = RegExp(r'/(invoice|prescription)/generatePDF/(\d+)$');

/// Generated invoice and prescription PDFs need a signed-in request, which the phone's browser cannot make.
/// Returns a short-lived signed link for them, any other address unchanged, or null if the server refused.
Future<String?> browserDocumentUrl(ApiClient api, String url) async {
  final match = _generatedPdf.firstMatch(url);
  if (match == null) return url;
  try {
    final res = await api.get('${match[1]}/link/${match[2]}', auth: true);
    final data = res.data;
    final link = data is Map ? data['url']?.toString() : null;
    return (link == null || link.isEmpty) ? null : link;
  } catch (_) {
    return null;
  }
}

void _failed(BuildContext context) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Could not open this file. Please try again.')));
}

/// Open a document in the browser or PDF viewer.
Future<void> openDocument(BuildContext context, ApiClient api, String url) async {
  final link = await browserDocumentUrl(api, url);
  final uri = link == null ? null : Uri.tryParse(link);
  final opened = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!opened && context.mounted) _failed(context);
}

/// Share the file itself: a signed link would expire before the recipient opens it.
Future<void> sharePdf(BuildContext context, ApiClient api, String url, {required String fileName, required String text}) async {
  final origin = shareOrigin(context);
  try {
    final link = await browserDocumentUrl(api, url);
    if (link == null) throw StateError('no link');
    final dir = await getTemporaryDirectory();
    final extension = sharedFileExtension(link);
    final path = '${dir.path}/${fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-')}.$extension';
    await Dio().download(link, path);
    await Share.shareXFiles([XFile(path, mimeType: _mimeTypes[extension])], text: text, sharePositionOrigin: origin);
  } catch (_) {
    if (context.mounted) _failed(context);
  }
}

const _mimeTypes = {'pdf': 'application/pdf', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'};

/// The kind of file behind a link; generated documents have no extension and are PDFs.
String sharedFileExtension(String link) {
  final path = Uri.tryParse(link)?.path ?? '';
  final extension = path.contains('.') ? path.split('.').last.toLowerCase() : '';
  return _mimeTypes.containsKey(extension) ? extension : 'pdf';
}
