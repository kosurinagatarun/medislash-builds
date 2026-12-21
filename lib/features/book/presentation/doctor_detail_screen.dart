import 'package:medislashapk/core/files/share_origin.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/doctor_branch_logic.dart';
import 'package:medislashapk/features/book/data/doctor_rating_display.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart' show TopDoctors;
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/features/book/presentation/profile_booking_widgets.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/overlap_profile.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';
import 'package:medislashapk/features/book/data/hospital_fee.dart';

Future<void> _openBranchDirections(Map<String, dynamic> branch) async {
  final uri = doctorBranchDirectionsUri(branch);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

final doctorPublicQuestionsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, doctorUserId) async {
  if (doctorUserId.isEmpty) return const [];
  try {
    final res = await ref.read(apiClientProvider).get(
          '${ApiEndpoints.getDoctorQuestionsPublic}/$doctorUserId',
        );
    if (!res.isSuccessful) return const [];
    return res.listData;
  } catch (_) {
    return const [];
  }
});

final class DoctorDetailScreen extends ConsumerStatefulWidget {
  const DoctorDetailScreen({super.key, required this.doctorId, this.initialType});
  final String doctorId;
  final String? initialType;

  @override
  ConsumerState<DoctorDetailScreen> createState() => _DoctorDetailScreenState();
}

final class _DoctorDetailScreenState extends ConsumerState<DoctorDetailScreen> {
  String _selectedType = '1';
  Map<String, dynamic>? _selectedBranch;
  final _questionCtrl = TextEditingController();
  bool _anonymous = false;

  /// Opened by the "Ask a specialist" tile.
  bool _asking = false;
  bool _submittingQuestion = false;

