import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../main.dart';
import '../utils/responsive.dart';
import '../utils/sevak_meta.dart';
import 'sevak_status_stamp.dart';

/// One membership application row. Three lines: who and status, the plan and
/// money, then the reference and period. Contact details stay in the sheet.
class LibraryApplicationCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final VoidCallback onTap;

  const LibraryApplicationCard({
    super.key,
    required this.row,
    required this.onTap,
  });

  String get _name {
    final name = row['full_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Unnamed applicant' : name;
  }

  String get _membershipId {
    final id = row['membership_id']?.toString().trim() ?? '';
    return id.isEmpty ? '' : id;
  }

  String get _plan {
    final plan = row['membership_type']?.toString().trim() ?? '';
    return plan.isEmpty ? 'No plan' : plan;
  }

  String get _period => formatSevakPeriod(row['start_date'], row['end_date']);

  Color _daysToneColor(String tone) => sevakDaysToneColor(tone);

  String _daysText(SevakDaysInfo info) {
    if (info.days < 0) return 'Expired ${info.days.abs()}d';
    if (info.days == 0) return 'Expires today';
    return '${info.days}d left';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final status = sevakStatusMeta(row['status']?.toString());
    final days = row['status'] == 'APPROVED'
        ? sevakDaysRemaining(row['end_date'])
        : null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(Responsive.pad(context, 14)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              _name,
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
                            flex: 2,
                            child: SevakStatusStamp(
                              meta: status,
                              label: status.shortLabel,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: Responsive.pad(context, 6)),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              '$_plan · ${formatSevakInr(row['membership_fee'])}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (days != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              flex: 2,
                              child: Text(
                                _daysText(days),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 11.5,
                                  color: _daysToneColor(days.tone),
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: Responsive.pad(context, 4)),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _period,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.9,
                                ),
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (_membershipId.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              _membershipId,
                              maxLines: 1,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.75,
                                ),
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: Responsive.pad(context, 8)),
                Icon(
                  LucideIcons.chevronRight,
                  size: Responsive.sp(context, 16),
                  color: scheme.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
