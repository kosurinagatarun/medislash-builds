// Filter/sort helpers mirroring website `UseAdvancedFilter` for doctors.

import 'package:medislashapk/features/book/data/hospital_fee.dart';

final class DoctorCatalogFilters {
  const DoctorCatalogFilters({
    this.departmentIds = const [],
    this.specializations = const [],
    this.appointmentTypes = const [],
    this.priceMin,
    this.priceMax,
    this.experienceMin,
    this.experienceMax,
    this.minRating,
    this.availableOnly = false,
    this.discountOnly = false,
    this.monToSat = false,
  });

  final List<String> departmentIds;
  final List<String> specializations;
  final List<String> appointmentTypes;
  final double? priceMin;
  final double? priceMax;
  final int? experienceMin;
  final int? experienceMax;
  final double? minRating;
  final bool availableOnly;
  final bool discountOnly;
  final bool monToSat;

  int get activeCount {
    var n = 0;
    if (departmentIds.isNotEmpty) n++;
    if (specializations.isNotEmpty) n++;
    if (appointmentTypes.isNotEmpty) n++;
    if (priceMin != null || priceMax != null) n++;
    if (experienceMin != null || experienceMax != null) n++;
    if (minRating != null && minRating! > 0) n++;
    if (availableOnly) n++;
    if (discountOnly) n++;
    if (monToSat) n++;
    return n;
  }

  DoctorCatalogFilters copyWith({
    List<String>? departmentIds,
    List<String>? specializations,
    List<String>? appointmentTypes,
    double? priceMin,
    double? priceMax,
    int? experienceMin,
    int? experienceMax,
    double? minRating,
    bool? availableOnly,
    bool? discountOnly,
    bool? monToSat,
    bool clearPrice = false,
    bool clearExperience = false,
    bool clearMinRating = false,
  }) {
    return DoctorCatalogFilters(
      departmentIds: departmentIds ?? this.departmentIds,
      specializations: specializations ?? this.specializations,
      appointmentTypes: appointmentTypes ?? this.appointmentTypes,
      priceMin: clearPrice ? null : (priceMin ?? this.priceMin),
      priceMax: clearPrice ? null : (priceMax ?? this.priceMax),
      experienceMin: clearExperience ? null : (experienceMin ?? this.experienceMin),
      experienceMax: clearExperience ? null : (experienceMax ?? this.experienceMax),
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      availableOnly: availableOnly ?? this.availableOnly,
      discountOnly: discountOnly ?? this.discountOnly,
      monToSat: monToSat ?? this.monToSat,
    );
  }
}

const doctorSortOptions = <(String key, String label)>[
  ('experience-desc', 'Experience (High to Low)'),
  ('experience-asc', 'Experience (Low to High)'),
  ('rating-desc', 'Rating (High to Low)'),
  ('rating-asc', 'Rating (Low to High)'),
  ('price-asc', 'Fee (Low to High)'),
  ('price-desc', 'Fee (High to Low)'),
  ('name-asc', 'Name (A-Z)'),
  ('name-desc', 'Name (Z-A)'),
  ('reviews-desc', 'Most reviewed'),
];

const doctorAppointmentTypeOptions = <(String code, String label)>[
  ('1', 'OPD'),
  ('2', 'Video Call'),
  ('3', 'Emergency'),
  ('4', 'Home Visit'),
];

String doctorDisplayName(Map<String, dynamic> d) {
  final first = d['f_name']?.toString().trim() ?? '';
  final last = d['l_name']?.toString().trim() ?? '';
  final combined = '$first $last'.trim();
  if (combined.isNotEmpty) return combined;
  return d['name']?.toString() ?? 'Doctor';
}

String? doctorClinicTitle(Map<String, dynamic> d) {
  final title = d['clinic_title']?.toString().trim();
  if (title != null && title.isNotEmpty) return title;
  final name = d['clinic_name']?.toString().trim();
  if (name != null && name.isNotEmpty) return name;
  return null;
}

