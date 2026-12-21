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
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

const homeCareServiceTypes = ['nursing', 'physiotherapy', 'caretaker'];

const _serviceMeta = <String, ({String title, String summary, String formLabel, String carePlaceholder, IconData icon, DsTone tone})>{
  'nursing': (
    title: 'Nursing',
    summary: 'Trained nurses',
    formLabel: 'home care nursing',
    carePlaceholder: 'For how many days, and what kind of care',
    icon: Icons.add_rounded,
    tone: DsTone.blue,
  ),
  'physiotherapy': (
    title: 'Physiotherapy',
    summary: 'Recovery at home',
    formLabel: 'home care physiotherapy',
    carePlaceholder: 'For how many days, and what kind of care',
    icon: Icons.timeline_rounded,
    tone: DsTone.green,
  ),
  'caretaker': (
    title: 'Care taker',
    summary: 'Daily support',
    formLabel: 'home care taker',
    carePlaceholder: 'For how many days, and what kind of care',
    icon: Icons.people_outline_rounded,
    tone: DsTone.blue,
  ),
};

/// Contact form opened for home care needs that have no request type of their own.
final _otherNeedPath = '${RoutePaths.contactUs}?subject=${Uri.encodeQueryComponent('Home care')}';

/// Hub: nursing, physiotherapy or care taker, plus the other care services.
final class HomeCareHubScreen extends StatelessWidget {
  const HomeCareHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PageShell(
      showBack: false,
      toolbar: false,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 3, AppSpacing.screen, 28),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(offset: const Offset(-3, 0), child: RoundBackButton(onPressed: () => dsGoBack(context))),
          ),
          const SizedBox(height: 2),
          Semantics(
            header: true,
            child: Text('Home care', style: TextStyle(color: AppColors.textPrimary, fontSize: 34, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
          ),
          Text('Care at your home', style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.43)),
          const SizedBox(height: 17),
          DsGradientPanel(
            padding: const EdgeInsets.fromLTRB(15, 22, 15, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 190,
                  child: Text('Trained help, at your door', style: TextStyle(color: Colors.white, fontSize: 24, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                ),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: () => context.push(_otherNeedPath),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF14558C),
                    minimumSize: const Size(48, 36),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Request a call', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          DsGroup(children: [
            for (final type in homeCareServiceTypes)
              DsRow(
                title: _serviceMeta[type]!.title,
                subtitle: _serviceMeta[type]!.summary,
                icon: _serviceMeta[type]!.icon,
                tone: _serviceMeta[type]!.tone,
                onTap: () => context.push(RoutePaths.homeCareServicePath(type)),
              ),
            DsRow(title: 'Other home care', subtitle: 'Tell us your need', icon: Icons.home_outlined, tone: DsTone.green, onTap: () => context.push(_otherNeedPath)),
          ]),
          const DsLabel('More services'),
          DsGroup(children: [
            DsRow(title: 'Second opinion', subtitle: 'Before surgery', icon: Icons.health_and_safety_outlined, onTap: () => context.push(RoutePaths.secondOpinion)),
            DsRow(title: 'Ambulance', subtitle: 'Request or call', icon: Icons.airport_shuttle_outlined, tone: DsTone.green, onTap: () => context.push(RoutePaths.ambulance)),
          ]),
          const DsLabel('Why MediSlash home care'),
          const DsChecklist(['Tell us the need once', 'We call you to confirm before anyone visits', 'Ask about charges on the call']),
        ],
      ),
    );
  }
}

/// Request form for one service type — mirrors website `HomeCareRequest.jsx`.
final class HomeCareRequestScreen extends ConsumerStatefulWidget {
  const HomeCareRequestScreen({super.key, required this.serviceType});

  final String serviceType;

  @override
  ConsumerState<HomeCareRequestScreen> createState() => _HomeCareRequestScreenState();
}

final class _HomeCareRequestScreenState extends ConsumerState<HomeCareRequestScreen> {
  final _patientName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _careNeeds = TextEditingController();
  final _notes = TextEditingController();

