import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/files/file_picker_service.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

const _docTypes = [
  ('prescription', 'Prescription'),
  ('lab_reports', 'Lab reports'),
  ('scan_reports', 'Scan reports'),
  ('discharge_summary', 'Discharge summary'),
  ('other', 'Other'),
];

const _genders = ['Male', 'Female', 'Other'];

final class SecondOpinionScreen extends ConsumerStatefulWidget {
  const SecondOpinionScreen({super.key});

  @override
  ConsumerState<SecondOpinionScreen> createState() => _SecondOpinionScreenState();
}

final class _SecondOpinionScreenState extends ConsumerState<SecondOpinionScreen> {
  bool _loading = false;
  String? _submittedId;

  final _patientName = TextEditingController();
  final _age = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _diagnosis = TextEditingController();
  final _symptoms = TextEditingController();
  final _problemDuration = TextEditingController();
  final _currentTreatment = TextEditingController();
  final _currentMedications = TextEditingController();
  final _treatingDoctor = TextEditingController();
  final _hospitalName = TextEditingController();
  final _specialty = TextEditingController();
  final _docTypesOther = TextEditingController();
  final _reason = TextEditingController();
  final _signature = TextEditingController();

  String? _gender;
  String _preferredMode = 'online';
  DateTime? _preferredDate;
  TimeOfDay? _preferredTime;
  final Set<String> _documentTypes = {};
  final List<PickedUploadFile> _attachments = [];
  bool _consent = false;

