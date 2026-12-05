import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/entity_widgets.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

String applyHomePlaceholders(String input, {required String clinicName, required String cityName}) {
  return input
      .replaceAll(RegExp(r'\{\{\s*clinic_name\s*\}\}', caseSensitive: false), clinicName)
      .replaceAll(RegExp(r'\{\{\s*city\s*\}\}', caseSensitive: false), cityName);
}

String configText(List<Map<String, dynamic>> config, String idName, [String fallback = '']) {
  for (final item in config) {
    if (item['id_name']?.toString() == idName) {
      final v = item['value']?.toString().trim() ?? '';
      if (v.isNotEmpty) return v;
    }
  }
  return fallback;
}

List<int> parsePromotedIds(List<Map<String, dynamic>> config, String idName) {
  final raw = configText(config, idName);
  if (raw.isEmpty) return const [];
  return raw
      .split(',')
      .map((s) => int.tryParse(s.trim()) ?? 0)
      .where((n) => n > 0)
      .toList();
}

List<Map<String, dynamic>> orderByPromotedIds(
  List<Map<String, dynamic>> items,
  List<int> promoted,
) {
  if (promoted.isEmpty) return items;
  final byId = <int, Map<String, dynamic>>{};
  for (final item in items) {
    final id = (item['id'] as num?)?.toInt();
    if (id != null) byId[id] = item;
  }
  final ordered = <Map<String, dynamic>>[];
  for (final id in promoted) {
    final hit = byId.remove(id);
    if (hit != null) ordered.add(hit);
  }
  ordered.addAll(byId.values);
  return ordered;
}

/// Website parity: when featured lab IDs are configured, keep only those (ordered).
List<Map<String, dynamic>> filterHomepageLabs(
  List<Map<String, dynamic>> labs,
  List<int> promotedIds,
) {
  if (promotedIds.isEmpty) return labs;
  final set = promotedIds.toSet();
  final filtered = [
    for (final lab in labs)
      if (set.contains((lab['id'] as num?)?.toInt())) lab,
  ];
  if (filtered.isEmpty) return labs;
  return orderByPromotedIds(filtered, promotedIds);
}

String storageImageUrl(String? path) {
  if (path == null || path.trim().isEmpty) return '';
  final s = path.trim();
  if (s.startsWith('http')) return s;
  if (s.contains('/')) {
    return 'https://api.medislash.in/public/storage/$s'.replaceAll('//public', '/public');
  }
  return 'https://api.medislash.in/public/$s';
}

void navigateAppPath(BuildContext context, String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return;
  if (trimmed.startsWith('http')) return;
  final uri = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  context.push(uri);
}

final class AmbulanceStrip extends StatelessWidget {
  const AmbulanceStrip({super.key, this.phone});

  final String? phone;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.error.withValues(alpha: 0.08),
      child: InkWell(
        onTap: () => context.push(RoutePaths.ambulance),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Icons.emergency_outlined, color: AppColors.error, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Need an ambulance?',
                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    Text(
                      phone != null && phone!.isNotEmpty
                          ? 'Request emergency support · $phone'
                          : 'Request emergency support',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

final class CmsHomeHero extends StatelessWidget {
  const CmsHomeHero({
    super.key,
    required this.kicker,
    required this.heading,
    required this.subtitle,
    required this.ctas,
    this.imageUrl,
  });

  final String kicker;
  final String heading;
  final String subtitle;
  final List<({String label, String path})> ctas;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imageUrl != null && imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: NetworkMediaImage(
                  url: imageUrl,
                  fit: BoxFit.cover,
                  backgroundColor: AppColors.surfaceContainerHighest,
                ),
              ),
            ),
          if (imageUrl != null && imageUrl!.isNotEmpty) const SizedBox(height: AppSpacing.md),
          Text(
            kicker,
            style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            heading,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: TextStyle(color: AppColors.textMuted, height: 1.4, fontSize: 14)),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < ctas.length; i++)
                if (i == 0)
                  FilledButton(
                    onPressed: () => navigateAppPath(context, ctas[i].path),
                    child: Text(ctas[i].label),
                  )
                else
                  OutlinedButton(
                    onPressed: () => navigateAppPath(context, ctas[i].path),
                    child: Text(ctas[i].label),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

final class HomeTrioCards extends StatelessWidget {
  const HomeTrioCards({
    super.key,
    required this.card1Title,
    required this.card1Body,
    required this.card1Path,
    required this.card2Title,
    required this.card2Body,
    required this.card2Path,
    required this.card3Title,
    required this.card3Body,
    required this.card3Path,
    this.phone,
  });

  final String card1Title;
  final String card1Body;
  final String card1Path;
  final String card2Title;
  final String card2Body;
  final String card2Path;
  final String card3Title;
  final String card3Body;
  final String card3Path;
  final String? phone;

  @override
  Widget build(BuildContext context) {
    final cards = [
      (card1Title, card1Body, card1Path, Icons.request_quote_outlined),
      (card2Title, card2Body, card2Path, Icons.health_and_safety_outlined),
      (card3Title, card3Body, card3Path, Icons.biotech_outlined),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (final c in cards)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => navigateAppPath(context, c.$3),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.accentGreen.withValues(alpha: 0.15),
                          child: Icon(c.$4, color: AppColors.accentGreen),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(c.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (phone != null && phone!.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => navigateAppPath(context, RoutePaths.contactUs),
                icon: const Icon(Icons.phone),
                label: Text('Call us: $phone'),
              ),
            ),
        ],
      ),
    );
  }
}

