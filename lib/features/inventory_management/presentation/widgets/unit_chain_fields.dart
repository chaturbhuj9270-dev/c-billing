import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';

/// Quantities typed for a master unit's nested levels on one product.
/// Inactive (no rows) for single-level packs, which keep their own field.
class UnitChainForm {
  final List<
    ({String unit, TextEditingController qty, TextEditingController price})
  >
  _rows = [];

  bool get isActive => _rows.isNotEmpty;

  List<UnitChainStep> get steps => [
        for (final r in _rows)
          UnitChainStep(
            unit: r.unit,
            qty: int.tryParse(r.qty.text.trim()),
            salesPrice: double.tryParse(r.price.text.trim()),
          ),
      ];

  UnitChainFields? get fields => UnitChain.resolve(steps);

  /// Smallest unit of the chain — the one stock is counted in.
  String? get stockUnit => isActive ? _rows.last.unit : null;

  /// Sale price fields of the units between the master and the stock unit.
  List<({String unit, TextEditingController price})> get middlePrices => [
        for (final r in _rows.take(_rows.isEmpty ? 0 : _rows.length - 1))
          (unit: r.unit, price: r.price),
      ];

  /// What one [unit] costs the customer when its own price is left empty.
  String autoPrice(String unit, String loosePrice) {
    final loose = double.tryParse(loosePrice.trim()) ?? 0;
    for (final l in fields?.allLevels ?? const <ProductUomConversion>[]) {
      if (l.unit == unit && loose > 0) {
        return MoneyFormat.amount(loose * l.factorToStock);
      }
    }
    return '0.00';
  }

  /// Fewer than two levels is a plain pack, so the form stays inactive.
  void load(List<UnitChainStep>? children) {
    clear();
    if (children == null || children.length < 2) return;
    for (final c in children) {
      _rows.add((
        unit: c.unit,
        qty: TextEditingController(text: c.qty == null ? '' : '${c.qty}'),
        price: TextEditingController(
          text: c.salesPrice == null ? '' : MoneyFormat.amount(c.salesPrice!),
        ),
      ));
    }
  }

  void clear() {
    final old = [for (final r in _rows) ...[r.qty, r.price]];
    _rows.clear();
    // The fields may still be mounted until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in old) {
        c.dispose();
      }
    });
  }
}

/// "How many Box in 1 Bunch", "How many Bottle in 1 Box", … with a live total.
class UnitChainFieldsView extends StatelessWidget {
  final String master;
  final UnitChainForm form;
  final AppLocalizations localizations;
  final VoidCallback onChanged;

  const UnitChainFieldsView({
    super.key,
    required this.master,
    required this.form,
    required this.localizations,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final rows = form._rows;
    final complete = form.fields != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: UnitQtyField(
              controller: rows[i].qty,
              label: localizations.unitChainQtyLabel(
                rows[i].unit,
                i == 0 ? master : rows[i - 1].unit,
              ),
              onChanged: onChanged,
            ),
          ),
        Text(
          UnitChain.hint(master, form.steps),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: complete
                ? AppColors.actionBright(context)
                : AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          complete
              ? localizations.unitChainStockHint(rows.last.unit)
              : localizations.unitChainEnterAll,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            color: AppColors.mutedText(context),
          ),
        ),
      ],
    );
  }
}

/// Whole-number quantity field for one nested level on a product.
class UnitQtyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  const UnitQtyField({
    super.key,
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: side,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) => onChanged(),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.primaryText(context),
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: '10',
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: border(BorderSide.none),
            enabledBorder: border(BorderSide.none),
            focusedBorder: border(
              BorderSide(color: AppColors.action(context), width: 1.4),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }
}

/// Choice chip used by the Add Custom Unit drawer.
class UnitChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const UnitChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          color: selected ? AppTheme.white : AppColors.secondaryText(context),
        ),
      ),
      selected: selected,
      onSelected: (_) => onSelected(),
      checkmarkColor: AppTheme.white,
      selectedColor: AppColors.action(context),
      backgroundColor: AppColors.chipFill(context),
    );
  }
}

/// Unit name input used by the Add Custom Unit drawer.
class UnitNameField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final VoidCallback onChanged;

  const UnitNameField({
    super.key,
    required this.controller,
    this.focusNode,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textCapitalization: TextCapitalization.words,
      style: AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        color: AppColors.primaryText(context),
      ),
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          color: AppColors.mutedText(context),
        ),
        filled: true,
        fillColor: AppColors.scaffold(context),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.action(context), width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }
}

/// One level of the Add Custom Unit drawer: pick or type the unit inside the
/// level above. [onRemove] is null for the first level, which is required.
class UnitChainLevelEditor extends StatelessWidget {
  final String title;
  final TextEditingController name;
  final FocusNode focusNode;
  final List<String> options;
  final int depth;
  final AppLocalizations localizations;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const UnitChainLevelEditor({
    super.key,
    required this.title,
    required this.name,
    required this.focusNode,
    required this.options,
    required this.depth,
    required this.localizations,
    required this.onChanged,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(left: 8.0 * depth, bottom: 12),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: AppColors.action(context), width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: localizations.delete,
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.mutedText(context),
                  ),
                ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final u in options)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: UnitChoiceChip(
                      label: u,
                      selected:
                          name.text.trim().toLowerCase() == u.toLowerCase(),
                      onSelected: () {
                        name.text = u;
                        onChanged();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          UnitNameField(
            controller: name,
            focusNode: focusNode,
            hint: localizations.subunitRequiredHint,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Lays price fields out two per row; an odd last one takes the full width.
class PriceFieldGrid extends StatelessWidget {
  final List<Widget> children;

  const PriceFieldGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: children[i]),
              if (i + 1 < children.length) ...[
                const SizedBox(width: 12),
                Expanded(child: children[i + 1]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