  @override
  void initState() {
    super.initState();
    final t = widget.initialType;
    if (t == '1' || t == '2' || t == '3' || t == '4') _selectedType = t!;
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _resolvedBranch(Map<String, dynamic> doctor) {
    final branches = doctorBranches(doctor);
    if (branches.isEmpty) return null;
    final currentId = '${_selectedBranch?['clinic_id'] ?? ''}';
    final current = findDoctorBranch(branches, currentId);
    if (current != null) return current;
    return primaryDoctorBranch(branches);
  }

  String _bookRoute(Map<String, dynamic> doctor) {
    final branch = _resolvedBranch(doctor);
    final clinicId = branch?['clinic_id']?.toString() ?? doctor['clinic_id']?.toString() ?? '';
    final base = '/book-appointment?doctorId=${doctorRouteSegment(doctor)}&type=$_selectedType';
    if (clinicId.isEmpty) return base;
    return '$base&clinicId=$clinicId';
  }

  String _typeLabel(List<AppointmentTypeOption> options) {
    for (final o in options) {
      if (o.code == _selectedType) {
        return o.label == 'In-clinic (OPD)' ? 'OPD' : o.label;
      }
    }
    return appointmentTypeLabel(_selectedType);
  }

  Future<void> _pickAppointmentType(
    BuildContext context, {
    required Map<String, dynamic> doctor,
    required List<AppointmentTypeOption> typeOptions,
  }) async {
    if (typeOptions.isEmpty) return;
    final picked = await showVisitTypeSheet(context, doctor: doctor, options: typeOptions, selected: _selectedType);
    if (picked == null || !mounted || !context.mounted) return;
    setState(() => _selectedType = picked);
    context.push(_bookRoute(doctor));
  }

  Future<void> _submitQuestion(String doctorUserId) async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: '/doctor/${widget.doctorId}',
    );
    if (!ok || !mounted) return;
    final text = _questionCtrl.text.trim();
    if (text.length < 5) return;
    setState(() => _submittingQuestion = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addDoctorQuestion,
            auth: true,
            data: {
              'doctor_user_id': doctorUserId,
              'question': text,
              'is_anonymous': _anonymous,
            },
          );
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not send your question.');
      _questionCtrl.clear();
      ref.invalidate(doctorPublicQuestionsProvider(doctorUserId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your question was sent.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submittingQuestion = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(doctorDetailProvider(widget.doctorId));
    return detail.when(
      loading: () => const MedislashScaffold(title: 'Doctor', body: LoadingView()),
      error: (e, _) => MedislashScaffold(
        title: 'Doctor',
        body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(doctorDetailProvider(widget.doctorId))),
      ),
      data: (doctor) {
        if (doctor.isEmpty) {
          return MedislashScaffold(
            title: 'Doctor',
            body: EmptyStateView(
              title: 'Doctor not found',
              actionLabel: 'Back to Doctors',
              onAction: () => context.go(RoutePaths.doctors),
            ),
          );
        }
        final userId = doctorUserId(doctor, fallback: widget.doctorId);
        final reviews = ref.watch(doctorReviewsProvider(widget.doctorId));
        final questions = ref.watch(doctorPublicQuestionsProvider(userId));
        final name = entityTitle(doctor, keys: const ['f_name', 'name']);
        final branches = doctorBranches(doctor);
        final selectedBranch = _resolvedBranch(doctor);
        final effective = mergeDoctorWithBranch(doctor, selectedBranch);
        final clinic = hospitalBranchDisplayTitle(effective);
        final about = (doctor['about'] ?? doctor['bio'] ?? doctor['description'] ?? '').toString().trim();
        final points = [
          for (final r in reviews.valueOrNull ?? const <Map<String, dynamic>>[])
            if (int.tryParse('${r['points'] ?? r['rating'] ?? ''}') case final p? when p > 0) p,
        ];
        var display = doctorDisplayRating(doctor);
        if (display.isPlaceholder && points.isNotEmpty) {
          display = DoctorDisplayRating(rating: points.reduce((a, b) => a + b) / points.length, reviewCount: points.length, isPlaceholder: false);
        }
        final exp = doctor['ex_year']?.toString();
        final imageUrl = entityImageUrl(doctor);
        final qualifications = _parseList(doctor['qualifications']);
        final languages = _parseList(doctor['languages']);
        final typeOptions = availableAppointmentTypes(effective);
        if (typeOptions.isNotEmpty && !typeOptions.any((t) => t.code == _selectedType)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _selectedType = typeOptions.first.code);
          });
        }
        final stop = doctor['stop_booking'] == 1 || doctor['stop_booking'] == '1' || doctor['stop_booking'] == true;
        final selectedFee = appointmentServiceFee(effective, _selectedType);
        final selectedDiscount = appointmentServiceDiscount(effective, _selectedType, selectedFee);
        final payable = (selectedFee - selectedDiscount).clamp(0, double.infinity);

