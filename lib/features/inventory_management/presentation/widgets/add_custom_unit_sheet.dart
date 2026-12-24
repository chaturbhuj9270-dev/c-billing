import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/unit_chain_fields.dart';

/// Opens the Add Custom Unit drawer. Returns the success message, or null when
/// closed without saving.
Future<String?> showAddCustomUnitSheet({
  required BuildContext context,
  required AppLocalizations localizations,
  required List<String> availableUnits,
}) {
  return showAppFormSheet<String>(
    context: context,
    initialChildSize: 0.85,
    minChildSize: 0.45,
    builder: (_, controller) => AddCustomUnitSheet(
      localizations: localizations,
      availableUnits: availableUnits,
      scrollController: controller,
    ),
  );
}

class _Level {
  final name = TextEditingController();
  final focus = FocusNode();
  final key = GlobalKey();

  void dispose() {
    name.dispose();
    focus.dispose();
  }
}

/// Master (with the units nested inside it) or a plain subunit. Only names are
/// asked here: quantities belong to each product and are typed on purchase.
class AddCustomUnitSheet extends StatefulWidget {
  final AppLocalizations localizations;
  final List<String> availableUnits;
  final ScrollController scrollController;

  const AddCustomUnitSheet({
    super.key,
    required this.localizations,
    required this.availableUnits,
    required this.scrollController,
  });

  @override
  State<AddCustomUnitSheet> createState() => _AddCustomUnitSheetState();
}

class _AddCustomUnitSheetState extends State<AddCustomUnitSheet> {
  final _name = TextEditingController();
  final _removed = <_Level>[];

  /// Units inside the master, biggest first.
  final _levels = [_Level()];
  late final List<String> _childOptions;
  bool _isMaster = false;
  bool _saving = false;
  String? _error;

  AppLocalizations get _l => widget.localizations;

  @override
  void initState() {
    super.initState();
    final catalog = UnitCatalogService.instance;
    final units = widget.availableUnits.where((u) => u.trim().isNotEmpty);
    // A master can hold another master (Bunch → Box), so offer those too.
    _childOptions = [
      ...units.where((u) => !catalog.isPackContainer(u)),
      ...units.where(catalog.isPackContainer),
    ];
    if (_childOptions.isNotEmpty &&
        !catalog.isPackContainer(_childOptions.first)) {
      _levels.first.name.text = _childOptions.first;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final l in [..._levels, ..._removed]) {
      l.dispose();
    }
    super.dispose();
  }

  List<String> _optionsAt(int level) => [
    for (final u in _childOptions)
      if (![
        _name,
        ..._levels.take(level).map((l) => l.name),
      ].any((c) => PurchaseSettingsService.unitNamesMatch(c.text, u)))
        u,
  ];

  void _changed() => setState(() => _error = null);

  void _addLevel() {
    final level = _Level();
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    setState(() {
      _error = null;
      _levels.add(level);
    });
    // The new row can land below the visible part, most of all with the
    // keyboard open, so bring it up instead of leaving it out of sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = level.key.currentContext;
      if (!mounted || row == null) return;
      if (typing) level.focus.requestFocus();
      Scrollable.ensureVisible(
        row,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Units nested inside a removed level go with it.
  void _removeFrom(int index) => setState(() {
    _error = null;
    _removed.addAll(_levels.skip(index));
    _levels.removeRange(index, _levels.length);
  });

  String? _validate(String name, List<String> children) {
    if (name.isEmpty) return _l.pleaseEnterUnitName;
    if (!_isMaster) return null;
    if (children.first.isEmpty) return _l.subunitRequiredError;
    if (children.any((c) => c.isEmpty)) return _l.pleaseEnterUnitName;
    if (PurchaseSettingsService.unitNamesMatch(name, children.first)) {
      return _l.subunitMustDifferError;
    }
    if (UnitChain.hasDuplicates(name, children)) return _l.unitChainDuplicate;
    if (UnitCatalogService.instance.isPackContainer(children.last)) {
      return _l.unitChainLastIsMaster(children.last);
    }
    return null;
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final units = [for (final l in _levels) l.name.text.trim()];
    final invalid = _validate(name, units);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    String? error;
    try {
      error = await _store(name, _isMaster ? units : const []);
    } catch (e) {
      error = '${_l.error}: $e';
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _error = error;
        _saving = false;
      });
      return;
    }
    Navigator.of(context).pop(
      _isMaster
          ? _l.masterUnitAddedWithSubunit(name, units.join(' → '))
          : _l.unitAddedSuccessfully(name),
    );
  }

