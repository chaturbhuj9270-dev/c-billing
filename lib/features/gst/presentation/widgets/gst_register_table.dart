import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Heading of one column. [end] puts headings and amounts on the right.
typedef GstColumn = ({String label, int flex, bool end});

/// One cell: [text], an optional second line, or a small [badge].
class GstCell {
  final String text;
  final String? caption;
  final bool badge;
  final bool strong;
  final Color? color;

  const GstCell(
    this.text, {
    this.caption,
    this.badge = false,
    this.strong = false,
    this.color,
  });
}

/// Read-only list of bills as a table. Web and desktop only; phones show the
/// same rows as cards.
class GstRegisterTable extends StatelessWidget {
  final List<GstColumn> columns;
  final int count;
  final List<GstCell> Function(int index) row;

  const GstRegisterTable({
    super.key,
    required this.columns,
    required this.count,
    required this.row,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        children: [
          Container(
            color: AppColors.chipFill(context),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: _line([
              for (final c in columns)
                Text(
                  c.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText(context),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: count,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: AppColors.border(context)),
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: _line([for (final c in row(i)) _cell(context, c)]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(List<Widget> cells) => Row(
    children: [
      for (final (i, cell) in cells.indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          flex: columns[i].flex,
          child: Align(
            alignment: columns[i].end
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: cell,
          ),
        ),
      ],
    ],
  );

  Widget _cell(BuildContext context, GstCell cell) {
    if (cell.badge) {
      final accent = AppColors.actionBright(context);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          cell.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: accent,
          ),
        ),
      );
    }
    final text = Text(
      cell.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 13,
        fontWeight: cell.strong ? FontWeight.w700 : FontWeight.w500,
        color: cell.color ?? AppColors.primaryText(context),
      ),
    );
    final caption = cell.caption;
    if (caption == null || caption.isEmpty) return text;
    return Tooltip(
      message: '${cell.text}\n$caption',
      waitDuration: const Duration(milliseconds: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
        ],
      ),
    );
  }
}
