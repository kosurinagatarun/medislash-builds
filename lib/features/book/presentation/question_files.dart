import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/files/file_picker_service.dart';
import 'package:medislashapk/core/files/patient_upload.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// "Attach a report" rows: the files waiting to be sent, and a row to add one.
final class AttachmentPicker extends StatelessWidget {
  const AttachmentPicker({super.key, required this.files, required this.onChanged, this.max = 5, this.title = 'Add a report or photo'});

  final List<PickedUploadFile> files;
  final ValueChanged<List<PickedUploadFile>> onChanged;
  final int max;
  final String title;

  Future<void> _add(BuildContext context) async {
    try {
      final file = await pickPatientFile(context);
      if (file != null) onChanged([...files, file]);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => DsGroup(children: [
        for (final f in files)
          DsRow(
            icon: Icons.description_outlined,
            tone: DsTone.green,
            title: f.name,
            trailing: IconButton(tooltip: 'Remove ${f.name}', onPressed: () => onChanged([...files]..remove(f)), icon: const Icon(Icons.close_rounded, size: 18)),
          ),
        if (files.length < max) DsRow(icon: Icons.photo_camera_outlined, title: title, onTap: () => _add(context)),
      ]);
}

/// Files already attached to a question thread.
final class ThreadAttachments extends StatelessWidget {
  const ThreadAttachments(this.raw, {super.key});

  final dynamic raw;

  @override
  Widget build(BuildContext context) {
    final files = raw is List ? raw.whereType<Map>().toList() : const <Map>[];
    if (files.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DsGroup(children: [
        for (final f in files)
          DsRow(
            icon: Icons.attach_file_rounded,
            title: f['file_name']?.toString() ?? 'File',
            subtitle: 'Tap to open',
            onTap: () {
              final url = resolveMediaUrl(f['file']?.toString());
              if (url.isNotEmpty) launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
          ),
      ]),
    );
  }
}
