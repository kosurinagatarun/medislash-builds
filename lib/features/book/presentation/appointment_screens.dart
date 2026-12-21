
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/files/file_picker_service.dart';
import 'package:medislashapk/core/files/patient_upload.dart';
import 'package:medislashapk/features/book/presentation/question_files.dart';
import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/config/platform_fee.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/payments/payment_modes.dart';
import 'package:medislashapk/core/payments/payment_service.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/doctor_branch_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/presentation/book_screens.dart';
import 'package:medislashapk/features/book/presentation/booking_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/features/book/presentation/widgets/callback_request_step.dart';
import 'package:medislashapk/features/book/presentation/widgets/on_call_booking_section.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/catalog_list_scaffold.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/family_member_booking_picker.dart';
import 'package:medislashapk/shared/widgets/payment_policy_note.dart';
import 'package:medislashapk/shared/widgets/payment_widgets.dart';
import 'package:medislashapk/shared/widgets/time_slot_picker.dart';
import 'package:medislashapk/features/book/data/hospital_fee.dart';
import 'package:medislashapk/features/book/data/coupon.dart';
import 'package:medislashapk/shared/widgets/design/coupon_box.dart';

export 'package:medislashapk/features/book/presentation/appointment_detail_screen.dart';
export 'package:medislashapk/features/book/presentation/visit_pass_screen.dart';

final appointmentsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getAppointments,
        query: {'user_id': '${user.id}'},
        auth: true,
      );
  return res.listData;
});

final appointmentDetailProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getAppointment}/$id', auth: true);
  return res.mapData ?? {};
});

final appointmentCancelHistoryProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, appointmentId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  try {
    final res = await ref.read(apiClientProvider).get(
          ApiEndpoints.appointmentCancelReqHistory(appointmentId),
          auth: true,
        );
    return res.listData;
  } catch (_) {
    return const [];
  }
});

final appointmentInvoiceProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, appointmentId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get(
        'get_invoice/appointment/$appointmentId',
        auth: true,
      );
  if (res.mapData != null && res.mapData!.isNotEmpty) return res.mapData;
  final list = res.listData;
  return list.isNotEmpty ? list.first : null;
});

final appointmentPrescriptionsProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, appointmentId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getPrescriptions,
        query: {'appointment_id': appointmentId},
        auth: true,
      );
  return res.listData;
});

final appointmentPatientFilesProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, patientId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  if (patientId.isEmpty) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getFiles,
        query: {'patient_id': patientId},
        auth: true,
      );
  return res.listData;
});

final class AppointmentFlowScreen extends ConsumerStatefulWidget {
  const AppointmentFlowScreen({super.key, this.doctorId, this.initialType, this.initialClinicId, this.initialDate});

  final String? doctorId;
  final String? initialType;
  final String? initialClinicId;
  final String? initialDate;

  @override
  ConsumerState<AppointmentFlowScreen> createState() => _AppointmentFlowScreenState();
}

final class _AppointmentFlowScreenState extends ConsumerState<AppointmentFlowScreen> {
  /// Website order: 0 Type → 1 Date & Time → 2 Patient → 3 Pay
  int _step = 0;
  DateTime _selectedDate = DateTime.now();
  AppointmentSlot? _selectedSlot;
  String _appointmentType = '1';
  bool _loading = false;
  bool _onCallContinued = false;
  String? _gateway = 'cashfree';
  Map<String, dynamic>? _selectedMember;
  Map<String, dynamic>? _doctor;
  Map<String, dynamic>? _selectedBranch;
  bool _branchInitialized = false;
  final _visitAddress = TextEditingController();
  final _reason = TextEditingController();
  List<PickedUploadFile> _reports = const [];
  bool _doctorTypeInitialized = false;

  /// Coupon accepted by the server for the hospital chosen below; cleared when the hospital changes.
  AppliedCoupon? _coupon;

  List<DateTime> get _bookingDates {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return [for (var i = 0; i < 15; i++) start.add(Duration(days: i))];
  }

  @override
  void initState() {
    super.initState();
    final t = widget.initialType;
    if (t == '1' || t == '2' || t == '3' || t == '4') {
      _appointmentType = t!;
    }
    final day = DateTime.tryParse(widget.initialDate ?? '');
    if (day != null && _bookingDates.any((d) => d.year == day.year && d.month == day.month && d.day == day.day)) {
      _selectedDate = day;
    }
  }