final class HomeHorizontalEntities extends StatelessWidget {
  const HomeHorizontalEntities({
    super.key,
    required this.title,
    required this.items,
    required this.onSeeAll,
    required this.onTapItem,
    this.subtitleKey,
  });

  final String title;
  final List<Map<String, dynamic>> items;
  final VoidCallback onSeeAll;
  final void Function(Map<String, dynamic> item) onTapItem;
  final String? subtitleKey;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title, actionLabel: 'View all', onAction: onSeeAll),
        SizedBox(
          height: 168,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: items.length.clamp(0, 12),
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final image = entityImageUrl(item);
              return SizedBox(
                width: 148,
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onTapItem(item),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              height: 84,
                              width: double.infinity,
                              child: image.isEmpty
                                  ? Container(color: AppColors.surfaceContainerHighest, child: const Icon(Icons.local_hospital_outlined))
                                  : NetworkMediaImage(
                                      url: image,
                                      fit: BoxFit.cover,
                                      placeholderIcon: Icons.broken_image_outlined,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            entityTitle(item, keys: const ['title', 'name', 'f_name', 'clinic_name']),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          if (subtitleKey != null && item[subtitleKey] != null)
                            Text(
                              item[subtitleKey].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

final class HomeDepartmentsGrid extends StatelessWidget {
  const HomeDepartmentsGrid({super.key, required this.departments});

  final List<Map<String, dynamic>> departments;

  @override
  Widget build(BuildContext context) {
    if (departments.isEmpty) return const SizedBox.shrink();
    final shown = departments.take(10).toList();
    return Column(
      children: [
        SectionHeader(title: 'Departments', actionLabel: 'See all', onAction: () => context.push(RoutePaths.departments)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final dept in shown)
                ActionChip(
                  avatar: SizedBox(
                    width: 20,
                    height: 20,
                    child: NetworkMediaImage(
                      url: entityImageUrl(dept),
                      width: 20,
                      height: 20,
                      fit: BoxFit.contain,
                      backgroundColor: Colors.transparent,
                      placeholderIcon: Icons.medical_services_outlined,
                    ),
                  ),
                  label: Text(entityTitle(dept)),
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: AppColors.divider),
                  onPressed: () {
                    final slug = dept['seo_slug']?.toString() ?? dept['slug']?.toString() ?? dept['id']?.toString() ?? '';
                    context.push('/department/$slug');
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

final class HomePromoBlock extends StatelessWidget {
  const HomePromoBlock({
    super.key,
    required this.headingBefore,
    required this.headingHighlight,
    required this.headingAfter,
    required this.body,
    required this.bullets,
    required this.ctaLabel,
    required this.ctaPath,
    this.imageUrl,
  });

  final String headingBefore;
  final String headingHighlight;
  final String headingAfter;
  final String body;
  final List<String> bullets;
  final String ctaLabel;
  final String ctaPath;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imageUrl != null && imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: NetworkMediaImage(
                url: imageUrl,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          if (imageUrl != null && imageUrl!.isNotEmpty) const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              children: [
                TextSpan(text: '$headingBefore '),
                TextSpan(text: headingHighlight, style: TextStyle(color: AppColors.accentGreen)),
                TextSpan(text: ' $headingAfter'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(body, style: TextStyle(color: AppColors.textMuted, height: 1.4)),
          const SizedBox(height: 12),
          for (final b in bullets.where((e) => e.trim().isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle, color: AppColors.accentGreen, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(b)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => navigateAppPath(context, ctaPath),
            child: Text(ctaLabel),
          ),
        ],
      ),
    );
  }
}

final class WhyChooseBlock extends StatelessWidget {
  const WhyChooseBlock({super.key, required this.title, required this.intro, required this.cards});

  final String title;
  final String intro;
  final List<({String title, String body, IconData icon})> cards;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.accentGreen, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(intro, style: TextStyle(color: AppColors.textMuted, height: 1.4)),
          const SizedBox(height: 12),
          for (final card in cards)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(card.icon, color: AppColors.primaryBlue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(card.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(card.body, style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

final class OpsStepsBlock extends StatelessWidget {
  const OpsStepsBlock({super.key, required this.kicker, required this.heading, required this.body, required this.steps});

  final String kicker;
  final String heading;
  final String body;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kicker, style: TextStyle(color: AppColors.accentGreen, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(heading, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(body, style: TextStyle(color: AppColors.textMuted, height: 1.4)),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++)
            if (steps[i].trim().isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  child: Text('${i + 1}', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                ),
                title: Text(steps[i], style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
        ],
      ),
    );
  }
}

final class HomeFaqBlock extends StatelessWidget {
  const HomeFaqBlock({super.key, required this.title, required this.items});

  final String title;
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              TextButton(onPressed: () => context.push(RoutePaths.faq), child: const Text('See all')),
            ],
          ),
          const SizedBox(height: 8),
          ...items.take(6).map((faq) {
            final q = faq['question']?.toString() ?? faq['title']?.toString() ?? 'Question';
            final a = faq['answer']?.toString() ?? faq['description']?.toString() ?? '';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Text(q, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(a, style: TextStyle(color: AppColors.textMuted, height: 1.4)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

final class CityPickerChip extends StatelessWidget {
  const CityPickerChip({super.key, required this.cityName, required this.onTap});

  final String cityName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ActionChip(
          avatar: Icon(Icons.location_on_outlined, size: 18, color: AppColors.primary),
          label: Text(cityName, style: const TextStyle(fontWeight: FontWeight.w600)),
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.divider),
          onPressed: onTap,
        ),
      ),
    );
  }
}
