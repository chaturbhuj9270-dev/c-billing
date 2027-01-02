import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/app_text_case.dart';

/// One product custom field with its Edit / Disable / Delete menu. Shared by
/// Product Settings and Purchase Settings, so both change the same list.
class CustomColumnCard extends StatelessWidget {
  const CustomColumnCard({super.key, required this.column, this.dragIndex});

  final CustomColumn column;

  /// Place in a reorderable list; null hides the drag handle.
  final int? dragIndex;

  void _onAction(BuildContext context, String action) {
    switch (action) {
      case 'edit':
        showCustomColumnEditor(context, existingColumn: column);
      case 'toggle':
        ProductSettingsService.instance.toggleColumnActive(column.id);
      case 'delete':
        confirmDeleteCustomColumn(context, column);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typeIcon = customColumnTypeIcon(column.type);
    final typeColor = customColumnTypeColor(context, column.type);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: column.isActive
              ? AppColors.action(context).withValues(alpha: 0.2)
              : AppTheme.grey.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Opacity(
        opacity: column.isActive ? 1.0 : 0.6,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: AppColors.card(context),
          ),
          child: Row(
            children: [
              // Drag handle
              if (dragIndex case final index?) ...[
                ReorderableDragStartListener(
                  index: index,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: AppTheme.grey400,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              // Type icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(typeIcon, color: typeColor, size: 22),
              ),
              const SizedBox(width: 12),
              // Column info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            column.name,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppColors.accent(context),
                            ),
                          ),
                        ),
                        if (column.isRequired) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Required',
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                                color: AppTheme.red,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      CustomColumn.getTypeDisplayName(column.type),
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                    if (column.type == CustomColumnType.dropdown &&
                        column.dropdownOptions != null &&
                        column.dropdownOptions!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Options: ${column.dropdownOptions!.join(", ")}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w400,
                          fontSize: 11,
                          color: AppColors.mutedText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              // Actions
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: AppColors.mutedText(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onSelected: (value) => _onAction(context, value),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          size: 20,
                          color: AppTheme.grey700,
                        ),
                        const SizedBox(width: 12),
                        const Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Row(
                      children: [
                        Icon(
                          column.isActive
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          size: 20,
                          color: AppColors.secondaryText(context),
                        ),
                        const SizedBox(width: 12),
                        Text(column.isActive ? 'Disable' : 'Enable'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.delete_rounded,
                          size: 20,
                          color: AppTheme.red,
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Delete',
                          style: TextStyle(color: AppTheme.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData customColumnTypeIcon(CustomColumnType type) {
  switch (type) {
    case CustomColumnType.text:
      return Icons.text_fields_rounded;
    case CustomColumnType.number:
      return Icons.numbers_rounded;
    case CustomColumnType.decimal:
      return Icons.percent_rounded;
    case CustomColumnType.date:
      return Icons.calendar_today_rounded;
    case CustomColumnType.dropdown:
      return Icons.arrow_drop_down_circle_rounded;
    case CustomColumnType.boolean:
      return Icons.toggle_on_rounded;
  }
}

Color customColumnTypeColor(BuildContext context, CustomColumnType type) {
  switch (type) {
    case CustomColumnType.text:
      return AppTheme.paletteFF667EEA;
    case CustomColumnType.number:
      return AppTheme.paletteFFF093FB;
    case CustomColumnType.decimal:
      return AppTheme.coral;
    case CustomColumnType.date:
      return AppColors.action(context);
    case CustomColumnType.dropdown:
      return AppTheme.purple;
    case CustomColumnType.boolean:
      return AppTheme.orange;
  }
}

/// Asks before a field is removed.
void confirmDeleteCustomColumn(BuildContext context, CustomColumn column) {
  showAppDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Delete Column?',
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w700,
          color: AppColors.accent(context),
        ),
      ),
      content: Text(
        'Are you sure you want to delete "${column.name}"? This action cannot be undone.',
        style: const AppTextStyle(fontFamily: 'Poppins'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            'Cancel',
            style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.mutedText(context)),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            ProductSettingsService.instance.deleteColumn(column.id);
            Navigator.pop(dialogContext);
            GlassyToast.show(context, '${column.name} deleted');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.red,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Delete',
            style: AppTextStyle(fontFamily: 'Poppins', color: AppTheme.white),
          ),
        ),
      ],
    ),
  );
}

/// Window to add a field, or to change [existingColumn].
void showCustomColumnEditor(
  BuildContext context, {
  CustomColumn? existingColumn,
}) {
  final nameController = TextEditingController(
    text: existingColumn?.name ?? '',
  );
  final placeholderController = TextEditingController(
    text: existingColumn?.placeholder ?? '',
  );
  final defaultValueController = TextEditingController(
    text: existingColumn?.defaultValue ?? '',
  );
  final dropdownOptionsController = TextEditingController(
    text: existingColumn?.dropdownOptions?.join(', ') ?? '',
  );

  CustomColumnType selectedType =
      existingColumn?.type ?? CustomColumnType.text;
  bool isRequired = existingColumn?.isRequired ?? false;

  showAppDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            existingColumn != null ? 'Edit Column' : 'Add Custom Column',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              color: AppColors.accent(context),
            ),
          ),
          content: SingleChildScrollView(
            child: RepaintBoundary(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Column Name
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: AppTextCase.formatters(
                    TextCapitalization.words,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Column Name *',
                    hintText: 'e.g., Warranty, Color, Size',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16),

                // Data Type Dropdown
                Text(
                  'Data Type',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.accent(context),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.grey400),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<CustomColumnType>(
                      value: selectedType,
                      isExpanded: true,
                      items: CustomColumnType.values.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Row(
                            children: [
                              Icon(
                                customColumnTypeIcon(type),
                                size: 20,
                                color: customColumnTypeColor(context, type),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                CustomColumn.getTypeDisplayName(type),
                                style: const AppTextStyle(
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (type) {
                        if (type != null) {
                          setDialogState(() => selectedType = type);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Dropdown Options (only for dropdown type)
                if (selectedType == CustomColumnType.dropdown) ...[
                  TextField(
                    controller: dropdownOptionsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Dropdown Options *',
                      hintText: 'Comma separated: Option1, Option2, Option3',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.accent(context),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Placeholder
                TextField(
                  controller: placeholderController,
                  decoration: InputDecoration(
                    labelText: 'Placeholder (optional)',
                    hintText: 'Hint text for the field',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Default Value (not for boolean)
                if (selectedType != CustomColumnType.boolean) ...[
                  TextField(
                    controller: defaultValueController,
                    keyboardType:
                        selectedType == CustomColumnType.number ||
                            selectedType == CustomColumnType.decimal
                        ? TextInputType.number
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: 'Default Value (optional)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.accent(context),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Required toggle
                SwitchListTile(
                  value: isRequired,
                  onChanged: (value) =>
                      setDialogState(() => isRequired = value),
                  title: const Text(
                    'Required Field',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'User must fill this field when adding product',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            )),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  GlassyToast.show(
                    context,
                    'Please enter a column name',
                    isError: true,
                  );
                  return;
                }

                // Parse dropdown options
                List<String>? dropdownOptions;
                if (selectedType == CustomColumnType.dropdown) {
                  final optionsText = dropdownOptionsController.text.trim();
                  if (optionsText.isEmpty) {
                    GlassyToast.show(
                      context,
                      'Please enter dropdown options',
                      isError: true,
                    );
                    return;
                  }
                  dropdownOptions = optionsText
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
                }

                final column = CustomColumn(
                  id:
                      existingColumn?.id ??
                      ProductSettingsService.instance.generateColumnId(),
                  name: name,
                  type: selectedType,
                  isRequired: isRequired,
                  defaultValue: defaultValueController.text.trim().isNotEmpty
                      ? defaultValueController.text.trim()
                      : null,
                  dropdownOptions: dropdownOptions,
                  placeholder: placeholderController.text.trim().isNotEmpty
                      ? placeholderController.text.trim()
                      : null,
                  isActive: existingColumn?.isActive ?? true,
                );

                if (existingColumn != null) {
                  ProductSettingsService.instance.updateColumn(
                    existingColumn.id,
                    column,
                  );
                } else {
                  ProductSettingsService.instance.addColumn(column);
                }

                Navigator.pop(context);
                GlassyToast.show(
                  context,
                  existingColumn != null ? 'Column updated' : 'Column added',
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                existingColumn != null ? 'Update' : 'Add',
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppTheme.white,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
