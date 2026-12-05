import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/core/theme/appearance.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

final class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearanceProvider);
    return AcScreen(
      title: 'Appearance',
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            for (final option in const [AppAppearance.light, AppAppearance.dark]) ...[
              if (option == AppAppearance.dark) const SizedBox(width: 12),
              Expanded(
                child: _Preview(
                  option: option,
                  selected: current == option,
                  onTap: () => setAppearance(ref, option),
                ),
              ),
            ],
          ],
        ),
        const DsLabel('Automatic'),
        DsGroup(children: [
          DsRow(title: 'Match my phone', selected: current == AppAppearance.system, onTap: () => setAppearance(ref, AppAppearance.system)),
        ]),
        const DsFootnote('Your choice is kept on this device.'),
      ],
    );
  }
}

final class _Preview extends StatelessWidget {
  const _Preview({required this.option, required this.selected, required this.onTap});

  final AppAppearance option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final night = option == AppAppearance.dark;
    final label = night ? 'Dark' : 'Light';
    Widget block(double height) => Container(
          height: height,
          decoration: BoxDecoration(
            color: night ? const Color(0xFF1B2335) : Colors.white,
            borderRadius: BorderRadius.circular(9),
            boxShadow: night ? null : const [BoxShadow(color: Color(0x1F000000), blurRadius: 10, spreadRadius: -5, offset: Offset(0, 4))],
          ),
        );
    return Semantics(
      button: true,
      selected: selected,
      label: '$label theme',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.all(selected ? 7 : 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? AppColors.action : AppColors.border, width: selected ? 2 : 1),
          ),
          child: Column(
            children: [
              Container(
                height: 128,
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 0),
                decoration: BoxDecoration(
                  color: night ? const Color(0xFF0D1220) : const Color(0xFFF3F6FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [block(30), const SizedBox(height: 8), block(56)]),
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(child: Text(label, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 12.5))),
            ],
          ),
        ),
      ),
    );
  }
}
