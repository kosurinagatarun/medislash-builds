import 'package:medislashapk/core/files/share_origin.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart';

/// "Offers for you": usable coupons first with what they save, locked ones greyed with the reason, and the invite card.
Future<void> showLabOffersSheet(
  BuildContext context, {
  required LabOffers offers,
  required String? appliedCode,
  required ValueChanged<LabOffer> onApply,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => _OffersSheet(offers: offers, appliedCode: appliedCode, onApply: (o) {
      Navigator.pop(ctx);
      onApply(o);
    }),
  );
}

final class _OffersSheet extends StatelessWidget {
  const _OffersSheet({required this.offers, required this.appliedCode, required this.onApply});

  final LabOffers offers;
  final String? appliedCode;
  final ValueChanged<LabOffer> onApply;

  @override
  Widget build(BuildContext context) {
    final usable = offers.offers.where((o) => o.eligible).toList();
    final locked = offers.offers.where((o) => !o.eligible).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 24),
        children: [
          Text('Offers for you', style: TextStyle(color: AppColors.textPrimary, fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(offers.offers.isEmpty ? 'No offers right now.' : 'Tap Apply to use one. Only one coupon works at a time.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(height: 14),
          if (offers.referral != null) _InviteCard(info: offers.referral!),
          for (final o in usable) _OfferCard(offer: o, applied: o.code == appliedCode, onApply: () => onApply(o)),
          if (locked.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Not available yet', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final o in locked) _OfferCard(offer: o, applied: false, onApply: null),
          ],
        ],
      ),
    );
  }
}

final class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.applied, required this.onApply});

  final LabOffer offer;
  final bool applied;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final locked = !offer.eligible;
    final fg = locked ? AppColors.textMuted : AppColors.textPrimary;
    final parts = <String>[
      if (!locked && offer.onlineDiscount > 0) '${rupees(offer.onlineDiscount)} off the platform fee',
      if (!locked && offer.providerDiscount > 0) '${rupees(offer.providerDiscount)} off at the lab',
    ];
    return Opacity(
      opacity: locked ? 0.7 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: offer.best && !locked ? AppColors.success : AppColors.divider, width: offer.best && !locked ? 1.5 : 0.8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(locked ? Icons.lock_outline_rounded : Icons.local_offer_outlined, size: 18, color: locked ? AppColors.textMuted : AppColors.success),
            const SizedBox(width: 8),
            Text(offer.code, style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
            if (offer.best && !locked) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Text('Best saving', style: TextStyle(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
            const Spacer(),
            if (!locked)
              TextButton(onPressed: applied ? null : onApply, child: Text(applied ? 'Applied' : 'Apply'))
            else
              IconButton(
                tooltip: 'Share',
                visualDensity: VisualDensity.compact,
                onPressed: () => Share.share('Use code ${offer.code} on MediSlash for ${offer.percent == offer.percent.roundToDouble() ? offer.percent.round() : offer.percent}% off your lab booking. https://medislash.in', sharePositionOrigin: shareOrigin(context)),
                icon: Icon(Icons.ios_share_rounded, size: 18, color: AppColors.textMuted),
              ),
          ]),
          if (!locked) Text('Save ${rupees(offer.discountTotal)}', style: TextStyle(color: AppColors.success, fontSize: 15, fontWeight: FontWeight.w800)),
          if (offer.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(offer.description, style: TextStyle(color: fg, fontSize: 13))),
          if (parts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(parts.join(' · '), style: TextStyle(color: AppColors.textMuted, fontSize: 12.5))),
          if (locked && offer.reason != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(offer.reason!, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
          if (offer.endsOn != null && offer.endsOn!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Valid till ${offer.endsOn}', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5))),
          if (!locked)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Share.share('Use code ${offer.code} on MediSlash and save on your lab booking. https://medislash.in', sharePositionOrigin: shareOrigin(context)),
                icon: const Icon(Icons.ios_share_rounded, size: 16),
                label: const Text('Share'),
              ),
            ),
        ]),
      ),
    );
  }
}

final class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.info});

  final ReferralInfo info;

  @override
  Widget build(BuildContext context) {
    String p(double v) => '${v == v.roundToDouble() ? v.round() : v}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Invite a friend', style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('They get ${p(info.friendPercent)}% off their first lab booking. You get a ${p(info.rewardPercent)}% coupon when they pay.', style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.35)),
        const SizedBox(height: 8),
        Row(children: [
          Text(info.code, style: TextStyle(color: AppColors.primary, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 1)),
          const Spacer(),
          FilledButton.tonalIcon(
            onPressed: () => Share.share('Book your lab tests on MediSlash and get ${p(info.friendPercent)}% off your first booking. Use my code ${info.code}. https://medislash.in', sharePositionOrigin: shareOrigin(context)),
            icon: const Icon(Icons.ios_share_rounded, size: 16),
            label: const Text('Share code'),
          ),
        ]),
      ]),
    );
  }
}

/// "You saved ₹X": shown on the payment step while a coupon is applied.
final class LabSavedBanner extends StatelessWidget {
  const LabSavedBanner({required this.coupon});

  final LabCouponQuote coupon;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Icon(Icons.celebration_outlined, color: AppColors.success),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('You saved ${rupees(coupon.total)}', style: TextStyle(color: AppColors.success, fontSize: 16, fontWeight: FontWeight.w800)),
              Text(
                coupon.providerDiscount > 0 ? 'with ${coupon.code}: ${rupees(coupon.discount)} off online, ${rupees(coupon.providerDiscount)} off at the lab' : 'with ${coupon.code}',
                style: TextStyle(color: AppColors.success, fontSize: 12.5),
              ),
            ]),
          ),
        ]),
      );
}
