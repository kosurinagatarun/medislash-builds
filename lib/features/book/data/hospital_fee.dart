/// Some hospitals do not publish a consultation price. Their doctors are stored
/// with a fee of 0, which means "charged at the hospital's own tariff", never
/// "free". Mirrors website `lib/hospitalFee.js`.
const kFeeAsPerHospital = 'Fee as per hospital';
const kAsPerHospital = 'As per hospital';
const kAsPerHospitalTariff = 'As per hospital tariff';

/// True when a fee is missing or 0, so no rupee amount should be printed.
bool isHospitalTariffFee(num? fee) => fee == null || !fee.isFinite || fee <= 0;

/// Price ordering: doctors with no published fee go last either way.
int comparePublishedFee(num a, num b, {bool descending = false}) {
  final aNone = isHospitalTariffFee(a);
  final bNone = isHospitalTariffFee(b);
  if (aNone || bNone) {
    if (aNone == bNone) return 0;
    return aNone ? 1 : -1;
  }
  return descending ? b.compareTo(a) : a.compareTo(b);
}