  @override
  void dispose() {
    _visitAddress.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _clearSlotSelection() {
    _selectedSlot = null;
    _onCallContinued = false;
  }

  void _ensureBranch(Map<String, dynamic> doctor) {
    final branches = doctorBranches(doctor);
    if (branches.isEmpty) {
      _selectedBranch = null;
      _branchInitialized = true;
      return;
    }
    if (_branchInitialized &&
        _selectedBranch != null &&
        findDoctorBranch(branches, '${_selectedBranch!['clinic_id'] ?? ''}') != null) {
      return;
    }
    final fromQuery = findDoctorBranch(branches, widget.initialClinicId);
    _selectedBranch = fromQuery ?? primaryDoctorBranch(branches);
    _branchInitialized = true;
  }

  void _onBranchSelected(Map<String, dynamic> branch, Map<String, dynamic> doctor) {
    setState(() {
      _selectedBranch = branch;
      _coupon = null;
      _clearSlotSelection();
      final effective = mergeDoctorWithBranch(doctor, branch);
      final types = availableAppointmentTypes(effective);
      if (types.isNotEmpty && !types.any((t) => t.code == _appointmentType)) {
        _appointmentType = types.first.code;
      }
    });
  }

  void _onAppointmentTypeChanged(String? value, Map<String, dynamic> doctor) {
    final next = value ?? '1';
    setState(() {
      _appointmentType = next;
      _clearSlotSelection();
      _step = 0;
    });
  }

  Future<void> _goToStep(int step) async {
    final target = step.clamp(0, 3);
    if (target >= 2) {
      final ok = await ensureLoggedInDialog(
        context,
        ref,
        signupRedirect: '/book-appointment?doctorId=${widget.doctorId}',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _step = target);
  }

  void _onDateChanged(DateTime picked) {
    setState(() {
      _selectedDate = picked;
      _selectedSlot = null;
    });
  }

  Future<void> _onOnCallContinue() async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: '/book-appointment?doctorId=${widget.doctorId}',
    );
    if (!ok || !mounted) return;
    setState(() {
      _selectedDate = DateTime.now();
      _selectedSlot = const AppointmentSlot(timeStart: '09:00', timeEnd: '09:15');
      _onCallContinued = true;
      _step = 2;
    });
  }

  Map<String, dynamic> _buildPayload({
    required Map<String, dynamic> doctor,
    required double platformFee,
    required double payableAtHospital,
    required String bookingOption,
    required String paymentStatus,
    required String paymentMethod,
    String? paymentTransactionId,
    double zoomVideoFee = 0,
    double zoomPayableTotal = 0,
    double? payNow,
    double couponOffAmount = 0,
  }) {
    final user = ref.read(authStateProvider).user!;
    final memberId = _selectedMember?['id'] ?? user.id;
    final appointmentDate = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final typeLabel = appointmentTypeLabel(_appointmentType, doctor: doctor);
    // Website parity: Zoom Video Call pays the consultation fee + platform fee online.
    final fullFee = bookingOption == 'pay_full_fee';
    final platformOnly = bookingOption == 'pay_platform_fee';
    final onlineTotal = fullFee
        ? zoomPayableTotal.toStringAsFixed(2)
        : (platformOnly ? (payNow ?? platformFee).toStringAsFixed(2) : '0');
    final description = fullFee ? 'Zoom video consultation (full payment) + platform fee' : 'Platform fee';

    return {
      'family_member_id': '$memberId',
      'booking_payment_option': bookingOption,
      'status': 'Confirmed',
      'date': appointmentDate,
      'time_slots': _selectedSlot?.timeStart,
      'doct_id': doctorUserId(doctor, fallback: widget.doctorId),
      'dept_id': '${doctor['department'] ?? doctor['department_id'] ?? ''}',
      'clinic_id': '${doctor['clinic_id'] ?? ''}',
      'type': typeLabel,
      'payment_status': paymentStatus,
      'fee': fullFee
          ? zoomVideoFee.toStringAsFixed(2)
          : (platformOnly ? (payNow ?? platformFee).toStringAsFixed(2) : '0'),
      'total_amount': onlineTotal,
      'unit_total_amount': onlineTotal,
      'invoice_description': description,
      'user_id': '${user.id}',
      'payment_method': paymentMethod,
      'is_wallet_txn': '0',
      'source': 'App',
      'name': user.displayName,
      'desc': description,
      'service_charge': fullFee ? platformFee.toStringAsFixed(2) : '0',
      'tax': '0',
      'unit_tax_amount': '0',
      'estimated_hospital_amount': payableAtHospital.toStringAsFixed(2),
      ...couponBookingFields(_coupon, couponOffAmount),
      if (_reason.text.trim().isNotEmpty) 'patient_reason': _reason.text.trim(),
      if (_appointmentType == '4' && _visitAddress.text.trim().isNotEmpty)
        'visit_address': _visitAddress.text.trim(),
      if (paymentTransactionId != null) 'payment_transaction_id': paymentTransactionId,
    };
  }

