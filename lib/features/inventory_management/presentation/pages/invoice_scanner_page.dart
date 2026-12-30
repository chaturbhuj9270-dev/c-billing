import 'dart:io';

import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/inventory_integration_service.dart';
import '../../../../core/services/invoice_ocr/invoice_custom_fields.dart';
import '../../../../core/services/invoice_scanner_service.dart';
import '../../../../core/services/purchase_settings_service.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../../company/offline/entities/company_entity.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../supplier/offline/entities/supplier_entity.dart';
import '../../data/services/purchase_batch_sync_service.dart';
import '../../data/services/purchase_sync_service.dart';
import 'package:c_billing/core/ui/app_motion.dart';

class InvoiceScannerPage extends StatefulWidget {
  const InvoiceScannerPage({super.key});

  /// Temporary kill-switch for Purchase-screen scan icons while on-device OCR
  /// is not reliable enough for production. Keep the page/routes intact so the
  /// feature can be re-enabled by flipping this to `true`.
  static const bool entryVisible = false;

  @override
  State<InvoiceScannerPage> createState() => _InvoiceScannerPageState();
}

class _InvoiceScannerPageState extends State<InvoiceScannerPage>
    with SingleTickerProviderStateMixin {
  final InvoiceScannerService _scannerService = InvoiceScannerService.instance;

  late AppLocalizations _l10n;
  late AnimationController _listAnim;

  bool _isScanning = false;
  bool _isSaving = false;
  bool _sourceExpanded = true;
  File? _selectedImage;
  String? _selectedPdfName;
  ScannedInvoiceData? _scannedData;
  String? _errorMessage;

  SupplierEntity? _selectedSupplier;
  CompanyEntity? _selectedCompany;
  List<SupplierEntity> _suppliers = [];
  List<CompanyEntity> _companies = [];
  List<ProductEntity> _products = [];

  final Map<int, TextEditingController> _qtyControllers = {};
  final Map<int, TextEditingController> _priceControllers = {};

  @override
  void initState() {
    super.initState();
    _l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    LanguageService.instance.addListener(_onLanguageChanged);
    _listAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _initializeService();
    _loadData();
  }

  void _onLanguageChanged() {
    if (!mounted) return;
    setState(() {
      _l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    });
  }

  Future<void> _initializeService() async {
    await _scannerService.initialize();
  }

  Future<void> _loadData() async {
    final suppliers = await SupplierOfflineController.instance.getAllSuppliers();
    final companies = await CompanyOfflineController.instance.getAllCompanies();
    final products = await ProductOfflineController.instance.getAllProducts();

    if (mounted) {
      setState(() {
        _suppliers = suppliers.where((s) => s.isActive).toList();
        _companies = companies.where((c) => c.isActive).toList();
        _products = products.where((p) => p.isActive).toList();
      });
    }
  }

  void _syncFieldControllers() {
    final items = _scannedData?.items ?? const <ScannedInvoiceItem>[];
    final live = <int>{};
    for (var i = 0; i < items.length; i++) {
      live.add(i);
      final item = items[i];
      _qtyControllers.putIfAbsent(
        i,
        () => TextEditingController(text: _fmtQty(item.quantity)),
      );
      _priceControllers.putIfAbsent(
        i,
        () => TextEditingController(
          text: item.purchasePrice.toStringAsFixed(2),
        ),
      );
      // Keep text in sync when item replaced via dialog
      if (_qtyControllers[i]!.text != _fmtQty(item.quantity) &&
          !_qtyControllers[i]!.selection.isValid) {
        _qtyControllers[i]!.text = _fmtQty(item.quantity);
      }
    }
    final stale = _qtyControllers.keys.where((k) => !live.contains(k)).toList();
    for (final k in stale) {
      _qtyControllers.remove(k)?.dispose();
      _priceControllers.remove(k)?.dispose();
    }
  }

  String _fmtQty(double q) {
    if (q == q.roundToDouble()) return q.toInt().toString();
    return q.toString();
  }

  @override
  void dispose() {
    LanguageService.instance.removeListener(_onLanguageChanged);
    _listAnim.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    for (final c in _priceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _selectedCount =>
      _scannedData?.items.where((i) => i.isSelected).length ?? 0;

  bool get _allSelected =>
      _scannedData != null &&
      _scannedData!.items.isNotEmpty &&
      _selectedCount == _scannedData!.items.length;

  bool get _noneSelected => _selectedCount == 0;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _scannerService.pickImage(source: source);
      if (file != null) {
        setState(() {
          _selectedImage = file;
          _selectedPdfName = null;
          _scannedData = null;
          _errorMessage = null;
          _sourceExpanded = true;
        });
        await _scanImage();
      }
    } catch (e) {
      setState(() {
        _errorMessage = '${_l10n.scanInvoicePickFailed}: $e';
      });
    }
  }

  Future<void> _pickAndScanPdf() async {
    try {
      final file = await _scannerService.pickPdf();
      if (file == null) return;
      setState(() {
        _selectedImage = null;
        _selectedPdfName = file.path.split(Platform.pathSeparator).last;
        _scannedData = null;
        _errorMessage = null;
        _isScanning = true;
        _sourceExpanded = true;
      });

      final result = await _scannerService.scanPdf(file);
      if (!mounted) return;
      _applyScanResult(result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = '${_l10n.scanInvoiceFailed}: $e';
        });
      }
    }
  }

  Future<void> _scanImage() async {
    if (_selectedImage == null) return;

    setState(() {
      _isScanning = true;
      _errorMessage = null;
    });

    try {
      final result = await _scannerService.scanInvoice(_selectedImage!);
      if (!mounted) return;
      _applyScanResult(result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = '${_l10n.scanInvoiceFailed}: $e';
        });
      }
    }
  }

  void _applyScanResult(InvoiceScanResult result) {
    setState(() {
      _isScanning = false;
      if (result.success && result.data != null) {
        _scannedData = result.data;
        _sourceExpanded = false;
        _matchProductsWithScannedItems();
        if (result.data!.supplierName != null) {
          _matchSupplier(result.data!.supplierName!);
        }
        _syncFieldControllers();
        _listAnim.forward(from: 0);
      } else {
        _errorMessage = _localizeScanError(
          result.errorMessage ?? _l10n.scanInvoiceFailed,
        );
      }
    });
  }

  String _localizeScanError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('no product table')) {
      return _l10n.scanInvoiceNoTableFound;
    }
    if (lower.contains('no line items could be read')) {
      return _l10n.scanInvoiceTableNoLines;
    }
    return raw;
  }

  void _matchProductsWithScannedItems() {
    if (_scannedData == null) return;

    for (var item in _scannedData!.items) {
      final barcode = item.extraFields['barcode'] ?? item.extraFields['Barcode'];
      ProductEntity? matchedProduct;

      if (barcode != null && barcode.trim().isNotEmpty) {
        final code = barcode.trim().toLowerCase();
        for (final p in _products) {
          final pCode = (p.barcode ?? '').trim().toLowerCase();
          if (pCode.isNotEmpty && pCode == code) {
            matchedProduct = p;
            break;
          }
        }
      }

      if (matchedProduct == null) {
        for (final p in _products) {
          final pn = p.name.toLowerCase();
          final sn = item.productName.toLowerCase();
          if (pn.contains(sn) || sn.contains(pn)) {
            matchedProduct = p;
            break;
          }
        }
      }

      if (matchedProduct != null && matchedProduct.name.isNotEmpty) {
        item.matchedProductId =
            matchedProduct.serverId ?? matchedProduct.id.toString();
        if (item.salesPrice == null || item.salesPrice == 0) {
          item.salesPrice = matchedProduct.salesPrice;
        }
      }
    }
  }

  void _matchSupplier(String supplierName) {
    SupplierEntity? matched;
    for (final s in _suppliers) {
      final sn = s.fullName.toLowerCase();
      final q = supplierName.toLowerCase();
      if (sn.contains(q) || q.contains(sn)) {
        matched = s;
        break;
      }
    }

    if (matched != null && matched.firstName.isNotEmpty) {
      setState(() {
        _selectedSupplier = matched;
      });
    }
  }

  void _toggleSelectAll(bool select) {
    if (_scannedData == null) return;
    setState(() {
      for (final item in _scannedData!.items) {
        item.isSelected = select;
      }
    });
  }

  void _toggleItemSelection(int index) {
    setState(() {
      _scannedData!.items[index].isSelected =
          !_scannedData!.items[index].isSelected;
    });
  }

  void _removeItem(int index) {
    setState(() {
      _scannedData!.items.removeAt(index);
      _syncFieldControllers();
    });
  }

  void _editItem(int index) {
    final item = _scannedData!.items[index];
    showAppDialog(
      context: context,
      builder: (context) => _EditItemDialog(
        item: item,
        products: _products,
        companies: _companies,
        l10n: _l10n,
        onSave: (updatedItem) {
          setState(() {
            _scannedData!.items[index] = updatedItem;
            _qtyControllers[index]?.text = _fmtQty(updatedItem.quantity);
            _priceControllers[index]?.text =
                updatedItem.purchasePrice.toStringAsFixed(2);
          });
        },
      ),
    );
  }

  Future<void> _savePurchaseRecords() async {
    if (_scannedData == null || _scannedData!.items.isEmpty) {
      GlassyToast.show(context, _l10n.scanInvoiceNoItemsToSave);
      return;
    }

    if (_selectedSupplier == null) {
      GlassyToast.show(context, _l10n.scanInvoiceSelectSupplier);
      return;
    }

    final selectedItems =
        _scannedData!.items.where((item) => item.isSelected).toList();
    if (selectedItems.isEmpty) {
      GlassyToast.show(
        context,
        _l10n.pleaseSelectAtLeastOneItem,
        isError: true,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      int successCount = 0;
      int failCount = 0;

      for (final item in selectedItems) {
        try {
          final productName = item.productName;

          ProductEntity? matchedProduct;
          if (item.matchedProductId != null) {
            for (final p in _products) {
              if ((p.serverId ?? p.id.toString()) == item.matchedProductId) {
                matchedProduct = p;
                break;
              }
            }
          }

          late final String finalProductId;
          if (matchedProduct == null) {
            final fieldValues =
                await InvoiceCustomFields.ensureColumnsAndValues(
                  item.extraFields,
                );
            final customFieldsJson = fieldValues.isEmpty
                ? null
                : InvoiceCustomFields.encodeCustomFieldsJson(fieldValues);

            final newProduct =
                await ProductOfflineController.instance.addProduct(
                  name: productName,
                  companyName: item.companyName ?? '',
                  purchasePrice: item.purchasePrice,
                  salesPrice: item.salesPrice ?? item.purchasePrice * 1.2,
                  unit: item.unit ?? 'pcs',
                  customFieldsJson: customFieldsJson,
                );
            finalProductId = newProduct.serverId ?? newProduct.id.toString();
            _products = [..._products, newProduct];
          } else {
            finalProductId =
                matchedProduct.serverId ?? matchedProduct.id.toString();
          }

          final hasGst =
              (item.cgstPercent != null && item.cgstPercent! > 0) ||
              (item.sgstPercent != null && item.sgstPercent! > 0) ||
              (item.hsnCode != null && item.hsnCode!.trim().isNotEmpty);

          await InventoryIntegrationService.instance.processPurchase(
            productId: finalProductId,
            productName: productName,
            supplierId:
                _selectedSupplier!.serverId ?? _selectedSupplier!.id.toString(),
            supplierName: _selectedSupplier!.fullName,
            companyId:
                _selectedCompany?.serverId ?? _selectedCompany?.id.toString(),
            companyName:
                item.companyName ?? _selectedCompany?.companyName ?? '',
            quantity: item.quantity,
            unit: item.unit ?? matchedProduct?.unit ?? 'pcs',
            purchasePrice: item.purchasePrice,
            salesPrice:
                item.salesPrice ??
                matchedProduct?.salesPrice ??
                item.purchasePrice * 1.2,
            batchNumber:
                PurchaseSettingsService.instance.showBatchNumber &&
                    item.batchNumber?.trim().isNotEmpty == true
                ? item.batchNumber!.trim()
                : null,
            productionDate: item.productionDate,
            expiryDate: item.expiryDate,
            warrantyMonths: null,
            notes:
                '${_l10n.scanInvoicePurchaseNote}'
                '${_scannedData!.invoiceNumber != null ? ' #${_scannedData!.invoiceNumber}' : ''}',
            isGstApplied: hasGst,
            cgstPercent: item.cgstPercent ?? 0,
            sgstPercent: item.sgstPercent ?? 0,
            hsnCode: item.hsnCode,
          );
          successCount++;
        } catch (e) {
          debugPrint('Failed to save item ${item.productName}: $e');
          failCount++;
        }
      }

      PurchaseSyncService.instance.syncNow();
      PurchaseBatchSyncService.instance.syncNow();

      if (mounted) {
        setState(() => _isSaving = false);
        GlassyToast.show(
          context,
          failCount == 0
              ? _l10n.scanInvoiceSaveSuccess(successCount)
              : _l10n.scanInvoiceSavePartial(successCount, failCount),
        );
        if (failCount == 0) {
          Navigator.of(context).pop(true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        GlassyToast.show(
          context,
          '${_l10n.scanInvoiceSaveError}: $e',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasItems =
        _scannedData != null && _scannedData!.items.isNotEmpty && !_isScanning;

    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            AppTopBar(
              title: _l10n.scanInvoiceTitle,
              subtitle: hasItems
                  ? _l10n.scanInvoiceReviewSubtitle
                  : _l10n.scanInvoiceSource,
            ),
            Expanded(
              child: ColoredBox(
                color: AppColors.scaffold(context),
                child: _buildBody(hasItems),
              ),
            ),
            if (hasItems) _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool hasItems) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: RepaintBoundary(child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                _buildSourceSection(),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _buildErrorBanner(),
                ],
                if (_isScanning) ...[
                  const SizedBox(height: 12),
                  _buildScanningCard(),
                ],
                if (hasItems) ...[
                  const SizedBox(height: 12),
                  _buildInvoiceMetaStrip(),
                  const SizedBox(height: 12),
                  _buildSupplierCard(),
                  const SizedBox(height: 12),
                  _buildSelectionBar(),
                ],
              ],
            ),
          )),
        ),
        if (hasItems)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final count = _scannedData!.items.length;
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.18, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: _listAnim,
                        curve: Interval(
                          (index / count) * 0.45,
                          0.45 + (index / count) * 0.55,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                    child: FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _listAnim,
                        curve: Interval(
                          (index / count) * 0.45,
                          0.45 + (index / count) * 0.55,
                          curve: Curves.easeOut,
                        ),
                      ),
                      child: _buildProductCard(index),
                    ),
                  );
                },
                childCount: _scannedData!.items.length,
              ),
            ),
          )
        else if (!_isScanning)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyHint(),
          ),
      ],
    );
  }

  Widget _buildEmptyHint() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.document_scanner_outlined,
              size: 44,
              color: AppColors.accentSoft(context, 0.55),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _l10n.scanInvoiceEmptyHint,
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _l10n.scanInvoiceEmptySubhint,
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: cs.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: cs.onErrorContainer,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanningCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppColors.action(context),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _l10n.scanInvoiceScanning,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _l10n.scanInvoiceScanningHint,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceSection() {
    final hasPreview = _selectedImage != null || _selectedPdfName != null;
    final collapsed = !_sourceExpanded && _scannedData != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            onTap: _scannedData == null
                ? null
                : () => setState(() => _sourceExpanded = !_sourceExpanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.document_scanner_rounded,
                      color: AppColors.actionBright(context),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _l10n.scanInvoiceSource,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.accent(context),
                          ),
                        ),
                        if (collapsed && hasPreview)
                          Text(
                            _selectedPdfName ??
                                _selectedImage!.path
                                    .split(Platform.pathSeparator)
                                    .last,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_scannedData != null)
                    Icon(
                      _sourceExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: AppColors.accent(context),
                    ),
                ],
              ),
            ),
          ),
          if (!collapsed) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                children: [
                  _buildPreviewArea(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _SourceActionTile(
                          icon: Icons.photo_camera_rounded,
                          label: _l10n.scanInvoiceCamera,
                          enabled: !_isScanning,
                          onTap: () => _pickImage(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SourceActionTile(
                          icon: Icons.photo_library_rounded,
                          label: _l10n.scanInvoiceGallery,
                          enabled: !_isScanning,
                          onTap: () => _pickImage(ImageSource.gallery),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SourceActionTile(
                          icon: Icons.picture_as_pdf_rounded,
                          label: _l10n.scanInvoiceUploadPdf,
                          enabled: !_isScanning,
                          onTap: _pickAndScanPdf,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedImage != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: _isScanning ? null : _scanImage,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(_l10n.scanInvoiceScanAgain),
                        style: FilledButton.styleFrom(
                          foregroundColor: AppColors.accent(context),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewArea() {
    if (_selectedImage != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.file(
            _selectedImage!,
            fit: BoxFit.contain,
            width: double.infinity,
          ),
        ),
      );
    }
    if (_selectedPdfName != null) {
      return Container(
        height: 88,
        decoration: BoxDecoration(
          color: AppColors.accentSoft(context, 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.picture_as_pdf_rounded, color: AppColors.actionBright(context)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _selectedPdfName!,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent(context),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      height: 120,
      decoration: BoxDecoration(
        color: AppTheme.grey.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_outlined,
            size: 36,
            color: AppTheme.grey.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 8),
          Text(
            _l10n.scanInvoiceNoSource,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceMetaStrip() {
    final d = _scannedData!;
    final chips = <Widget>[];
    if (d.invoiceNumber != null) {
      chips.add(_metaChip(Icons.tag_rounded, d.invoiceNumber!));
    }
    if (d.invoiceDate != null) {
      chips.add(
        _metaChip(
          Icons.event_rounded,
          DateFormat('dd MMM yyyy').format(d.invoiceDate!),
        ),
      );
    }
    if (d.totalAmount != null) {
      chips.add(
        _metaChip(
          Icons.payments_rounded,
          '₹${d.totalAmount!.toStringAsFixed(2)}',
        ),
      );
    }
    if (chips.isEmpty) return const SizedBox.shrink();

    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  Widget _metaChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.action(context).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.action(context).withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.actionBright(context)),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.accent(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupplierCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_shipping_rounded,
                  size: 18, color: AppColors.actionBright(context)),
              const SizedBox(width: 8),
              Text(
                _l10n.suppliers,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.accent(context),
                ),
              ),
              if (_scannedData?.supplierName != null) ...[
                const Spacer(),
                Flexible(
                  child: Text(
                    '${_l10n.scanInvoiceDetected}: ${_scannedData!.supplierName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<SupplierEntity>(
            initialValue: _selectedSupplier,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _l10n.scanInvoiceSelectSupplier,
              filled: true,
              fillColor: AppColors.inputFill(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
            items: _suppliers
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(s.fullName, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedSupplier = v),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<CompanyEntity>(
            initialValue: _selectedCompany,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _l10n.scanInvoiceSelectCompanyOptional,
              filled: true,
              fillColor: AppColors.inputFill(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
            items: _companies
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(c.companyName, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedCompany = v),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.action(context).withValues(alpha: 0.08),
            AppColors.action(context).withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accentSoft(context, 0.15)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _toggleSelectAll(!_allSelected),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _allSelected
                    ? AppColors.action(context)
                    : AppColors.card(context),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _allSelected
                      ? AppColors.action(context)
                      : AppColors.action(context).withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: _allSelected
                  ? const Icon(Icons.check, color: AppTheme.white, size: 16)
                  : _noneSelected
                      ? null
                      : Container(
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.action(context),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _allSelected ? _l10n.allSelected : _l10n.selectAll,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.accent(context),
                  ),
                ),
                Text(
                  _l10n.tapItemsToIncludeExclude,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.accentSoft(context, 0.6),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.action(context),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$_selectedCount / ${_scannedData!.items.length}',
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppTheme.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(int index) {
    final item = _scannedData!.items[index];
    final isSelected = item.isSelected;
    final hasMatch = item.matchedProductId != null;
    final qtyCtrl = _qtyControllers.putIfAbsent(
      index,
      () => TextEditingController(text: _fmtQty(item.quantity)),
    );
    final priceCtrl = _priceControllers.putIfAbsent(
      index,
      () => TextEditingController(
        text: item.purchasePrice.toStringAsFixed(2),
      ),
    );

    return GestureDetector(
      onTap: () => _toggleItemSelection(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.action(context).withValues(alpha: 0.4)
                : AppTheme.grey.withValues(alpha: 0.15),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? AppColors.action(context).withValues(alpha: 0.08)
                  : AppTheme.black.withValues(alpha: 0.03),
              blurRadius: isSelected ? 12 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: isSelected ? 1.0 : 0.6,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.action(context).withValues(alpha: 0.04)
                      : AppTheme.grey.withValues(alpha: 0.02),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(15)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.action(context)
                            : AppTheme.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.action(context)
                              : AppTheme.grey.withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check_rounded,
                              color: AppTheme.white,
                              size: 18,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '#${index + 1}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.accent(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productName,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.accent(context),
                              decoration: isSelected
                                  ? null
                                  : TextDecoration.lineThrough,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.companyName != null &&
                              item.companyName!.isNotEmpty)
                            Text(
                              item.companyName!,
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: AppTheme.grey600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.orange.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.currency_rupee_rounded,
                            size: 14,
                            color: AppTheme.orange,
                          ),
                          Text(
                            item.purchasePrice.toStringAsFixed(2),
                            style: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppTheme.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _infoChip(
                          Icons.numbers_rounded,
                          _l10n.scanInvoiceQtyLabel,
                          '${item.quantity} ${item.unit ?? ''}'.trim(),
                        ),
                        if (item.hsnCode != null && item.hsnCode!.isNotEmpty)
                          _infoChip(
                            Icons.tag_rounded,
                            'HSN',
                            item.hsnCode!,
                          ),
                        if (PurchaseSettingsService.instance.showBatchNumber &&
                            item.batchNumber != null &&
                            item.batchNumber!.isNotEmpty)
                          _infoChip(
                            Icons.qr_code_2_rounded,
                            'Batch',
                            item.batchNumber!,
                          ),
                        if (item.expiryDate != null)
                          _infoChip(
                            Icons.event_rounded,
                            'Exp',
                            DateFormat('dd/MM/yy').format(item.expiryDate!),
                          ),
                        _statusChip(hasMatch),
                      ],
                    ),
                    if (item.extraFields.isNotEmpty && !hasMatch) ...[
                      const SizedBox(height: 10),
                      Text(
                        _l10n.scanInvoiceCustomFieldsProposed,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: item.extraFields.entries
                            .map(
                              (e) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSoft(context, 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.accentSoft(context, 0.2),
                                  ),
                                ),
                                child: Text(
                                  '${e.key}: ${e.value}',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    color: AppColors.accent(context),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _buildInlineEditors(
                      index: index,
                      isSelected: isSelected,
                      qtyCtrl: qtyCtrl,
                      priceCtrl: priceCtrl,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => _editItem(index),
                          icon: const Icon(Icons.edit_rounded, size: 16),
                          label: Text(_l10n.edit),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.accent(context),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _removeItem(index),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 16),
                          label: Text(_l10n.scanInvoiceRemove),
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.red,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.mutedText(context)),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              color: AppTheme.grey,
            ),
          ),
          Text(
            value,
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.paletteFF333333,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(bool matched) {
    final color = matched ? AppTheme.green700 : AppTheme.blue700;
    final label =
        matched ? _l10n.scanInvoiceMatched : _l10n.scanInvoiceNewBadge;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineEditors({
    required int index,
    required bool isSelected,
    required TextEditingController qtyCtrl,
    required TextEditingController priceCtrl,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accentSoft(context, 0.15)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.shopping_cart_rounded,
              size: 18,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _l10n.scanInvoicePurchaseQty,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.accent(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _l10n.scanInvoiceAdjustBeforeSave,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: AppTheme.grey,
                  ),
                ),
              ],
            ),
          ),
          _compactField(
            controller: qtyCtrl,
            enabled: isSelected,
            width: 64,
            onChanged: (v) {
              final q = Qty.tryParse(v);
              if (q != null && q > 0) {
                setState(() => _scannedData!.items[index].quantity = q);
              }
            },
          ),
          const SizedBox(width: 8),
          _compactField(
            controller: priceCtrl,
            enabled: isSelected,
            width: 84,
            prefix: '₹',
            decimal: true,
            onChanged: (v) {
              final p = double.tryParse(v);
              if (p != null && p >= 0) {
                setState(() => _scannedData!.items[index].purchasePrice = p);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _compactField({
    required TextEditingController controller,
    required bool enabled,
    required double width,
    required ValueChanged<String> onChanged,
    String? prefix,
    bool decimal = false,
  }) {
    return SizedBox(
      width: width,
      height: 44,
      child: TextField(
        controller: controller,
        enabled: enabled,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: decimal
            ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
            : [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        textAlign: TextAlign.center,
        style: AppTextStyle(
          fontSize: 15,
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w700,
          color: AppColors.accent(context),
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.inputFill(context),
          prefixText: prefix,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.accent(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: AppColors.accentSoft(context, 0.3),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.accent(context), width: 2),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.grey300),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          hintText: '-',
          hintStyle: const AppTextStyle(
            color: AppTheme.grey400,
            fontFamily: 'Poppins',
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: AppTheme.transparent,
                child: InkWell(
                  onTap: _isSaving ? null : () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.accentSoft(context, 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.close_rounded,
                          color: AppColors.accent(context),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _l10n.cancel,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: AppColors.accent(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Material(
                color: AppTheme.transparent,
                child: InkWell(
                  onTap: _isSaving || _noneSelected
                      ? null
                      : _savePurchaseRecords,
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: _noneSelected || _isSaving
                          ? AppColors.action(context).withValues(alpha: 0.45)
                          : AppColors.action(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isSaving)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.white,
                            ),
                          )
                        else
                          const Icon(
                            Icons.save_rounded,
                            color: AppTheme.white,
                            size: 20,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          _isSaving
                              ? _l10n.scanInvoiceSaving
                              : _l10n.scanInvoiceSaveCount(_selectedCount),
                          style: const AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppTheme.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _SourceActionTile({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.45,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border(context)),
              color: AppColors.inputFill(context),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: AppColors.actionBright(context)),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditItemDialog extends StatefulWidget {
  final ScannedInvoiceItem item;
  final List<ProductEntity> products;
  final List<CompanyEntity> companies;
  final AppLocalizations l10n;
  final Function(ScannedInvoiceItem) onSave;

  const _EditItemDialog({
    required this.item,
    required this.products,
    required this.companies,
    required this.l10n,
    required this.onSave,
  });

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  late TextEditingController _nameController;
  late TextEditingController _quantityController;
  late TextEditingController _purchasePriceController;
  late TextEditingController _salesPriceController;
  late TextEditingController _unitController;
  late TextEditingController _batchController;
  late Map<String, TextEditingController> _extraControllers;

  String? _selectedCompanyName;
  String? _selectedProductId;
  DateTime? _expiryDate;
  DateTime? _productionDate;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item.productName);
    _quantityController = TextEditingController(
      text: widget.item.quantity.toString(),
    );
    _purchasePriceController = TextEditingController(
      text: widget.item.purchasePrice.toStringAsFixed(2),
    );
    _salesPriceController = TextEditingController(
      text: widget.item.salesPrice?.toStringAsFixed(2) ?? '',
    );
    _unitController = TextEditingController(text: widget.item.unit ?? '');
    _batchController = TextEditingController(
      text: widget.item.batchNumber ?? '',
    );
    _extraControllers = {
      for (final e in widget.item.extraFields.entries)
        e.key: TextEditingController(text: e.value),
    };
    _selectedCompanyName = widget.item.companyName;
    _selectedProductId = widget.item.matchedProductId;
    _expiryDate = widget.item.expiryDate;
    _productionDate = widget.item.productionDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _purchasePriceController.dispose();
    _salesPriceController.dispose();
    _unitController.dispose();
    _batchController.dispose();
    for (final c in _extraControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(
        l10n.scanInvoiceEditItem,
        style: const AppTextStyle(fontFamily: 'Poppins'),
      ),
      content: SingleChildScrollView(
        child: RepaintBoundary(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String?>(
              initialValue: _selectedProductId,
              decoration: InputDecoration(
                labelText: l10n.scanInvoiceMatchProduct,
                border: const OutlineInputBorder(),
                helperText: l10n.scanInvoiceMatchProductHint,
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(l10n.scanInvoiceNewProduct),
                ),
                ...widget.products.map((product) {
                  return DropdownMenuItem(
                    value: product.serverId ?? product.id.toString(),
                    child: Text(product.name),
                  );
                }),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedProductId = value;
                  if (value != null) {
                    final product = widget.products.firstWhere(
                      (p) => (p.serverId ?? p.id.toString()) == value,
                    );
                    _nameController.text = product.name;
                    _salesPriceController.text =
                        product.salesPrice.toStringAsFixed(2);
                    _unitController.text = product.unit ?? '';
                  }
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              inputFormatters: AppTextCase.formatters(
                TextCapitalization.words,
              ),
              decoration: InputDecoration(
                labelText: l10n.scanInvoiceProductName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantityController,
                    decoration: InputDecoration(
                      labelText: l10n.scanInvoiceQtyLabel,
                      border: const OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _unitController,
                    decoration: InputDecoration(
                      labelText: l10n.scanInvoiceUnitLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _purchasePriceController,
                    decoration: InputDecoration(
                      labelText: l10n.scanInvoicePurchasePrice,
                      border: const OutlineInputBorder(),
                      prefixText: '₹ ',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _salesPriceController,
                    decoration: InputDecoration(
                      labelText: l10n.scanInvoiceSalesPrice,
                      border: const OutlineInputBorder(),
                      prefixText: '₹ ',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _selectedCompanyName,
              decoration: InputDecoration(
                labelText: l10n.companies,
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(l10n.scanInvoiceNone),
                ),
                ...widget.companies.map((company) {
                  return DropdownMenuItem(
                    value: company.companyName,
                    child: Text(company.companyName),
                  );
                }),
                if (_selectedCompanyName != null &&
                    !widget.companies.any(
                      (c) => c.companyName == _selectedCompanyName,
                    ))
                  DropdownMenuItem(
                    value: _selectedCompanyName,
                    child: Text(
                      '${_selectedCompanyName!} (${l10n.scanInvoiceDetected})',
                    ),
                  ),
              ],
              onChanged: (value) {
                setState(() => _selectedCompanyName = value);
              },
            ),
            if (PurchaseSettingsService.instance.showBatchNumber) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _batchController,
                decoration: InputDecoration(
                  labelText: l10n.scanInvoiceBatchNumber,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            if (_extraControllers.isNotEmpty) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.scanInvoiceCustomFieldsProposed,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 8),
              ..._extraControllers.entries.map((e) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: e.value,
                    decoration: InputDecoration(
                      labelText: e.key,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _productionDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() => _productionDate = date);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.scanInvoiceProductionDate,
                        border: const OutlineInputBorder(),
                        suffixIcon: const Icon(Icons.calendar_today),
                      ),
                      child: Text(
                        _productionDate != null
                            ? DateFormat('dd/MM/yyyy').format(_productionDate!)
                            : l10n.scanInvoiceNotSet,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _expiryDate ??
                            DateTime.now().add(const Duration(days: 365)),
                        firstDate: DateTime.now(),
                        lastDate:
                            DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (date != null) {
                        setState(() => _expiryDate = date);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.scanInvoiceExpiryDate,
                        border: const OutlineInputBorder(),
                        suffixIcon: const Icon(Icons.calendar_today),
                      ),
                      child: Text(
                        _expiryDate != null
                            ? DateFormat('dd/MM/yyyy').format(_expiryDate!)
                            : l10n.scanInvoiceNotSet,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        )),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final extras = <String, String>{};
            for (final e in _extraControllers.entries) {
              final v = e.value.text.trim();
              if (v.isNotEmpty) extras[e.key] = v;
            }
            final updatedItem = widget.item.copyWith(
              productName: _nameController.text,
              quantity: Qty.tryParse(_quantityController.text) ??
                  widget.item.quantity,
              purchasePrice: double.tryParse(_purchasePriceController.text) ??
                  widget.item.purchasePrice,
              salesPrice: double.tryParse(_salesPriceController.text),
              unit: _unitController.text.isNotEmpty
                  ? _unitController.text
                  : null,
              companyName: _selectedCompanyName,
              batchNumber:
                  PurchaseSettingsService.instance.showBatchNumber &&
                          _batchController.text.isNotEmpty
                      ? _batchController.text
                      : null,
              matchedProductId: _selectedProductId,
              productionDate: _productionDate,
              expiryDate: _expiryDate,
              extraFields: extras,
            );
            widget.onSave(updatedItem);
            Navigator.of(context).pop();
          },
          child: Text(l10n.saveChanges),
        ),
      ],
    );
  }
}