  String _requestMode = 'custom'; // package | custom
  int? _selectedPackageId;
  DateTime? _preferredDate;
  String? _preferredTime; // Morning | Afternoon | Evening
  bool _consent = false;
  bool _loading = false;
  bool _packagesLoading = true;
  String? _submittedId;
  List<Map<String, dynamic>> _packages = const [];
  final List<PickedUploadFile> _attachments = [];
  bool _prefilled = false;

  late final String _serviceType;
  late final ({String title, String summary, String formLabel, String carePlaceholder, IconData icon, DsTone tone}) _meta;

  /// True when the account has no email, so the form has to ask for it up front.
  bool _askEmail = false;
  bool _thisWeek = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.serviceType.toLowerCase().trim();
    _serviceType = homeCareServiceTypes.contains(raw) ? raw : 'nursing';
    _meta = _serviceMeta[_serviceType]!;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _ensureAuthAndPrefill();
      await _loadPackages();
    });
  }

  @override
  void dispose() {
    _patientName.dispose();
    _phone.dispose();
    _email.dispose();
    _city.dispose();
    _address.dispose();
    _careNeeds.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _ensureAuthAndPrefill() async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: RoutePaths.homeCareServicePath(_serviceType),
    );
    if (!mounted) return;
    if (!ok) {
      context.pop();
      return;
    }
    _prefillFromUser();
  }

  void _prefillFromUser() {
    if (_prefilled) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    _prefilled = true;
    final name = [user.fName, user.lName].where((e) => (e ?? '').trim().isNotEmpty).join(' ').trim();
    if (name.isNotEmpty && _patientName.text.isEmpty) _patientName.text = name;
    if ((user.phone ?? '').isNotEmpty && _phone.text.isEmpty) _phone.text = user.phone!;
    if ((user.email ?? '').isNotEmpty && _email.text.isEmpty) {
      _email.text = user.email!;
    } else {
      final rawEmail = user.raw['email']?.toString() ?? '';
      if (rawEmail.isNotEmpty && _email.text.isEmpty) _email.text = rawEmail;
    }
    _askEmail = _email.text.trim().isEmpty;
    setState(() {});
  }

  Future<void> _loadPackages() async {
    setState(() => _packagesLoading = true);
    try {
      final res = await ref.read(apiClientProvider).get(
            ApiEndpoints.publicHomeCarePackages,
            auth: false,
            query: {'service_type': _serviceType},
          );
      final list = res.listData;
      if (!mounted) return;
      setState(() {
        _packages = list;
        _packagesLoading = false;
        if (list.isEmpty) {
          _requestMode = 'custom';
          _selectedPackageId = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _packages = const [];
        _packagesLoading = false;
        _requestMode = 'custom';
      });
    }
  }

  Future<void> _pickFiles() async {
    final List<PickedUploadFile> picked;
    try {
      picked = await FilePickerService.pickDocuments(context, allowMultiple: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _attachments.addAll(picked);
      if (_attachments.length > 5) {
        _attachments.removeRange(5, _attachments.length);
      }
    });
  }

  Future<void> _call(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.isEmpty) return;
    await launchUrl(Uri.parse('tel:$digits'));
  }

  String _startsFrom(dynamic price) {
    final n = double.tryParse('${price ?? ''}');
    if (n == null) return '';
    final label = n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
    return 'Starts from ₹$label';
  }

  Future<void> _submit() async {
    if (!ref.read(authStateProvider).isLoggedIn) {
      final ok = await ensureLoggedInDialog(
        context,
        ref,
        signupRedirect: RoutePaths.homeCareServicePath(_serviceType),
      );
      if (!ok || !mounted) return;
      _prefillFromUser();
    }

    if (_patientName.text.trim().isEmpty) {
      _toast('Enter patient name');
      return;
    }
    if (_phone.text.trim().isEmpty) {
      _toast('Enter phone number');
      return;
    }
    if (_email.text.trim().isEmpty) {
      _toast('Enter email');
      return;
    }
    if (_city.text.trim().isEmpty) {
      _toast('Enter city');
      return;
    }
    if (_requestMode == 'package' && _selectedPackageId == null) {
      _toast('Please select a package from the list');
      return;
    }
    if (_requestMode == 'custom' && _careNeeds.text.trim().isEmpty) {
      _toast('Please describe your care needs');
      return;
    }
    if (!_consent) {
      _toast('Consent is required');
      return;
    }

    final day = _thisWeek ? 'This week' : (_preferredDate == null ? '' : DateFormat('yyyy-MM-dd').format(_preferredDate!));
    final preferredDatetime = [day, _preferredTime ?? ''].where((v) => v.isNotEmpty).join(' ');

    setState(() => _loading = true);
    try {
      final fields = <String, dynamic>{
        'service_type': _serviceType,
        'patient_name': _patientName.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'city': _city.text.trim(),
        'address': _address.text.trim(),
        'care_needs': _careNeeds.text.trim(),
        'preferred_datetime': preferredDatetime,
        'notes': _notes.text.trim(),
        'consent_accepted': '1',
      };
      if (_requestMode == 'package' && _selectedPackageId != null) {
        fields['home_care_package_id'] = '${_selectedPackageId!}';
      }

      final formData = FormData.fromMap(fields);
      for (final file in _attachments) {
        formData.files.add(
          MapEntry(
            'attachments[]',
            ApiClient.filePart(file.path, filename: file.name),
          ),
        );
      }

      final res = await ref.read(apiClientProvider).postFormData(
            ApiEndpoints.addHomeCareRequest,
            formData: formData,
            auth: true,
          );
      if (!res.isSuccessful && res.response != 200) {
        throw ApiException(res.message ?? 'Could not submit request');
      }
      final id = res.mapData?['id']?.toString() ??
          (res.data is Map ? (res.data as Map)['id']?.toString() : null);
      if (mounted) setState(() => _submittedId = id ?? 'ok');
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _preferredDate ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _preferredDate = picked;
        _thisWeek = false;
      });
    }
  }

  void _pickDay(DateTime day) => setState(() {
        _preferredDate = DateUtils.isSameDay(_preferredDate, day) && !_thisWeek ? null : day;
        _thisWeek = false;
      });

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).valueOrNull;
    final companyPhone = configValue(config, 'phone');
    final loggedIn = ref.watch(authStateProvider).isLoggedIn;
    final title = '${_meta.title} at home';

    if (_submittedId != null) {
      return SentPage(
        pageTitle: 'Home care',
        title: 'Request sent',
        message: 'Our team will call you to confirm.',
        reference: _submittedId == 'ok' ? null : _submittedId,
        buttonLabel: 'Done',
        onPressed: () => context.go(RoutePaths.home),
      );
    }
    if (!loggedIn) {
      return PageShell(
        title: title,
        bottom: DsButton('Sign in', onPressed: _ensureAuthAndPrefill),
        body: StateBody(title: 'Sign in to continue', message: 'Sign in to request ${_meta.formLabel}.', icon: Icons.lock_outline_rounded),
      );
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final tomorrow = DateUtils.addDaysToDate(today, 1);
    bool isDay(DateTime d) => !_thisWeek && DateUtils.isSameDay(_preferredDate, d);
    final customDate = !_thisWeek && _preferredDate != null && !isDay(today) && !isDay(tomorrow);
    final packaged = _requestMode == 'package' && _selectedPackageId != null;
    final emailRow = DsFieldRow('Email', controller: _email, hint: 'Your email', keyboardType: TextInputType.emailAddress);

    return PageShell(
      title: title,
      bottom: DsButton('Send request', loading: _loading, onPressed: _submit),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DsLabel('Patient', top: 8),
            DsGroup(children: [
              DsFieldRow('Name', controller: _patientName, hint: 'Patient name', textCapitalization: TextCapitalization.words),
              DsFieldRow('Mobile', controller: _phone, hint: 'Mobile number', keyboardType: TextInputType.phone),
              DsFieldRow('Area', controller: _city, hint: 'Area and city', textCapitalization: TextCapitalization.words),
              if (_askEmail) emailRow,
            ]),
            DsLabel(packaged ? 'Anything else? (optional)' : 'What do you need?'),
            TextAreaCard(controller: _careNeeds, hint: _meta.carePlaceholder),
            const DsLabel('Preferred day'),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              DsChoice(label: 'Today', selected: isDay(today), onTap: () => _pickDay(today)),
              DsChoice(label: 'Tomorrow', selected: isDay(tomorrow), onTap: () => _pickDay(tomorrow)),
              DsChoice(
                label: 'This week',
                selected: _thisWeek,
                onTap: () => setState(() {
                  _thisWeek = !_thisWeek;
                  _preferredDate = null;
                }),
              ),
              if (customDate)
                DsChoice(label: DateFormat('d MMM yyyy').format(_preferredDate!), selected: true, onTap: _pickDate)
              else
                IconButton(
                  tooltip: 'Pick a date',
                  onPressed: _pickDate,
                  style: IconButton.styleFrom(backgroundColor: AppColors.surfaceSubtle, shape: const CircleBorder(), minimumSize: const Size(40, 40), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  icon: Icon(Icons.calendar_today_outlined, size: 17, color: AppColors.textPrimary),
                ),
            ]),
            const DsLabel('Preferred time'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final time in const ['Morning', 'Afternoon', 'Evening'])
                DsChoice(label: time, selected: _preferredTime == time, onTap: () => setState(() => _preferredTime = _preferredTime == time ? null : time)),
            ]),
            const DsLabel('What happens next'),
            const DsSteps([
              ('Send the request', 'We receive your details'),
              ('We call you', 'To confirm need and charges'),
              ('Care at home', 'On the agreed day'),
            ]),
            if (_packagesLoading) ...[
              const DsLabel('Packages'),
              const SkeletonRow(),
            ] else if (_packages.isNotEmpty) ...[
              const DsLabel('Packages'),
              DsGroup(children: [
                for (final pkg in _packages)
                  if (int.tryParse('${pkg['id']}') case final int id)
                    DsRow(
                      title: '${pkg['title'] ?? 'Package'}',
                      subtitle: [
                        '${pkg['description'] ?? ''}'.trim(),
                        [_startsFrom(pkg['price_from']), '${pkg['duration_label'] ?? ''}'.trim()].where((v) => v.isNotEmpty).join(' · '),
                      ].where((v) => v.isNotEmpty).join('\n'),
                      selected: _requestMode == 'package' && id == _selectedPackageId,
                      onTap: () => setState(() {
                        _requestMode = 'package';
                        _selectedPackageId = id;
                      }),
                    ),
                DsRow(
                  title: 'Custom request',
                  subtitle: 'Describe the care you need',
                  selected: !packaged,
                  onTap: () => setState(() {
                    _requestMode = 'custom';
                    _selectedPackageId = null;
                  }),
                ),
              ]),
            ],
            const DsLabel('More details'),
            DsGroup(children: [
              if (!_askEmail) emailRow,
              DsFieldRow('Address', controller: _address, hint: 'Street, landmark (optional)'),
            ]),
            const SizedBox(height: 12),
            TextAreaCard(controller: _notes, hint: 'Additional notes (optional)', lines: 3),
            const SizedBox(height: 12),
            AttachCard(title: 'Attach reports', subtitle: 'PDF or photo, up to 5', onTap: _pickFiles),
            if (_attachments.isNotEmpty) FileList(names: [for (final f in _attachments) f.name], onRemove: (i) => setState(() => _attachments.removeAt(i))),
            const SizedBox(height: 12),
            ConsentRow(
              value: _consent,
              onChanged: (v) => setState(() => _consent = v),
              text: 'I consent to MediSlash contacting me about this home care request and sharing relevant details with care coordinators.',
            ),
            if (companyPhone.isNotEmpty) ...[
              const DsLabel('Need help?'),
              DsGroup(children: [
                DsRow(title: 'Call MediSlash', subtitle: displayPhone(companyPhone), icon: Icons.call_outlined, onTap: () => _call(companyPhone)),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