String doctorDeptSpecLine(Map<String, dynamic> d) {
  final dept = d['department_name']?.toString().trim();
  final spec = d['specialization']?.toString().trim();
  if ((dept ?? '').isNotEmpty && (spec ?? '').isNotEmpty) return '$dept · $spec';
  return dept ?? spec ?? '';
}

double doctorOpdFee(Map<String, dynamic> d) =>
    double.tryParse(d['opd_fee']?.toString() ?? '') ?? 0;

double doctorOpdDiscountPercent(Map<String, dynamic> d) =>
    double.tryParse(d['opd_discount_percent']?.toString() ?? '') ?? 0;

double doctorDiscountedOpdFee(Map<String, dynamic> d) {
  final fee = doctorOpdFee(d);
  final pct = doctorOpdDiscountPercent(d);
  if (fee <= 0) return 0;
  if (pct <= 0) return fee;
  return fee - (fee * pct / 100);
}

double doctorFilterPrice(Map<String, dynamic> d, List<String> appointmentTypes) {
  if (appointmentTypes.contains('2')) {
    return double.tryParse(d['video_fee']?.toString() ?? '') ?? doctorOpdFee(d);
  }
  if (appointmentTypes.contains('3')) {
    return double.tryParse(d['emg_fee']?.toString() ?? '') ?? doctorOpdFee(d);
  }
  if (appointmentTypes.contains('4')) {
    return double.tryParse(d['home_visit_fee']?.toString() ?? '') ?? doctorOpdFee(d);
  }
  return doctorOpdFee(d);
}

int doctorExperienceYears(Map<String, dynamic> d) =>
    int.tryParse(d['ex_year']?.toString() ?? '') ?? 0;

/// Raw API average — use [doctorDisplayRating] for UI display.
double doctorRating(Map<String, dynamic> d) =>
    double.tryParse(d['average_rating']?.toString() ?? '') ?? 0;

int doctorAppointmentsDone(Map<String, dynamic> d) =>
    int.tryParse(d['total_appointment_done']?.toString() ?? '') ?? 0;

bool doctorStopBooking(Map<String, dynamic> d) =>
    d['stop_booking'] == 1 || d['stop_booking'] == '1' || d['stop_booking'] == true;

bool _flag(dynamic value) => value == 1 || value == '1' || value == true;

bool _matchesAppointmentType(Map<String, dynamic> d, String type) {
  return switch (type) {
    '2' => _flag(d['video_appointment']),
    '3' => _flag(d['emergency_appointment']),
    '4' => _flag(d['home_visit_appointment']),
    _ => _flag(d['clinic_appointment']) || doctorOpdFee(d) > 0,
  };
}

List<String> uniqueDoctorSpecializations(List<Map<String, dynamic>> doctors) {
  final specs = <String>{};
  for (final d in doctors) {
    final s = d['specialization']?.toString().trim() ?? '';
    if (s.isNotEmpty) specs.add(s);
  }
  final list = specs.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return list;
}

({double min, double max}) doctorFeeBounds(List<Map<String, dynamic>> doctors) {
  var min = double.infinity;
  var max = 0.0;
  for (final d in doctors) {
    final fee = doctorOpdFee(d);
    if (fee <= 0) continue;
    if (fee < min) min = fee;
    if (fee > max) max = fee;
  }
  if (min == double.infinity) return (min: 0, max: 10000);
  return (min: min, max: max < min ? min : max);
}

int doctorMaxExperience(List<Map<String, dynamic>> doctors) {
  var max = 50;
  for (final d in doctors) {
    final y = doctorExperienceYears(d);
    if (y > max) max = y;
  }
  return max;
}

