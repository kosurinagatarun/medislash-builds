import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/payments/payment_service.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/features/account/presentation/profile_screen.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart' show displayPhone;

final walletTransactionsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getAllTransactions,
        query: {'user_id': '${user.id}', 'is_wallet_txn': '1'},
        auth: true,
      );
  return res.listData;
});

/// Fetches the balance and history again. Never calls auth bootstrap: that rebuilds
/// the session and disposes the open page.
void _refreshWallet(WidgetRef ref) {
  ref.invalidate(profileProvider);
  ref.invalidate(walletTransactionsProvider);
}

bool _isDebit(Map<String, dynamic> txn) => acText(txn['transaction_type']) == 'Debited';

String _txnTitle(Map<String, dynamic> txn) {
  final text = acText(txn['description']).isEmpty ? acText(txn['desc']) : acText(txn['description']);
  return text.isEmpty ? 'Transaction' : text;
}

String _txnAmount(Map<String, dynamic> txn) {
  final raw = txn['amount'] ?? txn['total_amount'] ?? 0;
  final value = double.tryParse('$raw');
  return '${_isDebit(txn) ? '-' : '+'} ${value == null ? '₹$raw' : formatRupees(value.abs())}';
}

/// Website `Wallet.jsx` as a full screen.
final class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

final class _WalletScreenState extends ConsumerState<WalletScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshWallet(ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) return const AcLoginRequired(title: 'Wallet', redirect: RoutePaths.wallet);

    final profile = ref.watch(profileProvider);
    final balance = walletBalanceOf(profile.valueOrNull, auth.user?.raw);
    final txns = ref.watch(walletTransactionsProvider);
    final phone = configValue(ref.watch(appConfigProvider).valueOrNull, 'phone');

    return AcScreen(
      title: 'Wallet',
      onRefresh: () async => _refreshWallet(ref),
      children: [
        const SizedBox(height: 6),
        DsGradientPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Balance', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w400)),
            Text(formatRupees(balance), style: const TextStyle(color: Colors.white, fontSize: 34, height: 1.25, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            FilledButton(
              onPressed: () => context.push(RoutePaths.walletAdd),
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF14598F), minimumSize: const Size(48, 38), padding: const EdgeInsets.symmetric(horizontal: 16), shape: const StadiumBorder()),
              child: const Text('Add money', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        Semantics(header: true, child: Text('History', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3))),
        const SizedBox(height: 4),
        ...txns.when(
          skipLoadingOnRefresh: true,
          loading: () => const [SizedBox(height: 200, child: LoadingView())],
          error: (e, _) => [SizedBox(height: 340, child: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(walletTransactionsProvider)))],
          data: (items) {
            if (items.isEmpty) return const [SizedBox(height: 6), DsChecklist(['No transactions yet'])];
            return [
              for (final (i, txn) in items.take(2).indexed)
                DsListRow(
                  leading: acListTile(_isDebit(txn) ? AcIcons.clock : AcIcons.wallet, i),
                  title: _txnTitle(txn),
                  subtitle: acShortDate(txn['created_at']),
                  trailing: Text(_txnAmount(txn), style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
              if (items.length > 2) ...[
                const DsLabel('Earlier'),
                DsGroup(children: [
                  for (final (i, txn) in items.skip(2).indexed)
                    acRow(
                      _isDebit(txn) ? AcIcons.clock : AcIcons.wallet,
                      i,
                      _txnTitle(txn),
                      subtitle: acShortDate(txn['created_at']),
                      trailing: Text(_txnAmount(txn), style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                    ),
                ]),
              ],
            ];
          },
        ),
        const DsLabel('Need help?'),
        DsGroup(children: [
          if (phone.isNotEmpty) acRow(AcIcons.phone, 0, 'Call MediSlash', subtitle: displayPhone(phone), onTap: () => launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}'))),
          acRow(AcIcons.help, 1, 'Questions and answers', subtitle: 'How visits and payments work', onTap: () => context.push(RoutePaths.faq)),
        ]),
      ],
    );
  }
}

/// Website `AddMoney.jsx`.
final class AddMoneyScreen extends ConsumerStatefulWidget {
  const AddMoneyScreen({super.key});

  @override
  ConsumerState<AddMoneyScreen> createState() => _AddMoneyScreenState();
}

final class _AddMoneyScreenState extends ConsumerState<AddMoneyScreen> {
  final _amount = TextEditingController(text: '500');
  final _focus = FocusNode();
  String? _gateway = 'cashfree';
  bool _adding = false;

  @override
  void dispose() {
    _amount.dispose();
    _focus.dispose();
    super.dispose();
  }

  double get _value => double.tryParse(_amount.text.trim()) ?? 0;

  double _figureWidth(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: _amount.text.isEmpty ? '0' : _amount.text, style: Theme.of(context).textTheme.bodyLarge?.merge(style) ?? style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width + 6;
    painter.dispose();
    return width;
  }

  Future<void> _addMoney() async {
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final amount = _value;
    if (amount < 100) return acToast(context, 'Minimum top-up is ₹100');
    final gateway = _gateway ?? 'cashfree';
    _focus.unfocus();
    setState(() => _adding = true);
    try {
      final payload = {
        'amount': amount.toStringAsFixed(2),
        'user_id': '${user.id}',
        'desc': 'Wallet Recharge Transaction for userid - ${user.id}',
        'method': gateway,
        'payment_method': 'Online',
        'transaction_type': 'Credited',
        'description': 'Amount credited to user wallet',
        'name': user.displayName,
      };
      await ref.read(cashfreePaymentServiceProvider).pay(
            amountInr: amount,
            paymentType: 'Wallet',
            payload: payload,
          );
      if (!mounted) return;
      _refreshWallet(ref);
      acToast(context, 'Wallet topped up successfully');
      context.canPop() ? context.pop() : context.go(RoutePaths.wallet);
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) return const AcLoginRequired(title: 'Add money', redirect: RoutePaths.walletAdd);

    final balance = walletBalanceOf(ref.watch(profileProvider).valueOrNull, auth.user?.raw);
    final gateways = ref.watch(paymentGatewaysProvider);
    ref.listen(paymentGatewaysProvider, (prev, next) {
      next.whenData((items) {
        if (!mounted) return;
        final key = preferredPaymentGatewayKey(items);
        if (_gateway != key) setState(() => _gateway = key);
      });
    });
    final amount = _value;
    final figure = TextStyle(color: AppColors.textPrimary, fontSize: 56, fontWeight: FontWeight.w800, letterSpacing: -2);

    return AcScreen(
      title: 'Add money',
      bottom: DsButton(
        amount > 0 ? 'Add ${formatRupees(amount)}' : 'Add money',
        kind: DsButtonKind.success,
        loading: _adding,
        onPressed: _addMoney,
      ),
      children: [
        const SizedBox(height: 18),
        // The large figure is also where another amount is typed.
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ExcludeSemantics(child: Text('₹', style: figure)),
              SizedBox(
                // As wide as the typed figure, so ₹ stays beside it.
                width: _figureWidth(context, figure),
                child: Semantics(
                  label: 'Amount in rupees, minimum 100',
                  child: TextField(
                    controller: _amount,
                    focusNode: _focus,
                    enabled: !_adding,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    style: figure,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: figure.copyWith(color: AppColors.disabled),
                      filled: false,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 8, children: [
          for (final (preset, label) in const [(200, '₹200'), (500, '₹500'), (1000, '₹1,000')])
            DsChoice(label: label, selected: amount == preset, onTap: _adding ? null : () => setState(() => _amount.text = '$preset')),
        ]),
        const DsLabel('Pay with'),
        gateways.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(e.toString(), style: TextStyle(color: AppColors.error, fontSize: 12.5)),
          data: (items) {
            final shown = items.isEmpty ? [<String, dynamic>{'title': 'Cashfree'}] : items;
            final selected = _gateway ?? preferredPaymentGatewayKey(items);
            return DsGroup(children: [
              for (final (i, g) in shown.indexed)
                acRow(
                  AcIcons.card,
                  i,
                  acText(g['title']).isEmpty ? 'Cashfree' : acText(g['title']),
                  subtitle: 'UPI, cards, net banking',
                  onTap: _adding ? null : () => setState(() => _gateway = paymentGatewayKey(g)),
                  trailing: paymentGatewayKey(g) == selected ? AcIcon(AcIcons.check, size: 18, stroke: 2.8, color: AppColors.textMuted) : const SizedBox(width: 18),
                ),
            ]);
          },
        ),
        const DsLabel('After this'),
        DsSummary(
          [('Current balance', formatRupees(balance)), ('Adding', formatRupees(amount))],
          totalLabel: 'New balance',
          total: formatRupees(balance + amount),
        ),
        Semantics(
          link: true,
          child: InkWell(
            onTap: () => context.push(RoutePaths.paymentPolicy),
            child: const DsFootnote('Minimum ₹100. Wallet money follows the payment policy.'),
          ),
        ),
      ],
    );
  }
}
