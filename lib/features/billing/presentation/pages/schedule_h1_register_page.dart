import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/schedule_h1_register.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';

/// Derived Schedule H1 / X register from saved bills (no new collection).
class ScheduleH1RegisterPage extends StatefulWidget {
  const ScheduleH1RegisterPage({super.key});

  @override
  State<ScheduleH1RegisterPage> createState() => _ScheduleH1RegisterPageState();
}

class _ScheduleH1RegisterPageState extends State<ScheduleH1RegisterPage> {
  late AppLocalizations _localizations;
  List<ScheduleH1RegisterRow> _rows = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations(LanguageService.instance.currentLanguage);
    LanguageService.instance.addListener(_onLanguage);
    _load();
  }

  @override
  void dispose() {
    LanguageService.instance.removeListener(_onLanguage);
    super.dispose();
  }

  void _onLanguage() {
    if (!mounted) return;
    setState(() {
      _localizations =
          AppLocalizations(LanguageService.instance.currentLanguage);
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entities = await BillOfflineController.instance.getAllBills();
    final bills = entities.map(Bill.fromBillEntity).toList();
    if (!mounted) return;
    setState(() {
      _rows = ScheduleH1Register.fromBills(bills);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _localizations.scheduleH1Register,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? Center(
                        child: Text(
                          _localizations.scheduleH1RegisterEmpty,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _rows.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final r = _rows[i];
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.card(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.border(context),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.productName,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: AppColors.primaryText(context),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${r.billNumber} · ${dateFmt.format(r.billDate)}'
                                    '${r.drugSchedule != null ? ' · Sch ${r.drugSchedule}' : ''}',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppColors.secondaryText(context),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      'Qty ${r.quantity == r.quantity.roundToDouble() ? r.quantity.toInt() : r.quantity.toStringAsFixed(2)}',
                                      if (r.batchNumber != null &&
                                          r.batchNumber!.isNotEmpty)
                                        'Batch ${r.batchNumber}',
                                      if (r.patientName != null &&
                                          r.patientName!.trim().isNotEmpty)
                                        'Patient ${r.patientName}',
                                      if (r.rxNumber != null &&
                                          r.rxNumber!.trim().isNotEmpty)
                                        'Rx ${r.rxNumber}',
                                      if (r.doctorName != null &&
                                          r.doctorName!.trim().isNotEmpty)
                                        'Dr ${r.doctorName}',
                                    ].join(' · '),
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppColors.mutedText(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