  final _caseKey = GlobalKey();
  final _patientKey = GlobalKey();
  final _medicalKey = GlobalKey();
  final _doctorKey = GlobalKey();
  final _consentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final user = ref.read(authStateProvider).user;
    if (user != null) {
      _patientName.text = user.displayName;
      _phone.text = user.phone ?? '';
      _email.text = user.raw['email']?.toString() ?? '';
      _signature.text = user.displayName;
      final gender = user.raw['gender']?.toString().trim().toLowerCase();
      _gender = _genders.where((g) => g.toLowerCase() == gender).firstOrNull;
      final age = user.raw['age'];
      if (age != null) _age.text = age.toString();
    }
  }

  @override
  void dispose() {
    _patientName.dispose();
    _age.dispose();
    _phone.dispose();
    _email.dispose();
    _city.dispose();
    _diagnosis.dispose();
    _symptoms.dispose();
    _problemDuration.dispose();
    _currentTreatment.dispose();
    _currentMedications.dispose();
    _treatingDoctor.dispose();
    _hospitalName.dispose();
    _specialty.dispose();
    _docTypesOther.dispose();
    _reason.dispose();
    _signature.dispose();
    super.dispose();
  }

  /// First missing part of the page, as `(message, section)`.
  (String, GlobalKey)? _missing() {
    bool empty(TextEditingController c) => c.text.trim().isEmpty;
    if (empty(_patientName)) return ('Enter patient name', _caseKey);
    if (empty(_diagnosis)) return ('Enter the suggested surgery or diagnosis', _caseKey);
    if (empty(_reason)) return ('Add a note on why you want a second opinion', _caseKey);
    if (_attachments.isEmpty) return ('Upload at least one report or document', _caseKey);
    if (empty(_age) || (_gender ?? '').isEmpty || empty(_phone) || empty(_email) || empty(_city)) {
      return ('Complete all patient details', _patientKey);
    }
    if (empty(_symptoms) || empty(_problemDuration) || empty(_currentTreatment) || empty(_currentMedications)) {
      return ('Complete all medical details', _medicalKey);
    }
    if (empty(_treatingDoctor) || empty(_hospitalName) || empty(_specialty)) {
      return ('Complete doctor and hospital details', _doctorKey);
    }
    if (empty(_signature) || !_consent) return ('Sign your name and accept consent', _consentKey);
    return null;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickFiles() async {
    final List<PickedUploadFile> picked;
    try {
      picked = await FilePickerService.pickDocuments(context);
    } catch (e) {
      if (mounted) _toast(e.toString());
      return;
    }
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _attachments.addAll(picked);
      if (_attachments.length > 10) {
        _attachments.removeRange(10, _attachments.length);
      }
    });
  }

  String _preferredDateTime() {
    if (_preferredDate == null) return '';
    final date = DateFormat('yyyy-MM-dd').format(_preferredDate!);
    if (_preferredTime == null) return date;
    final hour = _preferredTime!.hour.toString().padLeft(2, '0');
    final minute = _preferredTime!.minute.toString().padLeft(2, '0');
    return '$date $hour:$minute';
  }

  Future<void> _submit() async {
    final missing = _missing();
    if (missing != null) {
      _toast(missing.$1);
      final section = missing.$2.currentContext;
      if (section != null) Scrollable.ensureVisible(section, duration: AppMotion.page, alignment: 0.05);
      return;
    }
    setState(() => _loading = true);
    try {
      final formData = FormData.fromMap({
        'patient_name': _patientName.text.trim(),
        'age': _age.text.trim(),
        'gender': _gender ?? '',
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'city': _city.text.trim(),
        'diagnosis_summary': _diagnosis.text.trim(),
        'symptoms': _symptoms.text.trim(),
        'problem_duration': _problemDuration.text.trim(),
        'current_treatment': _currentTreatment.text.trim(),
        'current_medications': _currentMedications.text.trim(),
        'treating_doctor_name': _treatingDoctor.text.trim(),
        'hospital_name': _hospitalName.text.trim(),
        'specialty_required': _specialty.text.trim(),
        'document_types_other': _docTypesOther.text.trim(),
        'reason': _reason.text.trim(),
        'preferred_mode': _preferredMode,
        'preferred_datetime': _preferredDateTime(),
        'signature_name': _signature.text.trim(),
        'document_types': jsonEncode(_documentTypes.toList()),
        'consent_accepted': _consent ? '1' : '0',
      });
      for (final attachment in _attachments) {
        formData.files.add(
          MapEntry('attachments[]', ApiClient.filePart(attachment.path, filename: attachment.name)),
        );
      }

      final res = await ref.read(apiClientProvider).postFormData(
            ApiEndpoints.addSecondOpinion,
            formData: formData,
            auth: true,
          );
      if (!res.status && res.response != 200) {
        throw ApiException(res.message ?? 'Could not submit request');
      }
      final id = res.mapData?['id']?.toString() ?? (res.data is Map ? (res.data as Map)['id']?.toString() : null);
      if (mounted) setState(() => _submittedId = id ?? 'ok');
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      initialDate: _preferredDate ?? DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _preferredDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _preferredTime ?? TimeOfDay.now());
    if (picked != null && mounted) setState(() => _preferredTime = picked);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final phone = configValue(ref.watch(appConfigProvider).valueOrNull, 'phone');
    if (!auth.isLoggedIn) {
      return PageShell(
        title: 'Second opinion',
        bottom: DsButton('Sign in', onPressed: () => context.push(RoutePaths.login)),
        body: const StateBody(
          title: 'Sign in to continue',
          message: 'Sign in to request a second opinion.',
          icon: Icons.lock_outline_rounded,
        ),
      );
    }

    if (_submittedId != null) {
      return SentPage(
        pageTitle: 'Second opinion',
        title: 'Reports received',
        message: 'We will contact you about your second opinion.',
        reference: _submittedId == 'ok' ? null : _submittedId,
        buttonLabel: 'Done',
        onPressed: () => context.go(RoutePaths.home),
      );
    }

    return PageShell(
      title: 'Second opinion',
      bottom: DsButton('Send request', loading: _loading, onPressed: _submit),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 12, AppSpacing.screen, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share your reports before you decide on surgery.', key: _caseKey, style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4)),
            SoftField(label: 'Patient name', controller: _patientName, hint: 'Full name', icon: Icons.person_outline_rounded, textCapitalization: TextCapitalization.words),
            SoftField(label: 'Suggested surgery', controller: _diagnosis, hint: 'Knee replacement', icon: Icons.description_outlined, maxLines: 3),
            SoftField(label: 'Notes', controller: _reason, hint: 'Add anything the doctor should know', maxLines: 5),
            const SizedBox(height: 12),
            AttachCard(title: 'Attach reports', subtitle: 'PDF or photo', onTap: _pickFiles),
            if (_attachments.isNotEmpty) FileList(names: [for (final f in _attachments) f.name], onRemove: (i) => setState(() => _attachments.removeAt(i))),
            const DsLabel('How a second opinion works'),
            const DsSteps([
              ('Share your reports', 'And the surgery suggested'),
              ('We review the request', 'And contact you'),
              ('Meet a specialist', 'Decide with more information'),
            ]),
            DsLabel('Patient details', key: _patientKey),
            DsGroup(children: [
              DsFieldRow('Age', controller: _age, hint: 'In years', keyboardType: TextInputType.number),
              DsFieldRow('Mobile', controller: _phone, hint: 'Contact number', keyboardType: TextInputType.phone),
              DsFieldRow('Email', controller: _email, hint: 'Your email', keyboardType: TextInputType.emailAddress),
              DsFieldRow('City', controller: _city, hint: 'City or area', textCapitalization: TextCapitalization.words),
            ]),
            const DsLabel('Gender'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in _genders) DsChoice(label: g, selected: _gender == g, onTap: () => setState(() => _gender = g)),
            ]),
            SoftField(key: _medicalKey, label: 'Symptoms or complaints', controller: _symptoms, hint: 'What you feel', maxLines: 4),
            SoftField(label: 'How long has it been', controller: _problemDuration, hint: 'For example, six months'),
            SoftField(label: 'Treatment so far', controller: _currentTreatment, hint: 'Current treatment taken', maxLines: 4),
            SoftField(label: 'Medicines you take', controller: _currentMedications, hint: 'Current medications', maxLines: 4),
            DsLabel('Doctor and hospital', key: _doctorKey),
            DsGroup(children: [
              DsFieldRow('Doctor', controller: _treatingDoctor, hint: 'Treating doctor', textCapitalization: TextCapitalization.words),
              DsFieldRow('Hospital', controller: _hospitalName, hint: 'Hospital or clinic', textCapitalization: TextCapitalization.words),
              DsFieldRow('Speciality', controller: _specialty, hint: 'Speciality required', textCapitalization: TextCapitalization.words),
            ]),
            const DsLabel('Types of report attached'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final type in _docTypes)
                DsChoice(
                  label: type.$2,
                  selected: _documentTypes.contains(type.$1),
                  onTap: () => setState(() => _documentTypes.contains(type.$1) ? _documentTypes.remove(type.$1) : _documentTypes.add(type.$1)),
                ),
            ]),
            if (_documentTypes.contains('other')) SoftField(label: 'Other document type', controller: _docTypesOther),
            const DsLabel('How would you like to meet'),
            DsSegmented<String>(
              segments: const {'online': 'Online', 'in_person': 'In person'},
              value: _preferredMode,
              onChanged: (v) => setState(() => _preferredMode = v),
            ),
            const SizedBox(height: 12),
            DsGroup(children: [
              DsRow(
                title: 'Preferred date',
                value: _preferredDate == null ? 'Optional' : DateFormat('EEE, d MMM yyyy').format(_preferredDate!),
                icon: Icons.calendar_today_outlined,
                onTap: _pickDate,
              ),
              DsRow(
                title: 'Preferred time',
                value: _preferredTime?.format(context) ?? 'Optional',
                icon: Icons.schedule_rounded,
                tone: DsTone.green,
                onTap: _preferredDate == null ? () => _toast('Choose a date first') : _pickTime,
              ),
            ]),
            SoftField(key: _consentKey, label: 'Signature (full name)', controller: _signature, hint: 'Your full name', icon: Icons.edit_outlined, textCapitalization: TextCapitalization.words),
            const SizedBox(height: 12),
            ConsentRow(value: _consent, onChanged: (v) => setState(() => _consent = v), text: 'I consent to share my medical records for a second opinion'),
            const DsLabel('Need help?'),
            DsGroup(children: [
              if (phone.isNotEmpty)
                DsRow(
                  title: 'Call MediSlash',
                  subtitle: displayPhone(phone),
                  icon: Icons.call_outlined,
                  onTap: () => launchUrl(Uri.parse('tel:${phone.replaceAll(RegExp(r'[^\d+]'), '')}')),
                ),
              DsRow(title: 'Questions and answers', subtitle: 'How visits and payments work', icon: Icons.help_outline_rounded, tone: DsTone.green, onTap: () => context.push(RoutePaths.faq)),
            ]),
          ],
        ),
      ),
    );
  }
}