  Map<String, dynamic>? _resolvedDoctor() {
    final id = widget.doctorId;
    if (id == null) return null;
    return ref.read(doctorDetailProvider(id)).valueOrNull ?? _doctor;
  }

  Future<Map<String, dynamic>?> _loadDoctorForBooking() async {
    final cached = _resolvedDoctor();
    if (cached != null && cached.isNotEmpty) return cached;
    final id = widget.doctorId;
    if (id == null) return null;
    try {
      return await ref.read(doctorDetailProvider(id).future);
    } catch (_) {
      return null;
    }
  }

  Future<void> _book(Map<String, dynamic> doctorFromUi) async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: '/book-appointment?doctorId=${widget.doctorId}',
    );
    if (!ok || !mounted) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final routeDoctorId = widget.doctorId?.trim();
    if (routeDoctorId == null || routeDoctorId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doctor not found')));
      return;
    }
    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a time slot')));
      return;
    }
    if (_selectedMember == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a family member')));
      return;
    }

    final doctor = doctorFromUi.isNotEmpty ? doctorFromUi : await _loadDoctorForBooking();
    final doctId = doctor == null ? null : resolvedDoctorUserId(doctor, fallback: routeDoctorId);
    if (doctor == null || doctId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doctor not found')));
      }
      return;
    }

    final modes = await ref.read(paymentModesProvider.future);
    final platformFee = ref.read(appointmentPlatformFeeProvider);
    final serviceFee = appointmentServiceFee(doctor, _appointmentType);
    final discount = appointmentServiceDiscount(doctor, _appointmentType, serviceFee);
    final couponSaving = couponOff(serviceFee, _coupon);
    final payableAtHospital = (serviceFee - discount - couponSaving).clamp(0, double.infinity).toDouble();

    final isZoomFullFee = _appointmentType == '2' &&
        isZoomType(videoTypeForDoctor(doctor)) &&
        modes.appointmentZoomFullFeeOnline;
    final zoomPayableTotal = double.parse((payableAtHospital + platformFee).toStringAsFixed(2));
    // A platform-fee coupon lowers the fee paid online; it never touches a consultation fee paid in full online.
    final feeSaving = isZoomFullFee ? 0.0 : couponFeeOff(platformFee, _coupon);
    final payNow = double.parse((platformFee - feeSaving).toStringAsFixed(2));
    if (isZoomFullFee && serviceFee <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This doctor has no video consultation fee configured. Please contact support.'),
        ),
      );
      return;
    }

    // Website appointments only support online payment (no pay-at-hospital).
    if (!isZoomFullFee && !modes.appointmentPlatformFeeOnline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Online platform fee payment is disabled')),
      );
      return;
    }
    if ((_gateway ?? 'cashfree').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a payment method')));
      return;
    }

    setState(() => _loading = true);
    PaymentResult? paid;
    Map<String, dynamic>? sent;
    try {
      final paymentPayload = _buildPayload(
        doctor: doctor,
        platformFee: platformFee,
        payableAtHospital: payableAtHospital,
        bookingOption: isZoomFullFee ? 'pay_full_fee' : 'pay_platform_fee',
        paymentStatus: 'Paid',
        paymentMethod: 'Online',
        zoomVideoFee: serviceFee,
        zoomPayableTotal: zoomPayableTotal,
        payNow: payNow,
        couponOffAmount: isZoomFullFee && _coupon?.onPlatformFee == true ? 0 : (_coupon?.onPlatformFee == true ? feeSaving : couponSaving),
      );

      sent = paymentPayload;
      final payment = await ref.read(cashfreePaymentServiceProvider).pay(
            amountInr: isZoomFullFee ? zoomPayableTotal : payNow,
            paymentType: isZoomFullFee ? 'AppointmentZoomFull' : 'Appointment',
            payload: paymentPayload,
          );
      paid = payment;

      final res = await bookAppointmentAfterPayment(
        ref,
        {
          ...paymentPayload,
          'payment_transaction_id': payment.paymentTransactionId,
        },
      );
      if (!res.status && res.response != 200) {
        throw ApiException(res.message ?? 'Booking failed after payment');
      }
      final id = res.createdId;
      ref.invalidate(appointmentsProvider);
      if (!mounted) return;
      // The visit is booked; a failed report upload must not look like a failed booking.
      var unsent = 0;
      if (_reports.isNotEmpty && id != null) {
        for (final report in _reports) {
          try {
            await ref.read(patientUploadProvider)('patient/files', report, {'appointment_id': '$id'});
          } catch (_) {
            unsent++;
          }
        }
      }
      if (!mounted) return;
      if (unsent > 0 || (_reports.isNotEmpty && id == null)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your visit is booked, but a report did not upload. Add it from Files.')));
      }
      context.go('/appointment-success/${id ?? '0'}');
    } catch (e) {
      final unconfirmed = e is PaymentUnconfirmedException ? e.cfOrderId : null;
      await reportFailedBooking(
        ref,
        failureType: paid != null ? 'booking_after_payment' : 'payment_failed',
        failureStage: paid != null ? 'booking' : 'gateway',
        errorMessage: e.toString(),
        bookingType: 'Appointment',
        payload: sent,
        paymentId: paid?.paymentTransactionId,
        gatewayOrderId: paid?.cfOrderId ?? unconfirmed,
      );
      // The slot may have just been taken: ask for the times again.
      ref.invalidate(appointmentSlotsProvider);
      if (mounted) {
        final text = paid == null ? e.toString() : 'Your payment was received but the booking is not confirmed yet. Check My Appointments before paying again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: Duration(seconds: paid == null ? 4 : 10)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _typeTile(Map<String, dynamic> doctor, AppointmentTypeOption option) {
    const icons = {'1': Icons.local_hospital_outlined, '2': Icons.videocam_outlined, '3': Icons.emergency_outlined, '4': Icons.home_outlined};
    const names = {'1': 'Hospital visit', '2': 'Video call', '3': 'Emergency', '4': 'Home visit'};
    final fee = appointmentServiceFee(doctor, option.code);
    final off = appointmentServiceDiscount(doctor, option.code, fee);
    return RadioTile(
      icon: icons[option.code] ?? Icons.event_outlined,
      title: names[option.code] ?? option.label,
      subtitle: isHospitalTariffFee(fee) ? 'Fee as per hospital' : '₹${(fee - off).clamp(0, double.infinity).round()}${option.code == '1' ? ' paid at the hospital' : (off > 0 ? ' · usual ₹${fee.round()}' : '')}',
      selected: _appointmentType == option.code,
      onTap: _loading ? null : () => _onAppointmentTypeChanged(option.code, doctor),
    );
  }

  Widget _buildSlotGrid(List<AppointmentSlot> slots) {
    if (slots.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 14),
        child: TimeSlotPicker(slots: [], selected: null, onSelected: _ignore, emptyMessage: 'No times available. Try another date or visit type.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        for (final part in groupSlotsByPartOfDay(slots)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
            child: Text(part.$1, style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          TimeSlotPicker(
            slots: [for (final s in part.$2) s.displayLabel],
            selected: _selectedSlot?.displayLabel,
            isUnavailable: (label) => part.$2.any((s) => s.displayLabel == label && !s.available),
            onSelected: (label) => setState(() => _selectedSlot = part.$2.firstWhere((s) => s.displayLabel == label)),
          ),
        ],
        const SizedBox(height: 12),
        const SlotLegend(),
      ],
    );
  }

  static void _ignore(String _) {}

  @override
  Widget build(BuildContext context) {
    if (widget.doctorId == null || widget.doctorId!.trim().isEmpty) {
      return const MedislashScaffold(
        title: 'Book appointment',
        body: EmptyStateView(title: 'Doctor not found', subtitle: 'Open booking from a doctor profile'),
      );
    }

    final auth = ref.watch(authStateProvider);
    // Booking UI stays available; login is prompted via dialog before payment / patient step.

    final platformFee = ref.watch(appointmentPlatformFeeProvider);
    final gateways = ref.watch(paymentGatewaysProvider);
    final paymentModes = ref.watch(paymentModesProvider);
    final doctorAsync = ref.watch(doctorDetailProvider(widget.doctorId!));
    final config = ref.watch(appConfigProvider).valueOrNull;
    final companyPhone = configValue(config, 'phone');
    final clinicName = configValue(config, 'clinic_name', 'Medislash');

    ref.listen(paymentGatewaysProvider, (previous, next) {
      next.whenData((items) {
        if (!mounted) return;
        final key = preferredPaymentGatewayKey(items);
        if (_gateway != key) setState(() => _gateway = key);
      });
    });

    ref.listen(doctorDetailProvider(widget.doctorId!), (previous, next) {
      next.whenData((doctor) {
        if (!mounted) return;
        setState(() {
          _doctor = doctor;
          _ensureBranch(doctor);
          final effective = mergeDoctorWithBranch(doctor, _selectedBranch);
          if (!_doctorTypeInitialized) {
            final types = availableAppointmentTypes(effective);
            if (types.isNotEmpty) {
              _appointmentType = types.first.code;
            }
            _doctorTypeInitialized = true;
          }
        });
      });
    });

    ref.listen(familyMembersProvider, (previous, next) {
      next.whenData((members) {
        if (!mounted || members.isEmpty) return;
        final selectedId = _selectedMember?['id'];
        final stillThere = selectedId != null &&
            members.any((m) => sameMemberId(m['id'], selectedId));
        if (!stillThere) {
          setState(() => _selectedMember = members.first);
        }
      });
    });

    return doctorAsync.when(
      loading: () => const MedislashScaffold(title: 'Book appointment', body: LoadingView()),
      error: (e, _) => MedislashScaffold(
        title: 'Book appointment',
        body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(doctorDetailProvider(widget.doctorId!))),
      ),
      data: (loadedDoctor) {
        final rawDoctor = _doctor ?? loadedDoctor;
        _ensureBranch(rawDoctor);
        final doctor = mergeDoctorWithBranch(rawDoctor, _selectedBranch);
        final branches = doctorBranches(rawDoctor);
        final doctorUserId = resolvedDoctorUserId(doctor, fallback: widget.doctorId);
        final onCall = isOnCallBooking(doctor);
        final callbackType = callbackBookingType(doctor, _appointmentType);
        final typeOptions = availableAppointmentTypes(doctor);
        if (typeOptions.isNotEmpty && !typeOptions.any((t) => t.code == _appointmentType)) {
          _appointmentType = typeOptions.first.code;
        }

        final serviceFee = appointmentServiceFee(doctor, _appointmentType);
        final discount = appointmentServiceDiscount(doctor, _appointmentType, serviceFee);
        final couponSaving = couponOff(serviceFee, _coupon);
        final payableAtHospital = (serviceFee - discount - couponSaving).clamp(0, double.infinity).toDouble();
        // Hospital publishes no consultation price: say so instead of printing "0".
        final noPublishedFee = isHospitalTariffFee(serviceFee);
        final isZoomFullFee = _appointmentType == '2' &&
            isZoomType(videoTypeForDoctor(doctor)) &&
            (paymentModes.valueOrNull?.appointmentZoomFullFeeOnline ?? true);
        final zoomPayableTotal = double.parse((payableAtHospital + platformFee).toStringAsFixed(2));
        final feeSaving = isZoomFullFee ? 0.0 : couponFeeOff(platformFee, _coupon);
        final onlinePayable = isZoomFullFee ? zoomPayableTotal : double.parse((platformFee - feeSaving).toStringAsFixed(2));
        final doctorName = '${doctor['f_name'] ?? ''} ${doctor['l_name'] ?? ''}'.trim();
        final memberName = _selectedMember == null
            ? ''
            : '${_selectedMember!['f_name'] ?? ''} ${_selectedMember!['l_name'] ?? ''}'.trim();

        final slotsAsync = (_step == 1 && !onCall && callbackType == null && doctorUserId != null)
            ? ref.watch(
                appointmentSlotsProvider(
                  (
                    doctorUserId: doctorUserId,
                    clinicId: doctor['clinic_id']?.toString(),
                    appointmentType: _appointmentType,
                    date: _selectedDate,
                    typeApiLabel: appointmentTypeLabel(_appointmentType, doctor: doctor),
                  ),
                ),
              )
            : null;

        final canContinueFromDate = callbackType != null
            ? false
            : onCall
                ? _onCallContinued
                : _selectedSlot != null;
        final canContinueFromPatient = _selectedMember != null;
        final canPay = _selectedMember != null &&
            _selectedSlot != null &&
            _gateway != null &&
            (isZoomFullFee
                ? !noPublishedFee
                : (paymentModes.valueOrNull?.appointmentPlatformFeeOnline ?? true));

        const stepNames = ['Visit type', 'Date and time', 'Patient', 'Payment'];
        final step = _step.clamp(0, 3);
        final slotStep = callbackType == null && !onCall;
        final usual = noPublishedFee ? 0 : serviceFee;

        Widget? action;
        if (step == 0) {
          action = DsButton('Continue', onPressed: typeOptions.isEmpty || (branches.length > 1 && _selectedBranch == null) ? null : () => _goToStep(1));
        } else if (step == 1 && slotStep) {
          action = DsButton('Continue', onPressed: canContinueFromDate ? () => _goToStep(2) : null);
        } else if (step == 2) {
          action = DsButton('Continue', onPressed: canContinueFromPatient ? () => _goToStep(3) : null);
        } else if (step == 3) {
          action = DsButton(
            'Pay ₹${onlinePayable.toStringAsFixed(onlinePayable % 1 == 0 ? 0 : 2)}',
            kind: DsButtonKind.success,
            loading: _loading,
            onPressed: canPay ? () => _book(doctor) : null,
          );
        }

        void back() {
          if (_loading) return;
          if (step > 0) {
            _goToStep(step - 1);
          } else if (context.canPop()) {
            context.pop();
          } else {
            context.go(RoutePaths.doctors);
          }
        }

        Widget heading(String text) => Padding(
              padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
              child: Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
            );

        return Stack(
          children: [
            DsScreen(
              title: 'Consultation',
              onBack: back,
              bottom: action,
              children: [
                Text('Step ${step + 1} of 4 · ${stepNames[step]}', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                BookingProgress(step: step, labels: stepNames),
                if (step == 0) ...[
                  BookingDoctorCard(
                    doctor: doctor,
                    name: doctorName.isEmpty ? 'Doctor' : doctorName,
                    place: doctor['clinic_title']?.toString() ?? doctor['clinic_name']?.toString() ?? '',
                  ),
                  if (branches.length > 1) ...[
                    heading('Choose a branch'),
                    for (final branch in branches) ...[
                      _BranchSelectTile(
                        title: hospitalBranchDisplayTitle(branch),
                        city: doctorBranchSubtitle(branch),
                        canDirections: doctorBranchDirectionsUri(branch) != null,
                        selected: '${_selectedBranch?['clinic_id'] ?? ''}' == '${branch['clinic_id'] ?? ''}',
                        onTap: () => _onBranchSelected(branch, rawDoctor),
                        onDirections: () async {
                          final uri = doctorBranchDirectionsUri(branch);
                          if (uri == null) return;
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  const SizedBox(height: 12),
                  for (final option in typeOptions) ...[
                    _typeTile(doctor, option),
                    const SizedBox(height: 10),
                  ],
                  if (_appointmentType == '2' && isZoomType(videoTypeForDoctor(doctor)))
                    const DsFootnote('Your video room is created after booking. Join from the appointment when the room opens.'),
                  const DsLabel('What is included', top: 12),
                  DsChecklist([
                    'Consultation with ${doctorName.isEmpty ? 'the doctor' : doctorName}',
                    if (isZoomFullFee) 'The consultation fee and platform fee are paid online' else if (discount > 0) 'Your discounted fee is paid at the hospital' else 'Your consultation fee is paid at the hospital',
                    if (!isZoomFullFee) 'A small platform fee is paid online',
                  ]),
                  if (usual > 0 && discount > 0) ...[
                    const SizedBox(height: 12),
                    DsStats([('₹${usual.toStringAsFixed(0)}', 'usual fee'), ('₹${discount.toStringAsFixed(0)}', 'you save'), ('₹${payableAtHospital.toStringAsFixed(0)}', isZoomFullFee ? 'consultation' : 'at hospital')]),
                  ],
                ] else if (step == 1) ...[
                  if (callbackType != null)
                    CallbackRequestStep(
                      requestType: callbackType,
                      doctorUserId: doctorUserId ?? '',
                      clinicId: '${doctor['clinic_id'] ?? ''}',
                      doctorName: doctorName,
                      clinicTitle: doctor['clinic_title']?.toString() ?? doctor['clinic_name']?.toString() ?? '',
                      defaultName: memberName,
                      defaultPhone: auth.user?.phone ?? '',
                    )
                  else if (onCall)
                    OnCallBookingSection(
                      clinicName: doctor['clinic_name']?.toString() ?? clinicName,
                      companyPhone: companyPhone,
                      onContinue: _onOnCallContinue,
                    )
                  else ...[
                    Padding(padding: const EdgeInsets.fromLTRB(0, 2, 0, 10), child: Text('Date', style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700))),
                    DsDateStrip(dates: _bookingDates, selected: _selectedDate, onSelected: _loading ? null : _onDateChanged),
                    if (doctorUserId == null)
                      const EmptyStateView(title: 'Doctor profile incomplete', icon: Icons.person_off)
                    else if (slotsAsync != null)
                      slotsAsync.when(
                        loading: () => const SizedBox(height: 140, child: LoadingView(message: 'Loading times…')),
                        error: (e, _) => ErrorStateView(
                          message: e.toString(),
                          onRetry: () => ref.invalidate(appointmentSlotsProvider((
                            doctorUserId: doctorUserId,
                            clinicId: doctor['clinic_id']?.toString(),
                            appointmentType: _appointmentType,
                            date: _selectedDate,
                            typeApiLabel: appointmentTypeLabel(_appointmentType, doctor: doctor),
                          ))),
                        ),
                        data: (slots) => _buildSlotGrid(slots),
                      ),
                    if (_selectedSlot != null) ...[
                      const DsLabel('Your choice'),
                      DsGroup(children: [
                        DsRow(
                          icon: Icons.event_rounded,
                          title: '${DateFormat('EEE, d MMMM').format(_selectedDate)} · ${_selectedSlot!.displayLabel}',
                          subtitle: '${appointmentTypeLabel(_appointmentType, doctor: doctor)} with ${doctorName.isEmpty ? 'the doctor' : doctorName}',
                        ),
                      ]),
                    ],
                  ],
                ] else if (step == 2) ...[
                  FamilyMemberBookingPicker(
                    selectedMemberId: _selectedMember?['id'],
                    onSelected: (member) => setState(() => _selectedMember = member),
                  ),
                  if ((auth.user?.phone ?? '').isNotEmpty) ...[
                    const DsLabel('Contact for this visit'),
                    DsGroup(children: [
                      _ContactRow('Mobile', [auth.user!.isdCode ?? '', auth.user!.phone!].where((e) => e.isNotEmpty).join(' ')),
                      if ((auth.user?.email ?? '').isNotEmpty) _ContactRow('Email', auth.user!.email!),
                    ]),
                  ],
                  const DsLabel('Reason for visit (optional)'),
                  TextField(controller: _reason, minLines: 2, maxLines: 5, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: dsInput(hint: 'What would you like help with?').copyWith(counterText: '')),
                  const DsLabel('Reports (optional)'),
                  AttachmentPicker(files: _reports, max: 3, onChanged: (v) => setState(() => _reports = v)),
                  const DsFootnote('The hospital sees what you add here.'),
                ] else ...[
                  if (!noPublishedFee && discount > 0) ...[
                    SavingsPanel(
                      saving: discount,
                      percent: appointmentDiscountPercent(doctor, _appointmentType),
                      payAtHospital: payableAtHospital,
                      place: [doctor['organisation_name'], doctor['clinic_title'] ?? doctor['clinic_name']].map((e) => e?.toString().trim() ?? '').where((e) => e.isNotEmpty && e != 'null').join(', '),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_appointmentType == '4') ...[
                    TextField(controller: _visitAddress, maxLines: 2, decoration: dsInput(hint: 'Home visit address', icon: Icons.home_outlined)),
                    const SizedBox(height: 12),
                  ],
                  if (!noPublishedFee && serviceFee > 0)
                    CouponBox<AppliedCoupon>(
                      appliedText: _coupon == null
                          ? null
                          : '${_coupon!.title} applied · ${_coupon!.percent == _coupon!.percent.roundToDouble() ? _coupon!.percent.round() : _coupon!.percent}% off${_coupon!.onPlatformFee ? (isZoomFullFee ? ' (platform-fee bookings only, not this video call)' : ' the platform fee') : ''}',
                      check: (code) async {
                        final r = await checkCoupon(ref, code: code, clinicId: '${doctor['clinic_id'] ?? ''}', userId: '${auth.user?.id ?? ''}');
                        return (value: r.coupon, message: r.message);
                      },
                      enabled: !_loading,
                      onChanged: (c) => setState(() => _coupon = c),
                    ),
                  PaymentSummaryCard(
                    lines: [
                      ('Date', '${DateFormat('EEE, d MMM').format(_selectedDate)} · ${_selectedSlot?.displayLabel ?? '—'}'),
                      ('Patient', memberName.isEmpty ? '—' : memberName),
                      if (_appointmentType != '1') ('Visit type', appointmentTypeLabel(_appointmentType, doctor: doctor)),
                      ('Consultation fee', noPublishedFee ? kAsPerHospital : '₹${serviceFee.toStringAsFixed(0)}'),
                      if (!noPublishedFee && discount > 0) ('MediSlash discount', '- ₹${discount.toStringAsFixed(0)}'),
                      if (couponSaving > 0) ('Coupon ${_coupon!.title}', '- ₹${couponSaving.toStringAsFixed(0)}'),
                      if (feeSaving > 0) ('Coupon ${_coupon!.title} off platform fee', '- ₹${feeSaving.toStringAsFixed(feeSaving % 1 == 0 ? 0 : 2)}'),
                      if (!isZoomFullFee) ('Pay at hospital', noPublishedFee ? kAsPerHospitalTariff : '₹${payableAtHospital.toStringAsFixed(0)}'),
                      (isZoomFullFee ? 'MediSlash platform fee' : 'Platform fee', '₹${platformFee.toStringAsFixed(platformFee % 1 == 0 ? 0 : 2)}'),
                    ],
                    totalLabel: isZoomFullFee ? 'Pay online now (full)' : 'Pay online now',
                    totalAmount: onlinePayable,
                  ),
                  const SizedBox(height: 4),
                  PaymentPolicyNote(variant: isZoomFullFee ? PaymentPolicyVariant.appointmentZoomFull : PaymentPolicyVariant.appointment),
                  paymentModes.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => Text('Could not load payment modes', style: TextStyle(color: AppColors.textMuted)),
                    data: (modes) => (isZoomFullFee || modes.appointmentPlatformFeeOnline)
                        ? const SizedBox.shrink()
                        : Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Online platform fee payment is currently disabled.', style: TextStyle(color: AppColors.error))),
                  ),
                  gateways.when(
                    loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator()),
                    error: (e, _) => Text(e.toString()),
                    data: (items) => PaymentGatewayPicker(
                      gateways: items,
                      selected: _gateway ?? preferredPaymentGatewayKey(items),
                      onChanged: (v) => setState(() => _gateway = v ?? 'cashfree'),
                      enabled: !_loading,
                    ),
                  ),
                ],
              ],
            ),
            if (_loading) const Material(type: MaterialType.transparency, child: Stack(children: [ConfirmingVisit()])),
          ],
        );
      },
    );
  }
}

/// "Label    value" line of the contact card.
final class _ContactRow extends StatelessWidget {
  const _ContactRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        child: Row(children: [
          SizedBox(width: 100, child: Text(label, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700))),
          Expanded(child: Text(value, style: TextStyle(color: AppColors.textPrimary, fontSize: 15))),
        ]),
      );
}

