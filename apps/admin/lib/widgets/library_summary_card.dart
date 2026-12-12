import 'package:flutter/material.dart';

import '../main.dart';
import '../utils/responsive.dart';
import '../utils/sevak_meta.dart';

/// A single overview card: four tappable buckets over one pipeline bar.
///
/// Keeping the counts and the bar in one quiet surface gives the screen one
/// place to look, instead of a rail of coloured tiles competing with the list.
class LibrarySummaryCard extends StatelessWidget {
  final int total;
  final int pending;
  final int awaiting;
  final int verified;
  final int approved;
  final int rejected;
  final int renewalsDue;
  final String selectedStatus;
  final bool renewalsOnly;
  final ValueChanged<String> onSelectStatus;
  final VoidCallback onToggleRenewals;

  const LibrarySummaryCard({
    super.key,
    required this.total,
    required this.pending,
    required this.awaiting,
    required this.verified,
    required this.approved,
    required this.rejected,
    required this.renewalsDue,
    required this.selectedStatus,
    required this.renewalsOnly,
    required this.onSelectStatus,
    required this.onToggleRenewals,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: Responsive.pad(context, 16)),
      padding: EdgeInsets.fromLTRB(
        Responsive.pad(context, 8),
        Responsive.pad(context, 8),
        Responsive.pad(context, 8),
        Responsive.pad(context, 12),
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _metric(
                context: context,
                label: 'Pending',
                value: pending,
                color: sevakStatusMeta('SUBMITTED').color,
                selected: selectedStatus == 'SUBMITTED' && !renewalsOnly,
                onTap: () => onSelectStatus('SUBMITTED'),
                scheme: scheme,
                textTheme: textTheme,
              ),
              _metric(
                context: context,
                label: 'To verify',
                value: awaiting,
                color: sevakStatusMeta('PAYMENT_SUBMITTED').color,
                selected:
                    selectedStatus == 'PAYMENT_SUBMITTED' && !renewalsOnly,
                onTap: () => onSelectStatus('PAYMENT_SUBMITTED'),
                scheme: scheme,
                textTheme: textTheme,
              ),
              _metric(
                context: context,
                label: 'Approved',
                value: approved,
                color: sevakStatusMeta('APPROVED').color,
                selected: selectedStatus == 'APPROVED' && !renewalsOnly,
                onTap: () => onSelectStatus('APPROVED'),
                scheme: scheme,
                textTheme: textTheme,
              ),
              _metric(
                context: context,
                label: 'Renewals',
                value: renewalsDue,
                color: const Color(0xFFb45309),
                selected: renewalsOnly,
                onTap: onToggleRenewals,
                scheme: scheme,
                textTheme: textTheme,
              ),
            ],
          ),
          SizedBox(height: Responsive.pad(context, 10)),
          _pipelineBar(context, colors),
          SizedBox(height: Responsive.pad(context, 7)),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatSevakCount(total)} memberships',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (verified > 0) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${formatSevakCount(verified)} verified',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric({
    required BuildContext context,
    required String label,
    required int value,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
    required ColorScheme scheme,
    required TextTheme textTheme,
  }) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: '$label: ${formatSevakCount(value)}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: EdgeInsets.symmetric(
              horizontal: Responsive.pad(context, 4),
              vertical: Responsive.pad(context, 8),
            ),
            decoration: BoxDecoration(
              color: selected
                  ? color.withValues(alpha: 0.09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? color : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: Responsive.pad(context, 3)),
                Text(
                  formatSevakCount(value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    fontSize: Responsive.sp(context, 21),
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pipelineBar(BuildContext context, AppColors colors) {
    final segments = <({int count, Color color})>[
      (count: pending, color: sevakStatusMeta('SUBMITTED').color),
      (count: awaiting, color: sevakStatusMeta('PAYMENT_SUBMITTED').color),
      (count: verified, color: sevakStatusMeta('VERIFIED').color),
      (count: approved, color: sevakStatusMeta('APPROVED').color),
      (count: rejected, color: sevakStatusMeta('REJECTED').color),
    ].where((segment) => segment.count > 0).toList();

    final known = segments.fold<int>(0, (sum, segment) => sum + segment.count);
    final unknown = total > known ? total - known : 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: Responsive.pad(context, 6),
        child: segments.isEmpty && unknown == 0
            ? ColoredBox(color: colors.surfaceContainerHigh)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < segments.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: segments[i].count,
                      child: ColoredBox(color: segments[i].color),
                    ),
                  ],
                  if (unknown > 0) ...[
                    if (segments.isNotEmpty) const SizedBox(width: 2),
                    Expanded(
                      flex: unknown,
                      child: ColoredBox(color: colors.surfaceContainerHigh),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