        void goBack() => context.canPop() ? context.pop() : context.go(RoutePaths.doctors);
        final opdPercent = double.tryParse(effective['opd_discount_percent']?.toString() ?? '') ?? 0;
        final tags = _parseList(doctor['specialization']);
        final others = [
          for (final d in ref.watch(doctorsFirstPageProvider).valueOrNull ?? const <Map<String, dynamic>>[])
            if (doctorRouteSegment(d) != doctorRouteSegment(doctor)) d,
        ].take(8).toList();

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              Expanded(
                child: OverlapProfile(
                  title: name,
                  header: _PhotoHeader(imageUrl: imageUrl, pill: opdPercent > 0 ? '${opdPercent.round()}% off OPD' : null),
                  headerHeight: MediaQuery.paddingOf(context).top + 204,
                  onBack: goBack,
                  actions: [OverlapButton(tooltip: 'Share', icon: Icons.ios_share_rounded, onPressed: () => Share.share('$name\nhttps://medislash.in/doctor/${doctorRouteSegment(doctor)}', sharePositionOrigin: shareOrigin(context)))],
                  slivers: [overlapBox(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                    _ProfileSummary(
                      name: name,
                      speciality: doctor['department_name']?.toString() ?? '',
                      display: display,
                      experienceYears: exp,
                      clinic: branches.length > 1 ? '${branches.length} branches' : (clinic == 'Hospital' ? '' : clinic),
                    ),
                    const SizedBox(height: 8),
                    _VisitTypes(
                      doctor: effective,
                      offered: [for (final t in typeOptions) t.code],
                      selected: _selectedType,
                      onSelect: (code) => setState(() => _selectedType = code),
                    ),
                    if (branches.length > 1) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SectionCard(
                        title: 'Hospital / branch',
                        subtitle: 'Select where you want to visit',
                        child: Column(
                          children: [
                            for (var i = 0; i < branches.length; i++) ...[
                              if (i > 0) const SizedBox(height: AppSpacing.xs),
                              _BranchCard(
                                title: hospitalBranchDisplayTitle(branches[i]),
                                city: doctorBranchSubtitle(branches[i]),
                                canDirections: doctorBranchDirectionsUri(branches[i]) != null,
                                selected: '${selectedBranch?['clinic_id'] ?? ''}' == '${branches[i]['clinic_id'] ?? ''}',
                                onTap: () => setState(() {
                                  _selectedBranch = branches[i];
                                  final next = mergeDoctorWithBranch(doctor, branches[i]);
                                  final types = availableAppointmentTypes(next);
                                  if (types.isNotEmpty && !types.any((t) => t.code == _selectedType)) {
                                    _selectedType = types.first.code;
                                  }
                                }),
                                onDirections: () => _openBranchDirections(branches[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (about.isNotEmpty) _SectionCard(title: 'About doctor', child: _ReadMore(about)),
                    if (tags.isNotEmpty) _SectionCard(title: 'Specializations', child: _Tags(tags)),
                    if (!stop && userId.isNotEmpty && typeOptions.any((t) => t.code == _selectedType) && !isOnCallBooking(effective) && callbackBookingType(effective, _selectedType) == null)
                      AvailableDays(
                        doctor: effective,
                        doctorUserId: userId,
                        type: _selectedType,
                        onPick: (day) => context.push('${_bookRoute(doctor)}&date=${day.year}-${'${day.month}'.padLeft(2, '0')}-${'${day.day}'.padLeft(2, '0')}'),
                      ),
                    if (languages.isNotEmpty) _SectionCard(title: 'Languages', child: _Tags(languages)),
                    if (typeOptions.isNotEmpty)
                      _SectionCard(
                        title: 'Consultation fees',
                        child: Column(
                          children: [
                            for (var i = 0; i < typeOptions.length; i++)
                              _FeeRow(
                                label: _feeLabel(typeOptions[i]),
                                selected: _selectedType == typeOptions[i].code,
                                fee: appointmentServiceFee(effective, typeOptions[i].code),
                                discount: appointmentServiceDiscount(effective, typeOptions[i].code, appointmentServiceFee(effective, typeOptions[i].code)),
                                onTap: () => setState(() => _selectedType = typeOptions[i].code),
                              ),
                            if (selectedDiscount > 0) _SaveRow(selectedDiscount),
                          ],
                        ),
                      ),
                    if (branches.length <= 1 && (effective['clinic_id']?.toString() ?? '').isNotEmpty)
                      _SectionCard(title: 'Hospital', child: _HospitalBlock(effective)),
                    if (qualifications.isNotEmpty) _SectionCard(title: 'Qualifications', child: _Tags(qualifications)),
                    _SectionCard(
                      title: 'Patient reviews',
                      child: reviews.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
                        ),
                        error: (_, _) => const _ReviewNote(title: 'Reviews are not available right now.'),
                        data: (items) {
                          if (items.isEmpty) return const _ReviewNote(title: '★ New', note: 'No reviews yet. Reviews appear after completed visits.');
                          final shown = items.take(5).toList();
                          return Column(
                            children: [
                              for (var i = 0; i < shown.length; i++) ...[
                                if (i > 0) const SizedBox(height: AppSpacing.xs),
                                _ReviewTile(review: shown[i]),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 85, child: ArtTile(asset: 'assets/design/art_psy.webp', label: 'Ask a specialist', onTap: () => setState(() => _asking = !_asking))),
                        SizedBox(width: 85, child: ArtTile(asset: 'assets/design/art_gp.webp', label: 'Compare', onTap: () => context.push(RoutePaths.compareDoctors))),
                      ],
                    ),
                    if (_asking)
                    _SectionCard(
                      title: 'Ask this doctor',
                      subtitle:
                          'Non-urgent questions only. Replies are general guidance — not a substitute for an in-person visit.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          questions.when(
                            loading: () => Text('Loading…', style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                            error: (_, _) => const SizedBox.shrink(),
                            data: (rows) {
                              if (rows.isEmpty) {
                                return Text(
                                  'No published conversations yet.',
                                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                                );
                              }
                              return Column(
                                children: [
                                  for (final row in rows.take(2))
                                    Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                                      padding: const EdgeInsets.all(AppSpacing.sm),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(AppRadius.md),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'QUESTION',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.6,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            row['question']?.toString() ?? '',
                                            style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          if (ref.watch(authStateProvider).isLoggedIn) ...[
                            TextField(
                              controller: _questionCtrl,
                              maxLines: 3,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Your question',
                                hintText: 'At least 5 characters',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            CheckboxListTile(
                              value: _anonymous,
                              onChanged: (v) => setState(() => _anonymous = v ?? false),
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: const Text('Ask anonymously', style: TextStyle(fontSize: 13)),
                            ),
                            FilledButton(
                              onPressed: _submittingQuestion || _questionCtrl.text.trim().length < 5
                                  ? null
                                  : () => _submitQuestion(userId),
                              child: _submittingQuestion
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text('Submit question'),
                            ),
                          ] else
                            OutlinedButton(
                              onPressed: () async {
                                await ensureLoggedInDialog(
                                  context,
                                  ref,
                                  signupRedirect: '/doctor/${widget.doctorId}',
                                );
                              },
                              child: const Text('Log in to ask a question'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                        ],
                      ),
                    ),
                    if (others.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 22), child: TopDoctors(title: 'Other top doctors', doctors: others)),
                  ]))],
                ),
              ),
              DsBottomArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (typeOptions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          children: [
                            Text(_typeLabel(typeOptions), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                            const Spacer(),
                            if (selectedFee <= 0)
                              Text(kAsPerHospital, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary))
                            else ...[
                              if (selectedDiscount > 0) ...[
                                Text('₹${selectedFee.toStringAsFixed(0)}', style: TextStyle(decoration: TextDecoration.lineThrough, color: AppColors.textMuted, fontSize: 13)),
                                const SizedBox(width: 6),
                              ],
                              Text('₹${payable.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.textPrimary)),
                            ],
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        SizedBox(
                          width: 130,
                          height: 52,
                          child: FilledButton(
                            onPressed: stop || typeOptions.isEmpty ? null : () => _pickAppointmentType(context, doctor: effective, typeOptions: typeOptions),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.secondaryTint,
                              foregroundColor: AppColors.success,
                              disabledBackgroundColor: AppColors.border,
                              disabledForegroundColor: AppColors.disabled,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(child: Text(_typeLabel(typeOptions), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                                const SizedBox(width: 4),
                                const Icon(Icons.expand_more_rounded, size: 20),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(child: DsButton(stop ? 'Unavailable' : 'Consult now', arrow: false, onPressed: stop ? null : () => context.push(_bookRoute(doctor)))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _feeLabel(AppointmentTypeOption o) => switch (o.code) {
        '1' => 'Hospital visit (OPD)',
        '2' => 'Video call',
        '3' => 'Emergency',
        '4' => 'Home visit',
        _ => o.label,
      };

  List<String> _parseList(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
    if (raw == null) return const [];
    return raw
        .toString()
        .split(RegExp(r'[,，]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}

/// The photo stays in place while the details slide up over it; once they reach the top the
/// doctor's name takes over the bar.
final class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({required this.imageUrl, required this.pill});

  final String imageUrl;
  final String? pill;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: top + 204,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: AppColors.dark ? [AppColors.primaryTint, AppColors.secondaryTint] : const [Color(0xFFCDE5FA), Color(0xFFD4F3E2)],
                ),
              ),
            ),
          ),
          Positioned(
            top: top + 6,
            bottom: 0,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 184,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(92)),
                  child: NetworkMediaImage(url: imageUrl, fit: BoxFit.cover, alignment: Alignment.topCenter, placeholderIcon: AppIcons.doctor, backgroundColor: Colors.transparent, memCacheWidth: 640),
                ),
              ),
            ),
          ),
          if (pill != null)
            Positioned(
              left: AppSpacing.screen,
              bottom: 36,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(30), boxShadow: AppShadows.soft),
                child: Text(pill!, style: TextStyle(color: AppColors.success, fontSize: 12, height: 1.3, fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}

final class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({required this.name, required this.speciality, required this.display, required this.experienceYears, required this.clinic});

  final String name;
  final String speciality;
  final DoctorDisplayRating display;
  final String? experienceYears;
  final String clinic;

  @override
  Widget build(BuildContext context) {
    final years = int.tryParse(experienceYears ?? '') ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(name, style: TextStyle(color: AppColors.textPrimary, fontSize: 24, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6))),
        if (speciality.isNotEmpty) ...[
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.health_and_safety_outlined, size: 18, color: AppColors.success),
            const SizedBox(width: 6),
            Expanded(child: Text(speciality, style: TextStyle(color: AppColors.inkTone(0xFF344054), fontSize: 14, fontWeight: FontWeight.w500))),
          ]),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.star_rounded, size: 17, color: AppColors.dark ? AppColors.warning : const Color(0xFFE8A317)),
            const SizedBox(width: 4),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: display.compactLabel, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                  if (clinic.isNotEmpty) TextSpan(text: ' · $clinic', style: TextStyle(color: AppColors.textMuted)),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (years > 0) ...[
              Container(width: 1, height: 34, margin: const EdgeInsets.symmetric(horizontal: 12), color: AppColors.border),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$years+ Years', style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w800)),
                Text('Experience', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ]),
            ],
          ],
        ),
      ],
    );
  }
}

final class _VisitTypes extends StatelessWidget {
  const _VisitTypes({required this.doctor, required this.offered, required this.selected, required this.onSelect});

  final Map<String, dynamic> doctor;
  final List<String> offered;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final types = [
      ('1', 'In-person', Icons.local_hospital_outlined),
      ('2', 'Video call', Icons.videocam_outlined),
      ('3', 'Emergency', Icons.emergency_outlined),
      if (offered.contains('4')) ('4', 'Home visit', Icons.home_outlined),
    ];
    return Container(
      decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          for (final t in types) Expanded(child: _type(t.$1, t.$2, t.$3)),
        ],
      ),
    );
  }

  Widget _type(String code, String label, IconData icon) {
    final on = offered.contains(code);
    final active = on && selected == code;
    var price = 'Not offered';
    if (on) {
      final fee = appointmentServiceFee(doctor, code);
      price = fee > 0 ? '₹${(fee - appointmentServiceDiscount(doctor, code, fee)).clamp(0, double.infinity).round()}' : 'At hospital';
    }
    return Semantics(
      button: on,
      selected: active,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: on ? () => onSelect(code) : null,
        child: Opacity(
          opacity: on ? 1 : 0.5,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 26, color: active ? AppColors.success : AppColors.textMuted),
              const SizedBox(height: 4),
              Text(label, maxLines: 1, style: TextStyle(color: active ? AppColors.textPrimary : AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
              Text(price, maxLines: 1, style: TextStyle(color: AppColors.textMuted, fontSize: 10.5, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}

final class _ReadMore extends StatefulWidget {
  const _ReadMore(this.text);

  final String text;

  @override
  State<_ReadMore> createState() => _ReadMoreState();
}

final class _ReadMoreState extends State<_ReadMore> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final plain = widget.text.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&').replaceAll(RegExp(r'\s+'), ' ').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(plain, maxLines: _open ? null : 2, overflow: _open ? null : TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.5)),
        if (plain.length > 90)
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(_open ? 'Show less' : 'Read more', style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }
}

final class _Tags extends StatelessWidget {
  const _Tags(this.items);

  final List<String> items;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(999)),
              child: Text(item, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
        ],
      );
}

final class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.45, letterSpacing: -0.25, color: AppColors.textPrimary))),
          if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.35)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

/// The doctor's hospital with a way to open it and, where known, to get there.
final class _HospitalBlock extends StatelessWidget {
  const _HospitalBlock(this.doctor);

