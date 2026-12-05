import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

const _emergencyTypes = [
  ('medical_emergency', 'Medical emergency'),
  ('accident', 'Accident / trauma'),
  ('patient_transfer', 'Patient transfer'),
  ('other', 'Other'),
];

const _red = Color(0xFFD92D20);

Future<void> _dial(String phone) async {
  final digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
  if (digits.isEmpty) return;
  await launchUrl(Uri.parse('tel:$digits'));
}

final class AmbulanceServiceScreen extends ConsumerStatefulWidget {
  const AmbulanceServiceScreen({super.key});

  @override
  ConsumerState<AmbulanceServiceScreen> createState() => _AmbulanceServiceScreenState();
}

final class _AmbulanceServiceScreenState extends ConsumerState<AmbulanceServiceScreen> {
  final _patientName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _pickupAddress = TextEditingController();
  final _pickupCity = TextEditingController();
  final _landmark = TextEditingController();
  final _destination = TextEditingController();
  final _notes = TextEditingController();
  String _emergencyType = 'medical_emergency';
  bool _loading = false;
  bool _locating = false;
  String _located = '';
  String? _submittedId;
  bool _prefilled = false;

  /// True when the account supplied the name, so it can sit further down.
  bool _nameKnown = false;

  @override
  void dispose() {
    _patientName.dispose();
    _phone.dispose();
    _email.dispose();
    _pickupAddress.dispose();
    _pickupCity.dispose();
    _landmark.dispose();
    _destination.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _prefillFromUser() {
    if (_prefilled) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    _prefilled = true;
    final name = [user.fName, user.lName].where((e) => (e ?? '').trim().isNotEmpty).join(' ').trim();
    _nameKnown = name.isNotEmpty;
    if (name.isNotEmpty && _patientName.text.isEmpty) _patientName.text = name;
    if ((user.phone ?? '').isNotEmpty && _phone.text.isEmpty) _phone.text = user.phone!;
    if ((user.email ?? '').isNotEmpty && _email.text.isEmpty) _email.text = user.email!;
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Puts a map link of the phone's position into the pickup fields.
  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (mounted) _toast('Location permission is needed. You can type the address instead.');
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) _toast('Turn on location services');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      if (!mounted) return;
      final link = 'My location: https://maps.google.com/?q=${pos.latitude.toStringAsFixed(6)},${pos.longitude.toStringAsFixed(6)}';
      final pickup = _pickupAddress.text.trim();
      if (pickup.isEmpty || pickup == _located) {
        _pickupAddress.text = link;
      } else {
        _landmark.text = link;
      }
      _located = link;
      _toast('Your location was added');
    } catch (_) {
      if (mounted) _toast('Could not get current location');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    if (_patientName.text.trim().isEmpty) return _toast('Enter patient name');
    if (_phone.text.trim().isEmpty) return _toast('Enter phone number');
    if (_pickupAddress.text.trim().isEmpty) return _toast('Enter pickup address');

    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addAmbulanceRequest,
            auth: true,
            data: {
              'patient_name': _patientName.text.trim(),
              'phone': _phone.text.trim(),
              if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
              'emergency_type': _emergencyType,
              'pickup_address': _pickupAddress.text.trim(),
              if (_pickupCity.text.trim().isNotEmpty) 'pickup_city': _pickupCity.text.trim(),
              if (_landmark.text.trim().isNotEmpty) 'pickup_landmark': _landmark.text.trim(),
              if (_destination.text.trim().isNotEmpty) 'destination': _destination.text.trim(),
              if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
            },
          );
      if (!res.isSuccessful && res.response != 200) {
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

  @override
  Widget build(BuildContext context) {
    _prefillFromUser();
    final config = ref.watch(appConfigProvider).valueOrNull;
    final companyPhone = configValue(config, 'phone');

    if (_submittedId != null) {
      return SentPage(
        pageTitle: 'Ambulance',
        title: 'Request received',
        message: 'Keep your phone free. We will call you now.',
        reference: _submittedId == 'ok' ? null : _submittedId,
        mark: const GradientMark(null, child: _AmbulanceGlyph(size: 40)),
        buttonKind: DsButtonKind.primary,
        buttonLabel: companyPhone.isEmpty ? 'Done' : 'Call us',
        onPressed: companyPhone.isEmpty ? () => dsGoBack(context) : () => _dial(companyPhone),
      );
    }

    final nameField = SoftField(label: 'Patient name', controller: _patientName, hint: 'Who needs the ambulance', icon: Icons.person_outline_rounded, textCapitalization: TextCapitalization.words);

    return PageShell(
      title: 'Ambulance',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (companyPhone.isNotEmpty)
            TextButton(
              onPressed: () => _dial(companyPhone),
              style: TextButton.styleFrom(minimumSize: const Size(48, 32), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              child: Text('Call ${displayPhone(companyPhone)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(height: 2),
          DsButton('Request ambulance', loading: _loading, onPressed: _submit),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 30, AppSpacing.screen, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 116,
                height: 116,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: _red, shape: BoxShape.circle),
                child: const _AmbulanceGlyph(size: 56),
              ),
            ),
            const SizedBox(height: 22),
            Semantics(
              header: true,
              child: Text('Need an ambulance?', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
            ),
            Text('Call us or send your pickup location.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
            SoftField(label: 'Pickup location', controller: _pickupAddress, hint: 'House, street, area', icon: Icons.location_on_outlined, maxLines: 3),
            SoftField(label: 'Contact number', controller: _phone, hint: 'Mobile number', icon: Icons.call_outlined, keyboardType: TextInputType.phone),
            if (!_nameKnown) nameField,
            const SizedBox(height: 12),
            const _PublicAmbulanceNote(),
            const SizedBox(height: 9),
            _LocationMap(busy: _locating, onTap: _useMyLocation),
            if (_nameKnown) nameField,
            const DsLabel('Emergency type'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in _emergencyTypes)
                DsChoice(label: t.$2, selected: _emergencyType == t.$1, onTap: _loading ? null : () => setState(() => _emergencyType = t.$1)),
            ]),
            SoftField(label: 'City or area', controller: _pickupCity, hint: 'Optional', icon: Icons.map_outlined, textCapitalization: TextCapitalization.words),
            SoftField(label: 'Landmark', controller: _landmark, hint: 'Optional', icon: Icons.flag_outlined),
            SoftField(label: 'Destination hospital', controller: _destination, hint: 'Optional', icon: Icons.local_hospital_outlined),
            SoftField(label: 'Email', controller: _email, hint: 'Optional', icon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress, textCapitalization: TextCapitalization.none),
            SoftField(label: 'Notes', controller: _notes, hint: 'Patient condition, equipment needed', minLines: 3, maxLines: 5),
          ],
        ),
      ),
    );
  }
}