final class _BranchSelectTile extends StatelessWidget {
  const _BranchSelectTile({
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
  Widget build(BuildContext context) => RadioTile(
        icon: Icons.local_hospital_outlined,
        title: title,
        subtitle: city,
        selected: selected,
        onTap: onTap,
        trailing: canDirections ? IconButton(tooltip: 'Directions', onPressed: onDirections, icon: Icon(Icons.directions_outlined, color: AppColors.primary)) : null,
      );
}


final class AppointmentsScreen extends ConsumerWidget {
  const AppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) {
      return CatalogListScaffold(
        title: 'Appointments',
        asyncItems: const AsyncData([]),
        onRefresh: () async {},
        itemBuilder: (_, __) => const SizedBox.shrink(),
        loginRequiredBody: EmptyStateView(
          title: 'Login to view appointments',
          actionLabel: 'Login',
          onAction: () => context.push(RoutePaths.login),
        ),
      );
    }
    final appointments = ref.watch(appointmentsProvider);
    return CatalogListScaffold(
      title: 'Appointments',
      searchHint: 'Search appointments',
      filterKeys: const ['doctor_name', 'status', 'date', 'time'],
      asyncItems: appointments,
      onRefresh: () async => ref.invalidate(appointmentsProvider),
      emptyTitle: 'No appointments yet',
      emptyActionLabel: 'Book doctor',
      emptyAction: () => context.go(RoutePaths.doctors),
      itemBuilder: (context, appt) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          title: Text(appt['doctor_name']?.toString() ?? 'Appointment #${appt['id']}'),
          subtitle: Text('${appt['date'] ?? ''} ${appt['time'] ?? ''}'),
          trailing: Text(appt['status']?.toString() ?? ''),
          onTap: () => context.push('/appointment/${appt['id']}'),
        ),
      ),
    );
  }
}

