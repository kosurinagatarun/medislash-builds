// A rating is shown only when patients have actually reviewed the doctor.
// Without reviews the label is "New" and there is no score.

final class DoctorDisplayRating {
  const DoctorDisplayRating({
    required this.rating,
    required this.reviewCount,
    required this.isPlaceholder,
  });

  final double rating;
  final int? reviewCount;
  final bool isPlaceholder;

  String get reviewsLabel => isPlaceholder ? 'New' : '${reviewCount ?? 0}';

  /// e.g. `4.8 (New)` or `4.8 (12)`
  /// `New`, or e.g. `4.8 (12)`.
  String get compactLabel => isPlaceholder ? 'New' : '${rating.toStringAsFixed(1)} ($reviewsLabel)';

  /// Score text for compact badges: `New` or e.g. `4.8`.
  String get valueLabel => isPlaceholder ? 'New' : rating.toStringAsFixed(1);
}

bool hasRealDoctorReviews(Map<String, dynamic> doc) {
  final reviews = int.tryParse(doc['number_of_reviews']?.toString() ?? '') ?? 0;
  final avg = double.tryParse(doc['average_rating']?.toString() ?? '') ?? 0;
  return reviews > 0 && avg > 0;
}

DoctorDisplayRating doctorDisplayRating(Map<String, dynamic> doc) {
  if (hasRealDoctorReviews(doc)) {
    final avg = double.tryParse(doc['average_rating']?.toString() ?? '') ?? 0;
    final reviews = int.tryParse(doc['number_of_reviews']?.toString() ?? '') ?? 0;
    return DoctorDisplayRating(
      rating: avg.clamp(0, 5),
      reviewCount: reviews,
      isPlaceholder: false,
    );
  }
  return const DoctorDisplayRating(rating: 0, reviewCount: null, isPlaceholder: true);
}
