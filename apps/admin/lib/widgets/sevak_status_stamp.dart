import 'package:flutter/material.dart';

import '../utils/sevak_meta.dart';

/// The membership status stamp. One motif, used on every list row and in the
/// detail header, so a status reads the same wherever it appears.
class SevakStatusStamp extends StatelessWidget {
  final SevakStatusMeta meta;
  final double fontSize;
  final String? label;

  const SevakStatusStamp({
    super.key,
    required this.meta,
    this.fontSize = 10.5,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: meta.soft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label ?? meta.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelSmall?.copyWith(
          color: meta.text,
          fontWeight: FontWeight.w700,
          fontSize: fontSize,
        ),
      ),
    );
  }
}
