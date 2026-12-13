import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../main.dart';
import '../utils/responsive.dart';
import '../utils/sevak_meta.dart';

/// One membership row. Kept deliberately quiet: the avatar, the member's name
/// and the days line live on the tile. Plan, fee, period, membership ID and the
/// rest of the record are shown in the sheet after tapping the row.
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

  String get _initial {
    final name = _name;
    return name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).extension<AppColors>()!;
    final days = sevakDaysForRow(row);
    final membership = sevakMembershipStatusMeta(row);
    final avatarColor = membership?.color ?? scheme.outline;
    final avatarSoft = membership?.soft ?? colors.surfaceContainerHigh;
    final avatarText = membership?.text ?? scheme.onSurfaceVariant;
    final daysColor = days == null
        ? scheme.onSurfaceVariant
        : sevakDaysToneColor(days.tone);

    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.pad(context, 12),
            vertical: Responsive.pad(context, 11),
          ),
          child: Row(
            children: [
              Container(
                width: Responsive.pad(context, 42),
                height: Responsive.pad(context, 42),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: avatarColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _initial,
                  style: textTheme.labelLarge?.copyWith(
                    color: avatarText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: Responsive.pad(context, 12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (days != null) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.clock,
                            size: Responsive.sp(context, 11),
                            color: daysColor,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              days.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 11.5,
                                color: daysColor,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: Responsive.pad(context, 6)),
              Icon(
                LucideIcons.chevronRight,
                size: Responsive.sp(context, 17),
                color: scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
