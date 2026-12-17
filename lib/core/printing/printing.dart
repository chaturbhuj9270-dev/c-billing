// Core printing module for POS thermal printers This module provides ESC/POS thermal printer support for: - Bluetooth printers - 58mm and 80mm paper sizes - Bill formatting with s...
library;

// Models
export 'models/print_bill_data.dart';
export 'models/printer_models.dart';

// Formatters
export 'formatters/esc_pos_bill_formatter.dart';

// Services
export 'services/pos_printer_service.dart';
export 'services/pdf_bill_service.dart';

// Shared report / invoice branding footer
export 'report_branding_footer.dart';

// UPI payment QR helpers (Scan QR + printed bills)
export 'upi_payment_uri.dart';