  /// Null when saved, otherwise the message to show.
  Future<String?> _store(String name, List<String> units) async {
    final catalog = UnitCatalogService.instance;
    final children = [for (final u in units) UnitChainStep(unit: u)];
    if (catalog.findByName(name) != null) {
      if (!_isMaster) return _l.unitAlreadyExists;
      final ok = await catalog.setPackContainer(
        name,
        true,
        defaultSubUnit: units.last,
        children: children,
      );
      return ok ? null : _l.couldNotUpdatePackUnit;
    }
    final result = await catalog.addCustomUnit(
      name,
      isPackContainer: _isMaster,
      defaultSubUnit: _isMaster ? units.last : null,
      children: children,
    );
    return switch (result) {
      UnitCatalogService.addResultOk => null,
      UnitCatalogService.addResultExists => _l.unitAlreadyExists,
      UnitCatalogService.addResultSubunitRequired => _l.subunitRequiredError,
      UnitCatalogService.addResultSubunitSame => _l.subunitMustDifferError,
      _ => _l.pleaseEnterUnitName,
    };
  }

  @override
  Widget build(BuildContext context) {
    return AppFormSheetScaffold(
      icon: Icons.inventory_2_outlined,
      title: _l.addCustomUnitTitle,
      scrollController: widget.scrollController,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppFormSectionCard(
            title: _l.unitKindPickerLabel,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  UnitChoiceChip(
                    label: _l.masterUnitsTitle,
                    selected: _isMaster,
                    onSelected: () => setState(() {
                      _isMaster = true;
                      _error = null;
                    }),
                  ),
                  UnitChoiceChip(
                    label: _l.subunitsTitle,
                    selected: !_isMaster,
                    onSelected: () => setState(() {
                      _isMaster = false;
                      _error = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _hint(_l.addCustomUnitTypeHint),
              const SizedBox(height: 12),
              UnitNameField(
                controller: _name,
                hint: _isMaster
                    ? _l.addPackContainerHint
                    : _l.addCustomUnitHint,
                onChanged: _changed,
              ),
            ],
          ),
          if (_isMaster) ...[
            const SizedBox(height: 12),
            AppFormSectionCard(children: _masterFields()),
          ],
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: _l.cancel,
        primaryLabel: _l.add,
        primaryLoading: _saving,
        onPrimary: _save,
        leading: _error == null
            ? null
            : Text(
                _error!,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.coral,
                ),
              ),
      ),
    );
  }

  List<Widget> _masterFields() {
    final accent = AppColors.actionBright(context);
    final name = _name.text.trim();
    final last = _levels.last.name.text.trim();
    final units = [
      for (final l in _levels)
        if (l.name.text.trim().isNotEmpty)
          UnitChainStep(unit: l.name.text.trim()),
    ];
    return [
      for (var i = 0; i < _levels.length; i++)
        KeyedSubtree(
          key: _levels[i].key,
          child: UnitChainLevelEditor(
            title: i == 0 && name.isEmpty
                ? _l.pickSubunitFromEnabled
                : _l.unitChainNextUnitLabel(
                    i == 0 ? name : _levels[i - 1].name.text.trim(),
                  ),
            name: _levels[i].name,
            focusNode: _levels[i].focus,
            options: _optionsAt(i),
            depth: i,
            localizations: _l,
            onChanged: _changed,
            onRemove: i == 0 ? null : () => _removeFrom(i),
          ),
        ),
      if (_levels.length < UnitChain.maxChildren && last.isNotEmpty)
        TextButton.icon(
          onPressed: _addLevel,
          icon: Icon(
            Icons.add_circle_outline_rounded,
            color: accent,
            size: 20,
          ),
          label: Text(
            _l.unitChainAddChild(last),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
      const SizedBox(height: 8),
      if (name.isNotEmpty && units.isNotEmpty) ...[
        Text(
          UnitChain.hint(name, units),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: accent,
          ),
        ),
        const SizedBox(height: 4),
      ],
      _hint(_l.unitChainQtyAtPurchase),
    ];
  }

  Widget _hint(String text) => Text(
    text,
    style: AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 12,
      color: AppColors.mutedText(context),
    ),
  );
}
