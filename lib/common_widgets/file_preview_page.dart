import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:c_billing/core/printing/indic_pdf_table.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/web_pdf_view.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/services/communication_service.dart';
import 'package:c_billing/core/services/whatsapp_share_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/ui/app_motion.dart';

// Optional side-panel fields for the desktop report preview.
class FilePreviewDetails {
  final String? title;
  final String? documentNo;
  final String? dateLabel;
  final String? customer;
  final String? itemsQty;
  final String? amount;
  final List<MapEntry<String, String>> extras;

  const FilePreviewDetails({
    this.title,
    this.documentNo,
    this.dateLabel,
    this.customer,
    this.itemsQty,
    this.amount,
    this.extras = const [],
  });
}

/// A PDF that is built while its preview is already open.
abstract interface class PdfPreviewSource {
  /// The first copy. It must not wait for the network when it can be avoided.
  Future<Uint8List> load();

  /// A corrected copy, or null when the first one is still right. Printing and
  /// sharing wait for this.
  Future<Uint8List?> refreshed();

  /// Paper size of the document, known once [load] has finished.
  PdfPageFormat? get pageFormat;

  /// The document for the paper chosen in the print dialog.
  Future<Uint8List> bytesFor(PdfPageFormat format);

  /// Saves the document so another app can be given the file.
  Future<File> writeFile(Uint8List bytes);
}

/// One drawn page: an image straight from the PDF, or a PNG for the later pages
/// of a long document because that needs far less memory.
class _PreviewPage {
  _PreviewPage.image(ui.Image this.image) : png = null;
  _PreviewPage.png(Uint8List this.png) : image = null;

  final ui.Image? image;
  final Uint8List? png;
}

/// Sharpness of the on-screen preview (never of the PDF itself).
///
/// With a known paper width the page is drawn 1.5x the screen's own pixels,
/// which leaves room to zoom. An A4 page at a fixed 300 dpi is far larger than
/// a phone screen and slow to draw.
@visibleForTesting
double pdfPreviewDpi({
  required double screenWidth,
  required double devicePixelRatio,
  double? pageWidth,
}) {
  final byScreen = (screenWidth * 1.5).clamp(150.0, 300.0);
  if (pageWidth == null || !pageWidth.isFinite || pageWidth <= 0) {
    return byScreen;
  }
  final inches = pageWidth / PdfPageFormat.inch;
  final needed = (screenWidth * devicePixelRatio * 1.5 / inches).clamp(
    150.0,
    300.0,
  );
  return needed < byScreen ? needed : byScreen;
}

// Preview for PDF and CSV files with share and print. Desktop uses a centered popup; phone uses a full page.
class FilePreviewPage extends StatefulWidget {
  // Local file on mobile and desktop. Omitted on web, where [bytes] is used.
  final File? file;

  // Document bytes. Required on web, where there is no local file to read.
  final Uint8List? bytes;

  /// Builds the PDF after this page is on screen, instead of [file] / [bytes].
  final PdfPreviewSource? source;
  final String fileName;
  final FilePreviewType fileType;
  final String? subtitle;
  final VoidCallback? onClose;

  // Optional customer phone number for direct WhatsApp sharing
  final String? customerPhone;

  // Optional message sent together with the document. When set (together with
  // [customerPhone]) the WhatsApp button opens that customer's chat with the
  // document and this message already attached, so only Send is left to tap.
  final String? whatsAppMessage;

  /// Same as [whatsAppMessage] for a [source] whose text is only known once
  /// the document is final.
  final String Function()? whatsAppMessageBuilder;

  /// Optional fixed render resolution for PDF pages. Null keeps the adaptive
  /// default (up to 300 dpi). Lower values use far less memory, which keeps the
  /// app alive while the user is away in WhatsApp.
  final double? renderDpi;

  // Optional payment QR action (UPI amount QR for bill collection).
  final VoidCallback? onViewPaymentQr;

  // Desktop and web show this preview in a centered dialog. Phone uses a full page.
  final bool presentedAsDialog;

  // Fit each PDF page whole inside the preview area.
  final bool fitPage;

  /// A report, not a bill or other customer document. On desktop it fills the
  /// window, shows pages as wide as possible, and has Print and Download in
  /// the header. Phones look the same either way.
  final bool isReport;

  // Right-side summary used by the desktop split preview.
  final FilePreviewDetails? details;

  /// Preferred paper size for the system print dialog (e.g. roll80 for POS).
  final PdfPageFormat? printPageFormat;

  /// When set, print rebuilds the PDF for the paper size chosen in the dialog
  /// (so A4 expands the receipt instead of leaving empty side margins).
  final Future<Uint8List> Function(PdfPageFormat format)? rebuildPdfForPrint;

  const FilePreviewPage({
    super.key,
    this.file,
    this.bytes,
    this.source,
    required this.fileName,
    required this.fileType,
    this.subtitle,
    this.onClose,
    this.customerPhone,
    this.whatsAppMessage,
    this.whatsAppMessageBuilder,
    this.renderDpi,
    this.onViewPaymentQr,
    this.presentedAsDialog = false,
    this.fitPage = false,
    this.isReport = false,
    this.details,
    this.printPageFormat,
    this.rebuildPdfForPrint,
  }) : assert(
         file != null || bytes != null || source != null,
         'Provide a file or document bytes',
       );