/// "Life at risk? Call 108" strip; dials the public ambulance.
final class _PublicAmbulanceNote extends StatelessWidget {
  const _PublicAmbulanceNote();

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkTone(0xFF8E1B14);
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.tone(0xFFFDECEA),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _dial('108'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.call_outlined, size: 18, color: ink),
                const SizedBox(width: 11),
                Expanded(
                  child: Text.rich(
                    const TextSpan(children: [
                      TextSpan(text: 'Life at risk? Call '),
                      TextSpan(text: '108', style: TextStyle(fontWeight: FontWeight.w800)),
                      TextSpan(text: ', the public ambulance, right away.'),
                    ]),
                    style: TextStyle(color: ink, fontSize: 13, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Drawn street pattern with a pin; tapping adds the phone's position.
final class _LocationMap extends StatelessWidget {
  const _LocationMap({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Use my location',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: SizedBox(
            height: 108,
            child: CustomPaint(
              painter: _StreetPainter(ground: AppColors.dark ? AppColors.surfaceSubtle : AppColors.tone(0xFFEAF1EE), road: AppColors.surface),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: AppColors.action, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 4)),
                      child: busy
                          ? const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.location_on_outlined, size: 18, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

final class _StreetPainter extends CustomPainter {
  const _StreetPainter({required this.ground, required this.road});

  final Color ground;
  final Color road;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final reach = size.longestSide + 60;
    void roads(double degrees, double spacing, double width) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(degrees * math.pi / 180);
      final paint = Paint()..color = road;
      for (var y = -reach; y < reach; y += spacing) {
        canvas.drawRect(Rect.fromLTWH(-reach, y, reach * 2, width), paint);
      }
      canvas.restore();
    }

    roads(28, 43, 7);
    roads(-62, 60, 6);
  }

  @override
  bool shouldRepaint(_StreetPainter old) => old.ground != ground || old.road != road;
}

/// Outline van with a cross, as in the design.
final class _AmbulanceGlyph extends StatelessWidget {
  const _AmbulanceGlyph({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: const _AmbulancePainter()));
}

final class _AmbulancePainter extends CustomPainter {
  const _AmbulancePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final body = Path()
      ..addRect(const Rect.fromLTWH(3, 7, 11, 10))
      ..moveTo(14, 10)
      ..lineTo(18, 10)
      ..lineTo(21, 13)
      ..lineTo(21, 17)
      ..lineTo(14, 17)
      ..moveTo(8.5, 9.5)
      ..lineTo(8.5, 14.5)
      ..moveTo(6, 12)
      ..lineTo(11, 12);
    canvas.drawPath(body, paint);
    for (final x in const [7.0, 17.0]) {
      canvas.drawCircle(Offset(x, 17.5), 2, paint);
    }
  }

  @override
  bool shouldRepaint(_AmbulancePainter oldDelegate) => false;
}
