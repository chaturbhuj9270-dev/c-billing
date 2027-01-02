import 'package:flutter/material.dart';
import '../../../../core/services/product_settings_service.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/custom_column_editor.dart';

class ProductSettingsPage extends StatefulWidget {
  const ProductSettingsPage({super.key});

  @override
  State<ProductSettingsPage> createState() => _ProductSettingsPageState();
}

class _ProductSettingsPageState extends State<ProductSettingsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: ListenableBuilder(
                listenable: ProductSettingsService.instance,
                builder: (context, _) {
                  final columns = ProductSettingsService.instance.customColumns;

                  if (columns.isEmpty) {
                    return _buildEmptyState();
                  }

                  return ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: columns.length,
                    onReorderItem: (oldIndex, newIndex) {
                      ProductSettingsService.instance.reorderColumns(
                        oldIndex,
                        newIndex,
                      );
                    },
                    itemBuilder: (context, index) {
                      final column = columns[index];
                      return CustomColumnCard(
                        key: ValueKey(column.id),
                        column: column,
                        dragIndex: index,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCustomColumnEditor(context),
        backgroundColor: AppColors.action(context),
        icon: const Icon(Icons.add_rounded, color: AppTheme.white),
        label: const Text(
          'Add Column',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            color: AppTheme.white,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return const AppTopBar(
      title: 'Product Settings',
      subtitle: 'Manage custom columns for products',
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.view_column_rounded,
              size: 40,
              color: AppColors.accent(context),
            ),
          ),
          SizedBox(height: 16),
          Text(
            'No Custom Columns',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add custom columns to capture additional\nproduct information',
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w400,
              fontSize: 14,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => showCustomColumnEditor(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.action(context),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.add_rounded, color: AppTheme.white),
            label: const Text(
              'Add First Column',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                color: AppTheme.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
