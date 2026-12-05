import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart';

enum DoctorLayout { list, grid }

const _key = 'medislash_doctor_layout';

final class DoctorLayoutNotifier extends StateNotifier<DoctorLayout> {
  DoctorLayoutNotifier() : super(DoctorLayout.list) {
    SharedPreferences.getInstance().then((p) {
      if (mounted && p.getString(_key) == 'grid') state = DoctorLayout.grid;
    });
  }

  void set(DoctorLayout value) {
    state = value;
    SharedPreferences.getInstance().then((p) => p.setString(_key, value.name));
  }
}

final doctorLayoutProvider = StateNotifierProvider<DoctorLayoutNotifier, DoctorLayout>((ref) => DoctorLayoutNotifier());

final class DoctorLayoutSwitch extends StatelessWidget {
  const DoctorLayoutSwitch({super.key, required this.layout, required this.onChanged});

  final DoctorLayout layout;
  final ValueChanged<DoctorLayout> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in const [(DoctorLayout.list, Icons.format_list_bulleted_rounded, 'List view'), (DoctorLayout.grid, Icons.grid_view_rounded, 'Grid view')])
              Semantics(
                button: true,
                selected: layout == o.$1,
                label: o.$3,
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onChanged(o.$1),
                  child: Container(
                    width: 32,
                    height: 28,
                    decoration: BoxDecoration(color: layout == o.$1 ? AppColors.action : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                    child: Icon(o.$2, size: 17, color: layout == o.$1 ? Colors.white : AppColors.textMuted),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Doctors as one column of cards or two per row.
final class SliverDoctors extends ConsumerWidget {
  const SliverDoctors({super.key, required this.doctors, this.noteFor});

  final List<Map<String, dynamic>> doctors;
  final String? Function(Map<String, dynamic>)? noteFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = ref.watch(doctorLayoutProvider) == DoctorLayout.grid;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 2, AppSpacing.screen, 8),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, row) {
            if (!grid) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: DoctorListCard(doctor: doctors[row], note: noteFor?.call(doctors[row])),
              );
            }
            Widget cell(int i) => i < doctors.length ? DoctorGridCard(doctor: doctors[i], note: noteFor?.call(doctors[i])) : const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [Expanded(child: cell(row * 2)), const SizedBox(width: 10), Expanded(child: cell(row * 2 + 1))],
                ),
              ),
            );
          },
          childCount: grid ? (doctors.length + 1) ~/ 2 : doctors.length,
          addAutomaticKeepAlives: false,
        ),
      ),
    );
  }
}