  // Opens print/report preview. Web, Windows, and Mac use a centered popup, or
  // the whole window for a report. Phone pushes a full page.
  static Future<void> open(
    BuildContext context, {
    File? file,
    Uint8List? bytes,
    PdfPreviewSource? source,
    required String fileName,
    required FilePreviewType fileType,
    String? subtitle,
    VoidCallback? onClose,
    String? customerPhone,
    String? whatsAppMessage,
    String Function()? whatsAppMessageBuilder,
    double? renderDpi,
    VoidCallback? onViewPaymentQr,
    bool centered = true,
    bool isReport = false,
    FilePreviewDetails? details,
    PdfPageFormat? printPageFormat,
    Future<Uint8List> Function(PdfPageFormat format)? rebuildPdfForPrint,
  }) {
    final desktop = DesktopCanvas.isDesktopPlatform;
    final page = FilePreviewPage(
      file: file,
      bytes: bytes,
      source: source,
      fileName: fileName,
      fileType: fileType,
      subtitle: subtitle,
      onClose: onClose,
      customerPhone: customerPhone,
      whatsAppMessage: whatsAppMessage,
      whatsAppMessageBuilder: whatsAppMessageBuilder,
      renderDpi: renderDpi,
      onViewPaymentQr: onViewPaymentQr,
      presentedAsDialog: desktop,
      fitPage: centered || desktop,
      isReport: isReport,
      details: details,
      printPageFormat: printPageFormat,
      rebuildPdfForPrint: rebuildPdfForPrint,
    );
    if (!desktop) {
      return Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page));
    }

    return _showCenteredDialog(context, page);
  }

  static Future<void> _showCenteredDialog(
    BuildContext context,
    FilePreviewPage page,
  ) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Close preview',
      barrierColor: AppTheme.black.withValues(alpha: 0.55),
      transitionDuration: AppMotion.popup,
      transitionBuilder: AppMotion.popupTransition,
      pageBuilder: (dialogContext, _, _) {
        final size = MediaQuery.sizeOf(dialogContext);
        if (page.isReport) {
          return Material(
            color: AppColors.card(dialogContext),
            child: SizedBox.fromSize(size: size, child: page),
          );
        }
        final width = (size.width - 48).clamp(720.0, 1180.0);
        final height = (size.height - 48).clamp(520.0, 820.0);
        return Center(
          child: Material(
            color: AppColors.card(dialogContext),
            elevation: 0,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(width: width, height: height, child: page),
          ),
        );
      },
    );
  }

  void _closePreview(BuildContext context) {
    onClose?.call();
    Navigator.of(context).pop();
  }

  @override
  State<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends State<FilePreviewPage>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  bool _isSharing = false;
  bool _isSharingWhatsApp = false;
  bool _isPrinting = false;
  List<List<String>>? _csvData;
  String? _errorMessage;
  Uint8List? _pdfBytes; // Pre-loaded PDF bytes

  // PDF page rendering state
  List<_PreviewPage> _renderedPages = [];
  static const int _directImagePages = 2;

  /// The PDF that may be printed or shared (see [PdfPreviewSource.refreshed]).
  Future<Uint8List>? _finalBytes;
  ({Uint8List bytes, File file})? _writtenFile;
  int _totalPages = 0;
  int _pagesRendered = 0;
  bool _isRenderingPdf = false;
  String _renderingStatus = '';

  // Zoom controls for CSV and desktop PDF
  double _zoomLevel = 1.0;
  static const double _minZoom = 0.5;
  static const double _maxZoom = 3.0;
  static const double _zoomStep = 0.25;
  // Always-light paper canvas so bill/PDF ink stays readable in dark theme.
  static const Color _pdfCanvasColor = AppTheme.lightScaffold;
  static const Color _pdfPaperColor = AppTheme.white;
  final TransformationController _transformationController =
      TransformationController();

  // Scroll controller for PDF
  final ScrollController _pdfScrollController = ScrollController();
  int _currentPage = 1;

  /// The full-window report layout of desktop and web.
  bool get _wideReport => widget.isReport && widget.presentedAsDialog;

  // A report opens without the details pane so its text gets the full width.
  late bool _isPreviewExpanded = _wideReport;
  final ScrollController _pdfSideScrollController = ScrollController();
  double _pinchStartZoom = 1;

  Timer? _spinnerTimer;
  bool _spinnerDue = false;

  @override
  void initState() {
    super.initState();
    if (widget.source != null) {
      _spinnerTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => _spinnerDue = true);
      });
    }
    WidgetsBinding.instance.addObserver(this);
    _pdfScrollController.addListener(_onPdfScroll);
    _transformationController.addListener(_onTransformationChanged);
    // Load after the first frame — PDF raster uses MediaQuery, which is not
    // safe to depend on during initState (causes "Unable to load preview").
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadFile();
    });
  }

  /// Keeps the % label in sync when the user pinches (InteractiveViewer).
  void _onTransformationChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    final clamped = scale.clamp(_minZoom, _maxZoom);
    if ((clamped - _zoomLevel).abs() < 0.01) return;
    if (!mounted) return;
    setState(() => _zoomLevel = clamped);
  }

  void _onPdfScroll() {
    if (!_pdfScrollController.hasClients || _totalPages <= 0) return;
    final max = _pdfScrollController.position.maxScrollExtent;
    if (max <= 0) return;
    final page =
        ((_pdfScrollController.offset / max) * (_totalPages - 1)).round() + 1;
    if (page != _currentPage && mounted) {
      setState(() => _currentPage = page.clamp(1, _totalPages));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _spinnerTimer?.cancel();
    _pdfScrollController.removeListener(_onPdfScroll);
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    _pdfScrollController.dispose();
    _pdfSideScrollController.dispose();
    _disposePages(_renderedPages);
    super.dispose();
  }

  static void _disposePages(List<_PreviewPage> pages) {
    for (final page in pages) {
      page.image?.dispose();
    }
  }

  /// Shows [pages] and frees the images they replace.
  void _showPages(List<_PreviewPage> pages) {
    if (!mounted) {
      // Pages already shown were freed by dispose.
      _disposePages([
        for (final page in pages)
          if (!_renderedPages.contains(page)) page,
      ]);
      return;
    }
    final old = [
      for (final page in _renderedPages)
        if (!pages.contains(page)) page,
    ];
    setState(() {
      _renderedPages = List.of(pages);
      _totalPages = pages.length;
      _pagesRendered = pages.length;
    });
    _disposePages(old);
  }

  Future<void> _loadFromSource(PdfPreviewSource source) async {
    final first = source.load().timeout(const Duration(seconds: 90));
    final checked = first.then(
      (bytes) async => await source.refreshed() ?? bytes,
    );
    // Reported below, or by the print / share that waits for it.
    checked.ignore();
    _finalBytes = checked;

    final shown = await first;
    if (!mounted) return;
    await _loadFromBytes(shown);
    final latest = await checked;
    if (mounted && !identical(latest, shown)) await _loadFromBytes(latest);
  }

  /// The PDF for print / share. Waits until it is final.
  Future<Uint8List> _outputBytes() async {
    if (widget.source != null) {
      final pending = _finalBytes;
      if (pending == null) throw Exception('Document is not ready');
      return pending;
    }
    return _pdfBytes ?? widget.bytes ?? await widget.file!.readAsBytes();
  }

  /// The document as a file, or null on web and when only bytes were given.
  Future<File?> _outputFile() async {
    final source = widget.source;
    if (source == null || kIsWeb) return widget.file;
    final bytes = await _outputBytes();
    final written = _writtenFile;
    if (written != null &&
        identical(written.bytes, bytes) &&
        written.file.existsSync()) {
      return written.file;
    }
    final file = await source.writeFile(bytes);
    _writtenFile = (bytes: bytes, file: file);
    return file;
  }

  void _zoomIn() {
    if (_zoomLevel < _maxZoom) {
      setState(() {
        _zoomLevel = (_zoomLevel + _zoomStep).clamp(_minZoom, _maxZoom);
        _updateTransformationMatrix();
      });
    }
  }

  void _zoomOut() {
    if (_zoomLevel > _minZoom) {
      setState(() {
        _zoomLevel = (_zoomLevel - _zoomStep).clamp(_minZoom, _maxZoom);
        _updateTransformationMatrix();
      });
    }
  }

  void _resetZoom() {
    setState(() {
      _zoomLevel = 1.0;
      _transformationController.value = Matrix4.identity();
    });
  }

  void _updateTransformationMatrix() {
    _transformationController.value = Matrix4.identity()
      ..scaleByDouble(_zoomLevel, _zoomLevel, _zoomLevel, 1);
  }

  Future<void> _loadFile() async {
    try {
      final source = widget.source;
      if (source != null) {
        await _loadFromSource(source);
        return;
      }
      if (widget.bytes != null) {
        await _loadFromBytes(widget.bytes!);
        return;
      }

      final file = widget.file;
      if (file == null) {
        throw Exception('No document to preview');
      }

      debugPrint('[FilePreviewPage] Loading file: ${file.path}');
      debugPrint('[FilePreviewPage] File type: ${widget.fileType}');

      if (!file.existsSync()) {
        throw Exception('File does not exist: ${file.path}');
      }

      final fileSize = file.lengthSync();
      debugPrint('[FilePreviewPage] File size: $fileSize bytes');

      if (fileSize == 0) {
        throw Exception('File is empty');
      }

      if (widget.fileType == FilePreviewType.csv) {
        final content = await file.readAsString();
        final lines = const LineSplitter().convert(content);
        _csvData = lines.map((line) => _parseCSVLine(line)).toList();
        setState(() => _isLoading = false);
      } else if (widget.fileType == FilePreviewType.pdf) {
        // Pre-load PDF bytes for faster rendering with retry mechanism
        int retries = 3;
        while (retries > 0) {
          try {
            _pdfBytes = await file.readAsBytes().timeout(
              const Duration(seconds: 30),
              onTimeout: () => throw Exception('PDF file reading timed out'),
            );

            if (_pdfBytes == null || _pdfBytes!.isEmpty) {
              throw Exception('PDF file is empty after reading');
            }

            debugPrint(
              '[FilePreviewPage] PDF bytes loaded: ${_pdfBytes!.length}',
            );

            // Basic PDF validation - check magic bytes
            if (_pdfBytes!.length < 4 ||
                String.fromCharCodes(_pdfBytes!.take(4)) != '%PDF') {
              throw Exception('Invalid PDF file format');
            }

            debugPrint('[FilePreviewPage] PDF file validated successfully');
            break;
          } catch (e) {
            retries--;
            if (retries == 0) rethrow;
            debugPrint(
              '[FilePreviewPage] PDF loading failed, retrying... ($retries attempts left): $e',
            );
            await Future.delayed(const Duration(milliseconds: 500));
          }
        }

        // Start rendering PDF pages
        setState(() {
          _isLoading = false;
          _isRenderingPdf = true;
          _renderingStatus = 'Preparing document...';
        });

        // Render PDF pages as images (more reliable than PdfPreview)
        await _renderPdfPages();
      }

      debugPrint('[FilePreviewPage] File loaded successfully');
    } catch (e, stack) {
      debugPrint('[FilePreviewPage] Error loading file: $e');
      debugPrint('[FilePreviewPage] Stack: $stack');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isRenderingPdf = false;
        _errorMessage = widget.source == null
            ? 'Error loading file: $e'
            : '${AppLocalizations(LanguageService.instance.currentLanguage).failedToGeneratePdf}: '
                  '${GlassyToastStyle.userFacingMessage(e)}';
      });
    }
  }

  Future<void> _loadFromBytes(Uint8List data) async {
    if (data.isEmpty) {
      throw Exception('Document is empty');
    }

    if (widget.fileType == FilePreviewType.csv) {
      final content = utf8.decode(data);
      final lines = const LineSplitter().convert(content);
      _csvData = lines.map((line) => _parseCSVLine(line)).toList();
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (data.length < 4 || String.fromCharCodes(data.take(4)) != '%PDF') {
      throw Exception('Invalid PDF file format');
    }

    _pdfBytes = data;
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRenderingPdf = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isRenderingPdf = true;
        _renderingStatus = 'Preparing document...';
      });
    }
    await _renderPdfPages();
  }

  // Render PDF pages as images for reliable display
  Future<void> _renderPdfPages() async {
    if (_pdfBytes == null || _pdfBytes!.isEmpty) {
      setState(() {
        _isRenderingPdf = false;
        _errorMessage = 'PDF data not available for rendering';
      });
      return;
    }

    try {
      debugPrint('[FilePreviewPage] Starting PDF page rendering...');

      // Prefer MediaQuery when available; fall back so rendering never crashes.
      final media = MediaQuery.maybeOf(context);
      // A fixed low resolution is meant for phones and looks soft at full width.
      final dpi =
          (_wideReport ? null : widget.renderDpi) ??
          pdfPreviewDpi(
            screenWidth: media?.size.width ?? 1024.0,
            devicePixelRatio: media?.devicePixelRatio ?? 1.0,
            pageWidth:
                (widget.printPageFormat ?? widget.source?.pageFormat)?.width,
          );

      // Collect all pages first to know total count
      final pages = <_PreviewPage>[];
      int pageCount = 0;
      bool timedOut = false;

      setState(() {
        _renderingStatus = 'Rendering pages...';
      });

      // Use Printing.raster to convert PDF pages to images with timeout
      try {
        await for (final page
            in Printing.raster(
              _pdfBytes!,
              pages: null, // Render all pages
              dpi: dpi,
            ).timeout(
              const Duration(seconds: 30),
              onTimeout: (sink) {
                debugPrint('[FilePreviewPage] PDF rendering timed out');
                timedOut = true;
                sink.close();
              },
            )) {
          // Turning a page into PNG and back is slower than drawing it.
          pages.add(
            pageCount < _directImagePages
                ? _PreviewPage.image(await page.toImage())
                : _PreviewPage.png(await page.toPng()),
          );
          pageCount++;

          debugPrint('[FilePreviewPage] Rendered page $pageCount');

          _showPages(pages);
          if (!mounted) return;
        }
      } catch (e) {
        debugPrint('[FilePreviewPage] PDF rendering error: $e');
        if (pages.isEmpty) rethrow;
        // If we have some pages, continue with what we have
      }

      if (pages.isEmpty) {
        if (timedOut) {
          throw Exception('PDF rendering timed out. Please try again.');
        }
        throw Exception('No pages were rendered from PDF');
      }

      debugPrint('[FilePreviewPage] PDF rendering complete: $pageCount pages');

      if (mounted) {
        setState(() {
          _isRenderingPdf = false;
          _totalPages = pageCount;
          _currentPage = pageCount > 0 ? 1 : 0;
        });
      }
    } catch (e, stack) {
      debugPrint('[FilePreviewPage] Error rendering PDF pages: $e');
      debugPrint('[FilePreviewPage] Stack: $stack');

      if (mounted) {
        setState(() {
          _isRenderingPdf = false;
          _errorMessage = 'Failed to render PDF: $e';
        });
      }
    }
  }

  List<String> _parseCSVLine(String line) {
    final result = <String>[];
    var current = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(current.toString().trim());
        current = StringBuffer();
      } else {
        current.write(char);
      }
    }
    result.add(current.toString().trim());
    return result;
  }

  String _downloadName(String extension) {
    final base = widget.fileName.trim().isEmpty
        ? 'report'
        : widget.fileName.trim();
    return base.toLowerCase().endsWith('.$extension')
        ? base
        : '$base.$extension';
  }

  Future<void> _shareBytes() async {
    final data = widget.source != null
        ? await _outputBytes()
        : _pdfBytes ?? widget.bytes;
    if (data == null) {
      throw Exception('Document is not ready');
    }
    if (widget.fileType == FilePreviewType.pdf) {
      await Printing.sharePdf(bytes: data, filename: _downloadName('pdf'));
      return;
    }
    downloadWebBytes(data, _downloadName('csv'), 'text/csv');
  }

  Future<void> _handleShare() async {
    if (_isSharing) return;

    setState(() => _isSharing = true);
    try {
      final file = await _outputFile();
      if (file == null) {
        await _shareBytes();
        return;
      }
      await Share.shareXFiles([
        XFile(file.path),
      ], subject: widget.fileName);
    } catch (e) {
      if (mounted) {
        _showSnackBar(GlassyToastStyle.userFacingMessage(e, fallback: "Error sharing file"), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  // Share via WhatsApp - opens WhatsApp with customer number if available
  Future<void> _handleWhatsAppShare() async {
    if (_isSharingWhatsApp) return;

    setState(() => _isSharingWhatsApp = true);

    final customerPhone = widget.customerPhone;

    try {
      final buildMessage = widget.whatsAppMessageBuilder;
      if (buildMessage != null) await _outputBytes();
      final message = buildMessage?.call() ?? widget.whatsAppMessage;
      if (message != null &&
          message.isNotEmpty &&
          customerPhone != null &&
          customerPhone.isNotEmpty) {
        await _sendToCustomerChat(customerPhone, message);
        return;
      }
      final file = await _outputFile();
      if (file == null) {
        await _shareBytes();
        return;
      }
      // Check if file exists
      if (!await file.exists()) {
        _showSnackBar('File not found', kind: GlassyToastKind.warning);
        return;
      }

      // Show guidance message
      if (customerPhone != null && customerPhone.isNotEmpty) {
        _showSnackBar('Tap WhatsApp → Select "$customerPhone"', kind: GlassyToastKind.primary);
      }

      // Share file directly - this opens share sheet with file attached User selects WhatsApp from sheet, then picks the contact
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: widget.fileName,
        text: customerPhone != null && customerPhone.isNotEmpty
            ? 'Invoice for $customerPhone'
            : 'Invoice: ${widget.fileName}',
      );
    } catch (e) {
      if (mounted) {
        _showSnackBar(GlassyToastStyle.userFacingMessage(e, fallback: "Error sharing"), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSharingWhatsApp = false);
      }
    }
  }

  // Second step (optional): the typed message. The PDF already carries the
  // message inside it, so nothing is lost if the user never comes back.
  static const Duration _messageStepWindow = Duration(minutes: 15);
  String? _messagePendingPhone;
  String? _messagePendingText;
  DateTime? _messagePendingAt;
  bool _leftForWhatsApp = false;

  bool _hasPendingMessage(String phone) =>
      _messagePendingPhone == phone &&
      _messagePendingText != null &&
      _messagePendingAt != null &&
      DateTime.now().difference(_messagePendingAt!) < _messageStepWindow;

  // When the user is back from the PDF step, the chat is opened again with the
  // message typed in (no dialog). Tapping the WhatsApp button does it by hand.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_messagePendingPhone == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftForWhatsApp = true;
    } else if (state == AppLifecycleState.resumed && _leftForWhatsApp) {
      _leftForWhatsApp = false;
      final phone = _messagePendingPhone!;
      if (!_hasPendingMessage(phone)) return;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        // Only when this preview is the screen the user is looking at.
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
        GlassyToast.show(
          context,
          AppLocalizations.of(
            LanguageService.instance.currentLanguage,
          ).customerReportOpeningMessage,
          kind: GlassyToastKind.primary,
        );
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted || !_hasPendingMessage(phone)) return;
        await _sendPendingMessage(phone);
      });
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  // Sends the report to the customer's own WhatsApp chat.
  //
  // WhatsApp ignores the caption of a PDF shared from another app, so the
  // message is printed inside the PDF as well. On Android:
  //   1. tap WhatsApp: the customer's chat opens with the PDF attached (share
  //      intent aimed at their number) - press Send;
  //   2. when the user returns, the chat opens again with the message typed in
  //      (also on tapping WhatsApp again) - press Send.
  // iPhone: share sheet with the PDF and message. Web / desktop: save the PDF
  // and open the chat with the message.
  Future<void> _sendToCustomerChat(String phone, String message) async {
    final file = await _outputFile();
    if (file != null && await file.exists()) {
      if (WhatsAppShareService.supportsDirectChat) {
        if (_hasPendingMessage(phone)) {
          await _sendPendingMessage(phone);
          return;
        }
        final opened = await WhatsAppShareService.sendFileToChat(
          phone: phone,
          filePath: file.path,
          message: '',
        );
        if (opened) {
          await WhatsAppShareService.markChatReady(phone);
          _messagePendingPhone = phone;
          _messagePendingText = message;
          _messagePendingAt = DateTime.now();
          _leftForWhatsApp = false;
          return;
        }
      }

      final mobile =
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);
      if (mobile) {
        await Share.shareXFiles(
          [XFile(file.path)],
          subject: widget.fileName,
          text: message,
        );
        return;
      }
    }

    // Web / desktop: save the PDF, then open the chat with the message text.
    final data = widget.source != null
        ? await _outputBytes()
        : _pdfBytes ??
              widget.bytes ??
              (file != null && await file.exists()
                  ? await file.readAsBytes()
                  : null);
    if (data != null) {
      await Printing.sharePdf(bytes: data, filename: _downloadName('pdf'));
    }
    await CommunicationService.instance.openWhatsApp(
      phone,
      message: message,
      context: mounted ? context : null,
    );
    if (mounted) {
      GlassyToast.show(
        context,
        AppLocalizations.of(
          LanguageService.instance.currentLanguage,
        ).customerReportAttachHint,
        kind: GlassyToastKind.primary,
      );
    }
  }

  // Opens the customer's chat with the reminder message typed in.
  Future<void> _sendPendingMessage(String phone) async {
    final text = _messagePendingText;
    _messagePendingPhone = null;
    _messagePendingText = null;
    _messagePendingAt = null;
    if (text == null || text.isEmpty) return;
    await CommunicationService.instance.openWhatsApp(
      phone,
      message: text,
      context: mounted ? context : null,
    );
  }

  Future<void> _handlePrint() async {
    if (_isPrinting) return;

    setState(() => _isPrinting = true);
    try {
      final Uint8List bytes = widget.fileType == FilePreviewType.pdf
          ? await _outputBytes()
          : await _generateCsvPdfForPrint();

      // Stop the spinner before opening system print UI.
      // Printing.layoutPdf often never completes when this preview is a
      // desktop dialog (macOS), which left the Print button spinning forever.
      if (mounted) setState(() => _isPrinting = false);

      if (!kIsWeb && DesktopCanvas.isDesktopPlatform) {
        final message = await _printPdfOnDesktop(bytes);
        if (mounted) _showSnackBar(message);
      } else if (widget.fileType == FilePreviewType.pdf) {
        await Printing.layoutPdf(
          onLayout: (format) async {
            final rebuild =
                widget.source?.bytesFor ?? widget.rebuildPdfForPrint;
            if (rebuild != null) {
              return rebuild(format);
            }
            return bytes;
          },
          name: widget.fileName,
          format:
              widget.source?.pageFormat ??
              widget.printPageFormat ??
              PdfPageFormat.standard,
        );
      } else {
        await Printing.layoutPdf(
          onLayout: (_) async => bytes,
          name: widget.fileName,
        );
        if (mounted) _showSnackBar('Print job sent successfully', kind: GlassyToastKind.success);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPrinting = false);
        _showSnackBar(GlassyToastStyle.userFacingMessage(e, fallback: "Error printing"), isError: true);
      }
    }
  }

  /// Desktop print that does not rely on [Printing.layoutPdf] (hangs under dialogs).
  /// Returns a short status message for the toast.
  Future<String> _printPdfOnDesktop(Uint8List bytes) async {
    File pdfFile;
    final existing = widget.file;
    if (existing != null && existing.existsSync()) {
      pdfFile = existing;
    } else {
      pdfFile = File(
        '${Directory.systemTemp.path}/c_billing_print_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await pdfFile.writeAsBytes(bytes, flush: true);
    }

    if (Platform.isMacOS) {
      final lp = await Process.run('lp', [pdfFile.path]);
      if (lp.exitCode == 0) {
        return 'Print job sent successfully';
      }
      await Process.run('open', ['-a', 'Preview', pdfFile.path]);
      return 'Opened in Preview — press ⌘P to print';
    }

    if (Platform.isWindows) {
      final printed = await Process.run('cmd', [
        '/c',
        'start',
        '',
        '/PRINT',
        pdfFile.path,
      ]);
      if (printed.exitCode == 0) {
        return 'Print job sent successfully';
      }
      await Process.run('cmd', ['/c', 'start', '', pdfFile.path]);
      return 'Opened PDF — use Print from the viewer';
    }

    final lp = await Process.run('lp', [pdfFile.path]);
    if (lp.exitCode == 0) {
      return 'Print job sent successfully';
    }
    await Process.run('xdg-open', [pdfFile.path]);
    return 'Opened PDF — use Print from the viewer';
  }

  Future<Uint8List> _generateCsvPdfForPrint() async {
    final data = _csvData;
    final doc = pw.Document();
    if (data == null || data.isEmpty) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Text('No data'),
        ),
      );
      return doc.save();
    }
    final headers = data.first;
    final rows = data.length > 1 ? data.sublist(1) : const <List<String>>[];
    final subtitle =
        widget.subtitle ?? DateTime.now().toString().split('.').first;
    final indic = await IndicPdfTable.warm(
      [headers, ...rows],
      extraTexts: [widget.fileName, subtitle],
      headerFontSize: 10,
      cellFontSize: 9,
      fontSizes: const [12, 18],
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              indic.text(
                widget.fileName,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
                asciiSafe: IndicPdfTable.pdfSafe,
              ),
              pw.SizedBox(height: 6),
              indic.text(
                subtitle,
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
                asciiSafe: IndicPdfTable.pdfSafe,
              ),
              pw.SizedBox(height: 16),
              IndicPdfTable.fromTextArray(
                cache: indic,
                headers: headers,
                data: rows,
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.green800,
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellAlignment: pw.Alignment.centerLeft,
              ),
            ],
          );
        },
      ),
    );
    return doc.save();
  }

  void _showSnackBar(
    String message, {
    bool isError = false,
    GlassyToastKind? kind,
  }) {
    GlassyToast.show(context, message, isError: isError, kind: kind);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.presentedAsDialog) {
      return ColoredBox(
        color: AppColors.card(context),
        child: Column(
          children: [
            _buildSplitHeader(),
            Expanded(child: _buildSplitBody()),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _buildHeader(),
            // Zoom for CSV (cell scale) and PDF (InteractiveViewer + buttons).
            if (!_isLoading && _errorMessage == null) _buildZoomControls(),
            Expanded(
              child: ColoredBox(
                color: AppColors.scaffold(context),
                child: _isLoading
                    ? _buildLoadingState()
                    : _errorMessage != null
                    ? _buildErrorState()
                    : widget.fileType == FilePreviewType.pdf
                    ? _buildPdfPreview()
                    : _buildCsvPreview(),
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  String get _previewTitle {
    final custom = widget.details?.title?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final name = widget.fileName.toLowerCase();
    if (name.contains('bill')) return 'Bill preview';
    if (name.contains('quotation')) return 'Quotation preview';
    if (name.contains('purchase')) return 'Purchase preview';
    return 'Report preview';
  }

  String get _previewSubtitle {
    final details = widget.details;
    final parts = <String>[];
    if (details?.documentNo != null && details!.documentNo!.isNotEmpty) {
      parts.add(details.documentNo!);
    }
    if (details?.dateLabel != null && details!.dateLabel!.isNotEmpty) {
      parts.add(details.dateLabel!);
    }
    if (parts.isEmpty && (widget.subtitle?.isNotEmpty ?? false)) {
      parts.add(widget.subtitle!);
    }
    if (parts.isEmpty) {
      parts.add(widget.fileName);
    }
    return parts.join(' · ');
  }

  Widget _buildSplitHeader() {
    final action = AppColors.action(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: action.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              widget.fileType == FilePreviewType.pdf
                  ? Icons.description_outlined
                  : Icons.table_chart_outlined,
              color: AppColors.actionBright(context),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _previewTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Poppins',
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _previewSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    color: AppColors.mutedText(context),
                    fontSize: 12,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
          if (_wideReport) ...[
            if (widget.customerPhone?.isNotEmpty ?? false) ...[
              _buildHeaderWhatsApp(),
              const SizedBox(width: 8),
            ],
            _buildPrintButton(inHeader: true),
            const SizedBox(width: 8),
            _buildDownloadButton(inHeader: true),
            const SizedBox(width: 12),
          ],
          if (widget.onViewPaymentQr != null) ...[
            Material(
              color: AppColors.chipFill(context),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onViewPaymentQr,
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.qr_code_2_rounded,
                    size: 20,
                    color: AppColors.actionBright(context),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Material(
            color: AppColors.chipFill(context),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => widget._closePreview(context),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Words beside the header icons need room; a narrow web window has none.
  bool get _headerHasLabels => MediaQuery.sizeOf(context).width >= 720;

  Widget _buildHeaderWhatsApp() {
    return Tooltip(
      message: 'WhatsApp',
      child: Material(
        color: AppColors.chipFill(context),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _isSharingWhatsApp ? null : _handleWhatsAppShare,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 18,
                color: AppTheme.paletteFF25D366,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrintButton({bool inHeader = false}) {
    final onPressed = _isPrinting ? null : _handlePrint;
    final icon = PrintingIcon(printing: _isPrinting, size: 18);
    final style = FilledButton.styleFrom(
      backgroundColor: AppColors.action(context),
      foregroundColor: AppTheme.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(inHeader ? 12 : 14),
      ),
    );
    if (inHeader && !_headerHasLabels) {
      return IconButton.filled(
        tooltip: 'Print',
        onPressed: onPressed,
        icon: icon,
        style: style,
      );
    }
    return SizedBox(
      height: inHeader ? 40 : 48,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(
          'Print',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w800,
            fontSize: inHeader ? 14 : 15,
          ),
        ),
        style: style,
      ),
    );
  }

  Widget _buildDownloadButton({bool inHeader = false}) {
    final onPressed = _isSharing ? null : _handleShare;
    final label = widget.fileType == FilePreviewType.pdf
        ? 'Download PDF'
        : 'Download CSV';
    final icon = _isSharing
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.action(context),
            ),
          )
        : const Icon(Icons.download_rounded, size: 18);
    final style = OutlinedButton.styleFrom(
      foregroundColor: AppColors.primaryText(context),
      side: BorderSide(color: AppColors.border(context)),
      backgroundColor: AppColors.chipFill(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(inHeader ? 12 : 14),
      ),
    );
    if (inHeader && !_headerHasLabels) {
      return IconButton.outlined(
        tooltip: label,
        onPressed: onPressed,
        icon: icon,
        style: style,
      );
    }
    return SizedBox(
      height: inHeader ? 40 : 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(
          label,
          style: const AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        style: style,
      ),
    );
  }

  Widget _buildSplitBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: _isPreviewExpanded ? 1 : 7, child: _buildPreviewPane()),
        if (!_isPreviewExpanded)
          SizedBox(width: 304, child: _buildDetailsPane()),
      ],
    );
  }

  Widget _buildPreviewPane() {
    final canvasColor = widget.fileType == FilePreviewType.pdf
        ? _pdfCanvasColor
        : AppColors.chipFill(context);
    return ColoredBox(
      color: canvasColor,
      child: Column(
        children: [
          _buildPreviewToolbar(),
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _errorMessage != null
                ? _buildErrorState()
                : widget.fileType == FilePreviewType.pdf
                ? _buildPdfPreview(showToolbar: false)
                : InteractiveViewer(
                    transformationController: _transformationController,
                    minScale: _minZoom,
                    maxScale: _maxZoom,
                    child: _buildCsvPreview(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewToolbar() {
    final muted = AppColors.mutedText(context);
    final text = AppColors.primaryText(context);
    final pages = _totalPages == 0 ? 1 : _totalPages;
    final pageChipLabel = widget.fileType == FilePreviewType.csv
        ? 'CSV'
        : (pages == 1 ? '1 page' : '$pages pages');
    final canZoomOut = _zoomLevel > _minZoom;
    final canZoomIn = _zoomLevel < _maxZoom;
    final canReset = (_zoomLevel - 1.0).abs() > 0.01;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.chipFill(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.description_outlined, size: 15, color: muted),
                const SizedBox(width: 6),
                Text(
                  pageChipLabel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: text,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.chipFill(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildZoomPillIcon(
                  Icons.remove_rounded,
                  onPressed: canZoomOut ? _zoomOut : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${(_zoomLevel * 100).round()}%',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                  ),
                ),
                _buildZoomPillIcon(
                  Icons.add_rounded,
                  onPressed: canZoomIn ? _zoomIn : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildToolbarIcon(
            Icons.restart_alt_rounded,
            onTap: canReset ? _resetZoom : null,
          ),
          const SizedBox(width: 4),
          _buildToolbarIcon(
            _wideReport
                ? Icons.info_outline_rounded
                : _isPreviewExpanded
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            onTap: () =>
                setState(() => _isPreviewExpanded = !_isPreviewExpanded),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarIcon(IconData icon, {VoidCallback? onTap}) {
    final enabled = onTap != null;
    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? AppColors.secondaryText(context)
                : AppColors.mutedText(context).withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsPane() {
    final details = widget.details;
    final typeLabel = widget.fileType == FilePreviewType.pdf ? 'PDF' : 'CSV';
    final sizeLabel = _getFileSizeString();
    final rows = <MapEntry<String, String>>[];

    void addRow(String label, String? value) {
      if (value == null || value.trim().isEmpty) return;
      rows.add(MapEntry(label, value.trim()));
    }

    final docLabel = widget.fileName.toLowerCase().contains('bill')
        ? 'Bill no'
        : 'Document';
    addRow(docLabel, details?.documentNo ?? _documentNoFromFileName());
    addRow('Date', details?.dateLabel ?? widget.subtitle);
    addRow('Customer', details?.customer);
    addRow('Items · Qty', details?.itemsQty);
    for (final extra in details?.extras ?? const <MapEntry<String, String>>[]) {
      addRow(extra.key, extra.value);
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(left: BorderSide(color: AppColors.border(context))),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final row in rows) ...[
                  _buildDetailRow(row.key, row.value),
                  const SizedBox(height: 14),
                ],
                if (details?.amount != null && details!.amount!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    details.amount!,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryText(context),
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  sizeLabel.isEmpty ? typeLabel : '$typeLabel · $sizeLabel',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
          if (!_wideReport) ...[
            const SizedBox(height: 12),
            _buildPrintButton(),
            const SizedBox(height: 10),
            _buildDownloadButton(),
          ],
          if (widget.onViewPaymentQr != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: widget.onViewPaymentQr,
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: const Text(
                  'Scan QR',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.action(context),
                  side: BorderSide(color: AppColors.action(context)),
                  backgroundColor: AppColors.accentSoft(context, 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
          if (!_wideReport &&
              widget.customerPhone != null &&
              widget.customerPhone!.isNotEmpty) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _isSharingWhatsApp ? null : _handleWhatsAppShare,
              icon: FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 16,
                color: AppTheme.paletteFF25D366,
              ),
              label: Text(
                'WhatsApp',
                style: AppTextStyle(
                  color: AppTheme.paletteFF25D366,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedText(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }

  String? _documentNoFromFileName() {
    final parts = widget.fileName.split(' - ');
    if (parts.length >= 2) return parts.sublist(1).join(' - ').trim();
    return null;
  }

  Widget _buildZoomControls() {
    final pages = widget.fileType == FilePreviewType.pdf
        ? (_totalPages == 0 ? 1 : _totalPages)
        : 1;
    final pageChipLabel = widget.fileType == FilePreviewType.csv
        ? 'CSV'
        : (pages == 1 ? '1 page' : '$pages pages');
    final muted = AppColors.mutedText(context);
    final text = AppColors.primaryText(context);
    final canZoomOut = _zoomLevel > _minZoom;
    final canZoomIn = _zoomLevel < _maxZoom;
    final canReset = (_zoomLevel - 1.0).abs() > 0.01;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border(context)),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.description_outlined, size: 16, color: muted),
                const SizedBox(width: 6),
                Text(
                  pageChipLabel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: text,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border(context)),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildZoomPillIcon(
                  Icons.remove_rounded,
                  onPressed: canZoomOut ? _zoomOut : null,
                ),
                GestureDetector(
                  onTap: canReset ? _resetZoom : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${(_zoomLevel * 100).round()}%',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: text,
                      ),
                    ),
                  ),
                ),
                _buildZoomPillIcon(
                  Icons.add_rounded,
                  onPressed: canZoomIn ? _zoomIn : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppTheme.transparent,
            child: InkWell(
              onTap: canReset ? _resetZoom : null,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.card(context),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Icon(
                  Icons.restart_alt_rounded,
                  size: 18,
                  color: canReset
                      ? AppColors.secondaryText(context)
                      : muted.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomPillIcon(IconData icon, {VoidCallback? onPressed}) {
    final enabled = onPressed != null;
    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? AppColors.primaryText(context)
                : AppColors.mutedText(context).withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final typeLabel = widget.fileType == FilePreviewType.pdf ? 'PDF' : 'CSV';
    return AppTopBar(
      title: widget.fileName,
      subtitle: widget.subtitle ?? '$typeLabel · ${_getFileSizeString()}',
      onBack: () => widget._closePreview(context),
      actions: [
        if (widget.onViewPaymentQr != null)
          AppTopBar.action(
            icon: Icons.qr_code_2_rounded,
            onTap: widget.onViewPaymentQr,
          ),
      ],
    );
  }

  String _getFileSizeString() {
    try {
      final bytes = widget.file?.lengthSync() ??
          widget.bytes?.length ??
          _pdfBytes?.length ??
          0;
      if (bytes < 1024) return '$bytes B';
      if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } catch (e) {
      return '';
    }
  }

  /// Quiet placeholder for the moment a bill is being built. The spinner only
  /// appears when that takes noticeably long, so a quick bill never shows it.
  Widget _buildBlankPaper() => ColoredBox(
    color: _pdfCanvasColor,
    child: Center(
      child: _spinnerDue
          ? SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.action(context),
              ),
            )
          : null,
    ),
  );

  Widget _buildLoadingState() {
    if (widget.source != null) return _buildBlankPaper();
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: CircularProgressIndicator(
              color: AppColors.accent(context),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Loading document...',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Please wait',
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

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(Icons.error_outline, color: AppTheme.red, size: 48),
            ),
            SizedBox(height: 20),
            Text(
              'Unable to load preview',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.accent(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'An unknown error occurred',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.mutedText(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _loadFile();
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action(context),
                foregroundColor: AppTheme.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfPreview({bool showToolbar = true}) {
    if (kIsWeb && _pdfBytes != null) {
      return buildWebPdfView(_pdfBytes!);
    }

    // The first page is shown while later ones are still being drawn.
    if (_isRenderingPdf && _renderedPages.isEmpty) {
      return widget.source != null
          ? _buildBlankPaper()
          : _buildPdfRenderingProgress();
    }

    if (_renderedPages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.picture_as_pdf_rounded,
                size: 48,
                color: AppTheme.orange700,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'PDF not rendered yet',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap to retry rendering',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isRenderingPdf = true;
                  _pagesRendered = 0;
                });
                _renderPdfPages();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action(context),
                foregroundColor: AppTheme.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Pinch-zoom must own gestures: a ListView inside InteractiveViewer steals
    // the scale gesture. Use constrained:false + Column so pinch zooms and
    // one-finger drag pans (scrolls) the document.
    final document = _wideReport ? _buildWideReportPages() : LayoutBuilder(
      builder: (context, constraints) {
        final pageChildren = <Widget>[
          for (var i = 0; i < _renderedPages.length; i++)
            _buildPdfPage(
              _renderedPages[i],
              i + 1,
              viewportWidth: constraints.maxWidth,
            ),
        ];

        final fittedChildren = widget.fitPage
            ? [
                for (final child in pageChildren)
                  SizedBox(
                    width: constraints.maxWidth,
                    height: constraints.maxHeight,
                    child: child,
                  ),
              ]
            : pageChildren;

        return InteractiveViewer(
          transformationController: _transformationController,
          minScale: _minZoom,
          maxScale: _maxZoom,
          // false = child keeps its size; pinch zooms, drag pans (scrolls).
          constrained: false,
          panEnabled: true,
          scaleEnabled: true,
          boundaryMargin: const EdgeInsets.all(120),
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: widget.fitPage ? 0 : 16,
                horizontal: widget.fitPage ? 0 : 12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: fittedChildren,
              ),
            ),
          ),
        );
      },
    );

    // The first page comes out like a receipt; a corrected copy of the same
    // document then replaces it without moving again.
    final pages = PaperFeed(child: document);

    // Keep the document canvas light in both themes so dark PDF ink stays readable
    // (same look as light theme). Chrome around the preview can still follow theme.
    if (!showToolbar) {
      return ColoredBox(color: _pdfCanvasColor, child: pages);
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            border: Border(bottom: BorderSide(color: AppColors.border(context))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context, 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 14,
                      color: AppColors.accent(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$_totalPages ${_totalPages == 1 ? 'page' : 'pages'}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '·  pinch to zoom',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ColoredBox(color: _pdfCanvasColor, child: pages),
        ),
      ],
    );
  }

  /// Report pages as wide as the window, one below the other. The mouse wheel
  /// scrolls down; the zoom buttons and a trackpad pinch change the page width.
  Widget _buildWideReportPages() {
    const gap = 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final first = _renderedPages.first.image;
        final portrait = first != null && first.height > first.width;
        final fitted = (constraints.maxWidth - gap * 2).clamp(
          120.0,
          portrait ? 1000.0 : 2000.0,
        );
        final pageWidth = fitted * _zoomLevel;
        final canvasWidth = pageWidth + gap * 2 > constraints.maxWidth
            ? pageWidth + gap * 2
            : constraints.maxWidth;
        return Listener(
          onPointerPanZoomStart: (_) => _pinchStartZoom = _zoomLevel,
          onPointerPanZoomUpdate: (event) {
            if ((event.scale - 1).abs() < 0.02) return;
            _zoomLevel = (_pinchStartZoom * event.scale).clamp(
              _minZoom,
              _maxZoom,
            );
            setState(_updateTransformationMatrix);
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: Scrollbar(
              controller: _pdfScrollController,
              child: Scrollbar(
                controller: _pdfSideScrollController,
                notificationPredicate: (notification) =>
                    notification.depth == 1,
                child: SingleChildScrollView(
                  controller: _pdfScrollController,
                  child: SingleChildScrollView(
                    controller: _pdfSideScrollController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: canvasWidth,
                      child: Column(
                        children: [
                          const SizedBox(height: gap),
                          for (var i = 0; i < _renderedPages.length; i++) ...[
                            _buildPaperImage(
                              _renderedPages[i],
                              i + 1,
                              fit: BoxFit.fitWidth,
                              width: pageWidth,
                            ),
                            const SizedBox(height: gap),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPdfRenderingProgress() {
    final progress = _totalPages > 0 ? _pagesRendered / _totalPages : 0.0;

    return Center(
      child: Container(
        margin: EdgeInsets.all(32),
        padding: EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated PDF icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.action(context).withValues(alpha: 0.1),
                    AppTheme.paletteFF2D6A4F.withValues(alpha: 0.1),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.picture_as_pdf_rounded,
                size: 40,
                color: AppColors.accent(context),
              ),
            ),
            SizedBox(height: 24),
            // Progress indicator
            SizedBox(
              width: 200,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _totalPages > 0 ? progress : null,
                      minHeight: 8,
                      backgroundColor: AppColors.border(context),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.action(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _totalPages > 0
                        ? 'Page $_pagesRendered of $_totalPages'
                        : _renderingStatus,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Rendering PDF...',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pdfPageError(int pageNumber) {
    return SizedBox(
      height: 200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: 32,
              color: AppTheme.grey400,
            ),
            const SizedBox(height: 8),
            Text(
              'Failed to load page $pageNumber',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaperImage(
    _PreviewPage page,
    int pageNumber, {
    required BoxFit fit,
    double? width,
    double? height,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _pdfPaperColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: _pdfPaperColor,
          child: page.image != null
              ? RawImage(
                  image: page.image,
                  fit: fit,
                  width: width,
                  height: height,
                  filterQuality: FilterQuality.medium,
                )
              : Image.memory(
                  page.png!,
                  fit: fit,
                  width: width,
                  height: height,
                  gaplessPlayback: true,
                  errorBuilder: (context, error, stackTrace) =>
                      _pdfPageError(pageNumber),
                ),
        ),
      ),
    );
  }

  Widget _buildPdfPage(
    _PreviewPage page,
    int pageNumber, {
    double? viewportWidth,
  }) {
    Widget paperImage({required BoxFit fit, double? width, double? height}) =>
        _buildPaperImage(
          page,
          pageNumber,
          fit: fit,
          width: width,
          height: height,
        );

    if (widget.fitPage) {
      final hideFooter = widget.presentedAsDialog;
      return Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, hideFooter ? 16 : 12),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Zoom is applied by InteractiveViewer; keep page fitted.
                  return Center(
                    child: paperImage(
                      fit: BoxFit.contain,
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                    ),
                  );
                },
              ),
            ),
            if (!hideFooter) ...[
              const SizedBox(height: 8),
              Text(
                'Page $pageNumber of $_totalPages',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final pageWidth = viewportWidth != null
        ? (viewportWidth - 24).clamp(120.0, 4000.0)
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          paperImage(fit: BoxFit.fitWidth, width: pageWidth),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: const BoxDecoration(
              color: AppTheme.grey100,
              border: Border(top: BorderSide(color: AppTheme.grey300)),
            ),
            child: Center(
              child: Text(
                'Page $pageNumber of $_totalPages',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCsvPreview() {
    if (_csvData == null || _csvData!.isEmpty) {
      return Center(
        child: Text(
          'No data to display',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.mutedText(context),
          ),
        ),
      );
    }

    final headers = _csvData!.isNotEmpty ? _csvData![0] : <String>[];
    final dataRows = _csvData!.length > 1
        ? _csvData!.sublist(1)
        : <List<String>>[];
    final columnCount = headers.length;

    return Container(
      margin: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Excel-style toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.paletteFF217346, // Excel green
                border: Border(
                  bottom: BorderSide(color: AppTheme.paletteFF185C37),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.grid_on,
                      color: AppTheme.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.fileName,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${dataRows.length} rows × $columnCount columns',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: AppColors.card(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Sheet indicator
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.table_rows_outlined,
                          size: 14,
                          color: AppTheme.paletteFF217346,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Sheet1',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.paletteFF217346,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Excel-style spreadsheet
            Expanded(child: _buildExcelGrid(headers, dataRows, columnCount)),
          ],
        ),
      ),
    );
  }

  Widget _buildExcelGrid(
    List<String> headers,
    List<List<String>> dataRows,
    int columnCount,
  ) {
    final double rowNumberWidth = 50.0 * _zoomLevel;
    final double cellWidth = 120.0 * _zoomLevel;
    final double cellHeight = 32.0 * _zoomLevel;
    final double headerHeight = 28.0 * _zoomLevel;
    final double fontSize = 11.0 * _zoomLevel;
    final double headerFontSize = 11.0 * _zoomLevel;
    final double padding = 8.0 * _zoomLevel;

    final scrollControllerH = ScrollController();
    final scrollControllerV = ScrollController();

    return Column(
      children: [
        // Column letters header (A, B, C...)
        SizedBox(
          height: headerHeight,
          child: Row(
            children: [
              // Top-left corner cell
              Container(
                width: rowNumberWidth,
                height: headerHeight,
                decoration: BoxDecoration(
                  color: AppTheme.paletteFFE7E6E6,
                  border: Border(
                    right: BorderSide(color: AppTheme.paletteFFB4B4B4),
                    bottom: BorderSide(color: AppTheme.paletteFFB4B4B4),
                  ),
                ),
              ),
              // Column letters
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollControllerH,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(columnCount, (index) {
                      return Container(
                        width: cellWidth,
                        height: headerHeight,
                        decoration: BoxDecoration(
                          color: AppTheme.paletteFFE7E6E6,
                          border: Border(
                            right: BorderSide(color: AppTheme.paletteFFB4B4B4),
                            bottom: BorderSide(color: AppTheme.paletteFFB4B4B4),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _getColumnLetter(index),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: headerFontSize,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.paletteFF444444,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Data rows with row numbers
        Expanded(
          child: Row(
            children: [
              // Row numbers column (fixed)
              SizedBox(
                width: rowNumberWidth,
                child: ListView.builder(
                  controller: scrollControllerV,
                  itemCount: dataRows.length + 1, // +1 for header row
                  itemBuilder: (context, rowIndex) {
                    return Container(
                      width: rowNumberWidth,
                      height: cellHeight,
                      decoration: BoxDecoration(
                        color: AppTheme.paletteFFE7E6E6,
                        border: Border(
                          right: BorderSide(color: AppTheme.paletteFFB4B4B4),
                          bottom: BorderSide(color: AppTheme.paletteFFD4D4D4),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${rowIndex + 1}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: fontSize,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.paletteFF444444,
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Data cells
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollUpdateNotification) {
                      scrollControllerH.jumpTo(notification.metrics.pixels);
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: cellWidth * columnCount,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification is ScrollUpdateNotification) {
                            scrollControllerV.jumpTo(
                              notification.metrics.pixels,
                            );
                          }
                          return false;
                        },
                        child: ListView.builder(
                          itemCount: dataRows.length + 1, // +1 for header row
                          itemBuilder: (context, rowIndex) {
                            final isHeader = rowIndex == 0;
                            final rowData = isHeader
                                ? headers
                                : dataRows[rowIndex - 1];
                            final isEvenRow = rowIndex % 2 == 0;

                            return SizedBox(
                              height: cellHeight,
                              child: Row(
                                children: List.generate(columnCount, (
                                  colIndex,
                                ) {
                                  final cellData = colIndex < rowData.length
                                      ? rowData[colIndex]
                                      : '';
                                  return Container(
                                    width: cellWidth,
                                    height: cellHeight,
                                    decoration: BoxDecoration(
                                      color: isHeader
                                          ? AppTheme.paletteFFF3F3F3
                                          : isEvenRow
                                          ? AppTheme.white
                                          : AppTheme.grey50,
                                      border: Border(
                                        right: BorderSide(
                                          color: AppColors.border(context),
                                        ),
                                        bottom: BorderSide(
                                          color: AppColors.border(context),
                                        ),
                                      ),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: padding,
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      cellData,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: fontSize,
                                        fontWeight: isHeader
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                        color: isHeader
                                            ? AppColors.actionBright(context)
                                            : AppTheme.paletteFF333333,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Bottom status bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.chipFill(context),
            border: Border(top: BorderSide(color: AppTheme.paletteFFD4D4D4)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 14,
                color: AppTheme.green700,
              ),
              const SizedBox(width: 6),
              Text(
                'Ready',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.mutedText(context),
                ),
              ),
              const Spacer(),
              Text(
                'Σ Sum: ${dataRows.length} rows',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.mutedText(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _getColumnLetter(int index) {
    String result = '';
    int temp = index;
    while (temp >= 0) {
      result = String.fromCharCode(65 + (temp % 26)) + result;
      temp = (temp ~/ 26) - 1;
    }
    return result;
  }

  Widget _buildBottomBar() {
    final hasCustomerPhone =
        widget.customerPhone != null && widget.customerPhone!.isNotEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        10,
        12,
        MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(top: BorderSide(color: AppColors.border(context))),
      ),
      child: Row(
        children: [
          if (widget.onViewPaymentQr != null)
            Expanded(
              child: _buildBottomAction(
                icon: Icons.qr_code_2_rounded,
                label: 'QR',
                isLoading: false,
                onPressed: widget.onViewPaymentQr!,
              ),
            ),
          Expanded(
            child: _buildBottomAction(
              icon: Icons.share_rounded,
              label: 'Share',
              isLoading: _isSharing,
              onPressed: _handleShare,
            ),
          ),
          Expanded(
            child: _buildBottomAction(
              iconWidget: const FaIcon(FontAwesomeIcons.whatsapp, size: 22),
              label: hasCustomerPhone ? 'Send' : 'WhatsApp',
              isLoading: _isSharingWhatsApp,
              onPressed: _handleWhatsAppShare,
              accentColor: AppTheme.paletteFF25D366,
            ),
          ),
          Expanded(
            child: _buildBottomAction(
              iconWidget: PrintingIcon(printing: _isPrinting),
              label: 'Print',
              isLoading: false,
              onPressed: _handlePrint, // Ignores taps while it prints.
              isPrimary: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction({
    IconData? icon,
    Widget? iconWidget,
    required String label,
    required bool isLoading,
    required VoidCallback onPressed,
    bool isPrimary = false,
    Color? accentColor,
  }) {
    final Color fg = isPrimary
        ? AppTheme.white
        : (accentColor ?? AppColors.action(context));
    final Color bg = isPrimary
        ? AppColors.action(context)
        : AppColors.chipFill(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                else if (iconWidget != null)
                  IconTheme(
                    data: IconThemeData(color: fg, size: 22),
                    child: iconWidget,
                  )
                else
                  Icon(icon, size: 22, color: fg),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    height: 1.1,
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

// File type for preview
enum FilePreviewType { pdf, csv }
