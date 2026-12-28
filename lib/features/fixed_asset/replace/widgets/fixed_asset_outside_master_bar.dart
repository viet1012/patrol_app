import 'package:flutter/material.dart';

import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_strings.dart';
import 'package:chuphinh/features/fixed_asset/reprint/widgets/fixed_asset_reprint_card.dart'
    show FixedAssetReprintColors;

/// Thanh "n máy ngoài danh sách gốc": bấm = chỉ xem các máy đó / bỏ lọc.
class FixedAssetOutsideMasterBar extends StatelessWidget {
  final int count;
  final bool active;
  final VoidCallback onTap;

  const FixedAssetOutsideMasterBar({
    super.key,
    required this.count,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const color = FixedAssetReprintColors.coral;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: active ? .24 : .1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: active ? 1 : .5)),
          ),
          child: Row(
            children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  active
                      ? FixedAssetReplaceStrings.outsideMasterActive(count)
                      : FixedAssetReplaceStrings.outsideMasterCount(count),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                active
                    ? FixedAssetReplaceStrings.outsideMasterClear
                    : FixedAssetReplaceStrings.outsideMasterView,
                style: const TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Icon(
                active ? Icons.close_rounded : Icons.chevron_right_rounded,
                size: 18,
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
