import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../main.dart';
import '../services/api_service.dart';
import '../utils/responsive.dart';
import '../utils/sevak_meta.dart';

const _pgGreen = Color(0xFF1D7A4F);
const _pgMonthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _formatMonth(dynamic value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.length < 7) return '—';
  final y = int.tryParse(raw.substring(0, 4));
  final m = int.tryParse(raw.substring(5, 7));
  if (y == null || m == null || m < 1 || m > 12) return '—';
  return '${_pgMonthNames[m - 1]} $y';
}

String _currentMonthOf(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

num _money(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}

String _shortDate(dynamic value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return '—';
  return formatSevakDate(text);
}

class PgRentersView extends StatefulWidget {
  const PgRentersView({super.key});

  @override
  State<PgRentersView> createState() => _PgRentersViewState();
}

/// Standalone PG tab for the admin shell's bottom navigation.
class PgRentersPage extends StatelessWidget {
  const PgRentersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: const PgRentersView(),
        ),
      ),
    );
  }
}

class _PgRentersViewState extends State<PgRentersView> {
  static const _debounceDuration = Duration(milliseconds: 250);

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>>? _rows;
  String? _error;
  bool _loading = true;
  String _status = 'active';
  String _query = '';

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
      });
    }
    try {
      final rows = await ApiService.listSevakPgRenters();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _rows ??= [];
        _loading = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_debounceDuration, () {
      if (!mounted) return;
      setState(() => _query = value);
    });
  }

  List<Map<String, dynamic>> get _all => _rows ?? const [];

  List<Map<String, dynamic>> get _filtered {
    final needle = _query.trim().toLowerCase();
    return _all.where((row) {
      if (_status != 'all' && row['status']?.toString() != _status) {
        return false;
      }
      if (needle.isEmpty) return true;
      return [row['name'], row['phone'], row['room']]
          .whereType<Object>()
          .any((value) => value.toString().toLowerCase().contains(needle));
    }).toList();
  }

  int _count(String status) =>
      _all.where((row) => row['status']?.toString() == status).length;

  num get _depositHeld => _all
      .where((row) => row['status']?.toString() == 'active')
      .fold(0, (sum, row) => sum + _money(row['deposit_held']));

  num get _rentThisMonth =>
      _all.fold(0, (sum, row) => sum + _money(row['rent_this_month']));

  int get _rentPending => _all
      .where(
        (row) =>
            row['status']?.toString() == 'active' &&
            row['rent_paid_this_month'] != true,
      )
      .length;

  Future<void> _openAdd() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _RenterFormDialog(),
    );
    if (saved == true && mounted) {
      _snack('Renter added');
      await _load(silent: true);
    }
  }

  Future<void> _openDetail(Map<String, dynamic> row) async {
    final id = row['id']?.toString() ?? '';
    if (id.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RenterDetailSheet(
        renterId: id,
        onChanged: () => _load(silent: true),
      ),
    );
    if (mounted) await _load(silent: true);
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFba1a1a) : _pgGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PG Renters',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      'Deposit once on joining · rent every month · refund on leaving',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _openAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.secondary,
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.pad(context, 12),
                    vertical: Responsive.pad(context, 10),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                icon: Icon(LucideIcons.plus, size: Responsive.sp(context, 15)),
                label: const Text('Add renter'),
              ),
            ],
          ),
        ),
        SizedBox(height: Responsive.pad(context, 10)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
          child: _stats(context),
        ),
        SizedBox(height: Responsive.pad(context, 10)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            style: textTheme.bodyMedium,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search by name, phone or room...',
              prefixIcon: Icon(
                LucideIcons.search,
                size: Responsive.sp(context, 18),
                color: scheme.onSurfaceVariant,
              ),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: Icon(
                        LucideIcons.x,
                        size: Responsive.sp(context, 16),
                      ),
                    ),
              filled: true,
              fillColor: Theme.of(context).extension<AppColors>()!.surfaceContainerLowest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(height: Responsive.pad(context, 8)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _filterChip('active', 'Active', _count('active')),
              _filterChip('left', 'Left', _count('left')),
              _filterChip('all', 'All', _all.length),
            ],
          ),
        ),
        SizedBox(height: Responsive.pad(context, 10)),
        if (_error != null)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFfdecea),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Could not load PG renters: $_error',
                      style: textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFb91c1c),
                      ),
                    ),
                  ),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
          ),
        Expanded(
          child: _loading && _rows == null
              ? const Center(child: CircularProgressIndicator())
              : _filtered.isEmpty
              ? _empty(context)
              : RefreshIndicator(
                  onRefresh: () => _load(silent: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      Responsive.pad(context, 16),
                      4,
                      Responsive.pad(context, 16),
                      Responsive.pad(context, 24),
                    ),
                    itemCount: _filtered.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(height: Responsive.pad(context, 8)),
                    itemBuilder: (context, index) =>
                        _renterTile(context, _filtered[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _stats(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final items = [
      ('Active renters', '${_count('active')}', const Color(0xFF0f766e)),
      ('Deposit held', formatSevakInr(_depositHeld), const Color(0xFF1d4ed8)),
      (
        'Rent this month',
        formatSevakInr(_rentThisMonth),
        const Color(0xFF15803d)
      ),
      ('Rent pending', '$_rentPending', const Color(0xFFb45309)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final half = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              Container(
                width: half,
                padding: EdgeInsets.all(Responsive.pad(context, 10)),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: item.$3,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _filterChip(String key, String label, int count) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final active = _status == key;
    return GestureDetector(
      onTap: () => setState(() => _status = key),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.pad(context, 10),
          vertical: Responsive.pad(context, 5),
        ),
        decoration: BoxDecoration(
          color: active
              ? scheme.secondary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? scheme.secondary.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Text(
          '$label $count',
          style: textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: active ? scheme.secondary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _renterTile(BuildContext context, Map<String, dynamic> row) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final active = row['status']?.toString() == 'active';
    final name = row['name']?.toString().trim() ?? 'Unnamed renter';
    final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    final room = row['room']?.toString().trim() ?? '';
    final phone = row['phone']?.toString().trim() ?? '';
    final sub = [
      if (room.isNotEmpty) 'Room $room',
      if (phone.isNotEmpty) phone,
    ].join(' · ');
    final paid = row['rent_paid_this_month'] == true;
    final color = active ? const Color(0xFF15803d) : const Color(0xFFb91c1c);
    final soft = active ? const Color(0xFFdcfce7) : const Color(0xFFfee2e2);

    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(row),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pad(context, 12),
            vertical: Responsive.pad(context, 11),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: Responsive.pad(context, 40),
                height: Responsive.pad(context, 40),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: soft,
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Text(
                  initial,
                  style: textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: Responsive.pad(context, 10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: soft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            active ? 'Active' : 'Left',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: color,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatSevakInr(row['monthly_rent'])}/mo · '
                            '${formatSevakInr(row['deposit_held'])} deposit',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (active) ...[
                          const SizedBox(width: 6),
                          Text(
                            paid ? 'Paid' : 'Pending',
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: paid
                                  ? const Color(0xFF15803d)
                                  : const Color(0xFFb45309),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: Responsive.pad(context, 6)),
              Icon(
                LucideIcons.chevronRight,
                size: Responsive.sp(context, 16),
                color: scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.inbox, size: 34, color: scheme.outline),
            const SizedBox(height: 10),
            Text(
              _query.isNotEmpty
                  ? 'No renters match your search'
                  : _status == 'left'
                  ? 'No renters have left yet'
                  : 'No PG renters yet',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (_status != 'left') ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _openAdd,
                child: const Text('Add the first renter'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail sheet
// ---------------------------------------------------------------------------

class _RenterDetailSheet extends StatefulWidget {
  final String renterId;
  final Future<void> Function()? onChanged;

  const _RenterDetailSheet({required this.renterId, this.onChanged});

  @override
  State<_RenterDetailSheet> createState() => _RenterDetailSheetState();
}

class _RenterDetailSheetState extends State<_RenterDetailSheet> {
  Map<String, dynamic>? _detail;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await ApiService.getSevakPgRenter(widget.renterId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  Future<void> _afterAction() async {
    await _load();
    await widget.onChanged?.call();
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFba1a1a) : _pgGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final detail = _detail;
    final active = detail?['status']?.toString() == 'active';
    final payments = ((detail?['payments'] as List?) ?? const [])
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail?['name']?.toString() ?? 'Renter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (detail != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              if ((detail['room']?.toString() ?? '').isNotEmpty)
                                'Room ${detail['room']}',
                              detail['phone']?.toString() ?? 'No phone',
                            ].join(' · '),
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (detail != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFFdcfce7)
                            : const Color(0xFFfee2e2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        active ? 'Active' : 'Left',
                        style: textTheme.labelSmall?.copyWith(
                          color: active
                              ? const Color(0xFF15803d)
                              : const Color(0xFFb91c1c),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
            ),
            if (_loading)
              const LinearProgressIndicator(minHeight: 2)
            else
              const SizedBox(height: 2),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : detail == null
                  ? const SizedBox.shrink()
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        Row(
                          children: [
                            _totalBox(
                              context,
                              'Deposit held',
                              formatSevakInr(detail['deposit_held']),
                            ),
                            const SizedBox(width: 8),
                            _totalBox(
                              context,
                              'Rent collected',
                              formatSevakInr(detail['rent_collected']),
                            ),
                            const SizedBox(width: 8),
                            _totalBox(
                              context,
                              'Months paid',
                              '${detail['rent_months_paid'] ?? 0}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _infoCard(context, [
                          ('Joined', _shortDate(detail['join_date'])),
                          ('Monthly rent', formatSevakInr(detail['monthly_rent'])),
                          ('Deposit taken', formatSevakInr(detail['deposit_collected'])),
                          ('Deposit refunded', formatSevakInr(detail['deposit_refunded_total'])),
                          (
                            'This month',
                            detail['rent_paid_this_month'] == true
                                ? 'Paid ${_shortDate(detail['rent_paid_on_this_month'])}'
                                : active
                                ? 'Pending'
                                : '—',
                          ),
                          (
                            detail['status']?.toString() == 'left'
                                ? 'Left on'
                                : 'Status',
                            detail['status']?.toString() == 'left'
                                ? _shortDate(detail['left_on'])
                                : 'Staying',
                          ),
                          if ((detail['notes']?.toString() ?? '').isNotEmpty)
                            ('Notes', detail['notes'].toString()),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.wallet,
                              size: 15,
                              color: scheme.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Payment ledger',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${payments.length} ${payments.length == 1 ? 'entry' : 'entries'}',
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (payments.isEmpty)
                          Text(
                            'No payments recorded yet.',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          )
                        else
                          for (final entry in payments)
                            _ledgerRow(context, entry),
                      ],
                    ),
            ),
            if (detail != null)
              Container(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  border: Border(
                    top: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: SafeArea(
                  top: false,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (active)
                        _actionButton(
                          context,
                          'Collect rent',
                          LucideIcons.indianRupee,
                          () => _collect(detail),
                          primary: true,
                        ),
                      if (active)
                        _actionButton(
                          context,
                          'Checkout',
                          LucideIcons.logOut,
                          () => _checkout(detail),
                        ),
                      _actionButton(
                        context,
                        'Edit',
                        LucideIcons.pencil,
                        () => _edit(detail),
                      ),
                      _actionButton(
                        context,
                        'Delete',
                        LucideIcons.trash2,
                        () => _delete(detail),
                        danger: true,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _totalBox(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(BuildContext context, List<(String, String)> rows) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      row.$1,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.$2,
                      textAlign: TextAlign.right,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _ledgerRow(BuildContext context, Map<String, dynamic> p) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final incoming = p['direction']?.toString() == 'in';
    final kind = p['kind']?.toString();
    final label = kind == 'deposit'
        ? 'Deposit'
        : kind == 'rent'
        ? 'Rent'
        : 'Deposit refund';
    final color = incoming
        ? const Color(0xFF15803d)
        : const Color(0xFFb91c1c);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).extension<AppColors>()!.surfaceContainerLow,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(
            incoming ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${_shortDate(p['paid_on'])}'
                  '${kind == 'rent' ? ' · ${_formatMonth(p['period_month'])}' : ''}',
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${incoming ? '+' : '−'}${formatSevakInr(p['amount'])}',
            style: textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool primary = false,
    bool danger = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (primary) {
      return FilledButton.icon(
        onPressed: onTap,
        style: FilledButton.styleFrom(backgroundColor: scheme.secondary),
        icon: Icon(icon, size: 15),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? scheme.error : scheme.onSurface,
        side: BorderSide(
          color: danger
              ? scheme.error.withValues(alpha: 0.45)
              : scheme.outlineVariant,
        ),
      ),
      icon: Icon(icon, size: 15),
      label: Text(label),
    );
  }

  Future<void> _edit(Map<String, dynamic> detail) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RenterFormDialog(renter: detail),
    );
    if (saved == true) {
      _snack('Renter details saved');
      await _afterAction();
    }
  }

  Future<void> _collect(Map<String, dynamic> detail) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CollectRentDialog(renter: detail),
    );
    if (saved == true) {
      _snack('Rent collected');
      await _afterAction();
    }
  }

  Future<void> _checkout(Map<String, dynamic> detail) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CheckoutDialog(renter: detail),
    );
    if (saved == true) {
      _snack('Renter checked out');
      await _afterAction();
    }
  }

  Future<void> _delete(Map<String, dynamic> detail) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteRenterDialog(renter: detail),
    );
    if (deleted == true && mounted) {
      Navigator.pop(context);
    }
  }
}

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------

class _RenterFormDialog extends StatefulWidget {
  final Map<String, dynamic>? renter;

  const _RenterFormDialog({this.renter});

  @override
  State<_RenterFormDialog> createState() => _RenterFormDialogState();
}

class _RenterFormDialogState extends State<_RenterFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _room;
  late final TextEditingController _rent;
  late final TextEditingController _deposit;
  late final TextEditingController _notes;
  late DateTime _joinDate;
  bool _collectNow = true;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.renter != null;

  @override
  void initState() {
    super.initState();
    final r = widget.renter;
    _name = TextEditingController(text: r?['name']?.toString() ?? '');
    _phone = TextEditingController(text: r?['phone']?.toString() ?? '');
    _room = TextEditingController(text: r?['room']?.toString() ?? '');
    _rent = TextEditingController(
      text: r == null ? '' : _money(r['monthly_rent']).toString(),
    );
    _deposit = TextEditingController(
      text: r == null ? '' : _money(r['deposit_amount']).toString(),
    );
    _notes = TextEditingController(text: r?['notes']?.toString() ?? '');
    _joinDate =
        DateTime.tryParse(r?['join_date']?.toString().substring(0, 10) ?? '') ??
        DateTime.now();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _room.dispose();
    _rent.dispose();
    _deposit.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickJoinDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _joinDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _joinDate = picked);
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Renter name is required.');
      return;
    }
    final rent = num.tryParse(_rent.text.trim()) ?? -1;
    final deposit = num.tryParse(_deposit.text.trim()) ?? -1;
    if (rent < 0) {
      setState(() => _error = 'Monthly rent must be a non-negative number.');
      return;
    }
    if (deposit < 0) {
      setState(() => _error = 'Deposit must be a non-negative number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = <String, dynamic>{
        'name': name,
        'phone': _phone.text.trim(),
        'room': _room.text.trim(),
        'monthlyRent': rent,
        'deposit': deposit,
        'joinDate': toSevakIsoDate(_joinDate),
        'notes': _notes.text.trim(),
        if (!_editing) 'collectNow': _collectNow,
      };
      if (_editing) {
        await ApiService.updateSevakPgRenter(
          widget.renter!['id'].toString(),
          payload,
        );
      } else {
        await ApiService.createSevakPgRenter(payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(_editing ? 'Edit renter' : 'Add PG renter'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _editing
                    ? 'Rent changes apply to future collections. Existing payments are kept.'
                    : 'Deposit and the first month rent are collected once on joining.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              _field(_name, 'Renter name *', autofocus: true),
              const SizedBox(height: 10),
              _field(_phone, 'Phone', keyboard: TextInputType.phone),
              const SizedBox(height: 10),
              _field(_room, 'Room / bed'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      _rent,
                      'Monthly rent (₹)',
                      keyboard: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      _deposit,
                      'Deposit (₹)',
                      keyboard: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickJoinDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Joining date',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: Text(formatSevakDate(toSevakIsoDate(_joinDate))),
                ),
              ),
              const SizedBox(height: 10),
              _field(_notes, 'Notes', maxLines: 2),
              if (!_editing) ...[
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _collectNow,
                  onChanged: (value) =>
                      setState(() => _collectNow = value ?? false),
                  title: const Text('Collect deposit + first month rent now'),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_editing ? 'Save changes' : 'Add renter'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    int maxLines = 1,
    bool autofocus = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      maxLines: maxLines,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

class _CollectRentDialog extends StatefulWidget {
  final Map<String, dynamic> renter;

  const _CollectRentDialog({required this.renter});

  @override
  State<_CollectRentDialog> createState() => _CollectRentDialogState();
}

class _CollectRentDialogState extends State<_CollectRentDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _month;
  late DateTime _paidOn;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _paidOn = now;
    _amount = TextEditingController(
      text: _money(widget.renter['monthly_rent']).toString(),
    );
    _note = TextEditingController();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Rent month',
    );
    if (picked != null && mounted) {
      setState(() => _month = DateTime(picked.year, picked.month));
    }
  }

  Future<void> _pickPaidOn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidOn,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _paidOn = picked);
  }

  Future<void> _submit() async {
    final amount = num.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Rent amount must be greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.collectSevakPgRent(
        widget.renter['id'].toString(),
        {
          'periodMonth': _currentMonthOf(_month),
          'amount': amount,
          'paidOn': toSevakIsoDate(_paidOn),
          'note': _note.text.trim(),
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text('Collect rent — ${widget.renter['name'] ?? ''}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rent only. Deposit was collected once on joining.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickMonth,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Rent month',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: Text(_formatMonth(_currentMonthOf(_month))),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (₹)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickPaidOn,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Received on',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: Text(formatSevakDate(toSevakIsoDate(_paidOn))),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'UPI / cash reference',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Collect rent'),
        ),
      ],
    );
  }
}

class _CheckoutDialog extends StatefulWidget {
  final Map<String, dynamic> renter;

  const _CheckoutDialog({required this.renter});

  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  late final TextEditingController _refund;
  late final TextEditingController _note;
  late DateTime _leftOn;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _leftOn = DateTime.now();
    _refund = TextEditingController(
      text: _money(widget.renter['deposit_held']).toString(),
    );
    _note = TextEditingController();
  }

  @override
  void dispose() {
    _refund.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickLeftOn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _leftOn,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _leftOn = picked);
  }

  Future<void> _submit() async {
    final held = _money(widget.renter['deposit_held']);
    final refund = num.tryParse(_refund.text.trim()) ?? -1;
    if (refund < 0) {
      setState(() => _error = 'Deposit refund must be a non-negative number.');
      return;
    }
    if (refund > held + 0.005) {
      setState(
        () => _error =
            'Refund cannot be more than the deposit held (${formatSevakInr(held)}).',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.checkoutSevakPgRenter(
        widget.renter['id'].toString(),
        {
          'leftOn': toSevakIsoDate(_leftOn),
          'refundAmount': refund,
          'note': _note.text.trim(),
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text('Checkout — ${widget.renter['name'] ?? ''}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Closes the tenancy and refunds the security deposit.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickLeftOn,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Leaving date',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: Text(formatSevakDate(toSevakIsoDate(_leftOn))),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _refund,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Deposit refund (₹)',
                helperText:
                    'Deposit held ${formatSevakInr(widget.renter['deposit_held'])}',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Checkout & refund'),
        ),
      ],
    );
  }
}

class _DeleteRenterDialog extends StatefulWidget {
  final Map<String, dynamic> renter;

  const _DeleteRenterDialog({required this.renter});

  @override
  State<_DeleteRenterDialog> createState() => _DeleteRenterDialogState();
}

class _DeleteRenterDialogState extends State<_DeleteRenterDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.deleteSevakPgRenter(widget.renter['id'].toString());
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sevakErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Delete renter?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.renter['name'] ?? 'This renter'} and every deposit / rent / refund '
            'entry will be permanently removed. Use Checkout instead to keep history.',
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Delete renter'),
        ),
      ],
    );
  }
}

