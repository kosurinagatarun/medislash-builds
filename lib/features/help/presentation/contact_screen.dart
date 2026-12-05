import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart' show faqListProvider;
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

/// The server needs a subject; used when the writer leaves it empty.
const _defaultSubject = 'Message from the app';

/// Opening hours as the website's FAQ states them: `(title, line)` or null.
(String, String)? hoursFromFaq(List<Map<String, dynamic>>? faq) {
  for (final item in faq ?? const <Map<String, dynamic>>[]) {
    if (!(item['question']?.toString().toLowerCase().contains('operating hours') ?? false)) continue;
    final answer = item['answer']?.toString().trim() ?? '';
    if (answer.isEmpty) return null;
    if (answer.contains('24 hours') && answer.contains('7 days')) return ('Open every day', '24 hours');
    return ('Operating hours', answer);
  }
  return null;
}

final class ContactUsScreen extends ConsumerStatefulWidget {
  const ContactUsScreen({super.key, this.subject});

  final String? subject;

  @override
  ConsumerState<ContactUsScreen> createState() => _ContactUsScreenState();
}

final class _ContactUsScreenState extends ConsumerState<ContactUsScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  late final _subject = TextEditingController(text: widget.subject ?? '');
  final _message = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty || _message.text.trim().isEmpty) {
      _toast('Please fill name, email, and message');
      return;
    }
    setState(() => _loading = true);
    try {
      final mobile = _mobile.text.trim();
      final subject = _subject.text.trim();
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addContactUs,
            auth: false,
            data: {
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'subject': subject.isEmpty ? _defaultSubject : subject,
              'message': mobile.isEmpty ? _message.text.trim() : '${_message.text.trim()}\n\nMobile: $mobile',
            },
          );
      if (!res.isSuccessful) {
        throw ApiException(res.message ?? 'Could not send message');
      }
      if (mounted) {
        _toast('Message sent');
        _name.clear();
        _mobile.clear();
        _email.clear();
        _subject.clear();
        _message.clear();
      }
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).valueOrNull;
    String value(String key) => configValue(config, key).trim();
    final phone = value('phone');
    final phone2 = value('phone_second');
    final whatsapp = value('whatsapp');
    final email = value('email');
    final address = value('address');
    final hours = hoursFromFaq(ref.watch(faqListProvider).valueOrNull);

    DsRow call(String number) => DsRow(
          title: 'Call',
          subtitle: displayPhone(number),
          icon: Icons.call_outlined,
          onTap: () => _open(Uri.parse('tel:${number.replaceAll(RegExp(r'[^\d+]'), '')}')),
        );

    final reach = <Widget>[
      if (phone.isNotEmpty) call(phone),
      if (phone2.isNotEmpty && phone2 != phone && phone2 != whatsapp) call(phone2),
      if (whatsapp.isNotEmpty)
        DsRow(
          title: 'WhatsApp',
          subtitle: displayPhone(whatsapp),
          icon: Icons.near_me_outlined,
          tone: DsTone.green,
          onTap: () => _open(Uri.parse('https://wa.me/${whatsapp.replaceAll(RegExp(r'[^\d]'), '')}')),
        ),
      if (email.isNotEmpty)
        DsRow(title: 'Email', subtitle: email, icon: Icons.mail_outline_rounded, onTap: () => _open(Uri.parse('mailto:$email'))),
    ];

    return PageShell(
      title: 'Contact us',
      bottom: DsButton('Send message', loading: _loading, onPressed: _submit),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 28),
        children: [
          if (reach.isNotEmpty) DsGroup(children: reach),
          const DsLabel('Send a message'),
          DsGroup(children: [
            DsFieldRow('Name', controller: _name, hint: 'Your name', textCapitalization: TextCapitalization.words),
            DsFieldRow('Mobile', controller: _mobile, hint: 'Your number', keyboardType: TextInputType.phone),
            DsFieldRow('Email', controller: _email, hint: 'Your email', keyboardType: TextInputType.emailAddress),
            DsFieldRow('Subject', controller: _subject, hint: 'Optional', textCapitalization: TextCapitalization.sentences),
          ]),
          const SizedBox(height: 12),
          TextAreaCard(controller: _message, hint: 'How can we help?', lines: 5),
          if (hours != null) ...[
            const DsLabel('Hours'),
            DsGroup(children: [DsRow(title: hours.$1, subtitle: hours.$2, icon: Icons.schedule_rounded)]),
          ],
          if (address.isNotEmpty) ...[
            const DsLabel('Address'),
            DsGroup(children: [DsRow(title: 'Office', subtitle: address, icon: Icons.location_on_outlined, tone: DsTone.green)]),
          ],
        ],
      ),
    );
  }
}