List<Map<String, dynamic>> filterAndSortDoctors({
  required List<Map<String, dynamic>> doctors,
  required String query,
  required DoctorCatalogFilters filters,
  required String sortKey,
  /// Keep the incoming order (e.g. nearest-first server rows); only filter.
  bool keepOrder = false,
}) {
  final q = query.trim().toLowerCase();
  var result = doctors.where((d) {
    if (q.isNotEmpty) {
      final hay = [
        doctorDisplayName(d),
        doctorClinicTitle(d) ?? '',
        doctorDeptSpecLine(d),
        d['department']?.toString() ?? '',
        d['organisation_name']?.toString() ?? '',
        d['clinic_organisation_name']?.toString() ?? '',
        d['clinics_address']?.toString() ?? '',
      ].join(' ').toLowerCase();
      if (!hay.contains(q)) return false;
    }
    if (filters.departmentIds.isNotEmpty) {
      final dept = d['department']?.toString() ?? d['department_id']?.toString() ?? '';
      if (!filters.departmentIds.contains(dept)) return false;
    }
    if (filters.specializations.isNotEmpty) {
      final spec = d['specialization']?.toString().toLowerCase() ?? '';
      final ok = filters.specializations.any((s) => spec.contains(s.toLowerCase()));
      if (!ok) return false;
    }
    if (filters.appointmentTypes.isNotEmpty) {
      final ok = filters.appointmentTypes.any((t) => _matchesAppointmentType(d, t));
      if (!ok) return false;
    }
    if (filters.priceMin != null || filters.priceMax != null) {
      final price = doctorFilterPrice(d, filters.appointmentTypes);
      if (filters.priceMin != null && price < filters.priceMin!) return false;
      if (filters.priceMax != null && price > filters.priceMax!) return false;
    }
    if (filters.experienceMin != null || filters.experienceMax != null) {
      final exp = doctorExperienceYears(d);
      if (filters.experienceMin != null && exp < filters.experienceMin!) return false;
      if (filters.experienceMax != null && exp > filters.experienceMax!) return false;
    }
    if (filters.minRating != null && filters.minRating! > 0) {
      if (doctorRating(d) < filters.minRating!) return false;
    }
    if (filters.availableOnly && doctorStopBooking(d)) return false;
    if (filters.discountOnly && doctorOpdDiscountPercent(d) <= 0) return false;
    if (filters.monToSat && visitDays(d).where((day) => day != 'Sunday').length < 6) return false;
    return true;
  }).toList();

  if (keepOrder) return result;

  int cmpNum(num a, num b) => a.compareTo(b);
  result.sort((a, b) {
    final pa = a['is_promoted'] == 1 || a['is_promoted'] == true || a['is_promoted'] == '1';
    final pb = b['is_promoted'] == 1 || b['is_promoted'] == true || b['is_promoted'] == '1';
    if (pa != pb) return pa ? -1 : 1;

    switch (sortKey) {
      case 'experience-asc':
        return cmpNum(doctorExperienceYears(a), doctorExperienceYears(b));
      case 'rating-desc':
        return cmpNum(doctorRating(b), doctorRating(a));
      case 'rating-asc':
        return cmpNum(doctorRating(a), doctorRating(b));
      case 'price-asc':
        return comparePublishedFee(doctorDiscountedOpdFee(a), doctorDiscountedOpdFee(b));
      case 'price-desc':
        return comparePublishedFee(doctorDiscountedOpdFee(a), doctorDiscountedOpdFee(b), descending: true);
      case 'name-asc':
        return doctorDisplayName(a).toLowerCase().compareTo(doctorDisplayName(b).toLowerCase());
      case 'name-desc':
        return doctorDisplayName(b).toLowerCase().compareTo(doctorDisplayName(a).toLowerCase());
      case 'reviews-desc':
        final ra = int.tryParse(a['number_of_reviews']?.toString() ?? '') ?? 0;
        final rb = int.tryParse(b['number_of_reviews']?.toString() ?? '') ?? 0;
        return cmpNum(rb, ra);
      case 'experience-desc':
      default:
        return cmpNum(doctorExperienceYears(b), doctorExperienceYears(a));
    }
  });

  return result;
}

/// Weekdays with published times, as sent by the server. Empty when not known.
List<String> visitDays(Map<String, dynamic> d) {
  final raw = d['visit_days'];
  return raw is List ? [for (final e in raw) '$e'] : const [];
}