  final Map<String, dynamic> doctor;

  @override
  Widget build(BuildContext context) {
    String text(String key) => doctor[key]?.toString().trim() ?? '';
    final organisation = text('organisation_name');
    final title = organisation.isNotEmpty ? organisation : hospitalBranchDisplayTitle(doctor);
    final place = [if (organisation.isNotEmpty) text('clinic_title'), text('city_title')].where((e) => e.isNotEmpty && e != 'null').join(', ');
    final image = resolveMediaUrl(doctor['clinic_thumb_image']?.toString());
    final directions = doctorBranchDirectionsUri(doctor);
    void open() => context.push('/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(doctor))}/${doctor['clinic_id']}');
    return Column(children: [
      DsCard(
        radius: 21,
        onTap: open,
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(width: 86, height: 96, child: NetworkMediaImage(url: image, fit: BoxFit.cover, placeholderIcon: Icons.apartment_outlined, memCacheWidth: 260)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
              if (place.isNotEmpty) Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              const SizedBox(height: 3),
              Text('View hospital', style: TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
      if (directions != null) ...[
        const SizedBox(height: 9),
        Material(
          color: AppColors.secondaryTint,
          borderRadius: BorderRadius.circular(19),
          child: InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: () => _openBranchDirections(doctor),
            child: SizedBox(
              height: 104,
              width: double.infinity,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: AppColors.action, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 4)),
                  child: const Icon(Icons.location_on_outlined, size: 17, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text('Get directions', style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ],
    ]);
  }
}

final class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.title,
    required this.city,
    required this.canDirections,
    required this.selected,
    required this.onTap,
    required this.onDirections,
  });

  final String title;
  final String city;
  final bool canDirections;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryTint : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? AppColors.primary : AppColors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    if (city.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(city, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ],
                ),
              ),
              if (canDirections)
                TextButton(
                  onPressed: onDirections,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Directions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _FeeRow extends StatelessWidget {
  const _FeeRow({required this.label, required this.selected, required this.fee, required this.discount, required this.onTap});

  final String label;
  final bool selected;
  final double fee;
  final double discount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final payable = (fee - discount).clamp(0, double.infinity);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
          child: Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(color: AppColors.textPrimary, fontSize: 13))),
              if (fee > 0) ...[
                if (discount > 0) ...[
                  Text('₹${fee.toStringAsFixed(0)}', style: TextStyle(decoration: TextDecoration.lineThrough, color: AppColors.textMuted, fontSize: 13)),
                  const SizedBox(width: 6),
                ],
                Text('₹${payable.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.textPrimary)),
              ] else
                Text(kAsPerHospital, style: TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

final class _SaveRow extends StatelessWidget {
  const _SaveRow(this.amount);

  final double amount;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          Expanded(child: Text('You save', style: TextStyle(color: AppColors.textPrimary, fontSize: 13))),
          Text('₹${amount.toStringAsFixed(0)}', style: TextStyle(color: AppColors.success, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      );
}

final class _ReviewNote extends StatelessWidget {
  const _ReviewNote({required this.title, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
            if (note != null) Text(note!, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ]),
        ),
      );
}

final class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final Map<String, dynamic> review;

  @override
  Widget build(BuildContext context) {
    final name = [
      review['f_name'],
      review['l_name'],
    ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
    final points = int.tryParse(review['points']?.toString() ?? review['rating']?.toString() ?? '') ?? 0;
    final body = review['description']?.toString() ?? review['review']?.toString() ?? review['comment']?.toString() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name.isEmpty ? 'Patient' : name,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Row(
            children: List.generate(
              5,
              (i) => Icon(i < points ? Icons.star_rounded : Icons.star_border_rounded, size: 14, color: AppColors.warning),
            ),
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
