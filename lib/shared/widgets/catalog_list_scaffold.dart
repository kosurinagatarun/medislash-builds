import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/utils/city_picker.dart';
import 'package:medislashapk/shared/utils/entity_filter.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/entity_widgets.dart';
import 'package:medislashapk/shared/widgets/ui_primitives.dart';

typedef CatalogItemBuilder = Widget Function(BuildContext context, Map<String, dynamic> item);
typedef CatalogItemFilter = bool Function(Map<String, dynamic> item, String filterKey);

enum CatalogLayout { list, grid }

final class CatalogFilterOption {
  const CatalogFilterOption({required this.label, required this.key});
  final String label;
  final String key;
}

/// Shared native catalog: sticky search, pull-refresh, empty/error/loading states.
final class CatalogListScaffold extends ConsumerStatefulWidget {
  const CatalogListScaffold({
    super.key,
    required this.title,
    required this.asyncItems,
    required this.onRefresh,
    required this.itemBuilder,
    this.searchHint = 'Search in list',
    this.filterKeys = const ['title', 'name', 'f_name', 'clinic_name', 'question', 'doctor_name', 'status', 'address'],
    this.emptyTitle = 'Nothing here yet',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyActionLabel,
    this.emptyAction,
    this.embedded = false,
    this.showBack = true,
    this.showGlobalSearch = true,
    this.showCityChip = false,
    this.onCityChanged,
    this.actions,
    this.floatingActionButton,
    this.loginRequiredBody,
    this.header,
    this.noResultsTitle = 'No matches',
    this.noResultsSubtitle = 'Try a different search term.',
    this.filterOptions = const [],
    this.itemFilter,
    this.layout = CatalogLayout.list,
    this.gridCrossAxisCount = 2,
    this.gridChildAspectRatio = 0.72,
  });

  final String title;
  final AsyncValue<List<Map<String, dynamic>>> asyncItems;
  final Future<void> Function() onRefresh;
  final CatalogItemBuilder itemBuilder;
  final String searchHint;
  final List<String> filterKeys;
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;
  final String? emptyActionLabel;
  final VoidCallback? emptyAction;
  final bool embedded;
  final bool showBack;
  final bool showGlobalSearch;
  final bool showCityChip;
  final VoidCallback? onCityChanged;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget? loginRequiredBody;
  final Widget? header;
  final String noResultsTitle;
  final String noResultsSubtitle;
  final List<CatalogFilterOption> filterOptions;
  final CatalogItemFilter? itemFilter;
  final CatalogLayout layout;
  final int gridCrossAxisCount;
  final double gridChildAspectRatio;

  @override
  ConsumerState<CatalogListScaffold> createState() => _CatalogListScaffoldState();
}

