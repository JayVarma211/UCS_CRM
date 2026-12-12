import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../main.dart';
import '../services/api_service.dart';
import '../services/backend_picker.dart';
import '../utils/responsive.dart';
import '../utils/sevak_meta.dart';
import '../widgets/library_application_card.dart';
import '../widgets/library_summary_card.dart';
import '../widgets/skeleton_loader.dart';
import 'library_application_sheet.dart';

/// Sevak Library memberships inside the admin app.
///
/// One overview card, one search row with a filter sheet, then the register.
/// The web panel fetches the latest 200 applications and filters them locally;
/// this screen keeps the same contract so counts and buckets agree on both.
class LibraryPage extends StatefulWidget {
  final VoidCallback? onLogout;

  /// Injection point for previews and tests. Production leaves this null and
  /// the page reads the live endpoints.
  final SevakLibraryLoader? loader;

  const LibraryPage({super.key, this.onLogout, this.loader});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class SevakLibrarySnapshot {
  final Map<String, dynamic> dashboard;
  final List<Map<String, dynamic>> rows;
  final int total;

  const SevakLibrarySnapshot({
    required this.dashboard,
    required this.rows,
    required this.total,
  });
}

typedef SevakLibraryLoader = Future<SevakLibrarySnapshot> Function();

class _LibraryPageState extends State<LibraryPage> {
  static const Duration _searchDebounce = Duration(milliseconds: 250);
  static const int _rowLimit = 200;

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _dashboard;
  int _total = 0;
  bool _loading = true;
  bool _authError = false;
  String? _error;

