import 'package:flutter/material.dart';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/billing/domain/utils/bill_replacement.dart';
import 'package:c_billing/features/billing/domain/utils/return_line_quantity.dart';

/// Top of billing while products are replaced: what comes back, its credit and
/// the difference to receive from or pay to the customer.
class BillReplacementSummary extends StatelessWidget {
  final BillReplacement replacement;
  final double credit;
  final double newTotal;

  const BillReplacementSummary({
    super.key,
    required this.replacement,
    required this.credit,
    required this.newTotal,
  });

  static String _returned(BillReplacement r) => r.items
      .map(
        (i) =>
            '${i.productName} × '
            '${ReturnLineQuantity.label(i, r.quantityOf(i))}',
      )
      .join(', ');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations(LanguageService.instance.currentLanguage);
    final cleared = replacement.settlement.clearedPending;
    final receive = BillReplacement.amountToReceive(credit, newTotal);
    final back = BillReplacement.amountToPayBack(credit, newTotal);
    final muted = AppColors.mutedText(context);

    Widget line(String label, double amount) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 12, color: muted)),
          ),
          Text(
            MoneyFormat.rupee(amount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(context),
            ),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.orange.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${replacement.bill.billNumber} · ${_returned(replacement)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(context),
            ),
          ),
          if (cleared > 0.009) line(l10n.returnClearedFromPending, cleared),
          line(l10n.returnCredit, credit),
          line(l10n.newProducts, newTotal),
          Divider(height: 14, color: AppColors.border(context)),
          Row(
            children: [
              Expanded(
                child: Text(
                  receive > 0
                      ? l10n.receiveFromCustomer
                      : back > 0
                      ? l10n.payToCustomer
                      : l10n.noAmountToSettle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ),
              if (receive > 0 || back > 0)
                Text(
                  MoneyFormat.rupee(receive > 0 ? receive : back),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: receive > 0
                        ? AppColors.actionBright(context)
                        : AppTheme.orange,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