final class _CatalogListScaffoldState extends ConsumerState<CatalogListScaffold> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedFilterKey = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Widget> get _appBarActions {
    final items = <Widget>[...?widget.actions];
    if (widget.showGlobalSearch) {
      items.add(
        IconButton(
          icon: const Icon(Icons.travel_explore_outlined),
          tooltip: 'Global search',
          onPressed: () => context.push(RoutePaths.search),
        ),
      );
    }
    return items;
  }

  Widget _embeddedTabHeader() {
    final city = ref.watch(selectedCityProvider);
    return ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.sm, AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => showCityPickerSheet(context, ref, onChanged: widget.onCityChanged),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, color: AppColors.primary, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              city.name,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Icon(Icons.expand_more_rounded, color: AppColors.textMuted, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...?widget.actions?.map((a) {
                if (a is IconButton) {
                  return IconButton(
                    icon: Icon((a.icon as Icon?)?.icon ?? Icons.more_horiz, color: AppColors.textPrimary),
                    onPressed: a.onPressed,
                    tooltip: a.tooltip,
                  );
                }
                return a;
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.md, widget.embedded && widget.showCityChip ? 0 : 8, AppSpacing.md, 4),
      child: Material(
        elevation: widget.embedded ? 2 : 0,
        shadowColor: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        color: AppColors.surface,
        child: SearchField(
          hint: widget.searchHint,
          readOnly: false,
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
        ),
      ),
    );
  }

  Widget _filterChipsRow() {
    if (widget.filterOptions.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 4, AppSpacing.md, 8),
      child: Row(
        children: [
          AppChipFilter(
            label: 'All',
            selected: _selectedFilterKey == 'all',
            onTap: () => setState(() => _selectedFilterKey = 'all'),
          ),
          for (final opt in widget.filterOptions)
            AppChipFilter(
              label: opt.label,
              selected: _selectedFilterKey == opt.key,
              onTap: () => setState(() => _selectedFilterKey = opt.key),
            ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> items) {
    var result = filterEntities(items, _query, keys: widget.filterKeys);
    if (_selectedFilterKey != 'all' && widget.itemFilter != null) {
      result = result.where((item) => widget.itemFilter!(item, _selectedFilterKey)).toList();
    }
    return result;
  }

  Widget _scrollableChild(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items) {
    final filtered = _applyFilters(items);
    if (items.isEmpty) {
      return _scrollableChild(
        EmptyStateView(
          title: widget.emptyTitle,
          subtitle: widget.emptySubtitle,
          icon: widget.emptyIcon,
          actionLabel: widget.emptyActionLabel,
          onAction: widget.emptyAction,
        ),
      );
    }
    if (filtered.isEmpty) {
      return _scrollableChild(
        EmptyStateView(
          title: widget.noResultsTitle,
          subtitle: widget.noResultsSubtitle,
          icon: Icons.search_off_outlined,
        ),
      );
    }
    final listKey = ValueKey('$_query|$_selectedFilterKey|${filtered.length}|${widget.layout.name}');
    if (widget.layout == CatalogLayout.grid) {
      return AnimatedSwitcher(
        duration: AppMotion.fast,
        child: GridView.builder(
          key: listKey,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 4, AppSpacing.md, AppSpacing.lg),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: widget.gridCrossAxisCount,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: widget.gridChildAspectRatio,
          ),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final child = widget.itemBuilder(context, filtered[index]);
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 220 + (index % 6) * 40),
              curve: AppMotion.curve,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - value)),
                  child: child,
                ),
              ),
              child: child,
            );
          },
        ),
      );
    }

    return AnimatedSwitcher(
      duration: AppMotion.fast,
      child: ListView(
        key: listKey,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        children: [
          for (final item in filtered) widget.itemBuilder(context, item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loginRequiredBody != null) {
      return MedislashScaffold(
        title: widget.title,
        showBack: widget.showBack,
        embedded: widget.embedded,
        actions: _appBarActions,
        body: widget.loginRequiredBody!,
      );
    }

    if (widget.embedded && widget.showCityChip) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _embeddedTabHeader(),
            Transform.translate(
              offset: const Offset(0, -12),
              child: _searchBar(),
            ),
            if (widget.header != null) widget.header!,
            _filterChipsRow(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.accentGreen,
                onRefresh: widget.onRefresh,
                child: widget.asyncItems.when(
                  loading: () => ListShimmerLoader(grid: widget.layout == CatalogLayout.grid),
                  error: (e, _) => _scrollableChild(
                    ErrorStateView(message: e.toString(), onRetry: widget.onRefresh),
                  ),
                  data: _buildList,
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: widget.floatingActionButton,
      );
    }

    return MedislashScaffold(
      title: widget.title,
      showBack: widget.showBack,
      embedded: widget.embedded,
      actions: _appBarActions.isEmpty ? null : _appBarActions,
      floatingActionButton: widget.floatingActionButton,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.header != null) widget.header!,
          _searchBar(),
          _filterChipsRow(),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.accentGreen,
              onRefresh: widget.onRefresh,
              child: widget.asyncItems.when(
                loading: () => ListShimmerLoader(grid: widget.layout == CatalogLayout.grid),
                error: (e, _) => _scrollableChild(
                  ErrorStateView(message: e.toString(), onRetry: widget.onRefresh),
                ),
                data: _buildList,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