  String _query = '';
  String _status = 'all';
  bool _renewalOnly = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
        _authError = false;
      });
    }

    try {
      final snapshot = widget.loader != null
          ? await widget.loader!()
          : await _fetchSnapshot();

      if (!mounted) return;
      setState(() {
        _dashboard = snapshot.dashboard;
        _rows = snapshot.rows;
        _total = snapshot.total;
        _loading = false;
        _error = null;
        _authError = false;
      });
    } catch (error) {
      if (!mounted) return;
      final message = sevakErrorMessage(error);
      final authError = isSevakAuthError(error);

      // Keep a usable list on screen when a pull-to-refresh fails; only the
      // first load has no content to fall back to.
      if (_rows.isNotEmpty) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not refresh: $message'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFba1a1a),
            action: authError && widget.onLogout != null
                ? SnackBarAction(
                    label: 'Sign in',
                    textColor: Colors.white,
                    onPressed: widget.onLogout!,
                  )
                : null,
          ),
        );
        return;
      }

      setState(() {
        _loading = false;
        _error = message;
        _authError = authError;
      });
    }
  }

  Future<SevakLibrarySnapshot> _fetchSnapshot() async {
    final results = await Future.wait<dynamic>([
      ApiService.getSevakDashboard().catchError(
        (Object _) => <String, dynamic>{},
      ),
      ApiService.getSevakApplications(limit: _rowLimit),
    ]).timeout(const Duration(seconds: 60));

    final dashboard = results[0] as Map<String, dynamic>;
    final envelope = results[1] as Map<String, dynamic>;
    final rawRows = envelope['data'];
    final rows = rawRows is List
        ? rawRows
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList()
        : <Map<String, dynamic>>[];

    return SevakLibrarySnapshot(
      dashboard: dashboard,
      rows: rows,
      total: (envelope['count'] as num?)?.toInt() ?? rows.length,
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDebounce, () {
      if (!mounted) return;
      setState(() => _query = value);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  void _applyStatus(String status) {
    setState(() {
      _renewalOnly = false;
      _status = _status == status ? 'all' : status;
    });
  }

  void _toggleRenewals() {
    setState(() {
      _status = 'all';
      _renewalOnly = !_renewalOnly;
    });
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _status = 'all';
      _renewalOnly = false;
    });
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_LibraryFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) => _FilterSheet(
          status: _status,
          renewalOnly: _renewalOnly,
          total: _totalCount,
          counts: {
            for (final status in sevakStatusOrder) status: _countFor(status),
          },
          renewalsDue: _renewalCount,
          scrollController: scrollController,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _status = result.status;
      _renewalOnly = result.renewalOnly;
    });
  }

  int _countFor(String status) {
    final byStatus = _dashboard?['byStatus'];
    if (byStatus is Map && byStatus[status] is num) {
      return (byStatus[status] as num).toInt();
    }
    return _rows.where((row) => row['status'] == status).length;
  }

  int get _totalCount {
    final total = _dashboard?['total'];
    return total is num ? total.toInt() : _rows.length;
  }

  int get _renewalCount => _rows.where((row) => isSevakRenewalDue(row)).length;

  bool get _hasActiveFilters => _status != 'all' || _renewalOnly;

  bool get _hasAnyFilter => _hasActiveFilters || _query.trim().isNotEmpty;

  List<Map<String, dynamic>> get _filtered {
    final query = _query.trim().toLowerCase();
    return _rows.where((row) {
      if (_renewalOnly && !isSevakRenewalDue(row)) return false;
      if (_status != 'all' && row['status'] != _status) return false;
      if (query.isEmpty) return true;
      final haystack = [
        row['full_name'],
        row['email'],
        row['mobile'],
        row['ref'],
        row['membership_id'],
      ].whereType<Object>().join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  Future<void> _openApplication(Map<String, dynamic> row) async {
    FocusScope.of(context).unfocus();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LibraryApplicationSheet(
        application: row,
        onChanged: () => _load(silent: true),
        onSessionExpired: widget.onLogout,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(scheme, textTheme),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? _buildSkeleton(colors)
                  : _error != null
                  ? _buildError(scheme, textTheme)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LibrarySummaryCard(
                          total: _totalCount,
                          pending: _countFor('SUBMITTED'),
                          awaiting: _countFor('PAYMENT_SUBMITTED'),
                          verified: _countFor('VERIFIED'),
                          approved: _countFor('APPROVED'),
                          rejected: _countFor('REJECTED'),
                          renewalsDue: _renewalCount,
                          selectedStatus: _status,
                          renewalsOnly: _renewalOnly,
                          onSelectStatus: _applyStatus,
                          onToggleRenewals: _toggleRenewals,
                        ),
                        const SizedBox(height: 12),
                        _buildSearchRow(scheme, textTheme, colors),
                        if (_hasActiveFilters) ...[
                          const SizedBox(height: 8),
                          _buildActiveFilters(scheme, textTheme),
                        ],
                        const SizedBox(height: 12),
                        _buildSectionHeader(scheme, textTheme),
                        const SizedBox(height: 6),
                        Expanded(child: _buildList(scheme, textTheme)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ColorScheme scheme, TextTheme textTheme) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Responsive.pad(context, 16),
        Responsive.pad(context, 12),
        Responsive.pad(context, 8),
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Library',
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Sevak Library memberships',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _loading ? null : () => _load(),
            tooltip: 'Refresh library',
            icon: _loading
                ? SizedBox(
                    width: Responsive.sp(context, 18),
                    height: Responsive.sp(context, 18),
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchRow(
    ColorScheme scheme,
    TextTheme textTheme,
    AppColors colors,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search applications',
                hintStyle: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                ),
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: Responsive.sp(context, 18),
                  color: scheme.onSurfaceVariant,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: 38,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(
                          LucideIcons.x,
                          size: Responsive.sp(context, 16),
                          color: scheme.onSurfaceVariant,
                        ),
                        onPressed: _clearSearch,
                        tooltip: 'Clear search',
                      ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: 38,
                ),
                filled: true,
                fillColor: colors.surfaceContainerLowest,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: Responsive.pad(context, 10),
                  vertical: Responsive.pad(context, 12),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: scheme.secondary, width: 1.4),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildFilterButton(scheme, colors),
        ],
      ),
    );
  }

  Widget _buildFilterButton(ColorScheme scheme, AppColors colors) {
    final active = _hasActiveFilters;
    return Semantics(
      button: true,
      label: active ? 'Change application filters' : 'Filter applications',
      child: Material(
        color: active
            ? scheme.secondary.withValues(alpha: 0.08)
            : colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: _openFilters,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: Responsive.pad(context, 44),
            height: Responsive.pad(context, 44),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active
                    ? scheme.secondary.withValues(alpha: 0.4)
                    : colors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  LucideIcons.slidersHorizontal,
                  size: Responsive.sp(context, 18),
                  color: active ? scheme.secondary : scheme.onSurfaceVariant,
                ),
                if (active)
                  Positioned(
                    right: Responsive.pad(context, 10),
                    top: Responsive.pad(context, 10),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheme.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFilters(ColorScheme scheme, TextTheme textTheme) {
    final chips = <Widget>[];
    if (_status != 'all') {
      chips.add(
        _activeChip(
          label: sevakStatusLabel(_status),
          color: sevakStatusMeta(_status).color,
          onClear: () => setState(() => _status = 'all'),
          scheme: scheme,
          textTheme: textTheme,
        ),
      );
    }
    if (_renewalOnly) {
      chips.add(
        _activeChip(
          label: 'Renewals due',
          color: const Color(0xFFb45309),
          onClear: () => setState(() => _renewalOnly = false),
          scheme: scheme,
          textTheme: textTheme,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: chips,
            ),
          ),
          TextButton(
            onPressed: _clearFilters,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.pad(context, 6),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Clear all',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeChip({
    required String label,
    required Color color,
    required VoidCallback onClear,
    required ColorScheme scheme,
    required TextTheme textTheme,
  }) {
    return Semantics(
      button: true,
      label: 'Remove $label filter',
      child: GestureDetector(
        onTap: onClear,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pad(context, 9),
            vertical: Responsive.pad(context, 5),
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(LucideIcons.x, size: 12, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(ColorScheme scheme, TextTheme textTheme) {
    final filtered = _filtered.length;
    final showingLatest = _total > _rows.length;
    final meta = _hasAnyFilter
        ? '$filtered of ${formatSevakCount(_total)}'
        : formatSevakCount(_total);
    final latest = showingLatest
        ? ' · latest ${formatSevakCount(_rows.length)}'
        : '';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              'Applications',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '$meta$latest',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(ColorScheme scheme, TextTheme textTheme) {
    final rows = _filtered;
    if (rows.isEmpty) {
      return RefreshIndicator(
        color: scheme.secondary,
        onRefresh: () => _load(silent: true),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(Responsive.pad(context, 24)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hasAnyFilter
                            ? LucideIcons.searchX
                            : LucideIcons.bookOpen,
                        size: Responsive.sp(context, 36),
                        color: scheme.outline,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _hasAnyFilter
                            ? 'No applications match these filters'
                            : 'No applications yet',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (_hasAnyFilter) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _clearFilters,
                          child: const Text('Clear filters'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: scheme.secondary,
      onRefresh: () => _load(silent: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          Responsive.pad(context, 16),
          Responsive.pad(context, 2),
          Responsive.pad(context, 16),
          Responsive.pad(context, 24),
        ),
        itemCount: rows.length,
        separatorBuilder: (_, _) =>
            SizedBox(height: Responsive.pad(context, 10)),
        itemBuilder: (context, index) {
          final row = rows[index];
          return LibraryApplicationCard(
            row: row,
            onTap: () => _openApplication(row),
          );
        },
      ),
    );
  }

  Widget _buildError(ColorScheme scheme, TextTheme textTheme) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(Responsive.pad(context, 24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _authError ? LucideIcons.logIn : LucideIcons.cloudOff,
              size: Responsive.sp(context, 36),
              color: scheme.outline,
            ),
            const SizedBox(height: 10),
            Text(
              _authError ? 'Session expired' : 'Could not load the library',
              textAlign: TextAlign.center,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _authError
                  ? 'Sign in again to continue managing memberships.'
                  : (_error ?? 'Check your connection and try again.'),
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            if (_authError)
              FilledButton(
                onPressed: widget.onLogout,
                child: const Text('Sign in again'),
              )
            else ...[
              OutlinedButton(
                onPressed: () => _load(),
                child: const Text('Retry'),
              ),
              const SizedBox(height: 8),
              BackendPicker(onChanged: () => _load()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSkeleton(AppColors colors) {
    return SkeletonLoader(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
        children: [
          SkeletonBlock(
            height: Responsive.pad(context, 96),
            borderRadius: 12,
            color: colors.surfaceContainerHigh,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SkeletonBlock(
                  height: Responsive.pad(context, 44),
                  borderRadius: 10,
                  color: colors.surfaceContainerHigh,
                ),
              ),
              const SizedBox(width: 8),
              SkeletonBlock(
                width: Responsive.pad(context, 44),
                height: Responsive.pad(context, 44),
                borderRadius: 10,
                color: colors.surfaceContainerHigh,
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < 5; i++) ...[
            SkeletonBlock(
              height: Responsive.pad(context, 92),
              borderRadius: 12,
              color: colors.surfaceContainerHigh,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _LibraryFilter {
  final String status;
  final bool renewalOnly;

  const _LibraryFilter({required this.status, required this.renewalOnly});
}

class _FilterSheet extends StatelessWidget {
  final String status;
  final bool renewalOnly;
  final int total;
  final Map<String, int> counts;
  final int renewalsDue;
  final ScrollController scrollController;

  const _FilterSheet({
    required this.status,
    required this.renewalOnly,
    required this.total,
    required this.counts,
    required this.renewalsDue,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final active = status != 'all' || renewalOnly;

    void choose(String nextStatus, bool nextRenewal) {
      Navigator.pop(
        context,
        _LibraryFilter(status: nextStatus, renewalOnly: nextRenewal),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            Responsive.pad(context, 16),
            Responsive.pad(context, 8),
            Responsive.pad(context, 16),
            Responsive.pad(context, 12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter applications',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close',
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _option(
                context: context,
                label: 'All applications',
                count: total,
                color: scheme.secondary,
                selected: status == 'all' && !renewalOnly,
                onTap: () => choose('all', false),
                scheme: scheme,
                textTheme: textTheme,
              ),
              for (final statusKey in sevakStatusOrder)
                _option(
                  context: context,
                  label: sevakStatusLabel(statusKey),
                  count: counts[statusKey] ?? 0,
                  color: sevakStatusMeta(statusKey).color,
                  selected: status == statusKey && !renewalOnly,
                  onTap: () => choose(statusKey, false),
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              _option(
                context: context,
                label: 'Renewals due',
                subtitle: 'Approved memberships ending within 30 days',
                count: renewalsDue,
                color: const Color(0xFFb45309),
                selected: renewalOnly,
                onTap: () => choose('all', true),
                scheme: scheme,
                textTheme: textTheme,
              ),
              if (active) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => choose('all', false),
                    child: const Text('Clear filter'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _option({
    required BuildContext context,
    required String label,
    String? subtitle,
    required int count,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
    required ColorScheme scheme,
    required TextTheme textTheme,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pad(context, 8),
            vertical: Responsive.pad(context, 10),
          ),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                formatSevakCount(count),
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected ? LucideIcons.check : LucideIcons.chevronRight,
                size: 16,
                color: selected ? color : scheme.outline.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
