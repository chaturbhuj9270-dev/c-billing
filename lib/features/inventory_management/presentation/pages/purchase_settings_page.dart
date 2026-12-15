import 'dart:async';

import 'package:flutter/material.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/services/unit_family.dart';
import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';

class PurchaseSettingsPage extends StatefulWidget {
  const PurchaseSettingsPage({super.key});

  @override
  State<PurchaseSettingsPage> createState() => _PurchaseSettingsPageState();
}

class _PurchaseSettingsPageState extends State<PurchaseSettingsPage>
    with SingleTickerProviderStateMixin {
  late bool _showManufacturingDate;
  late bool _showExpiryDate;
  late bool _showWarranty;
  late bool _showBatchNumber;
  late bool _useFefo;
  bool _defaultPurchaseTaxInclusive = false;
  bool _purchaseInclusiveCogsExclusive = true;
  bool _autoApplyGst = true;
  late TextEditingController _defaultGstRateController;
  late AppLocalizations _localizations;
  late List<String> _availableUnits;
  late String _defaultUnit;
  late List<int> _warrantyOptions;
  late int _defaultWarranty;
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _showManufacturingDate =
        PurchaseSettingsService.instance.showManufacturingDate;
    _showExpiryDate = PurchaseSettingsService.instance.showExpiryDate;
    _showWarranty = PurchaseSettingsService.instance.showWarranty;
    _showBatchNumber = PurchaseSettingsService.instance.showBatchNumber;
    _useFefo = PurchaseSettingsService.instance.useFefo;
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    _defaultPurchaseTaxInclusive =
        GstSettingsService.instance.defaultPurchaseTaxInclusive;
    _purchaseInclusiveCogsExclusive =
        GstSettingsService.instance.purchaseInclusiveCogsExclusive;
    _autoApplyGst = GstSettingsService.instance.autoApplyGst;
    _defaultGstRateController = TextEditingController(
      text: _formatGstRate(GstSettingsService.instance.defaultCgstPercent),
    );
    GstSettingsService.instance.reload().then((_) {
      if (!mounted) return;
      setState(() {
        _defaultPurchaseTaxInclusive =
            GstSettingsService.instance.defaultPurchaseTaxInclusive;
        _purchaseInclusiveCogsExclusive =
            GstSettingsService.instance.purchaseInclusiveCogsExclusive;
        _autoApplyGst = GstSettingsService.instance.autoApplyGst;
        _defaultGstRateController.text = _formatGstRate(
          GstSettingsService.instance.defaultCgstPercent,
        );
      });
    });
    _availableUnits = List.from(
      PurchaseSettingsService.instance.availableUnits,
    );
    _defaultUnit = PurchaseSettingsService.instance.defaultUnit;
    _warrantyOptions = List.from(
      PurchaseSettingsService.instance.warrantyOptions,
    );
    _defaultWarranty = PurchaseSettingsService.instance.defaultWarranty;

    // Repair empty/partial unit catalogs before the user edits units.
    UnitCatalogService.instance.ensureCatalogSeeded().then((_) {
      if (!mounted) return;
      setState(() {
        _availableUnits = List.from(
          PurchaseSettingsService.instance.availableUnits,
        );
        _defaultUnit = PurchaseSettingsService.instance.defaultUnit;
      });
    });

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _defaultGstRateController.dispose();
    _animController.dispose();
    super.dispose();
  }

  String _formatGstRate(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toString();
  }

  Future<void> _persistDefaultGstRate(String raw) async {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed < 0 || parsed > 100) return;
    await GstSettingsService.instance.setDefaultGstPercents(
      cgstPercent: parsed,
      sgstPercent: parsed,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          const AppTopBar(
            title: 'Purchase Settings',
            subtitle: 'Customize your purchase form',
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                // Main Content
                SliverToBoxAdapter(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Date Fields Section
                          _buildSectionCard(
                            icon: Icons.calendar_month_rounded,
                            iconColor: AppColors.action(context),
                            title: 'Date Fields',
                            subtitle:
                                'Control date field visibility on purchase form',
                            children: [
                              _buildModernToggle(
                                icon: Icons.factory_rounded,
                                iconColor: AppTheme.green,
                                title: 'Manufacturing Date',
                                subtitle: 'Show production date field',
                                value: _showManufacturingDate,
                                onChanged: (value) async {
                                  setState(
                                    () => _showManufacturingDate = value,
                                  );
                                  await PurchaseSettingsService.instance
                                      .setShowManufacturingDate(value);
                                },
                              ),
                              Container(
                                margin: const EdgeInsets.symmetric(vertical: 8),
                                height: 1,
                                color: AppTheme.grey.withValues(alpha: 0.1),
                              ),
                              _buildModernToggle(
                                icon: Icons.event_busy_rounded,
                                iconColor: AppTheme.coral,
                                title: 'Expiry Date',
                                subtitle: 'Show expiration date field',
                                value: _showExpiryDate,
                                onChanged: (value) async {
                                  setState(() => _showExpiryDate = value);
                                  await PurchaseSettingsService.instance
                                      .setShowExpiryDate(value);
                                },
                              ),
                              Container(
                                margin: const EdgeInsets.symmetric(vertical: 8),
                                height: 1,
                                color: AppTheme.grey.withValues(alpha: 0.1),
                              ),
                              _buildModernToggle(
                                icon: Icons.qr_code_2_rounded,
                                iconColor: AppTheme.toneBlue,
                                title: 'Enable Batch / Lot Number',
                                subtitle:
                                    'Allow entering manufacturer batch on purchase (medical)',
                                value: _showBatchNumber,
                                onChanged: (value) async {
                                  setState(() => _showBatchNumber = value);
                                  await PurchaseSettingsService.instance
                                      .setShowBatchNumber(value);
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          _buildSectionCard(
                            icon: Icons.receipt_long_rounded,
                            iconColor: AppTheme.blue,
                            title: _localizations.purchaseGstSettingsTitle,
                            subtitle:
                                _localizations.purchaseGstSettingsSubtitle,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  ChoiceChip(
                                    label: Text(
                                      _localizations.excludingGst,
                                      style: TextStyle(
                                        fontFamily: 'Literata',
                                        fontWeight: !_defaultPurchaseTaxInclusive
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    selected: !_defaultPurchaseTaxInclusive,
                                    onSelected: (_) async {
                                      setState(
                                        () =>
                                            _defaultPurchaseTaxInclusive = false,
                                      );
                                      await GstSettingsService.instance
                                          .setDefaultPurchaseTaxInclusive(
                                            false,
                                          );
                                    },
                                  ),
                                  ChoiceChip(
                                    label: Text(
                                      _localizations.includingGst,
                                      style: TextStyle(
                                        fontFamily: 'Literata',
                                        fontWeight: _defaultPurchaseTaxInclusive
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    selected: _defaultPurchaseTaxInclusive,
                                    onSelected: (_) async {
                                      setState(
                                        () =>
                                            _defaultPurchaseTaxInclusive = true,
                                      );
                                      await GstSettingsService.instance
                                          .setDefaultPurchaseTaxInclusive(true);
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _defaultPurchaseTaxInclusive
                                    ? _localizations.includingGstPurchaseHint
                                    : _localizations.excludingGstPurchaseHint,
                                style: TextStyle(
                                  fontFamily: 'Literata',
                                  fontSize: 12,
                                  color: AppTheme.grey600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildModernToggle(
                                icon: Icons.calculate_rounded,
                                iconColor: AppTheme.teal,
                                title:
                                    _localizations.useExclusiveCogsForInclusive,
                                subtitle: _localizations
                                    .useExclusiveCogsForInclusiveHint,
                                value: _purchaseInclusiveCogsExclusive,
                                onChanged: (value) async {
                                  setState(
                                    () =>
                                        _purchaseInclusiveCogsExclusive = value,
                                  );
                                  await GstSettingsService.instance
                                      .setPurchaseInclusiveCogsExclusive(value);
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildModernToggle(
                                icon: Icons.auto_awesome_rounded,
                                iconColor: AppTheme.blue,
                                title: _localizations.autoApplyGstTitle,
                                subtitle: _localizations.autoApplyGstHint,
                                value: _autoApplyGst,
                                onChanged: (value) async {
                                  setState(() => _autoApplyGst = value);
                                  await GstSettingsService.instance
                                      .setAutoApplyGst(value);
                                },
                              ),
                              if (_autoApplyGst) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _localizations.defaultGstRateTitle,
                                  style: const TextStyle(
                                    fontFamily: 'Literata',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _localizations.defaultGstRateHint,
                                  style: TextStyle(
                                    fontFamily: 'Literata',
                                    fontSize: 12,
                                    color: AppTheme.grey600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _defaultGstRateController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'CGST % (= SGST %)',
                                    suffixText: '%',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    unawaited(_persistDefaultGstRate(value));
                                  },
                                  onEditingComplete: () {
                                    unawaited(
                                      _persistDefaultGstRate(
                                        _defaultGstRateController.text,
                                      ),
                                    );
                                    FocusScope.of(context).unfocus();
                                  },
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 20),

                          _buildSectionCard(
                            icon: Icons.inventory_2_rounded,
                            iconColor: AppTheme.toneCyan,
                            title: 'Stock Issue Order',
                            subtitle: 'How stock is consumed when selling',
                            children: [
                              _buildModernToggle(
                                icon: Icons.hourglass_bottom_rounded,
                                iconColor: AppTheme.coral,
                                title: 'FEFO (Expiry first)',
                                subtitle:
                                    'Sell nearest-expiry batches first. Off = FIFO by purchase date',
                                value: _useFefo,
                                onChanged: (value) async {
                                  setState(() => _useFefo = value);
                                  await PurchaseSettingsService.instance
                                      .setUseFefo(value);
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Measurement Units Section
                          _buildSectionCard(
                            icon: Icons.straighten_rounded,
                            iconColor: AppTheme.paletteFF7B68EE,
                            title: _localizations.unitsForThisShopTitle,
                            subtitle: _localizations.unitsForThisShopSubtitle,
                            children: [
                              // (A) Units for this shop — catalog + family groups
                              _buildSubSectionHeader(
                                icon: Icons.check_circle_outline,
                                title: _localizations.unitsOnForPurchaseTitle,
                                color: AppColors.accent(context),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _localizations.unitsOnForPurchaseHint,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.grey,
                                  fontFamily: 'Literata',
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildUnitsChipSelector(),
                              const SizedBox(height: 16),
                              _buildAddCustomButton(
                                label: _localizations.addCustomUnitTitle,
                                color: AppColors.accent(context),
                                onPressed: () => _showAddCustomUnitDialog(),
                              ),
                              const SizedBox(height: 20),
                              Container(
                                height: 1,
                                color: AppTheme.grey.withValues(alpha: 0.1),
                              ),
                              const SizedBox(height: 20),
                              // (B) Pack / containers — only marked packs + add flow
                              _buildSubSectionHeader(
                                icon: Icons.inventory_2_outlined,
                                title: _localizations.packContainersTitle,
                                color: AppTheme.toneCyan,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _localizations.packContainersHint,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.grey,
                                  fontFamily: 'Literata',
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildPackContainerChipSelector(),
                              const SizedBox(height: 12),
                              _buildAddCustomButton(
                                label: _localizations.addPackContainerLabel,
                                color: AppTheme.toneCyan,
                                onPressed: () =>
                                    _showAddCustomUnitDialog(forcePack: true),
                              ),
                              const SizedBox(height: 20),
                              Container(
                                height: 1,
                                color: AppTheme.grey.withValues(alpha: 0.1),
                              ),
                              const SizedBox(height: 20),
                              // (C) Default unit — enabled units only
                              _buildSubSectionHeader(
                                icon: Icons.star_rounded,
                                title: _localizations.defaultUnitTitle,
                                color: AppTheme.amber900,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _localizations.defaultUnitHint,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.grey,
                                  fontFamily: 'Literata',
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildDefaultUnitSelector(),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Warranty Section
                          _buildSectionCard(
                            icon: Icons.verified_user_rounded,
                            iconColor: AppTheme.purple,
                            title: 'Warranty Settings',
                            subtitle: 'Configure product warranty options',
                            children: [
                              _buildModernToggle(
                                icon: Icons.shield_rounded,
                                iconColor: AppTheme.purple,
                                title: 'Enable Warranty Field',
                                subtitle:
                                    'Show warranty selection on purchase form',
                                value: _showWarranty,
                                onChanged: (value) async {
                                  setState(() => _showWarranty = value);
                                  await PurchaseSettingsService.instance
                                      .setShowWarranty(value);
                                },
                              ),
                              if (_showWarranty) ...[
                                const SizedBox(height: 20),
                                Container(
                                  height: 1,
                                  color: AppTheme.grey.withValues(alpha: 0.1),
                                ),
                                const SizedBox(height: 20),
                                // Warranty Options
                                _buildSubSectionHeader(
                                  icon: Icons.schedule_rounded,
                                  title: 'Warranty Periods',
                                  color: AppTheme.purple,
                                ),
                                const SizedBox(height: 12),
                                _buildWarrantyChipSelector(),
                                const SizedBox(height: 16),
                                _buildAddCustomButton(
                                  label: 'Add Custom Warranty',
                                  color: AppTheme.purple,
                                  onPressed: _showAddCustomWarrantyDialog,
                                ),
                                const SizedBox(height: 20),
                                Container(
                                  height: 1,
                                  color: AppTheme.grey.withValues(alpha: 0.1),
                                ),
                                const SizedBox(height: 20),
                                // Default Warranty
                                _buildSubSectionHeader(
                                  icon: Icons.star_rounded,
                                  title: 'Default Warranty',
                                  color: AppTheme.pink,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Pre-selected warranty on new purchases',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.grey,
                                    fontFamily: 'Literata',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _buildDefaultWarrantySelector(),
                              ],
                            ],
                          ),

                          const SizedBox(height: 24),

                          // Info Card
                          Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.action(
                                    context,
                                  ).withValues(alpha: 0.05),
                                  AppColors.action(
                                    context,
                                  ).withValues(alpha: 0.02),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.accentSoft(context, 0.1),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.action(
                                      context,
                                    ).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.lightbulb_outline_rounded,
                                    color: AppColors.accent(context),
                                    size: 22,
                                  ),
                                ),
                                SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Pro Tip',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'Literata',
                                          color: AppColors.accent(context),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Settings are saved automatically. Changes will apply to new purchases immediately.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.grey600,
                                          fontFamily: 'Literata',
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

  // Build a section card with header and children
  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Section Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  iconColor.withValues(alpha: 0.08),
                  iconColor.withValues(alpha: 0.02),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [iconColor, iconColor.withValues(alpha: 0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: iconColor.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: AppTheme.white, size: 24),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Literata',
                          color: AppColors.accent(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.grey,
                          fontFamily: 'Literata',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Section Content
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  // Modern toggle with better visual
  Widget _buildModernToggle({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Literata',
                  color: AppColors.accent(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.grey,
                  fontFamily: 'Literata',
                ),
              ),
            ],
          ),
        ),
        Transform.scale(
          scale: 0.9,
          child: Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppTheme.white,
            activeTrackColor: AppColors.action(context),
            inactiveThumbColor: AppTheme.white,
            inactiveTrackColor: AppTheme.grey300,
            trackOutlineColor: WidgetStateProperty.all(AppTheme.transparent),
          ),
        ),
      ],
    );
  }

  // Sub-section header
  Widget _buildSubSectionHeader({
    required IconData icon,
    required String title,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamily: 'Literata',
            color: color,
          ),
        ),
      ],
    );
  }

  /// Settings chip source = synced catalog (not hardcoded builtInUnits grid).
  /// Also keeps any currently-available unit visible if the catalog is still
  /// loading or temporarily missing a row.
  List<String> _catalogUnitNamesForSettings() {
    final names = <String>[];
    void addAll(Iterable<String> source) {
      for (final u in source) {
        final t = u.trim();
        if (t.isEmpty) continue;
        if (!names.any((n) => n.toLowerCase() == t.toLowerCase())) {
          names.add(t);
        }
      }
    }

    addAll(UnitCatalogService.instance.catalogUnitNames);
    addAll(_availableUnits);
    return names;
  }

  String _familyTitle(UnitFamilyKind kind) {
    switch (kind) {
      case UnitFamilyKind.mass:
        return _localizations.unitFamilyMass;
      case UnitFamilyKind.volume:
        return _localizations.unitFamilyVolume;
      case UnitFamilyKind.length:
        return _localizations.unitFamilyLength;
      case UnitFamilyKind.count:
        return _localizations.unitFamilyCount;
      case UnitFamilyKind.pack:
        return _localizations.unitFamilyPack;
      case UnitFamilyKind.other:
        return _localizations.unitFamilyOther;
    }
  }

  String? _familyHint(UnitFamilyKind kind) {
    switch (kind) {
      case UnitFamilyKind.mass:
        return _localizations.unitFamilyMassHint;
      case UnitFamilyKind.volume:
        return _localizations.unitFamilyVolumeHint;
      case UnitFamilyKind.length:
        return _localizations.unitFamilyLengthHint;
      case UnitFamilyKind.count:
        return _localizations.unitFamilyCountHint;
      case UnitFamilyKind.pack:
        return _localizations.unitFamilyPackHint;
      case UnitFamilyKind.other:
        return null;
    }
  }

  Widget _buildPackContainerChipSelector() {
    final packs = UnitCatalogService.instance.packContainerDefinitions;
    if (packs.isEmpty) {
      return Text(
        _localizations.noPackContainersYet,
        style: TextStyle(
          fontSize: 13,
          color: AppTheme.grey600,
          fontFamily: 'Literata',
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: packs.map((def) {
        final unit = def.name;
        final sub = def.defaultSubUnit?.trim();
        final label = (sub != null && sub.isNotEmpty) ? '$unit → $sub' : unit;
        return FilterChip(
          label: Text(
            label,
            style: const TextStyle(
              color: AppTheme.white,
              fontFamily: 'Literata',
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
          selected: true,
          onSelected: (selected) async {
            if (selected) return;
            final ok =
                await UnitCatalogService.instance.setPackContainer(unit, false);
            if (!mounted) return;
            setState(() {
              _availableUnits = List.from(
                PurchaseSettingsService.instance.availableUnits,
              );
              _defaultUnit = PurchaseSettingsService.instance.defaultUnit;
            });
            if (!ok) {
              GlassyToast.show(
                context,
                _localizations.couldNotUpdatePackUnit,
                isError: true,
              );
            }
          },
          selectedColor: AppTheme.toneCyan,
          checkmarkColor: AppTheme.white,
          backgroundColor: AppColors.chipFill(context),
          side: const BorderSide(color: AppTheme.toneCyan, width: 0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        );
      }).toList(),
    );
  }

  // Units chip selector — catalog units grouped by educational families
  Widget _buildUnitsChipSelector() {
    final catalog = UnitCatalogService.instance;
    final allUnits = _catalogUnitNamesForSettings();
    final grouped = UnitFamily.groupNames(
      allUnits,
      isPackContainer: catalog.isPackContainer,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final kind in UnitFamily.orderedKinds)
          if ((grouped[kind] ?? const []).isNotEmpty) ...[
            Text(
              _familyTitle(kind),
              style: TextStyle(
                fontFamily: 'Literata',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppColors.primaryText(context),
              ),
            ),
            if (_familyHint(kind) != null) ...[
              const SizedBox(height: 4),
              Text(
                _familyHint(kind)!,
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontSize: 11,
                  color: AppTheme.grey600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: grouped[kind]!.map((unit) {
                return _buildAvailableUnitChip(unit);
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  Widget _buildAvailableUnitChip(String unit) {
    final isSelected = PurchaseSettingsService.listHasUnit(
      _availableUnits,
      unit,
    );
    final isDefault = PurchaseSettingsService.unitNamesMatch(
      _defaultUnit,
      unit,
    );
    final isCustom = PurchaseSettingsService.instance.isCustomUnit(unit) ||
        (UnitCatalogService.instance.findByName(unit)?.isBuiltIn == false);
    final isPack = UnitCatalogService.instance.isPackContainer(unit);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      child: FilterChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              unit,
              style: TextStyle(
                color: isSelected ? AppTheme.white : AppTheme.grey700,
                fontFamily: 'Literata',
                fontWeight: isDefault ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
            if (isPack) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.inventory_2_outlined,
                size: 13,
                color: isSelected ? AppTheme.white70 : AppTheme.toneCyan,
              ),
            ],
            if (isDefault) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.star_rounded,
                size: 14,
                color: isSelected ? AppTheme.amber300 : AppTheme.amber,
              ),
            ],
            if (isCustom && !isDefault) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => _showRemoveCustomUnitDialog(unit),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: isSelected ? AppTheme.white70 : AppTheme.grey400,
                ),
              ),
            ],
          ],
        ),
        selected: isSelected,
        onSelected: (selected) =>
            _handleUnitSelection(unit, selected, isDefault),
        selectedColor: AppColors.action(context),
        checkmarkColor: AppTheme.white,
        backgroundColor: AppColors.chipFill(context),
        side: BorderSide(
          color: isSelected ? AppColors.action(context) : AppTheme.grey300,
          width: isSelected ? 0 : 1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      ),
    );
  }

  // Handle unit selection
  void _handleUnitSelection(String unit, bool selected, bool isDefault) async {
    if (!selected && (_availableUnits.length <= 1 || isDefault)) {
      GlassyToast.show(
        context,
        isDefault
            ? 'Cannot remove the default unit. Change the default first.'
            : 'At least one unit must be selected.',
      );
      return;
    }

    setState(() {
      if (selected) {
        if (!PurchaseSettingsService.listHasUnit(_availableUnits, unit)) {
          _availableUnits.add(unit.trim());
        }
      } else {
        _availableUnits.removeWhere(
          (u) => PurchaseSettingsService.unitNamesMatch(u, unit),
        );
      }
    });
    await PurchaseSettingsService.instance.setAvailableUnits(_availableUnits);
    // Keep catalog isActive aligned so Pack/container chips are not stuck
    // unselected (isPackContainer used to require isActive).
    await UnitCatalogService.instance.setUnitActive(unit, selected);
    if (!mounted) return;
    // Service may re-canonicalize or fall back the default when availability
    // changes — keep the page chip state in sync so Default Unit stays tappable.
    setState(() {
      _availableUnits = List.from(
        PurchaseSettingsService.instance.availableUnits,
      );
      _defaultUnit = PurchaseSettingsService.instance.defaultUnit;
    });
  }

  // Show remove custom unit dialog
  void _showRemoveCustomUnitDialog(String unit) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.coral.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: AppTheme.coral,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Remove Unit',
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to remove "$unit"?',
          style: const TextStyle(fontFamily: 'Literata', fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.grey600, fontFamily: 'Literata'),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.coral,
              foregroundColor: AppTheme.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Remove',
              style: TextStyle(fontFamily: 'Literata'),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await UnitCatalogService.instance.removeCustomUnit(unit);
      setState(() {
        _availableUnits = List.from(
          PurchaseSettingsService.instance.availableUnits,
        );
      });
    }
  }

  // Default unit selector
  Widget _buildDefaultUnitSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: _availableUnits.map((unit) {
        final isSelected = PurchaseSettingsService.unitNamesMatch(
          _defaultUnit,
          unit,
        );
        return ChoiceChip(
          label: Text(
            unit,
            style: TextStyle(
              color: isSelected ? AppTheme.white : AppTheme.grey700,
              fontFamily: 'Literata',
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
          selected: isSelected,
          // Always apply on tap (including when Material tries to deselect the
          // current chip). setDefaultUnit is case-insensitive and no-ops only
          // when the unit is not in availableUnits.
          onSelected: (_) async {
            setState(() => _defaultUnit = unit);
            await PurchaseSettingsService.instance.setDefaultUnit(unit);
            if (!mounted) return;
            setState(() {
              _defaultUnit = PurchaseSettingsService.instance.defaultUnit;
            });
          },
          selectedColor: AppTheme.amber900,
          backgroundColor: AppColors.chipFill(context),
          side: BorderSide(
            color: isSelected ? AppTheme.amber900 : AppTheme.grey300,
            width: isSelected ? 0 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      }).toList(),
    );
  }

  // Warranty chip selector
  Widget _buildWarrantyChipSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: PurchaseSettingsService.instance.allWarrantyOptions.map((
        months,
      ) {
        final isSelected = _warrantyOptions.contains(months);
        final isDefault = _defaultWarranty == months;

        return FilterChip(
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                PurchaseSettingsService.instance.getWarrantyLabel(months),
                style: TextStyle(
                  color: isSelected ? AppTheme.white : AppTheme.grey700,
                  fontFamily: 'Literata',
                  fontWeight: isDefault ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
              if (isDefault) ...[
                SizedBox(width: 4),
                Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: isSelected ? AppTheme.amber300 : AppTheme.amber,
                ),
              ],
            ],
          ),
          selected: isSelected,
          onSelected: (selected) =>
              _handleWarrantySelection(months, selected, isDefault),
          selectedColor: AppTheme.purple,
          checkmarkColor: AppTheme.white,
          backgroundColor: AppColors.chipFill(context),
          side: BorderSide(
            color: isSelected ? AppTheme.purple : AppTheme.grey300,
            width: isSelected ? 0 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        );
      }).toList(),
    );
  }

  // Handle warranty selection
  void _handleWarrantySelection(
    int months,
    bool selected,
    bool isDefault,
  ) async {
    if (!selected && (_warrantyOptions.length <= 1 || isDefault)) {
      GlassyToast.show(
        context,
        isDefault
            ? 'Cannot remove the default warranty. Change the default first.'
            : 'At least one warranty option must be selected.',
      );
      return;
    }

    setState(() {
      if (selected) {
        _warrantyOptions.add(months);
        _warrantyOptions.sort();
      } else {
        _warrantyOptions.remove(months);
      }
    });
    await PurchaseSettingsService.instance.setWarrantyOptions(_warrantyOptions);
  }

  // Default warranty selector
  Widget _buildDefaultWarrantySelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: _warrantyOptions.map((months) {
        final isSelected = _defaultWarranty == months;
        return ChoiceChip(
          label: Text(
            PurchaseSettingsService.instance.getWarrantyLabel(months),
            style: TextStyle(
              color: isSelected ? AppTheme.white : AppTheme.grey700,
              fontFamily: 'Literata',
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
          selected: isSelected,
          onSelected: (selected) async {
            if (selected) {
              setState(() => _defaultWarranty = months);
              await PurchaseSettingsService.instance.setDefaultWarranty(months);
            }
          },
          selectedColor: AppTheme.pink,
          backgroundColor: AppColors.chipFill(context),
          side: BorderSide(
            color: isSelected ? AppTheme.pink : AppTheme.grey300,
            width: isSelected ? 0 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      }).toList(),
    );
  }

  // Add custom button
  Widget _buildAddCustomButton({
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(Icons.add_rounded, size: 18, color: color),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Literata',
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    );
  }

  List<String> _enabledBaseUnitOptions({String? exclude}) {
    final catalog = UnitCatalogService.instance;
    final excludeLower = exclude?.trim().toLowerCase();
    return _availableUnits.where((u) {
      final t = u.trim();
      if (t.isEmpty) return false;
      if (excludeLower != null && t.toLowerCase() == excludeLower) {
        return false;
      }
      return !catalog.isPackContainer(t);
    }).toList();
  }

  // Show add custom unit dialog (optional pack/container + subunit picker)
  void _showAddCustomUnitDialog({bool forcePack = false}) {
    final controller = TextEditingController();
    final subUnitController = TextEditingController();
    var asPackContainer = forcePack;
    String? selectedSubunit;
    final baseOptions = _enabledBaseUnitOptions();
    if (baseOptions.isNotEmpty) {
      selectedSubunit = baseOptions.first;
      subUnitController.text = selectedSubunit;
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final accent = forcePack || asPackContainer
              ? AppTheme.toneCyan
              : AppColors.action(context);
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent,
                        accent.withValues(alpha: 0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    forcePack
                        ? Icons.inventory_2_outlined
                        : Icons.add_rounded,
                    color: AppTheme.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    forcePack
                        ? _localizations.addPackContainerLabel
                        : _localizations.addCustomUnitTitle,
                    style: const TextStyle(
                      fontFamily: 'Literata',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    forcePack
                        ? _localizations.addPackContainerExamples
                        : _localizations.unitFamilyExamplesHint,
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontSize: 12,
                      color: AppTheme.grey600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(fontFamily: 'Literata'),
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      hintText: forcePack
                          ? _localizations.addPackContainerHint
                          : _localizations.addCustomUnitHint,
                      hintStyle: TextStyle(
                        color: AppTheme.grey400,
                        fontFamily: 'Literata',
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: accent, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                  if (!forcePack) ...[
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: asPackContainer,
                      onChanged: (v) =>
                          setDialogState(() => asPackContainer = v ?? false),
                      title: Text(
                        _localizations.masterPackUnitLabel,
                        style: const TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        _localizations.masterPackUnitHint,
                        style: TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 12,
                          color: AppTheme.grey600,
                        ),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ],
                  if (asPackContainer) ...[
                    const SizedBox(height: 8),
                    Text(
                      _localizations.pickSubunitFromEnabled,
                      style: const TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (baseOptions.isEmpty)
                      Text(
                        _localizations.enableBaseUnitBeforePack,
                        style: TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 12,
                          color: AppTheme.coral,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: baseOptions.map((u) {
                          final selected =
                              PurchaseSettingsService.unitNamesMatch(
                            selectedSubunit ?? '',
                            u,
                          );
                          return ChoiceChip(
                            label: Text(
                              u,
                              style: TextStyle(
                                fontFamily: 'Literata',
                                fontSize: 13,
                                color: selected
                                    ? AppTheme.white
                                    : AppTheme.grey700,
                              ),
                            ),
                            selected: selected,
                            onSelected: (_) {
                              setDialogState(() {
                                selectedSubunit = u;
                                subUnitController.text = u;
                              });
                            },
                            selectedColor: accent,
                            backgroundColor: AppColors.chipFill(context),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subUnitController,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(fontFamily: 'Literata'),
                      onChanged: (v) => setDialogState(
                        () => selectedSubunit = v.trim().isEmpty ? null : v,
                      ),
                      decoration: InputDecoration(
                        labelText: _localizations.subunitRequiredLabel,
                        hintText: _localizations.subunitRequiredHint,
                        labelStyle: const TextStyle(fontFamily: 'Literata'),
                        hintStyle: TextStyle(
                          color: AppTheme.grey400,
                          fontFamily: 'Literata',
                        ),
                        filled: true,
                        fillColor: AppColors.scaffold(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: accent, width: 2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _localizations.subunitRequiredHelp,
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 12,
                        color: AppTheme.grey600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  _localizations.cancel,
                  style: TextStyle(
                    color: AppTheme.grey600,
                    fontFamily: 'Literata',
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  final unitName = controller.text.trim();
                  final subName = subUnitController.text.trim().isNotEmpty
                      ? subUnitController.text.trim()
                      : (selectedSubunit?.trim() ?? '');
                  if (unitName.isEmpty) {
                    GlassyToast.show(
                      context,
                      _localizations.pleaseEnterUnitName,
                      isError: true,
                    );
                    return;
                  }

                  if (asPackContainer && subName.isEmpty) {
                    GlassyToast.show(
                      context,
                      _localizations.subunitRequiredError,
                      isError: true,
                    );
                    return;
                  }

                  if (asPackContainer &&
                      subName.toLowerCase() == unitName.toLowerCase()) {
                    GlassyToast.show(
                      context,
                      _localizations.subunitMustDifferError,
                      isError: true,
                    );
                    return;
                  }

                  try {
                    final existing =
                        UnitCatalogService.instance.findByName(unitName);
                    if (existing != null) {
                      if (asPackContainer) {
                        final ok = await UnitCatalogService.instance
                            .setPackContainer(
                          unitName,
                          true,
                          defaultSubUnit: subName,
                        );
                        if (!mounted || !context.mounted) return;
                        if (!ok) {
                          GlassyToast.show(
                            context,
                            _localizations.couldNotUpdatePackUnit,
                            isError: true,
                          );
                          return;
                        }
                        setState(() {
                          _availableUnits = List.from(
                            PurchaseSettingsService.instance.availableUnits,
                          );
                          _defaultUnit =
                              PurchaseSettingsService.instance.defaultUnit;
                        });
                        Navigator.pop(context);
                        GlassyToast.show(
                          context,
                          _localizations.masterUnitAddedWithSubunit(
                            unitName,
                            subName,
                          ),
                        );
                        return;
                      }
                      GlassyToast.show(
                        context,
                        _localizations.unitAlreadyExists,
                        isError: true,
                      );
                      return;
                    }

                    final result =
                        await UnitCatalogService.instance.addCustomUnit(
                      unitName,
                      isPackContainer: asPackContainer,
                      defaultSubUnit: asPackContainer ? subName : null,
                    );
                    if (!mounted || !context.mounted) return;

                    if (result == UnitCatalogService.addResultExists) {
                      GlassyToast.show(
                        context,
                        _localizations.unitAlreadyExists,
                        isError: true,
                      );
                      return;
                    }
                    if (result == UnitCatalogService.addResultSubunitRequired) {
                      GlassyToast.show(
                        context,
                        _localizations.subunitRequiredError,
                        isError: true,
                      );
                      return;
                    }
                    if (result == UnitCatalogService.addResultSubunitSame) {
                      GlassyToast.show(
                        context,
                        _localizations.subunitMustDifferError,
                        isError: true,
                      );
                      return;
                    }
                    if (result != UnitCatalogService.addResultOk) {
                      GlassyToast.show(
                        context,
                        _localizations.pleaseEnterUnitName,
                        isError: true,
                      );
                      return;
                    }

                    setState(() {
                      _availableUnits = List.from(
                        PurchaseSettingsService.instance.availableUnits,
                      );
                      _defaultUnit =
                          PurchaseSettingsService.instance.defaultUnit;
                    });
                    Navigator.pop(context);
                    final msg = asPackContainer
                        ? _localizations.masterUnitAddedWithSubunit(
                            unitName,
                            subName,
                          )
                        : _localizations.unitAddedSuccessfully(unitName);
                    GlassyToast.show(context, msg);
                  } catch (e) {
                    if (!mounted || !context.mounted) return;
                    GlassyToast.show(
                      context,
                      '${_localizations.error}: $e',
                      isError: true,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: AppTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  _localizations.add,
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Show add custom warranty dialog
  void _showAddCustomWarrantyDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.purple,
                    AppTheme.purple.withValues(alpha: 0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: AppTheme.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Add Custom Warranty',
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: TextStyle(fontFamily: 'Literata'),
          decoration: InputDecoration(
            hintText: 'Enter warranty in months',
            hintStyle: TextStyle(
              color: AppTheme.grey400,
              fontFamily: 'Literata',
            ),
            suffixText: 'months',
            suffixStyle: TextStyle(
              color: AppTheme.grey600,
              fontFamily: 'Literata',
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.purple, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.grey600, fontFamily: 'Literata'),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final months = int.tryParse(controller.text.trim());
              if (months == null || months <= 0) {
                GlassyToast.show(
                  context,
                  'Please enter a valid number',
                  isError: true,
                );
                return;
              }

              if (_warrantyOptions.contains(months)) {
                GlassyToast.show(
                  context,
                  'This warranty period already exists',
                  isError: true,
                );
                return;
              }

              setState(() {
                _warrantyOptions.add(months);
                _warrantyOptions.sort();
              });
              await PurchaseSettingsService.instance.setWarrantyOptions(
                _warrantyOptions,
              );
              if (!mounted || !context.mounted) return;
              Navigator.pop(context);
              GlassyToast.show(
                context,
                '${PurchaseSettingsService.instance.getWarrantyLabel(months)} added successfully',
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.purple,
              foregroundColor: AppTheme.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            child: const Text(
              'Add',
              style: TextStyle(
                fontFamily: 'Literata',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
