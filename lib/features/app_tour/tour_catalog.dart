import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../common_widgets/glassy_bottom_nav_bar.dart';
import '../../core/services/two_step_verification_service.dart';
import '../../core/access/app_module.dart';
import '../../core/ui/owner_settings_gate.dart';
import '../billing/presentation/pages/bill_report_settings_page.dart';
import '../billing/presentation/pages/bill_settings_page.dart';
import '../dashboard/presentation/widgets/web_side_menu.dart';
import '../event_order/presentation/pages/event_order_settings_page.dart';
import '../inventory_management/presentation/pages/barcode_settings_page.dart';
import '../inventory_management/presentation/pages/product_settings_page.dart';
import '../inventory_management/presentation/pages/purchase_report_settings_page.dart';
import '../inventory_management/presentation/pages/purchase_settings_page.dart';
import '../inventory_management/presentation/pages/stock_report_settings_page.dart';
import '../quotation/presentation/pages/quotation_settings_page.dart';
import 'tour_models.dart';

/// All tours, in the order in which a new shop needs them.
/// Keep the texts short and in everyday words: one idea per step.
class TourCatalog {
  static TourModule? byId(String id) {
    for (final tour in all) {
      if (tour.id == id) return tour;
    }
    return null;
  }

  static TourModule? byShellIndex(int index) {
    final module = AppModule.fromShellIndex(index);
    if (module == null) return null;
    if (module == AppModule.profile || module == AppModule.password) {
      return byId('account');
    }
    return byId(module.key);
  }

  static final List<TourModule> all = [
    _start,
    _shop,
    _products,
    _purchase,
    _stock,
    _billing,
    _invoices,
    _customers,
    _dashboard,
    _orders,
    _quotations,
    _barcode,
    _purchaseReturn,
    _suppliers,
    _companies,
    _expenses,
    _reports,
    _gst,
    _employees,
    _account,
  ];

  static final _billSettings = TourPlace.settings(
    'bill_settings',
    () => const OwnerSettingsGate(child: BillSettingsPage()),
  );
  static final _billColumns = TourPlace.settings(
    'bill_columns',
    () => const BillReportSettingsPage(),
  );
  /// Lists of the web and desktop app.
  static const _tableTitle = TourText(
    'The Table',
    'तालिका',
    'तक्ता',
  );
  static final _purchaseSettings = TourPlace.settings(
    'purchase_settings',
    () => const OwnerSettingsGate(child: PurchaseSettingsPage()),
  );
  static final _purchaseColumns = TourPlace.settings(
    'purchase_columns',
    () => const PurchaseReportSettingsPage(),
  );
  static final _stockColumns = TourPlace.settings(
    'stock_columns',
    () => const StockReportSettingsPage(),
  );
  static final _productSettings = TourPlace.settings(
    'product_settings',
    () => const ProductSettingsPage(),
  );
  static final _barcodeSettings = TourPlace.settings(
    'barcode_settings',
    () => const BarcodeSettingsPage(),
  );
  static final _orderSettings = TourPlace.settings(
    'order_settings',
    () => const EventOrderSettingsPage(),
  );
  static final _quotationSettings = TourPlace.settings(
    'quotation_settings',
    () => const QuotationSettingsPage(),
  );

  // ---------------------------------------------------------------- Start
  static final _start = TourModule(
    id: 'start',
    icon: Icons.rocket_launch_rounded,
    name: const TourText('Start Here', 'यहां से शुरू करें', 'इथून सुरुवात करा'),
    about: const TourText(
      'Menu, Pages And First Steps',
      'मेनू, पेज और पहले कदम',
      'मेनू, पेज आणि पहिली पावले',
    ),
    steps: [
      const TourStep(
        Icons.waving_hand_rounded,
        TourText('Welcome', 'स्वागत है', 'स्वागत आहे'),
        TourText(
          'Your shop works in four steps. Add your products, enter what you buy, make bills, and collect the money. The app does the counting for you.',
          'आपकी दुकान चार कदमों में चलती है। उत्पाद जोड़ें, खरीद लिखें, बिल बनाएं और पैसे लें। हिसाब ऐप खुद रखता है।',
          'तुमचे दुकान चार पायऱ्यांत चालते. उत्पादने जोडा, खरेदी लिहा, बिल बनवा आणि पैसे घ्या. हिशोब ॲप स्वतः ठेवते.',
        ),
        flow: [
          (
            Icons.inventory_2_rounded,
            TourText('Products', 'उत्पाद', 'उत्पादने'),
          ),
          (Icons.shopping_cart_rounded, TourText('Purchase', 'खरीद', 'खरेदी')),
          (Icons.receipt_long_rounded, TourText('Bill', 'बिल', 'बिल')),
          (Icons.currency_rupee_rounded, TourText('Money', 'पैसे', 'पैसे')),
        ],
      ),
      const TourStep(
        Icons.menu_rounded,
        TourText('This Is Your Menu', 'यह आपका मेनू है', 'हा तुमचा मेनू आहे'),
        TourText(
          'Press a name to open that part of the app. The coloured one is open now.',
          'किसी नाम को दबाएं और वह हिस्सा खुल जाएगा। जो रंगीन है वह अभी खुला है।',
          'नाव दाबा आणि तो भाग उघडेल. जो रंगीत आहे तो आता उघडा आहे.',
        ),
        spots: [TourSpot.type(WebSideMenu), TourSpot.type(GlassyBottomNavBar)],
      ),
      const TourStep(
        Icons.apps_rounded,
        TourText('More Modules', 'और मॉड्यूल', 'आणखी मॉड्यूल'),
        TourText(
          'Invoices, Products, Orders, Suppliers, Expenses, Reports and My GST are inside this button.',
          'बिल, उत्पाद, ऑर्डर, आपूर्तिकर्ता, खर्च, रिपोर्ट और मेरा GST इस बटन के अंदर हैं।',
          'बिले, उत्पादने, ऑर्डर, पुरवठादार, खर्च, अहवाल आणि माझा GST या बटणात आहेत.',
        ),
        spots: [TourSpot.icon(Icons.apps_rounded)],
        on: TourOn.phone,
        opens: true,
      ),
      const TourStep(
        Icons.more_vert_rounded,
        TourText('Page Options', 'पेज के विकल्प', 'पेजचे पर्याय'),
        TourText(
          'Download, settings, language and help of the open page are here.',
          'खुले पेज का डाउनलोड, सेटिंग्स, भाषा और मदद यहां हैं।',
          'उघड्या पेजचे डाउनलोड, सेटिंग्ज, भाषा आणि मदत इथे आहेत.',
        ),
        spots: [TourSpot.icon(Icons.more_vert_rounded)],
        on: TourOn.phone,
        opens: true,
      ),
      TourStep(
        Icons.tune_rounded,
        const TourText('Page Buttons', 'पेज के बटन', 'पेजची बटणे'),
        const TourText(
          'The buttons at the top right belong to the open page: download, settings and columns of its report.',
          'ऊपर दाईं ओर के बटन खुले पेज के हैं: डाउनलोड, सेटिंग्स और रिपोर्ट के कॉलम।',
          'वर उजवीकडील बटणे उघड्या पेजची आहेत: डाउनलोड, सेटिंग्ज आणि अहवालाचे कॉलम.',
        ),
        spots: [
          TourSpot.text((t) => [t.settings]),
        ],
        on: TourOn.desktop,
      ),
      const TourStep(
        Icons.account_circle_rounded,
        TourText('Your Account', 'आपका खाता', 'तुमचे खाते'),
        TourText(
          'Press here for shop details, employees, language, theme and logout.',
          'दुकान विवरण, कर्मचारी, भाषा, थीम और लॉगआउट के लिए यहां दबाएं।',
          'दुकान तपशील, कर्मचारी, भाषा, थीम आणि लॉगआउटसाठी इथे दाबा.',
        ),
        spots: [
          TourSpot.key(ValueKey('web-account-menu')),
          TourSpot.image('assets/images/app_logo.png'),
        ],
      ),
      const TourStep(
        Icons.help_rounded,
        TourText('Help On Every Page', 'हर पेज पर मदद', 'प्रत्येक पेजवर मदत'),
        TourText(
          'Forgot what a page does? Press the question mark. The tour of that page starts again.',
          'भूल गए कि पेज क्या करता है? प्रश्न चिह्न दबाएं। उस पेज का टूर फिर शुरू होगा।',
          'पेज काय करते ते विसरलात? प्रश्नचिन्ह दाबा. त्या पेजचा टूर पुन्हा सुरू होईल.',
        ),
        spots: [TourSpot.key(ValueKey('app-tour-help'))],
        on: TourOn.desktop,
      ),
      const TourStep(
        Icons.help_rounded,
        TourText('Help On Every Page', 'हर पेज पर मदद', 'प्रत्येक पेजवर मदत'),
        TourText(
          'Forgot what a page does? Press the three dots, then Show Tour Of This Page. All other pages have a question mark at the top.',
          'भूल गए कि पेज क्या करता है? तीन बिंदु दबाएं, फिर इस पेज का टूर दिखाएं। बाकी सभी पेज पर ऊपर प्रश्न चिह्न है।',
          'पेज काय करते ते विसरलात? तीन ठिपके दाबा, मग या पेजचा टूर दाखवा. इतर सर्व पेजवर वर प्रश्नचिन्ह आहे.',
        ),
        spots: [TourSpot.icon(Icons.more_vert_rounded)],
        on: TourOn.phone,
      ),
      const TourStep(
        Icons.flag_rounded,
        TourText('Do This First', 'सबसे पहले यह करें', 'सर्वात आधी हे करा'),
        TourText(
          'Fill in Shop Details. Add your products. Add one purchase, so that the stock is counted. Then make your first bill.',
          'दुकान विवरण भरें। उत्पाद जोड़ें। एक खरीद जोड़ें, ताकि स्टॉक गिना जाए। फिर अपना पहला बिल बनाएं।',
          'दुकान तपशील भरा. उत्पादने जोडा. एक खरेदी जोडा, म्हणजे स्टॉक मोजला जाईल. मग पहिले बिल बनवा.',
        ),
        flow: [
          (Icons.storefront_rounded, TourText('Shop', 'दुकान', 'दुकान')),
          (
            Icons.inventory_2_rounded,
            TourText('Products', 'उत्पाद', 'उत्पादने'),
          ),
          (Icons.shopping_cart_rounded, TourText('Purchase', 'खरीद', 'खरेदी')),
          (Icons.receipt_long_rounded, TourText('Bill', 'बिल', 'बिल')),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Shop
  static final _shop = TourModule(
    id: 'shop',
    module: AppModule.shop,
    icon: Icons.storefront_rounded,
    name: const TourText('Shop Details', 'दुकान विवरण', 'दुकान तपशील'),
    about: const TourText(
      'Name, GST, Bank And Logo On Your Bills',
      'बिल पर नाम, GST, बैंक और लोगो',
      'बिलावर नाव, GST, बँक आणि लोगो',
    ),
    steps: [
      const TourStep(
        Icons.storefront_rounded,
        TourText(
          'Your Shop On Every Bill',
          'हर बिल पर आपकी दुकान',
          'प्रत्येक बिलावर तुमचे दुकान',
        ),
        TourText(
          'What you fill in here is printed on your bills. Do it once, change it any time.',
          'यहां जो भरेंगे वही बिल पर छपेगा। एक बार भरें, कभी भी बदलें।',
          'इथे जे भराल तेच बिलावर छापले जाते. एकदा भरा, कधीही बदला.',
        ),
        flow: [
          (Icons.edit_rounded, TourText('Fill In', 'भरें', 'भरा')),
          (Icons.save_rounded, TourText('Save', 'सेव करें', 'सेव्ह करा')),
          (Icons.receipt_long_rounded, TourText('On Bill', 'बिल पर', 'बिलावर')),
        ],
      ),
      TourStep(
        Icons.badge_rounded,
        const TourText('Shop And Owner', 'दुकान और मालिक', 'दुकान आणि मालक'),
        const TourText(
          'Write the shop name and the owner name. Boxes with a star must be filled.',
          'दुकान और मालिक का नाम लिखें। तारे वाले खाने भरना जरूरी है।',
          'दुकानाचे आणि मालकाचे नाव लिहा. तारा असलेले रकाने भरणे आवश्यक आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.shopInformation], card: true),
        ],
      ),
      TourStep(
        Icons.call_rounded,
        const TourText('Phone And Address', 'फोन और पता', 'फोन आणि पत्ता'),
        const TourText(
          'Customers see this on the bill, so they can call you or find the shop.',
          'ग्राहक इसे बिल पर देखते हैं, ताकि फोन कर सकें या दुकान ढूंढ सकें।',
          'ग्राहक हे बिलावर पाहतात, म्हणजे फोन करू शकतात किंवा दुकान शोधू शकतात.',
        ),
        spots: [
          TourSpot.text((t) => [t.contactInformation], card: true),
        ],
      ),
      TourStep(
        Icons.receipt_rounded,
        const TourText(
          'GST And Shop Type',
          'GST और दुकान का प्रकार',
          'GST आणि दुकानाचा प्रकार',
        ),
        const TourText(
          'Enter the GST number if you have one. Choose the shop type. Medical adds batch, expiry and prescription fields.',
          'GST नंबर हो तो भरें। दुकान का प्रकार चुनें। मेडिकल चुनने पर बैच, एक्सपायरी और पर्ची के खाने जुड़ते हैं।',
          'GST नंबर असेल तर भरा. दुकानाचा प्रकार निवडा. मेडिकल निवडल्यास बॅच, एक्सपायरी आणि प्रिस्क्रिप्शनचे रकाने मिळतात.',
        ),
        spots: [
          TourSpot.text((t) => [t.businessInformation], card: true),
        ],
      ),
      TourStep(
        Icons.qr_code_2_rounded,
        const TourText('Bank And UPI ID', 'बैंक और UPI ID', 'बँक आणि UPI ID'),
        const TourText(
          'The UPI ID makes the payment QR. Without it the app cannot show a QR to your customer.',
          'UPI ID से भुगतान का QR बनता है। इसके बिना ऐप ग्राहक को QR नहीं दिखा सकता।',
          'UPI ID मुळे पेमेंट QR तयार होतो. त्याशिवाय ॲप ग्राहकाला QR दाखवू शकत नाही.',
        ),
        spots: [
          TourSpot.text((t) => [t.bankDetails], card: true),
        ],
      ),
      TourStep(
        Icons.brush_rounded,
        const TourText(
          'Logo And Signature',
          'लोगो और हस्ताक्षर',
          'लोगो आणि सही',
        ),
        const TourText(
          'Add your logo and draw your signature. Both are printed on the bill.',
          'अपना लोगो जोड़ें और हस्ताक्षर बनाएं। दोनों बिल पर छपते हैं।',
          'तुमचा लोगो जोडा आणि सही काढा. दोन्ही बिलावर छापले जातात.',
        ),
        spots: [
          TourSpot.text((t) => ['Branding'], card: true),
        ],
      ),
      TourStep(
        Icons.gavel_rounded,
        const TourText('Terms On The Bill', 'बिल की शर्तें', 'बिलावरील अटी'),
        const TourText(
          'Write your rules here, for example: Goods once sold are not taken back.',
          'अपने नियम यहां लिखें, जैसे: बिका हुआ माल वापस नहीं होगा।',
          'तुमचे नियम इथे लिहा, उदा.: विकलेला माल परत घेतला जाणार नाही.',
        ),
        spots: [
          TourSpot.text((t) => ['Terms & Conditions'], card: true),
        ],
      ),
      TourStep(
        Icons.save_rounded,
        const TourText(
          'Do Not Forget To Save',
          'सेव करना न भूलें',
          'सेव्ह करायला विसरू नका',
        ),
        const TourText(
          'Press Save Shop Details at the end. The next bill uses the new details.',
          'अंत में दुकान विवरण सेव करें। अगला बिल नए विवरण के साथ छपेगा।',
          'शेवटी दुकान तपशील सेव्ह करा. पुढचे बिल नवीन तपशिलांसह छापले जाईल.',
        ),
        spots: [
          TourSpot.text((t) => [t.saveShopDetails]),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Products
  static final _products = TourModule(
    id: 'products',
    module: AppModule.products,
    icon: Icons.inventory_2_rounded,
    name: const TourText('Products', 'उत्पाद', 'उत्पादने'),
    about: const TourText(
      'The List Of Everything You Sell',
      'आप जो भी बेचते हैं उसकी सूची',
      'तुम्ही जे विकता त्याची यादी',
    ),
    steps: [
      const TourStep(
        Icons.inventory_2_rounded,
        TourText(
          'What Is A Product?',
          'उत्पाद क्या है?',
          'उत्पादन म्हणजे काय?',
        ),
        TourText(
          'Everything you sell is a product with a name, a price and a code. Add it once, then use it in every bill.',
          'आप जो बेचते हैं वह उत्पाद है: नाम, कीमत और कोड के साथ। एक बार जोड़ें, हर बिल में उपयोग करें।',
          'तुम्ही जे विकता ते उत्पादन आहे: नाव, किंमत आणि कोडसह. एकदा जोडा, प्रत्येक बिलात वापरा.',
        ),
        flow: [
          (
            Icons.add_box_rounded,
            TourText('Add Once', 'एक बार जोड़ें', 'एकदा जोडा'),
          ),
          (
            Icons.qr_code_scanner_rounded,
            TourText('Scan', 'स्कैन करें', 'स्कॅन करा'),
          ),
          (
            Icons.receipt_long_rounded,
            TourText('In The Bill', 'बिल में', 'बिलात'),
          ),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Add A Product', 'उत्पाद जोड़ें', 'उत्पादन जोडा'),
        const TourText(
          'Press Add Product. Write the name, code, unit and sale price. GST, HSN and barcode are there too if you need them.',
          'उत्पाद जोड़ें दबाएं। नाम, कोड, यूनिट और बिक्री मूल्य लिखें। जरूरत हो तो GST, HSN और बारकोड भी हैं।',
          'उत्पादन जोडा दाबा. नाव, कोड, युनिट आणि विक्री किंमत लिहा. गरज असल्यास GST, HSN आणि बारकोडही आहेत.',
        ),
        spots: [
          TourSpot.text((t) => [t.addProduct]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find A Product', 'उत्पाद ढूंढें', 'उत्पादन शोधा'),
        const TourText(
          'Type a few letters of the name or the code. The list gets shorter while you type.',
          'नाम या कोड के कुछ अक्षर लिखें। लिखते ही सूची छोटी होती जाती है।',
          'नाव किंवा कोडची काही अक्षरे लिहा. लिहिताना यादी लहान होत जाते.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchProducts]),
        ],
      ),
      TourStep(
        Icons.account_tree_rounded,
        const TourText(
          'Two Kinds Of Lists',
          'दो तरह की सूची',
          'दोन प्रकारच्या याद्या',
        ),
        const TourText(
          'Flat View shows every product. Grouped View puts the same products together, for example all sizes of one shirt.',
          'Flat View हर उत्पाद दिखाता है। Grouped View एक जैसे उत्पाद साथ रखता है, जैसे एक शर्ट के सभी साइज।',
          'Flat View प्रत्येक उत्पादन दाखवते. Grouped View सारखी उत्पादने एकत्र ठेवते, उदा. एका शर्टचे सर्व साइज.',
        ),
        spots: [
          TourSpot.text((t) => ['Grouped View']),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press a heading to sort, for example Stock. Right-click a row for more. Columns hides what you do not need.',
          'क्रम बदलने के लिए शीर्षक दबाएं, जैसे स्टॉक। और विकल्पों के लिए पंक्ति पर राइट-क्लिक करें। कॉलम से गैर-जरूरी चीजें छिपाएं।',
          'क्रम बदलण्यासाठी शीर्षक दाबा, उदा. साठा. आणखी पर्यायांसाठी ओळीवर राइट-क्लिक करा. कॉलम मधून नको ते लपवा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('product-table-columns'))],
      ),
      const TourStep(
        Icons.touch_app_rounded,
        TourText('Open A Product', 'उत्पाद खोलें', 'उत्पादन उघडा'),
        TourText(
          'Press a product in the list to see its stock and prices, or to change it.',
          'सूची में उत्पाद दबाएं: उसका स्टॉक और कीमत देखें या बदलें।',
          'यादीतील उत्पादन दाबा: त्याचा स्टॉक आणि किंमत पाहा किंवा बदला.',
        ),
        spots: [TourSpot.line()],
        opens: true,
      ),
      const TourStep(
        CupertinoIcons.barcode,
        TourText('Print Barcodes', 'बारकोड छापें', 'बारकोड छापा'),
        TourText(
          'This button opens the barcode page. Print stickers and scan them while billing.',
          'यह बटन बारकोड पेज खोलता है। स्टिकर छापें और बिल बनाते समय स्कैन करें।',
          'हे बटण बारकोड पेज उघडते. स्टिकर छापा आणि बिल बनवताना स्कॅन करा.',
        ),
        spots: [
          TourSpot.icon(CupertinoIcons.barcode),
          TourSpot.icon(Icons.barcode_reader),
        ],
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText(
          'Settings: Your Own Fields',
          'सेटिंग्स: अपने खाने',
          'सेटिंग्ज: तुमचे स्वतःचे रकाने',
        ),
        const TourText(
          'Need more than name and price? Press Add Column and make your own field, for example Material or Rack.',
          'नाम और कीमत से ज्यादा चाहिए? कॉलम जोड़ें और अपना खाना बनाएं, जैसे Material या Rack।',
          'नाव आणि किंमतीपेक्षा जास्त हवे? कॉलम जोडा आणि स्वतःचा रकाना बनवा, उदा. Material किंवा Rack.',
        ),
        place: _productSettings,
        spots: [
          TourSpot.text((t) => [t.addColumn, 'Add Column', 'Add First Column']),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Purchase
  static final _purchase = TourModule(
    id: 'purchase',
    module: AppModule.purchase,
    icon: Icons.shopping_cart_rounded,
    name: const TourText('Purchase', 'खरीद', 'खरेदी'),
    about: const TourText(
      'Goods You Buy For The Shop',
      'दुकान के लिए खरीदा माल',
      'दुकानासाठी खरेदी केलेला माल',
    ),
    steps: [
      const TourStep(
        Icons.shopping_cart_rounded,
        TourText(
          'Why Enter Purchases?',
          'खरीद क्यों लिखें?',
          'खरेदी का लिहायची?',
        ),
        TourText(
          'A purchase adds goods to your stock and tells the app what they cost. That is how it knows your profit.',
          'खरीद से माल स्टॉक में जुड़ता है और ऐप को लागत पता चलती है। इसी से वह आपका लाभ जानता है।',
          'खरेदीमुळे माल स्टॉकमध्ये जोडला जातो आणि ॲपला किंमत कळते. त्यावरून ते तुमचा नफा सांगते.',
        ),
        flow: [
          (
            Icons.local_shipping_rounded,
            TourText('Supplier', 'आपूर्तिकर्ता', 'पुरवठादार'),
          ),
          (Icons.shopping_cart_rounded, TourText('Purchase', 'खरीद', 'खरेदी')),
          (
            Icons.warehouse_rounded,
            TourText('Stock Up', 'स्टॉक बढ़ा', 'स्टॉक वाढला'),
          ),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Add A Purchase', 'खरीद जोड़ें', 'खरेदी जोडा'),
        const TourText(
          'Press here, choose the supplier, then add products with quantity and price. Save, and the stock goes up.',
          'यहां दबाएं, आपूर्तिकर्ता चुनें, फिर मात्रा और कीमत के साथ उत्पाद जोड़ें। सेव करें और स्टॉक बढ़ जाएगा।',
          'इथे दाबा, पुरवठादार निवडा, मग प्रमाण आणि किंमतीसह उत्पादने जोडा. सेव्ह करा आणि स्टॉक वाढेल.',
        ),
        spots: [
          TourSpot.text((t) => [t.addPurchase]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.payments_rounded,
        const TourText(
          'Total Of Purchases',
          'खरीद का कुल',
          'खरेदीची एकूण रक्कम',
        ),
        const TourText(
          'This is the value of the purchases in the list below.',
          'यह नीचे की सूची की सभी खरीद का मूल्य है।',
          'खालील यादीतील सर्व खरेदीचे हे मूल्य आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.totalValue], card: true),
        ],
      ),
      TourStep(
        Icons.filter_alt_rounded,
        const TourText(
          'Show What You Need',
          'जो चाहिए वही देखें',
          'हवे तेच पाहा',
        ),
        const TourText(
          'Choose today, this month, this year, your own dates or one supplier.',
          'आज, यह महीना, यह साल, अपनी तारीखें या एक आपूर्तिकर्ता चुनें।',
          'आज, हा महिना, हे वर्ष, तुमच्या तारखा किंवा एक पुरवठादार निवडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.today, 'Today']),
          TourSpot.text((t) => [t.supplier, 'Supplier']),
        ],
      ),
      const TourStep(
        Icons.search_rounded,
        TourText('Find A Purchase', 'खरीद खोजें', 'खरेदी शोधा'),
        TourText(
          'Type a product or company. The list, the totals and the report then show only those purchases.',
          'उत्पाद या कंपनी लिखें। फिर सूची, कुल और रिपोर्ट में सिर्फ वही खरीद दिखेंगी।',
          'उत्पादन किंवा कंपनी लिहा. मग यादी, एकूण आणि अहवालात फक्त तीच खरेदी दिसेल.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('purchase-table-search'))],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        TourText('The Purchase Table', 'खरीद की तालिका', 'खरेदीचा तक्ता'),
        TourText(
          'Batch shows the number on the packet and its expiry. Press a heading to sort, a row to see it, or right-click to edit or delete. Tick rows to add them up.',
          'बैच में पैकेट का नंबर और एक्सपायरी दिखती है। क्रम के लिए शीर्षक दबाएं, देखने के लिए पंक्ति, बदलने या हटाने के लिए राइट-क्लिक करें। जोड़ के लिए टिक करें।',
          'बॅच मध्ये पाकिटावरील नंबर आणि एक्सपायरी दिसते. क्रमासाठी शीर्षक दाबा, पाहण्यासाठी ओळ, बदलण्यासाठी किंवा हटवण्यासाठी राइट-क्लिक करा. बेरजेसाठी टिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('purchase-sort-date'))],
      ),
      const TourStep(
        Icons.view_column_rounded,
        TourText('Your Own Table', 'अपनी पसंद की तालिका', 'तुमच्या आवडीचा तक्ता'),
        TourText(
          'Columns hides what you do not need. Compact makes the rows smaller, so you see more at once.',
          'कॉलम से गैर-जरूरी चीजें छिपाएं। छोटी पंक्तियां चुनें तो एक साथ ज्यादा खरीद दिखेंगी।',
          'कॉलम मधून नको ते लपवा. लहान ओळी निवडल्या की एकाच वेळी जास्त खरेदी दिसते.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('purchase-table-columns'))],
      ),
      TourStep(
        Icons.download_rounded,
        const TourText('Purchase Report', 'खरीद रिपोर्ट', 'खरेदी अहवाल'),
        const TourText(
          'Download makes a PDF of the purchases you see. On a phone it is in the three-dot menu.',
          'डाउनलोड से दिख रही खरीद का PDF बनता है। फोन पर यह तीन बिंदु वाले मेनू में है।',
          'डाउनलोडने दिसणाऱ्या खरेदीचे PDF बनते. फोनवर ते तीन ठिपक्यांच्या मेनूत आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.downloadAction]),
          const TourSpot.icon(Icons.more_vert_rounded),
        ],
        opens: true,
        opensOn: TourOn.phone,
      ),
      TourStep(
        Icons.calendar_month_rounded,
        const TourText(
          'Settings: Dates And Batch',
          'सेटिंग्स: तारीख और बैच',
          'सेटिंग्ज: तारीख आणि बॅच',
        ),
        const TourText(
          'Turn on the fields you need: manufacturing date, expiry date and batch number. Useful for medicine and food.',
          'जो खाने चाहिए उन्हें चालू करें: बनने की तारीख, एक्सपायरी और बैच नंबर। दवा और खाने के सामान के लिए उपयोगी।',
          'हवे ते रकाने चालू करा: उत्पादन तारीख, एक्सपायरी आणि बॅच नंबर. औषधे आणि खाद्यपदार्थांसाठी उपयोगी.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => ['Date Fields'], card: true),
        ],
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText(
          'Settings: Your Own Fields',
          'सेटिंग्स: अपने खाने',
          'सेटिंग्ज: तुमचे स्वतःचे रकाने',
        ),
        const TourText(
          'Make your own field for products here, for example Material or Rack. It is the same list as in Product Settings.',
          'यहां उत्पाद के लिए अपना खाना बनाएं, जैसे Material या Rack। यह वही सूची है जो Product Settings में है।',
          'इथे उत्पादनासाठी स्वतःचा रकाना बनवा, उदा. Material किंवा Rack. ही Product Settings मधलीच यादी आहे.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => [t.productCustomFields], card: true),
        ],
      ),
      TourStep(
        Icons.percent_rounded,
        const TourText(
          'Settings: Purchase GST',
          'सेटिंग्स: खरीद पर GST',
          'सेटिंग्ज: खरेदीवरील GST',
        ),
        const TourText(
          'Say if your purchase price already has GST in it. Excluding: GST is added on top. Including: GST is inside.',
          'बताएं कि खरीद मूल्य में GST शामिल है या नहीं। Excluding: GST ऊपर से जुड़ता है। Including: GST अंदर है।',
          'खरेदी किंमतीत GST आहे का ते सांगा. Excluding: GST वरून जोडला जातो. Including: GST आत आहे.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => [t.purchaseGstSettingsTitle], card: true),
        ],
      ),
      TourStep(
        Icons.swap_vert_rounded,
        const TourText(
          'Settings: What Is Sold First',
          'सेटिंग्स: पहले क्या बिके',
          'सेटिंग्ज: आधी काय विकले जाते',
        ),
        const TourText(
          'On: goods that expire first are sold first. Off: goods bought first are sold first.',
          'चालू: जो पहले एक्सपायर होगा वह पहले बिकेगा। बंद: जो पहले खरीदा वह पहले बिकेगा।',
          'चालू: जे आधी एक्सपायर होते ते आधी विकले जाते. बंद: जे आधी घेतले ते आधी विकले जाते.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => ['Stock Issue Order'], card: true),
        ],
      ),
      TourStep(
        Icons.straighten_rounded,
        const TourText('Settings: Units', 'सेटिंग्स: यूनिट', 'सेटिंग्ज: युनिट'),
        const TourText(
          'Turn on the units you use, such as Box, Strip, Kg or Pcs. You can buy in Box and sell in Pcs, or add your own unit.',
          'जो यूनिट चाहिए चालू करें, जैसे Box, Strip, Kg या Pcs। Box में खरीदें और Pcs में बेचें, या अपना यूनिट जोड़ें।',
          'हवे ते युनिट चालू करा, जसे Box, Strip, Kg किंवा Pcs. Box मध्ये खरेदी करा आणि Pcs मध्ये विका, किंवा स्वतःचे युनिट जोडा.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => [t.differentSaleUnitTitle]),
          TourSpot.text((t) => [t.unitsForThisShopTitle], card: true),
        ],
      ),
      TourStep(
        Icons.verified_rounded,
        const TourText(
          'Settings: Warranty',
          'सेटिंग्स: वारंटी',
          'सेटिंग्ज: वॉरंटी',
        ),
        const TourText(
          'Do you sell fans or phones? Turn this on to note the warranty of each purchase.',
          'पंखे या फोन बेचते हैं? हर खरीद की वारंटी लिखने के लिए इसे चालू करें।',
          'पंखे किंवा फोन विकता? प्रत्येक खरेदीची वॉरंटी लिहिण्यासाठी हे चालू करा.',
        ),
        place: _purchaseSettings,
        spots: [
          TourSpot.text((t) => ['Warranty Settings'], card: true),
        ],
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText(
          'Settings: Report Columns',
          'सेटिंग्स: रिपोर्ट के कॉलम',
          'सेटिंग्ज: अहवालाचे कॉलम',
        ),
        const TourText(
          'Choose which columns the purchase report shows, such as Batch. Turn off what you do not need.',
          'चुनें कि खरीद रिपोर्ट में कौन से कॉलम दिखें, जैसे Batch। जो नहीं चाहिए उसे बंद करें।',
          'खरेदी अहवालात कोणते कॉलम दिसावेत ते निवडा, जसे Batch. नको ते बंद करा.',
        ),
        place: _purchaseColumns,
      ),
    ],
  );

  // ---------------------------------------------------------------- Stock
  static final _stock = TourModule(
    id: 'availability',
    module: AppModule.availability,
    icon: Icons.warehouse_rounded,
    name: const TourText('Stock', 'स्टॉक', 'स्टॉक'),
    about: const TourText(
      'What Is Left In The Shop',
      'दुकान में कितना माल बचा है',
      'दुकानात किती माल शिल्लक आहे',
    ),
    steps: [
      const TourStep(
        Icons.warehouse_rounded,
        TourText(
          'Stock Counts Itself',
          'स्टॉक खुद गिना जाता है',
          'स्टॉक आपोआप मोजला जातो',
        ),
        TourText(
          'A purchase adds to the stock. A bill takes away from it. You only look here to see what is left.',
          'खरीद से स्टॉक बढ़ता है। बिल से घटता है। यहां बस देखें कि कितना बचा है।',
          'खरेदीने स्टॉक वाढतो. बिलाने कमी होतो. इथे फक्त किती शिल्लक आहे ते पाहा.',
        ),
        flow: [
          (
            Icons.add_shopping_cart_rounded,
            TourText('Purchase +', 'खरीद +', 'खरेदी +'),
          ),
          (Icons.warehouse_rounded, TourText('Stock', 'स्टॉक', 'स्टॉक')),
          (Icons.receipt_long_rounded, TourText('Bill −', 'बिल −', 'बिल −')),
        ],
      ),
      TourStep(
        Icons.currency_rupee_rounded,
        const TourText(
          'Value Of Your Stock',
          'स्टॉक का मूल्य',
          'स्टॉकचे मूल्य',
        ),
        const TourText(
          'The money that is lying in your shop as goods.',
          'माल के रूप में दुकान में पड़ा आपका पैसा।',
          'मालाच्या रूपात दुकानात असलेले तुमचे पैसे.',
        ),
        spots: [
          TourSpot.text((t) => [t.stockValue], card: true),
        ],
      ),
      TourStep(
        Icons.warning_amber_rounded,
        const TourText(
          'What Is Running Out?',
          'क्या खत्म हो रहा है?',
          'काय संपत आले आहे?',
        ),
        const TourText(
          'Press Low Stock to see what to buy soon. Out of Stock and Expired are next to it.',
          'जल्दी क्या खरीदना है यह देखने के लिए कम स्टॉक दबाएं। खत्म और एक्सपायर माल पास में है।',
          'लवकर काय घ्यायचे ते पाहण्यासाठी कमी स्टॉक दाबा. संपलेला आणि एक्सपायर माल बाजूला आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.lowStock, 'Low Stock']),
        ],
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find A Product', 'उत्पाद ढूंढें', 'उत्पादन शोधा'),
        const TourText(
          'Type the name to see its quantity, pack, rack and code.',
          'नाम लिखें और उसकी मात्रा, पैक, रैक और कोड देखें।',
          'नाव लिहा आणि त्याचे प्रमाण, पॅक, रॅक आणि कोड पाहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchProducts]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'What is missing or expired is on top. Batch shows the oldest lot; +1 means one more. Press a row to see all.',
          'जो खत्म या एक्सपायर है वह सबसे ऊपर है। बैच में सबसे पुराना माल दिखता है; +1 यानी एक और। सब देखने के लिए पंक्ति दबाएं।',
          'जे संपले किंवा एक्सपायर झाले ते सर्वात वर आहे. बॅच मध्ये सर्वात जुना माल दिसतो; +1 म्हणजे आणखी एक. सर्व पाहण्यासाठी ओळ दाबा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('stock-sort-status'))],
      ),
      const TourStep(
        Icons.edit_note_rounded,
        TourText('Correct The Stock', 'स्टॉक सुधारें', 'स्टॉक दुरुस्त करा'),
        TourText(
          'Open a product to see its batches. Add Stock enters more goods. Adjust corrects a wrong count, for example after breakage.',
          'उत्पाद खोलें और उसके बैच देखें। Add stock से और माल लिखें। Adjust से गलत गिनती सुधारें, जैसे टूट-फूट के बाद।',
          'उत्पादन उघडा आणि त्याचे बॅच पाहा. Add stock ने आणखी माल लिहा. Adjust ने चुकीची मोजणी दुरुस्त करा, उदा. तुटफुटीनंतर.',
        ),
        spots: [TourSpot.line()],
        opens: true,
      ),
      TourStep(
        Icons.download_rounded,
        const TourText('Stock Report', 'स्टॉक रिपोर्ट', 'स्टॉक अहवाल'),
        const TourText(
          'Download makes a PDF of your stock. On a phone it is in the three-dot menu.',
          'डाउनलोड से स्टॉक का PDF बनता है। फोन पर यह तीन बिंदु वाले मेनू में है।',
          'डाउनलोडने स्टॉकचे PDF बनते. फोनवर ते तीन ठिपक्यांच्या मेनूत आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.downloadAction]),
          const TourSpot.icon(Icons.more_vert_rounded),
        ],
        opens: true,
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText(
          'Settings: Report Columns',
          'सेटिंग्स: रिपोर्ट के कॉलम',
          'सेटिंग्ज: अहवालाचे कॉलम',
        ),
        const TourText(
          'Choose which columns the stock report shows, such as Batch.',
          'चुनें कि स्टॉक रिपोर्ट में कौन से कॉलम दिखें, जैसे Batch।',
          'स्टॉक अहवालात कोणते कॉलम दिसावेत ते निवडा, जसे Batch.',
        ),
        place: _stockColumns,
      ),
    ],
  );

  // ---------------------------------------------------------------- Billing
  static final _billing = TourModule(
    id: 'billing',
    module: AppModule.billing,
    icon: Icons.receipt_long_rounded,
    name: const TourText('Billing', 'बिलिंग', 'बिलिंग'),
    about: const TourText(
      'Make And Print A Bill',
      'बिल बनाएं और छापें',
      'बिल बनवा आणि छापा',
    ),
    steps: [
      const TourStep(
        Icons.receipt_long_rounded,
        TourText('A Bill In 3 Steps', '3 कदमों में बिल', '3 पायऱ्यांत बिल'),
        TourText(
          'Add the items, choose how the customer pays, then print. Stock and customer account are updated by the app.',
          'आइटम जोड़ें, भुगतान चुनें, फिर प्रिंट करें। स्टॉक और ग्राहक का खाता ऐप खुद बदलता है।',
          'आयटम जोडा, पेमेंट निवडा, मग प्रिंट करा. स्टॉक आणि ग्राहकाचे खाते ॲप स्वतः बदलते.',
        ),
        flow: [
          (
            Icons.add_shopping_cart_rounded,
            TourText('Add Items', 'आइटम जोड़ें', 'आयटम जोडा'),
          ),
          (Icons.payments_rounded, TourText('Payment', 'भुगतान', 'पेमेंट')),
          (Icons.print_rounded, TourText('Print', 'प्रिंट', 'प्रिंट')),
        ],
      ),
      TourStep(
        Icons.qr_code_scanner_rounded,
        const TourText('Add A Product', 'उत्पाद जोड़ें', 'उत्पादन जोडा'),
        const TourText(
          'Scan the barcode, or type the code here. Then set the quantity and add it to the bill.',
          'बारकोड स्कैन करें या यहां कोड लिखें। फिर मात्रा चुनें और बिल में जोड़ें।',
          'बारकोड स्कॅन करा किंवा इथे कोड लिहा. मग प्रमाण निवडा आणि बिलात जोडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.billSearchHint]),
          TourSpot.text((t) => ['Product code or barcode']),
        ],
      ),
      TourStep(
        Icons.list_alt_rounded,
        const TourText(
          'Or Pick From The List',
          'या सूची से चुनें',
          'किंवा यादीतून निवडा',
        ),
        const TourText(
          'Do not know the code? Open the product list and search by name. Your best sellers are on top.',
          'कोड याद नहीं? उत्पाद सूची खोलें और नाम से ढूंढें। सबसे ज्यादा बिकने वाले ऊपर हैं।',
          'कोड माहीत नाही? उत्पादन यादी उघडा आणि नावाने शोधा. सर्वाधिक विकले जाणारे वर आहेत.',
        ),
        spots: [
          TourSpot.text((t) => [t.addItemAction]),
          const TourSpot.icon(Icons.search_rounded),
        ],
        opens: true,
      ),
      const TourStep(
        Icons.add_task_rounded,
        TourText(
          'After The First Item',
          'पहला आइटम जोड़ने के बाद',
          'पहिला आयटम जोडल्यावर',
        ),
        TourText(
          'When the bill has an item, this page also shows the customer, the total, the payment and Print. Here is what each one does.',
          'बिल में आइटम आते ही इस पेज पर ग्राहक, कुल राशि, भुगतान और प्रिंट भी दिखते हैं। अब देखें कि हर एक क्या करता है।',
          'बिलात आयटम आला की या पेजवर ग्राहक, एकूण रक्कम, पेमेंट आणि प्रिंटही दिसतात. आता प्रत्येक काय करते ते पाहा.',
        ),
        flow: [
          (Icons.person_rounded, TourText('Customer', 'ग्राहक', 'ग्राहक')),
          (Icons.calculate_rounded, TourText('Total', 'कुल', 'एकूण')),
          (Icons.payments_rounded, TourText('Payment', 'भुगतान', 'पेमेंट')),
          (Icons.print_rounded, TourText('Print', 'प्रिंट', 'प्रिंट')),
        ],
        on: TourOn.phone,
      ),
      TourStep(
        Icons.person_rounded,
        const TourText('Customer Name', 'ग्राहक का नाम', 'ग्राहकाचे नाव'),
        const TourText(
          'You may leave it empty, then the bill counts as fully paid. Choose a customer when some money stays pending.',
          'इसे खाली छोड़ सकते हैं, तब बिल पूरा चुकाया माना जाता है। पैसे बाकी रहें तो ग्राहक चुनें।',
          'हे रिकामे ठेवू शकता, तेव्हा बिल पूर्ण भरलेले मानले जाते. पैसे बाकी राहणार असतील तर ग्राहक निवडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.findExistingCustomer]),
          TourSpot.text((t) => [t.customer], card: true),
        ],
      ),
      TourStep(
        Icons.calculate_rounded,
        const TourText('Bill Summary', 'बिल सारांश', 'बिल सारांश'),
        const TourText(
          'Items, discount, tax and the total to pay. After adding an item you can also give a discount or add a service charge.',
          'आइटम, छूट, टैक्स और कुल राशि। आइटम जोड़ने के बाद छूट या सेवा शुल्क भी जोड़ सकते हैं।',
          'आयटम, सूट, कर आणि एकूण रक्कम. आयटम जोडल्यावर सूट किंवा सेवा शुल्कही जोडू शकता.',
        ),
        spots: [const TourSpot.key(ValueKey('desktop-bill-total'))],
      ),
      TourStep(
        Icons.pie_chart_rounded,
        const TourText('Full Or Partial', 'पूरा या आंशिक', 'पूर्ण किंवा आंशिक'),
        const TourText(
          'Full: the customer paid everything. Partial: type what you received. The rest is written in the customer account.',
          'पूरा: ग्राहक ने सब चुका दिया। आंशिक: जो मिला वह लिखें। बाकी ग्राहक के खाते में लिखा जाता है।',
          'पूर्ण: ग्राहकाने सर्व पैसे दिले. आंशिक: जेवढे मिळाले ते लिहा. बाकी ग्राहकाच्या खात्यात लिहिले जाते.',
        ),
        spots: [
          TourSpot.text((t) => [t.partial]),
        ],
      ),
      TourStep(
        Icons.account_balance_wallet_rounded,
        const TourText(
          'How Was It Paid?',
          'भुगतान कैसे हुआ?',
          'पैसे कसे दिले?',
        ),
        const TourText(
          'Choose Cash, UPI, Card, Online Transfer or Cheque.',
          'Cash, UPI, Card, Online Transfer या Cheque चुनें।',
          'Cash, UPI, Card, Online Transfer किंवा Cheque निवडा.',
        ),
        spots: [
          TourSpot.text((t) => ['UPI']),
        ],
      ),
      TourStep(
        Icons.print_rounded,
        const TourText('Print The Bill', 'बिल प्रिंट करें', 'बिल प्रिंट करा'),
        const TourText(
          'Press Print to save and print the bill. It can be pressed after you add an item.',
          'बिल सेव और प्रिंट करने के लिए प्रिंट दबाएं। आइटम जोड़ने के बाद यह दबाया जा सकता है।',
          'बिल सेव्ह आणि प्रिंट करण्यासाठी प्रिंट दाबा. आयटम जोडल्यावर ते दाबता येते.',
        ),
        spots: [
          TourSpot.text((t) => [t.printBillAction]),
        ],
      ),
      TourStep(
        Icons.qr_code_2_rounded,
        const TourText('Payment QR', 'भुगतान QR', 'पेमेंट QR'),
        const TourText(
          'Shows a QR with the amount already filled in. The customer scans it with any UPI app. It needs your UPI ID in Shop Details.',
          'राशि भरा हुआ QR दिखाता है। ग्राहक किसी भी UPI ऐप से स्कैन करे। दुकान विवरण में UPI ID जरूरी है।',
          'रक्कम भरलेला QR दाखवतो. ग्राहक कोणत्याही UPI ॲपने स्कॅन करतो. दुकान तपशिलात UPI ID आवश्यक आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.showPaymentQr]),
        ],
      ),
      TourStep(
        Icons.print_outlined,
        const TourText(
          'Settings: Bill Type',
          'सेटिंग्स: बिल का प्रकार',
          'सेटिंग्ज: बिलाचा प्रकार',
        ),
        const TourText(
          'POS Printer prints a small receipt. Normal Bill makes a full page PDF.',
          'POS Printer छोटी रसीद छापता है। Normal Bill पूरे पेज का PDF बनाता है।',
          'POS Printer छोटी पावती छापतो. Normal Bill पूर्ण पानाचे PDF बनवते.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.billType], card: true),
        ],
      ),
      TourStep(
        Icons.pause_circle_rounded,
        const TourText(
          'Settings: Billing',
          'सेटिंग्स: बिलिंग',
          'सेटिंग्ज: बिलिंग',
        ),
        const TourText(
          'Ask for a phone number on every bill. Or turn on Hold Bill to keep an unfinished bill aside and serve the next customer.',
          'हर बिल पर फोन नंबर मांगें। या Hold Bill चालू करें: अधूरा बिल अलग रखें और अगले ग्राहक को देखें।',
          'प्रत्येक बिलावर फोन नंबर मागा. किंवा Hold Bill चालू करा: अपूर्ण बिल बाजूला ठेवा आणि पुढच्या ग्राहकाला पाहा.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.billingSettings], card: true),
        ],
      ),
      TourStep(
        Icons.article_rounded,
        const TourText(
          'Settings: Print',
          'सेटिंग्स: प्रिंट',
          'सेटिंग्ज: प्रिंट',
        ),
        const TourText(
          'Show or hide the customer name and phone on the printed bill.',
          'छपे बिल पर ग्राहक का नाम और फोन दिखाएं या छिपाएं।',
          'छापील बिलावर ग्राहकाचे नाव आणि फोन दाखवा किंवा लपवा.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.printSettings], card: true),
        ],
      ),
      TourStep(
        Icons.percent_rounded,
        const TourText('Settings: GST', 'सेटिंग्स: GST', 'सेटिंग्ज: GST'),
        const TourText(
          'Turn on CGST and SGST for customers in your state, IGST for other states. Ask your CA for the right rate.',
          'अपने राज्य के ग्राहकों के लिए CGST और SGST, दूसरे राज्यों के लिए IGST चालू करें। सही दर अपने CA से पूछें।',
          'तुमच्या राज्यातील ग्राहकांसाठी CGST आणि SGST, इतर राज्यांसाठी IGST चालू करा. योग्य दर तुमच्या CA ला विचारा.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.taxSettings], card: true),
        ],
      ),
      TourStep(
        Icons.add_card_rounded,
        const TourText(
          'Settings: Other Charges',
          'सेटिंग्स: अन्य शुल्क',
          'सेटिंग्ज: इतर शुल्क',
        ),
        const TourText(
          'Turn this on to add labour, loading or delivery charges below the items.',
          'आइटम के नीचे मजदूरी, लोडिंग या डिलीवरी शुल्क जोड़ने के लिए इसे चालू करें।',
          'आयटमखाली मजुरी, लोडिंग किंवा डिलिव्हरी शुल्क जोडण्यासाठी हे चालू करा.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => ['Other charges'], card: true),
        ],
      ),
      TourStep(
        Icons.cast_rounded,
        const TourText(
          'Settings: Remote QR',
          'सेटिंग्स: रिमोट QR',
          'सेटिंग्ज: रिमोट QR',
        ),
        const TourText(
          'Put a second phone on the counter with the QR agent app. It shows the payment QR to the customer.',
          'काउंटर पर QR एजेंट ऐप वाला दूसरा फोन रखें। वह ग्राहक को भुगतान QR दिखाता है।',
          'काउंटरवर QR एजंट ॲप असलेला दुसरा फोन ठेवा. तो ग्राहकाला पेमेंट QR दाखवतो.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.remoteQr], card: true),
        ],
      ),
      TourStep(
        Icons.stars_rounded,
        const TourText(
          'Settings: Employee Token',
          'सेटिंग्स: कर्मचारी टोकन',
          'सेटिंग्ज: कर्मचारी टोकन',
        ),
        const TourText(
          'Reward your staff. Each bill line asks for a token number and that employee gets points.',
          'अपने कर्मचारियों को इनाम दें। हर आइटम पर टोकन नंबर पूछा जाता है और उस कर्मचारी को अंक मिलते हैं।',
          'कर्मचाऱ्यांना बक्षीस द्या. प्रत्येक आयटमला टोकन नंबर विचारला जातो आणि त्या कर्मचाऱ्याला गुण मिळतात.',
        ),
        place: _billSettings,
        spots: [
          TourSpot.text((t) => [t.employeeTokenTitle], card: true),
        ],
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText(
          'Settings: Bill Columns',
          'सेटिंग्स: बिल के कॉलम',
          'सेटिंग्ज: बिलाचे कॉलम',
        ),
        const TourText(
          'Choose which columns are printed on the bill, and drag them into the order you like.',
          'चुनें कि बिल पर कौन से कॉलम छपें, और उन्हें खींचकर अपने क्रम में रखें।',
          'बिलावर कोणते कॉलम छापायचे ते निवडा आणि ओढून हव्या त्या क्रमाने ठेवा.',
        ),
        place: _billColumns,
        spots: [
          TourSpot.text((t) => [t.toggleColumnsDescription], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Invoices
  static final _invoices = TourModule(
    id: 'invoices',
    module: AppModule.invoices,
    icon: Icons.description_rounded,
    name: const TourText('Invoices', 'बिल सूची', 'बिलांची यादी'),
    about: const TourText(
      'Old Bills, Returns And Payments',
      'पुराने बिल, वापसी और भुगतान',
      'जुनी बिले, परतावा आणि पेमेंट',
    ),
    steps: [
      const TourStep(
        Icons.history_rounded,
        TourText(
          'All Your Old Bills',
          'आपके सभी पुराने बिल',
          'तुमची सर्व जुनी बिले',
        ),
        TourText(
          'Every bill you printed is kept here. Print it again, take a payment, or take goods back.',
          'आपका हर बिल यहां रहता है। फिर से प्रिंट करें, भुगतान लें या माल वापस लें।',
          'तुमचे प्रत्येक बिल इथे असते. पुन्हा प्रिंट करा, पेमेंट घ्या किंवा माल परत घ्या.',
        ),
        flow: [
          (Icons.receipt_long_rounded, TourText('Bill', 'बिल', 'बिल')),
          (Icons.visibility_rounded, TourText('Open', 'खोलें', 'उघडा')),
          (
            Icons.assignment_return_rounded,
            TourText('Print Or Return', 'प्रिंट या वापसी', 'प्रिंट किंवा परत'),
          ),
        ],
      ),
      TourStep(
        Icons.payments_rounded,
        const TourText('Total Sales', 'कुल बिक्री', 'एकूण विक्री'),
        const TourText(
          'The value of the bills in the list below.',
          'नीचे की सूची के सभी बिलों की राशि।',
          'खालील यादीतील सर्व बिलांची रक्कम.',
        ),
        spots: [
          TourSpot.text((t) => [t.totalSales], card: true),
        ],
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find A Bill', 'बिल ढूंढें', 'बिल शोधा'),
        const TourText(
          'Type the bill number or the customer name.',
          'बिल नंबर या ग्राहक का नाम लिखें।',
          'बिल नंबर किंवा ग्राहकाचे नाव लिहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchBills]),
        ],
      ),
      const TourStep(
        Icons.qr_code_scanner_rounded,
        TourText('Customer Is Back?', 'ग्राहक वापस आया?', 'ग्राहक परत आला?'),
        TourText(
          'Every printed bill ends with a barcode. Scan it here and that bill opens at once. No need to search.',
          'हर छपे बिल के अंत में बारकोड होता है। उसे यहां स्कैन करें, वही बिल तुरंत खुलेगा। ढूंढना नहीं पड़ता।',
          'प्रत्येक छापील बिलाच्या शेवटी बारकोड असतो. तो इथे स्कॅन करा, तेच बिल लगेच उघडेल. शोधावे लागत नाही.',
        ),
        spots: [TourSpot.key(ValueKey('bill-scan'))],
      ),
      TourStep(
        Icons.filter_alt_rounded,
        const TourText('Choose The Days', 'दिन चुनें', 'दिवस निवडा'),
        const TourText(
          'Only the bills of today are shown at first. Press This Week or This Month to see more.',
          'पहले सिर्फ आज के बिल दिखते हैं। और देखने के लिए यह सप्ताह या यह महीना दबाएं।',
          'आधी फक्त आजची बिले दिसतात. आणखी पाहण्यासाठी हा आठवडा किंवा हा महिना दाबा.',
        ),
        spots: [
          TourSpot.text((t) => [t.thisWeek]),
        ],
      ),
      const TourStep(
        Icons.payments_outlined,
        TourText('Cash Or UPI?', 'नकद या UPI?', 'रोख की UPI?'),
        TourText(
          'Press Payment type to see only the cash bills, only the UPI bills, or the bills that are not paid.',
          'सिर्फ नकद के बिल, सिर्फ UPI के बिल या जिनका भुगतान नहीं हुआ वे बिल देखने के लिए भुगतान का प्रकार दबाएं।',
          'फक्त रोखीची बिले, फक्त UPI ची बिले किंवा पैसे बाकी असलेली बिले पाहण्यासाठी पेमेंटचा प्रकार दाबा.',
        ),
        spots: [TourSpot.key(ValueKey('invoice-payment-filter'))],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Amount is the bill. Returned is what came back. Net Sales is what is left. Tick bills to add them up.',
          'रकम बिल की है। वापस किया गया माल अलग दिखता है। शुद्ध बिक्री वह है जो बचता है। जोड़ देखने के लिए बिल पर टिक करें।',
          'रक्कम बिलाची आहे. परत आलेला माल वेगळा दिसतो. निव्वळ विक्री म्हणजे उरलेली रक्कम. बेरीज पाहण्यासाठी बिलांवर टिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('invoice-sort-net'))],
      ),
      const TourStep(
        Icons.touch_app_rounded,
        TourText('Open A Bill', 'बिल खोलें', 'बिल उघडा'),
        TourText(
          'Press a bill. View QR takes the pending money. Preview Bill prints or shares it.',
          'बिल दबाएं। QR देखें से बाकी पैसे लें। बिल पूर्वावलोकन से प्रिंट या शेयर करें।',
          'बिल दाबा. QR पाहा ने बाकी पैसे घ्या. बिल पूर्वावलोकनाने प्रिंट किंवा शेअर करा.',
        ),
        spots: [TourSpot.line()],
        opens: true,
      ),
      const TourStep(
        Icons.edit_outlined,
        TourText(
          'Wrong Payment Type?',
          'भुगतान का प्रकार गलत है?',
          'पेमेंटचा प्रकार चुकला?',
        ),
        TourText(
          'Saved as Cash but paid by UPI? Open the bill and press the pencil beside Payment type. The amount and the customer balance stay the same.',
          'नकद लिखा है पर UPI से मिला? बिल खोलें और भुगतान का प्रकार के पास की पेंसिल दबाएं। राशि और ग्राहक का बकाया वही रहता है।',
          'रोख लिहिले पण UPI ने मिळाले? बिल उघडा आणि पेमेंटचा प्रकार शेजारील पेन्सिल दाबा. रक्कम आणि ग्राहकाची बाकी तीच राहते.',
        ),
      ),
      const TourStep(
        Icons.assignment_return_rounded,
        TourText('Return Or Replace', 'वापसी या बदलाव', 'परत किंवा बदल'),
        TourText(
          'Customer brings goods back? Open the bill and press Return. To give other goods instead, press Replace Products. Stock and account are corrected by the app.',
          'ग्राहक माल वापस लाया? बिल खोलें और वापसी दबाएं। बदले में दूसरा माल देना हो तो उत्पाद बदलें दबाएं। स्टॉक और खाता ऐप सुधारता है।',
          'ग्राहकाने माल परत आणला? बिल उघडा आणि परत दाबा. त्याऐवजी दुसरा माल द्यायचा असेल तर उत्पादने बदला दाबा. स्टॉक आणि खाते ॲप दुरुस्त करते.',
        ),
      ),
      TourStep(
        Icons.picture_as_pdf_rounded,
        const TourText('Bill Report', 'बिल रिपोर्ट', 'बिल अहवाल'),
        const TourText(
          'One PDF with all bills of the chosen days, with paid and pending amounts.',
          'चुने हुए दिनों के सभी बिलों का एक PDF, चुकाई और बाकी राशि के साथ।',
          'निवडलेल्या दिवसांच्या सर्व बिलांचे एक PDF, भरलेल्या आणि बाकी रकमेसह.',
        ),
        spots: [
          TourSpot.text((t) => [t.billReportAction, t.billReport]),
          const TourSpot.icon(Icons.description_rounded),
        ],
      ),
      TourStep(
        Icons.view_column_rounded,
        const TourText('Settings: Columns', 'सेटिंग्स: कॉलम', 'सेटिंग्ज: कॉलम'),
        const TourText(
          'Choose the columns of the printed bill and of the report. The report always shows the batch number.',
          'छपे बिल और रिपोर्ट के कॉलम चुनें। रिपोर्ट में बैच नंबर हमेशा दिखता है।',
          'छापील बिलाचे आणि अहवालाचे कॉलम निवडा. अहवालात बॅच नंबर नेहमी दिसतो.',
        ),
        place: _billColumns,
        spots: [
          TourSpot.text((t) => [t.toggleColumnsDescription], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Customers
  static final _customers = TourModule(
    id: 'customers',
    module: AppModule.customers,
    icon: Icons.people_rounded,
    name: const TourText('Customers', 'ग्राहक', 'ग्राहक'),
    about: const TourText(
      'Who Buys And Who Still Owes Money',
      'कौन खरीदता है और किस पर पैसे बाकी हैं',
      'कोण खरेदी करतो आणि कोणाकडे पैसे बाकी आहेत',
    ),
    steps: [
      const TourStep(
        Icons.people_rounded,
        TourText('The Account Book', 'खाता बही', 'खातेवही'),
        TourText(
          'When a bill is not fully paid, the rest is written on the customer. When the money comes, it is taken off.',
          'बिल पूरा न चुके तो बाकी राशि ग्राहक के नाम लिखी जाती है। पैसे आने पर वह घट जाती है।',
          'बिल पूर्ण भरले नाही तर बाकी रक्कम ग्राहकाच्या नावे लिहिली जाते. पैसे आले की ती कमी होते.',
        ),
        flow: [
          (Icons.receipt_long_rounded, TourText('Bill', 'बिल', 'बिल')),
          (Icons.hourglass_bottom_rounded, TourText('Pending', 'बाकी', 'बाकी')),
          (Icons.currency_rupee_rounded, TourText('Paid', 'चुकाया', 'भरले')),
        ],
      ),
      TourStep(
        Icons.hourglass_bottom_rounded,
        const TourText('Money To Come', 'आने वाले पैसे', 'येणे बाकी'),
        const TourText(
          'This is what all customers together still owe you.',
          'यह सभी ग्राहकों पर मिलाकर बाकी राशि है।',
          'सर्व ग्राहकांकडे मिळून इतके पैसे बाकी आहेत.',
        ),
        spots: [
          TourSpot.text((t) => [t.pendingAmount], card: true),
        ],
      ),
      TourStep(
        Icons.person_add_rounded,
        const TourText('Add A Customer', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
        const TourText(
          'Press here and write the name and mobile number. You can also add a customer while making a bill.',
          'यहां दबाएं और नाम व मोबाइल नंबर लिखें। बिल बनाते समय भी ग्राहक जोड़ सकते हैं।',
          'इथे दाबा आणि नाव व मोबाइल नंबर लिहा. बिल बनवतानाही ग्राहक जोडू शकता.',
        ),
        spots: [
          TourSpot.text((t) => [t.addCustomer]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find A Customer', 'ग्राहक ढूंढें', 'ग्राहक शोधा'),
        const TourText(
          'Type the name or number. Sort by Pending Amount to see who owes the most.',
          'नाम या नंबर लिखें। किस पर सबसे ज्यादा बाकी है यह देखने के लिए लंबित राशि से क्रम लगाएं।',
          'नाव किंवा नंबर लिहा. कोणाकडे सर्वाधिक बाकी आहे ते पाहण्यासाठी प्रलंबित रकमेने क्रम लावा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchCustomers]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press Pending in the heading to see who owes the most. Right-click a row for more. Columns hides what you do not need.',
          'सबसे ज्यादा बकाया किसका है यह देखने के लिए शीर्षक में बकाया दबाएं। और विकल्पों के लिए पंक्ति पर राइट-क्लिक करें।',
          'सर्वात जास्त बाकी कोणाची ते पाहण्यासाठी शीर्षकातील बाकी दाबा. आणखी पर्यायांसाठी ओळीवर राइट-क्लिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('customer-sort-pending'))],
      ),
      TourStep(
        Icons.account_balance_wallet_rounded,
        const TourText(
          'Wallet Of A Customer',
          'ग्राहक का वॉलेट',
          'ग्राहकाचे वॉलेट',
        ),
        const TourText(
          'The wallet button shows billed, received and pending money of one customer, with all bills and orders.',
          'वॉलेट बटन एक ग्राहक का कुल बिल, मिला और बाकी पैसा दिखाता है, सभी बिल और ऑर्डर के साथ।',
          'वॉलेट बटण एका ग्राहकाचे एकूण बिल, मिळालेले आणि बाकी पैसे दाखवते, सर्व बिले आणि ऑर्डरसह.',
        ),
        spots: [
          TourSpot.text((t) => [t.customerWallet]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.swap_horiz_rounded,
        const TourText('Take A Payment', 'भुगतान लें', 'पेमेंट घ्या'),
        const TourText(
          'Press a customer who owes money, then Collect, and type what you received. History shows every entry with its date.',
          'जिस पर पैसे बाकी हैं उस ग्राहक को दबाएं, फिर Collect, और मिली राशि लिखें। इतिहास में हर एंट्री तारीख के साथ है।',
          'ज्याच्याकडे पैसे बाकी आहेत तो ग्राहक दाबा, मग Collect, आणि मिळालेली रक्कम लिहा. इतिहासात प्रत्येक नोंद तारखेसह आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.customerHistory]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.chat_rounded,
        const TourText(
          'WhatsApp Reminders',
          'WhatsApp रिमाइंडर',
          'WhatsApp रिमाइंडर',
        ),
        const TourText(
          'Remind many customers of their pending money at once. Only customers who agreed get a message.',
          'एक साथ कई ग्राहकों को बाकी पैसे याद दिलाएं। संदेश सिर्फ उन्हीं को जाता है जिन्होंने हां कहा है।',
          'एकाच वेळी अनेक ग्राहकांना बाकी पैशांची आठवण करा. ज्यांनी होकार दिला त्यांनाच मेसेज जातो.',
        ),
        spots: [
          TourSpot.text((t) => [t.waReminders], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Dashboard
  static final _dashboard = TourModule(
    id: 'dashboard',
    module: AppModule.dashboard,
    icon: Icons.dashboard_rounded,
    name: const TourText('Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
    about: const TourText(
      'How Your Shop Is Doing Today',
      'आज आपकी दुकान कैसी चल रही है',
      'आज तुमचे दुकान कसे चालले आहे',
    ),
    steps: [
      const TourStep(
        Icons.dashboard_rounded,
        TourText(
          'Your Shop At A Glance',
          'एक नजर में आपकी दुकान',
          'एका नजरेत तुमचे दुकान',
        ),
        TourText(
          'You do not enter anything here. The numbers come from your bills, purchases and expenses.',
          'यहां कुछ लिखना नहीं है। संख्याएं आपके बिल, खरीद और खर्च से आती हैं।',
          'इथे काहीही लिहायचे नाही. आकडे तुमची बिले, खरेदी आणि खर्चातून येतात.',
        ),
        flow: [
          (Icons.receipt_long_rounded, TourText('Sales', 'बिक्री', 'विक्री')),
          (Icons.wallet_rounded, TourText('Expenses', 'खर्च', 'खर्च')),
          (Icons.savings_rounded, TourText('Profit', 'लाभ', 'नफा')),
        ],
      ),
      TourStep(
        Icons.date_range_rounded,
        const TourText('Choose The Period', 'अवधि चुनें', 'कालावधी निवडा'),
        const TourText(
          'Press Today, This Week or This Month. All numbers below change with it.',
          'आज, यह सप्ताह या यह महीना दबाएं। नीचे की सभी संख्याएं उसी के अनुसार बदलती हैं।',
          'आज, हा आठवडा किंवा हा महिना दाबा. खालील सर्व आकडे त्यानुसार बदलतात.',
        ),
        spots: [
          TourSpot.text((t) => [t.thisWeek]),
        ],
      ),
      TourStep(
        Icons.trending_up_rounded,
        const TourText('Sales', 'बिक्री', 'विक्री'),
        const TourText(
          'Total Sales is the money of all bills. Net Sales is what remains after returned goods.',
          'कुल बिक्री सभी बिलों की राशि है। वापस आए माल को घटाकर शुद्ध बिक्री बचती है।',
          'एकूण विक्री ही सर्व बिलांची रक्कम आहे. परत आलेला माल वजा केल्यावर निव्वळ विक्री उरते.',
        ),
        spots: [
          TourSpot.text((t) => [t.totalSales], card: true),
        ],
      ),
      TourStep(
        Icons.savings_rounded,
        const TourText('Your Real Profit', 'आपका असली लाभ', 'तुमचा खरा नफा'),
        const TourText(
          'Profit from sales minus shop expenses such as rent and electricity.',
          'बिक्री का लाभ, उसमें से किराया और बिजली जैसे दुकान के खर्च घटाकर।',
          'विक्रीचा नफा, त्यातून भाडे आणि वीज असे दुकानाचे खर्च वजा करून.',
        ),
        spots: [
          TourSpot.text((t) => [t.dashProfitAfterExpenses], card: true),
        ],
      ),
      TourStep(
        Icons.show_chart_rounded,
        const TourText('Sales Chart', 'बिक्री का चार्ट', 'विक्रीचा चार्ट'),
        const TourText(
          'See if you sell more or less than before. Switch between week, month and year.',
          'देखें कि बिक्री पहले से ज्यादा है या कम। सप्ताह, महीना और साल बदलें।',
          'विक्री आधीपेक्षा जास्त आहे की कमी ते पाहा. आठवडा, महिना आणि वर्ष बदला.',
        ),
        spots: [
          TourSpot.text((t) => ['Sales Analysis'], card: true),
        ],
      ),
      TourStep(
        Icons.account_balance_wallet_rounded,
        const TourText(
          'Stock And Payments',
          'स्टॉक और भुगतान',
          'स्टॉक आणि पेमेंट',
        ),
        const TourText(
          'Value of your goods, money received, and money that customers still have to pay.',
          'आपके माल का मूल्य, मिला हुआ पैसा और ग्राहकों पर बाकी पैसा।',
          'तुमच्या मालाचे मूल्य, मिळालेले पैसे आणि ग्राहकांकडे बाकी असलेले पैसे.',
        ),
        spots: [
          TourSpot.text((t) => [t.stockAndPayments], card: true),
        ],
      ),
      TourStep(
        Icons.lightbulb_rounded,
        const TourText('Quick Insights', 'त्वरित जानकारी', 'झटपट माहिती'),
        const TourText(
          'Press a row to see best sellers, customers who must pay, goods that run low, and coming orders.',
          'पंक्ति दबाएं: सबसे ज्यादा बिकने वाला माल, बाकी वाले ग्राहक, कम होता माल और आने वाले ऑर्डर देखें।',
          'ओळ दाबा: सर्वाधिक विकला जाणारा माल, बाकी असलेले ग्राहक, कमी होणारा माल आणि येणारे ऑर्डर पाहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.quickInsights], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Orders
  static final _orders = TourModule(
    id: 'events',
    module: AppModule.events,
    icon: Icons.assignment_turned_in_rounded,
    name: const TourText('Orders', 'ऑर्डर', 'ऑर्डर'),
    about: const TourText(
      'Bookings For A Later Day',
      'बाद की तारीख की बुकिंग',
      'नंतरच्या तारखेची बुकिंग',
    ),
    steps: [
      const TourStep(
        Icons.assignment_turned_in_rounded,
        TourText('When To Use An Order', 'ऑर्डर कब बनाएं', 'ऑर्डर कधी बनवायची'),
        TourText(
          'The customer wants the goods on another day, for example for a wedding. Note the date, the goods and the advance.',
          'ग्राहक को माल किसी और दिन चाहिए, जैसे शादी के लिए। तारीख, माल और एडवांस लिखें।',
          'ग्राहकाला माल दुसऱ्या दिवशी हवा आहे, उदा. लग्नासाठी. तारीख, माल आणि ॲडव्हान्स लिहा.',
        ),
        flow: [
          (
            Icons.edit_calendar_rounded,
            TourText('Book', 'बुक करें', 'बुक करा'),
          ),
          (
            Icons.currency_rupee_rounded,
            TourText('Advance', 'एडवांस', 'ॲडव्हान्स'),
          ),
          (
            Icons.local_shipping_rounded,
            TourText('Deliver', 'डिलीवर करें', 'डिलिव्हर करा'),
          ),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Make An Order', 'ऑर्डर बनाएं', 'ऑर्डर बनवा'),
        const TourText(
          'Press New Order. Choose the customer and date, add products and charges, and type the advance.',
          'नया ऑर्डर दबाएं। ग्राहक और तारीख चुनें, उत्पाद और शुल्क जोड़ें, और एडवांस लिखें।',
          'नवीन ऑर्डर दाबा. ग्राहक आणि तारीख निवडा, उत्पादने आणि शुल्क जोडा, आणि ॲडव्हान्स लिहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.newOrder]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.rule_rounded,
        const TourText(
          'State Of The Orders',
          'ऑर्डर की स्थिति',
          'ऑर्डरची स्थिती',
        ),
        const TourText(
          'Pending, Confirmed and Cancelled show how many orders there are. Press one to see only those.',
          'लंबित, पक्के और रद्द ऑर्डर की संख्या दिखती है। किसी एक को दबाएं और वही देखें।',
          'प्रलंबित, निश्चित आणि रद्द ऑर्डरची संख्या दिसते. एक दाबा आणि फक्त त्या पाहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.pending, 'Pending'], card: true),
        ],
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find An Order', 'ऑर्डर ढूंढें', 'ऑर्डर शोधा'),
        const TourText(
          'Type the customer name, or press Next Week to see what is coming.',
          'ग्राहक का नाम लिखें, या आगे क्या है यह देखने के लिए Next Week दबाएं।',
          'ग्राहकाचे नाव लिहा, किंवा पुढे काय आहे ते पाहण्यासाठी Next Week दाबा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchEventsOrOrders]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'See total, advance and due of every order. The three dots at the end of a row have QR, share, cancel and delete.',
          'हर ऑर्डर का कुल, अग्रिम और बाकी देखें। पंक्ति के अंत में तीन बिंदुओं में QR, शेयर, रद्द और हटाना है।',
          'प्रत्येक ऑर्डरचे एकूण, आगाऊ आणि बाकी पाहा. ओळीच्या शेवटी तीन ठिपक्यांत QR, शेअर, रद्द आणि हटवणे आहे.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('order-sort-due'))],
      ),
      const TourStep(
        Icons.touch_app_rounded,
        TourText('Open An Order', 'ऑर्डर खोलें', 'ऑर्डर उघडा'),
        TourText(
          'Press an order to change it, print it or cancel it.',
          'ऑर्डर दबाएं: उसे बदलें, प्रिंट करें या रद्द करें।',
          'ऑर्डर दाबा: ती बदला, प्रिंट करा किंवा रद्द करा.',
        ),
        spots: [TourSpot.line()],
        opens: true,
      ),
      const TourStep(
        Icons.summarize_rounded,
        TourText('Order Report', 'ऑर्डर रिपोर्ट', 'ऑर्डर अहवाल'),
        TourText(
          'Makes a report of the orders in the list. It works when there is at least one order.',
          'सूची के ऑर्डर की रिपोर्ट बनाता है। कम से कम एक ऑर्डर होने पर काम करता है।',
          'यादीतील ऑर्डरचा अहवाल बनवते. किमान एक ऑर्डर असल्यास चालते.',
        ),
        spots: [TourSpot.icon(Icons.summarize_rounded)],
        opens: true,
      ),
      TourStep(
        Icons.print_outlined,
        const TourText(
          'Settings: Bill Type',
          'सेटिंग्स: बिल का प्रकार',
          'सेटिंग्ज: बिलाचा प्रकार',
        ),
        const TourText(
          'Choose how orders are printed: small receipt or full page.',
          'चुनें कि ऑर्डर कैसे छपे: छोटी रसीद या पूरा पेज।',
          'ऑर्डर कशी छापायची ते निवडा: छोटी पावती किंवा पूर्ण पान.',
        ),
        place: _orderSettings,
        spots: [
          TourSpot.text((t) => [t.billType, 'Bill Type'], card: true),
        ],
      ),
      TourStep(
        Icons.dashboard_customize_rounded,
        const TourText(
          'Settings: Your Own Fields',
          'सेटिंग्स: अपने खाने',
          'सेटिंग्ज: तुमचे स्वतःचे रकाने',
        ),
        const TourText(
          'Add fields that you always ask for, for example Delivery Place.',
          'जो बात आप हमेशा पूछते हैं उसके लिए खाना जोड़ें, जैसे डिलीवरी की जगह।',
          'तुम्ही नेहमी विचारता त्यासाठी रकाना जोडा, उदा. डिलिव्हरीचे ठिकाण.',
        ),
        place: _orderSettings,
        spots: [
          TourSpot.text((t) => [t.customFields, 'Custom Fields'], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Quotations
  static final _quotations = TourModule(
    id: 'quotations',
    module: AppModule.quotations,
    icon: Icons.request_quote_rounded,
    name: const TourText('Quotations', 'कोटेशन', 'कोटेशन'),
    about: const TourText(
      'Tell A Price Before Selling',
      'बेचने से पहले कीमत बताएं',
      'विकण्यापूर्वी किंमत सांगा',
    ),
    steps: [
      const TourStep(
        Icons.request_quote_rounded,
        TourText(
          'A Quotation Is Not A Bill',
          'कोटेशन बिल नहीं है',
          'कोटेशन म्हणजे बिल नाही',
        ),
        TourText(
          'It only tells the customer the price. Stock and accounts do not change. It is kept on this device only.',
          'यह ग्राहक को सिर्फ कीमत बताता है। स्टॉक और खाता नहीं बदलता। यह केवल इसी डिवाइस पर रहता है।',
          'हे ग्राहकाला फक्त किंमत सांगते. स्टॉक आणि खाते बदलत नाही. ते फक्त याच डिव्हाइसवर राहते.',
        ),
        flow: [
          (
            Icons.person_rounded,
            TourText('Customer Asks', 'ग्राहक पूछे', 'ग्राहक विचारतो'),
          ),
          (
            Icons.request_quote_rounded,
            TourText('Quotation', 'कोटेशन', 'कोटेशन'),
          ),
          (Icons.share_rounded, TourText('Send', 'भेजें', 'पाठवा')),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Make A Quotation', 'कोटेशन बनाएं', 'कोटेशन बनवा'),
        const TourText(
          'Press New Quotation, add the products and charges, then print or share it.',
          'नया कोटेशन दबाएं, उत्पाद और शुल्क जोड़ें, फिर प्रिंट या शेयर करें।',
          'नवीन कोटेशन दाबा, उत्पादने आणि शुल्क जोडा, मग प्रिंट किंवा शेअर करा.',
        ),
        spots: [
          TourSpot.text((t) => [t.newQuotation]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find It Again', 'फिर से ढूंढें', 'पुन्हा शोधा'),
        const TourText(
          'Type the customer name to find an old quotation.',
          'पुराना कोटेशन ढूंढने के लिए ग्राहक का नाम लिखें।',
          'जुने कोटेशन शोधण्यासाठी ग्राहकाचे नाव लिहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchQuotations]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press a heading to sort. Press a row to open it. Tick rows to add up their amount. Columns hides what you do not need.',
          'क्रम बदलने के लिए शीर्षक दबाएं। खोलने के लिए पंक्ति दबाएं। जोड़ देखने के लिए टिक करें।',
          'क्रम बदलण्यासाठी शीर्षक दाबा. उघडण्यासाठी ओळ दाबा. बेरीज पाहण्यासाठी टिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('quotation-table-columns'))],
      ),
      TourStep(
        Icons.print_outlined,
        const TourText(
          'Settings: Format',
          'सेटिंग्स: प्रारूप',
          'सेटिंग्ज: प्रकार',
        ),
        const TourText(
          'Small receipt or full page PDF.',
          'छोटी रसीद या पूरे पेज का PDF।',
          'छोटी पावती किंवा पूर्ण पानाचे PDF.',
        ),
        place: _quotationSettings,
        spots: [
          TourSpot.text((t) => [t.quotationFormat], card: true),
        ],
      ),
      TourStep(
        Icons.article_rounded,
        const TourText(
          'Settings: Print',
          'सेटिंग्स: प्रिंट',
          'सेटिंग्ज: प्रिंट',
        ),
        const TourText(
          'Show or hide the customer name and phone on the quotation.',
          'कोटेशन पर ग्राहक का नाम और फोन दिखाएं या छिपाएं।',
          'कोटेशनवर ग्राहकाचे नाव आणि फोन दाखवा किंवा लपवा.',
        ),
        place: _quotationSettings,
        spots: [
          TourSpot.text((t) => [t.printSettings], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Barcode
  static final _barcode = TourModule(
    id: 'barcode',
    module: AppModule.barcode,
    icon: CupertinoIcons.barcode,
    name: const TourText('Barcode', 'बारकोड', 'बारकोड'),
    about: const TourText(
      'Print Stickers For Your Products',
      'अपने उत्पादों के स्टिकर छापें',
      'तुमच्या उत्पादनांचे स्टिकर छापा',
    ),
    steps: [
      const TourStep(
        CupertinoIcons.barcode,
        TourText('Faster Billing', 'तेज बिलिंग', 'जलद बिलिंग'),
        TourText(
          'Print a sticker, put it on the product, and scan it at the counter. No typing.',
          'स्टिकर छापें, उत्पाद पर लगाएं और काउंटर पर स्कैन करें। कुछ लिखना नहीं पड़ता।',
          'स्टिकर छापा, उत्पादनावर लावा आणि काउंटरवर स्कॅन करा. काही लिहावे लागत नाही.',
        ),
        flow: [
          (Icons.print_rounded, TourText('Print', 'छापें', 'छापा')),
          (Icons.sell_rounded, TourText('Stick', 'लगाएं', 'लावा')),
          (
            Icons.qr_code_scanner_rounded,
            TourText('Scan', 'स्कैन करें', 'स्कॅन करा'),
          ),
        ],
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Choose The Product', 'उत्पाद चुनें', 'उत्पादन निवडा'),
        const TourText(
          'Find the product and press it. Its sticker is shown before you print.',
          'उत्पाद ढूंढें और दबाएं। छापने से पहले उसका स्टिकर दिखता है।',
          'उत्पादन शोधा आणि दाबा. छापण्यापूर्वी त्याचे स्टिकर दिसते.',
        ),
        spots: [
          TourSpot.text(
            (t) => [t.searchProducts, 'Search by name, company or code...'],
          ),
        ],
      ),
      TourStep(
        Icons.qr_code_2_rounded,
        const TourText(
          'Kind Of Barcode',
          'बारकोड का प्रकार',
          'बारकोडचा प्रकार',
        ),
        const TourText(
          'Leave it as it is if you are not sure. On a phone these options are in the Barcode tab.',
          'पता न हो तो इसे वैसे ही रहने दें। फोन पर ये विकल्प बारकोड टैब में हैं।',
          'खात्री नसेल तर ते तसेच ठेवा. फोनवर हे पर्याय बारकोड टॅबमध्ये आहेत.',
        ),
        spots: [
          TourSpot.text((t) => ['Barcode Format']),
          TourSpot.text((t) => [t.barcode, 'Barcode']),
        ],
      ),
      TourStep(
        Icons.numbers_rounded,
        const TourText('How Many Stickers?', 'कितने स्टिकर?', 'किती स्टिकर?'),
        const TourText(
          'Type the number of stickers, then press Print.',
          'स्टिकर की संख्या लिखें, फिर प्रिंट दबाएं।',
          'स्टिकरची संख्या लिहा, मग प्रिंट दाबा.',
        ),
        spots: [
          TourSpot.text((t) => ['Print Quantity']),
        ],
      ),
      TourStep(
        Icons.print_outlined,
        const TourText(
          'Settings: Your Printer',
          'सेटिंग्स: आपका प्रिंटर',
          'सेटिंग्ज: तुमचा प्रिंटर',
        ),
        const TourText(
          'Say which printer you have: office printer with A4 paper, sticker roll printer or POS printer.',
          'बताएं कि कौन सा प्रिंटर है: A4 वाला ऑफिस प्रिंटर, स्टिकर रोल प्रिंटर या POS प्रिंटर।',
          'कोणता प्रिंटर आहे ते सांगा: A4 चा ऑफिस प्रिंटर, स्टिकर रोल प्रिंटर किंवा POS प्रिंटर.',
        ),
        place: _barcodeSettings,
        spots: [
          TourSpot.text((t) => [t.printerTypeTitle], card: true),
        ],
      ),
      TourStep(
        Icons.aspect_ratio_rounded,
        const TourText(
          'Settings: Sticker Size',
          'सेटिंग्स: स्टिकर का आकार',
          'सेटिंग्ज: स्टिकरचा आकार',
        ),
        const TourText(
          'Choose the size of your sticker paper. It is written on the packet.',
          'अपने स्टिकर पेपर का आकार चुनें। यह पैकेट पर लिखा होता है।',
          'तुमच्या स्टिकर पेपरचा आकार निवडा. तो पाकिटावर लिहिलेला असतो.',
        ),
        place: _barcodeSettings,
        spots: [
          TourSpot.text((t) => [t.labelSizeTitle], card: true),
        ],
      ),
      TourStep(
        Icons.text_fields_rounded,
        const TourText(
          'Settings: Text On It',
          'सेटिंग्स: स्टिकर पर क्या लिखें',
          'सेटिंग्ज: स्टिकरवर काय लिहायचे',
        ),
        const TourText(
          'Turn price, company, size, batch and expiry on or off.',
          'कीमत, कंपनी, साइज, बैच और एक्सपायरी चालू या बंद करें।',
          'किंमत, कंपनी, साइज, बॅच आणि एक्सपायरी चालू किंवा बंद करा.',
        ),
        place: _barcodeSettings,
        spots: [
          TourSpot.text((t) => [t.labelContentTitle], card: true),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Purchase return
  static final _purchaseReturn = TourModule(
    id: 'purchase_return',
    module: AppModule.purchaseReturn,
    icon: Icons.undo_rounded,
    name: const TourText('Purchase Return', 'खरीद वापसी', 'खरेदी परत'),
    about: const TourText(
      'Send Goods Back To The Supplier',
      'आपूर्तिकर्ता को माल वापस भेजें',
      'पुरवठादाराला माल परत पाठवा',
    ),
    steps: [
      const TourStep(
        Icons.undo_rounded,
        TourText(
          'Bad Or Extra Goods?',
          'खराब या ज्यादा माल?',
          'खराब किंवा जास्त माल?',
        ),
        TourText(
          'Return them to the supplier here. The stock goes down and you owe the supplier less.',
          'उसे यहां से आपूर्तिकर्ता को वापस करें। स्टॉक घटता है और आपकी देनदारी कम होती है।',
          'तो इथून पुरवठादाराला परत करा. स्टॉक कमी होतो आणि तुमचे देणे कमी होते.',
        ),
        flow: [
          (Icons.warehouse_rounded, TourText('Stock −', 'स्टॉक −', 'स्टॉक −')),
          (
            Icons.local_shipping_rounded,
            TourText('Supplier', 'आपूर्तिकर्ता', 'पुरवठादार'),
          ),
          (
            Icons.currency_rupee_rounded,
            TourText('Owe Less', 'कम देना', 'देणे कमी'),
          ),
        ],
      ),
      TourStep(
        Icons.play_arrow_rounded,
        const TourText('Start A Return', 'वापसी शुरू करें', 'परत सुरू करा'),
        const TourText(
          'Press here, choose the supplier, then the products and how many go back.',
          'यहां दबाएं, आपूर्तिकर्ता चुनें, फिर उत्पाद और कितने वापस जाने हैं वह लिखें।',
          'इथे दाबा, पुरवठादार निवडा, मग उत्पादने आणि किती परत जाणार ते लिहा.',
        ),
        spots: [
          const TourSpot.icon(Icons.add_rounded),
          const TourSpot.icon(Icons.add),
          TourSpot.text((t) => [t.startPurchaseReturn]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.history_rounded,
        const TourText('Old Returns', 'पुरानी वापसी', 'जुने परतावे'),
        const TourText(
          'All returns you made are listed here.',
          'आपकी सभी वापसी यहां दिखती हैं।',
          'तुम्ही केलेले सर्व परतावे इथे दिसतात.',
        ),
        spots: [
          TourSpot.text((t) => [t.returnHistory]),
        ],
      ),
      TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        const TourText(
          'Press a heading to sort the old returns. Press a row to see all goods that went back.',
          'पुरानी वापसी का क्रम बदलने के लिए शीर्षक दबाएं। वापस गया सारा माल देखने के लिए पंक्ति दबाएं।',
          'जुन्या परताव्यांचा क्रम बदलण्यासाठी शीर्षक दाबा. परत गेलेला सर्व माल पाहण्यासाठी ओळ दाबा.',
        ),
        on: TourOn.desktop,
        spots: [
          TourSpot.text((t) => [t.returnHistory]),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Suppliers
  static final _suppliers = TourModule(
    id: 'suppliers',
    module: AppModule.suppliers,
    icon: Icons.local_shipping_rounded,
    name: const TourText('Suppliers', 'आपूर्तिकर्ता', 'पुरवठादार'),
    about: const TourText(
      'People You Buy From And What You Owe',
      'जिनसे खरीदते हैं और उन्हें कितना देना है',
      'ज्यांच्याकडून घेता आणि त्यांना किती देणे आहे',
    ),
    steps: [
      const TourStep(
        Icons.local_shipping_rounded,
        TourText(
          'Who Do You Buy From?',
          'आप किससे खरीदते हैं?',
          'तुम्ही कोणाकडून घेता?',
        ),
        TourText(
          'A purchase is written on its supplier. When you pay, enter it here and your dues go down.',
          'खरीद उसके आपूर्तिकर्ता के नाम लिखी जाती है। पैसे देने पर यहां लिखें और देनदारी घट जाएगी।',
          'खरेदी तिच्या पुरवठादाराच्या नावे लिहिली जाते. पैसे दिल्यावर इथे लिहा आणि देणे कमी होईल.',
        ),
        flow: [
          (Icons.shopping_cart_rounded, TourText('Purchase', 'खरीद', 'खरेदी')),
          (Icons.menu_book_rounded, TourText('You Owe', 'देना है', 'देणे आहे')),
          (
            Icons.payments_rounded,
            TourText('You Pay', 'आप दें', 'तुम्ही देता'),
          ),
        ],
      ),
      TourStep(
        Icons.hourglass_bottom_rounded,
        const TourText('Money You Owe', 'आपको देना है', 'तुम्हाला देणे आहे'),
        const TourText(
          'This is what you still have to pay to all suppliers together.',
          'सभी आपूर्तिकर्ताओं को मिलाकर इतना देना बाकी है।',
          'सर्व पुरवठादारांना मिळून इतके देणे बाकी आहे.',
        ),
        spots: [
          TourSpot.text((t) => [t.pendingPayable], card: true),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText(
          'Add A Supplier',
          'आपूर्तिकर्ता जोड़ें',
          'पुरवठादार जोडा',
        ),
        const TourText(
          'Press here and write the agency name, the supplier person and the phone number.',
          'यहां दबाएं और एजेंसी का नाम, वहां के व्यक्ति का नाम और फोन नंबर लिखें।',
          'इथे दाबा आणि एजन्सीचे नाव, तिथल्या व्यक्तीचे नाव व फोन नंबर लिहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.addSupplier]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find And Open', 'ढूंढें और खोलें', 'शोधा आणि उघडा'),
        const TourText(
          'Search the agency or person, then open the supplier to see purchases, payments and the balance.',
          'एजेंसी या व्यक्ति का नाम ढूंढें, फिर आपूर्तिकर्ता खोलें: खरीद, भुगतान और बाकी राशि देखें।',
          'एजन्सी किंवा व्यक्तीचे नाव शोधा, मग पुरवठादार उघडा: खरेदी, पेमेंट आणि बाकी रक्कम पाहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchSuppliers]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press Pending payable in the heading to see whom you owe the most. Pay is on the row. Right-click a row for more.',
          'किसे सबसे ज्यादा देना है यह देखने के लिए शीर्षक में बकाया दबाएं। भुगतान का बटन पंक्ति में है। और के लिए राइट-क्लिक करें।',
          'कोणाला सर्वात जास्त द्यायचे ते पाहण्यासाठी शीर्षकातील बाकी दाबा. पैसे देण्याचे बटण ओळीत आहे. आणखीसाठी राइट-क्लिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('supplier-sort-pending'))],
      ),
    ],
  );

  // ---------------------------------------------------------------- Companies
  static final _companies = TourModule(
    id: 'companies',
    module: AppModule.companies,
    icon: Icons.business_rounded,
    name: const TourText('Companies', 'कंपनियां', 'कंपन्या'),
    about: const TourText(
      'Brands That Make Your Products',
      'आपके उत्पाद बनाने वाले ब्रांड',
      'तुमची उत्पादने बनवणारे ब्रँड',
    ),
    steps: [
      const TourStep(
        Icons.business_rounded,
        TourText('What Is A Company?', 'कंपनी क्या है?', 'कंपनी म्हणजे काय?'),
        TourText(
          'The company makes the product. The supplier brings it to you. With companies you find products of one brand quickly.',
          'कंपनी उत्पाद बनाती है। आपूर्तिकर्ता उसे आप तक लाता है। कंपनी से एक ब्रांड के उत्पाद जल्दी मिलते हैं।',
          'कंपनी उत्पादन बनवते. पुरवठादार ते तुमच्यापर्यंत आणतो. कंपनीमुळे एका ब्रँडची उत्पादने लवकर सापडतात.',
        ),
        flow: [
          (Icons.business_rounded, TourText('Company', 'कंपनी', 'कंपनी')),
          (
            Icons.local_shipping_rounded,
            TourText('Supplier', 'आपूर्तिकर्ता', 'पुरवठादार'),
          ),
          (
            Icons.storefront_rounded,
            TourText('Your Shop', 'आपकी दुकान', 'तुमचे दुकान'),
          ),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Add A Company', 'कंपनी जोड़ें', 'कंपनी जोडा'),
        const TourText(
          'Press here and write the brand name. Then choose it when you add a product.',
          'यहां दबाएं और ब्रांड का नाम लिखें। फिर उत्पाद जोड़ते समय उसे चुनें।',
          'इथे दाबा आणि ब्रँडचे नाव लिहा. मग उत्पादन जोडताना ते निवडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.addCompany]),
          const TourSpot.icon(Icons.add_rounded),
          const TourSpot.icon(Icons.add),
        ],
        opens: true,
      ),
      TourStep(
        Icons.search_rounded,
        const TourText('Find A Company', 'कंपनी ढूंढें', 'कंपनी शोधा'),
        const TourText(
          'Type the name. Sort the list by name, date or code.',
          'नाम लिखें। सूची को नाम, तारीख या कोड से क्रम में लगाएं।',
          'नाव लिहा. यादी नाव, तारीख किंवा कोडने क्रमाने लावा.',
        ),
        spots: [
          TourSpot.text((t) => [t.searchCompanies]),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press a heading to sort. Press a row to change it, or right-click for more. Columns hides what you do not need.',
          'क्रम बदलने के लिए शीर्षक दबाएं। बदलने के लिए पंक्ति दबाएं, और विकल्पों के लिए राइट-क्लिक करें।',
          'क्रम बदलण्यासाठी शीर्षक दाबा. बदलण्यासाठी ओळ दाबा, आणखी पर्यायांसाठी राइट-क्लिक करा.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('company-table-columns'))],
      ),
    ],
  );

  // ---------------------------------------------------------------- Expenses
  static final _expenses = TourModule(
    id: 'expenses',
    module: AppModule.expenses,
    icon: Icons.account_balance_wallet_rounded,
    name: const TourText('Expenses', 'खर्च', 'खर्च'),
    about: const TourText(
      'Rent, Electricity, Salary And More',
      'किराया, बिजली, वेतन और बाकी',
      'भाडे, वीज, पगार आणि इतर',
    ),
    steps: [
      const TourStep(
        Icons.account_balance_wallet_rounded,
        TourText('Money The Shop Spends', 'दुकान का खर्च', 'दुकानाचा खर्च'),
        TourText(
          'Write rent, electricity and other costs here. The dashboard takes them off, so you see the real profit.',
          'किराया, बिजली और बाकी खर्च यहां लिखें। डैशबोर्ड इन्हें घटाता है, ताकि असली लाभ दिखे।',
          'भाडे, वीज आणि इतर खर्च इथे लिहा. डॅशबोर्ड ते वजा करतो, म्हणजे खरा नफा दिसतो.',
        ),
        flow: [
          (
            Icons.trending_up_rounded,
            TourText('Sale Profit', 'बिक्री लाभ', 'विक्री नफा'),
          ),
          (Icons.remove_circle_rounded, TourText('Expenses', 'खर्च', 'खर्च')),
          (
            Icons.savings_rounded,
            TourText('Real Profit', 'असली लाभ', 'खरा नफा'),
          ),
        ],
      ),
      TourStep(
        Icons.add_rounded,
        const TourText('Add An Expense', 'खर्च जोड़ें', 'खर्च जोडा'),
        const TourText(
          'Press Add Expense, choose the kind, type the amount and how you paid.',
          'खर्च जोड़ें दबाएं, प्रकार चुनें, राशि और भुगतान का तरीका लिखें।',
          'खर्च जोडा दाबा, प्रकार निवडा, रक्कम आणि पैसे कसे दिले ते लिहा.',
        ),
        spots: [
          TourSpot.text((t) => [t.addExpense, 'Add Expense']),
        ],
        opens: true,
      ),
      TourStep(
        Icons.payments_rounded,
        const TourText('Total Expenses', 'कुल खर्च', 'एकूण खर्च'),
        const TourText(
          'The sum of the expenses in the list below.',
          'नीचे की सूची के सभी खर्च का जोड़।',
          'खालील यादीतील सर्व खर्चाची बेरीज.',
        ),
        spots: [
          TourSpot.text((t) => ['Total Expenses'], card: true),
        ],
      ),
      TourStep(
        Icons.category_rounded,
        const TourText('Kinds Of Expenses', 'खर्च के प्रकार', 'खर्चाचे प्रकार'),
        const TourText(
          'Press a kind, for example Rent, to see only that. Choose the month next to it.',
          'किसी प्रकार को दबाएं, जैसे Rent, और सिर्फ वही देखें। महीना पास में चुनें।',
          'एखादा प्रकार दाबा, उदा. Rent, आणि फक्त तोच पाहा. महिना बाजूला निवडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.allCategories, 'All Categories']),
        ],
      ),
      const TourStep(
        Icons.table_rows_rounded,
        _tableTitle,
        TourText(
          'Press Amount in the heading to see the biggest cost first. Tick rows to add them up. Edit and delete are on the row.',
          'सबसे बड़ा खर्च पहले देखने के लिए शीर्षक में रकम दबाएं। जोड़ देखने के लिए टिक करें। बदलना और हटाना पंक्ति में है।',
          'सर्वात मोठा खर्च आधी पाहण्यासाठी शीर्षकातील रक्कम दाबा. बेरीज पाहण्यासाठी टिक करा. बदलणे आणि हटवणे ओळीत आहे.',
        ),
        on: TourOn.desktop,
        spots: [TourSpot.key(ValueKey('expense-sort-amount'))],
      ),
      TourStep(
        Icons.picture_as_pdf_rounded,
        const TourText('Expense Report', 'खर्च रिपोर्ट', 'खर्च अहवाल'),
        const TourText(
          'Makes a report of the expenses you see.',
          'दिख रहे खर्च की रिपोर्ट बनाता है।',
          'दिसणाऱ्या खर्चाचा अहवाल बनवते.',
        ),
        spots: [
          TourSpot.text((t) => [t.generateReport, 'Generate Report']),
        ],
        opens: true,
      ),
    ],
  );

  // ---------------------------------------------------------------- Reports
  static final _reports = TourModule(
    id: 'reports',
    module: AppModule.reports,
    icon: Icons.assessment_rounded,
    name: const TourText(
      'Business Reports',
      'व्यवसाय रिपोर्ट',
      'व्यवसाय अहवाल',
    ),
    about: const TourText(
      'PDF And Excel Of Everything',
      'हर चीज का PDF और Excel',
      'प्रत्येक गोष्टीचे PDF आणि Excel',
    ),
    steps: [
      const TourStep(
        Icons.assessment_rounded,
        TourText(
          'All Reports In One Place',
          'सभी रिपोर्ट एक जगह',
          'सर्व अहवाल एकाच ठिकाणी',
        ),
        TourText(
          'Choose a report, choose the days, and get a file for yourself or your accountant.',
          'रिपोर्ट चुनें, दिन चुनें, और अपने या अकाउंटेंट के लिए फाइल पाएं।',
          'अहवाल निवडा, दिवस निवडा, आणि स्वतःसाठी किंवा अकाउंटंटसाठी फाइल मिळवा.',
        ),
        flow: [
          (Icons.list_alt_rounded, TourText('Report', 'रिपोर्ट', 'अहवाल')),
          (Icons.date_range_rounded, TourText('Days', 'दिन', 'दिवस')),
          (
            Icons.picture_as_pdf_rounded,
            TourText('PDF Or Excel', 'PDF या Excel', 'PDF किंवा Excel'),
          ),
        ],
      ),
      TourStep(
        Icons.list_alt_rounded,
        const TourText('Choose A Report', 'रिपोर्ट चुनें', 'अहवाल निवडा'),
        const TourText(
          'Sales, purchases, stock, customers, expenses and GST. Press the one you need. Reports with products also show the batch number.',
          'बिक्री, खरीद, स्टॉक, ग्राहक, खर्च और GST। जो चाहिए उसे दबाएं। उत्पाद वाली रिपोर्ट में बैच नंबर भी दिखता है।',
          'विक्री, खरेदी, स्टॉक, ग्राहक, खर्च आणि GST. हवा तो दाबा. उत्पादनांच्या अहवालात बॅच नंबरही दिसतो.',
        ),
        spots: [
          TourSpot.text((t) => ['Sales / Bills'], card: true),
        ],
      ),
      TourStep(
        Icons.date_range_rounded,
        const TourText(
          'Period And Format',
          'अवधि और प्रारूप',
          'कालावधी आणि प्रकार',
        ),
        const TourText(
          'After you press a report, choose the days. Then choose PDF to print or Excel to calculate.',
          'रिपोर्ट दबाने के बाद दिन चुनें। फिर प्रिंट के लिए PDF या हिसाब के लिए Excel चुनें।',
          'अहवाल दाबल्यावर दिवस निवडा. मग प्रिंटसाठी PDF किंवा हिशोबासाठी Excel निवडा.',
        ),
        spots: [
          TourSpot.text((t) => ['Excel']),
        ],
      ),
      TourStep(
        Icons.download_rounded,
        const TourText('Get The File', 'फाइल पाएं', 'फाइल मिळवा'),
        const TourText(
          'Preview shows the report first. Generate makes the file, ready to share.',
          'Preview पहले रिपोर्ट दिखाता है। Generate फाइल बनाता है, जिसे शेयर कर सकते हैं।',
          'Preview आधी अहवाल दाखवतो. Generate फाइल बनवते, जी शेअर करता येते.',
        ),
        spots: [
          TourSpot.text((t) => ['Generate PDF']),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- GST
  static final _gst = TourModule(
    id: 'gst',
    module: AppModule.gst,
    icon: Icons.account_balance_rounded,
    name: const TourText('My GST', 'मेरा GST', 'माझा GST'),
    about: const TourText(
      'Tax To Pay And Report For Your CA',
      'देने वाला टैक्स और CA के लिए रिपोर्ट',
      'भरायचा कर आणि CA साठी अहवाल',
    ),
    steps: [
      const TourStep(
        Icons.account_balance_rounded,
        TourText(
          'GST In Simple Words',
          'आसान शब्दों में GST',
          'सोप्या शब्दांत GST',
        ),
        TourText(
          'You collect GST on sales. You already paid GST on purchases. You pay only the difference to the government.',
          'बिक्री पर आप GST लेते हैं। खरीद पर आप GST दे चुके हैं। सरकार को सिर्फ अंतर देना होता है।',
          'विक्रीवर तुम्ही GST घेता. खरेदीवर तुम्ही GST दिला आहे. सरकारला फक्त फरक द्यायचा असतो.',
        ),
        flow: [
          (
            Icons.add_circle_rounded,
            TourText('GST From Sales', 'बिक्री का GST', 'विक्रीचा GST'),
          ),
          (
            Icons.remove_circle_rounded,
            TourText('GST On Purchases', 'खरीद का GST', 'खरेदीचा GST'),
          ),
          (
            Icons.account_balance_rounded,
            TourText('To Pay', 'देना है', 'भरायचे'),
          ),
        ],
      ),
      TourStep(
        Icons.date_range_rounded,
        const TourText('Choose The Month', 'महीना चुनें', 'महिना निवडा'),
        const TourText(
          'GST is counted month by month. Last Month is the one you usually file.',
          'GST महीने के हिसाब से गिना जाता है। आम तौर पर पिछला महीना फाइल होता है।',
          'GST महिन्यानुसार मोजला जातो. साधारणपणे मागचा महिना फाइल केला जातो.',
        ),
        spots: [
          TourSpot.text((t) => [t.gstThisMonth]),
        ],
      ),
      TourStep(
        Icons.payments_rounded,
        const TourText('GST To Pay', 'देने वाला GST', 'भरायचा GST'),
        const TourText(
          'The big number is the GST you have to pay in cash for the chosen period.',
          'बड़ी संख्या चुनी हुई अवधि के लिए नकद देने वाला GST है।',
          'मोठा आकडा म्हणजे निवडलेल्या कालावधीसाठी रोख भरायचा GST.',
        ),
        spots: [
          TourSpot.text((t) => [t.gstCashToPay, t.gstNetPayable], card: true),
        ],
      ),
      TourStep(
        Icons.event_available_rounded,
        const TourText(
          'Filing Dates',
          'फाइल करने की तारीख',
          'फाइल करण्याची तारीख',
        ),
        const TourText(
          'The last days for GSTR-1 and GSTR-3B, with the days left.',
          'GSTR-1 और GSTR-3B की आखिरी तारीख, बचे हुए दिनों के साथ।',
          'GSTR-1 आणि GSTR-3B ची शेवटची तारीख, उरलेल्या दिवसांसह.',
        ),
        spots: [
          TourSpot.text((t) => [t.gstDueDatesTitle], card: true),
          const TourSpot.icon(Icons.event_rounded),
        ],
      ),
      TourStep(
        Icons.table_chart_rounded,
        const TourText('Tax Details', 'टैक्स विवरण', 'कर तपशील'),
        const TourText(
          'Every sale and purchase behind the number, in tables. Made for your CA.',
          'संख्या के पीछे की हर बिक्री और खरीद, टेबल में। आपके CA के लिए।',
          'आकड्यामागील प्रत्येक विक्री आणि खरेदी, टेबलमध्ये. तुमच्या CA साठी.',
        ),
        spots: [
          TourSpot.text((t) => [t.gstTaxDetailsTitle, t.gstSeeTaxDetails]),
        ],
        opens: true,
      ),
      TourStep(
        Icons.send_rounded,
        const TourText(
          'Send It To Your CA',
          'अपने CA को भेजें',
          'तुमच्या CA ला पाठवा',
        ),
        const TourText(
          'One press makes the report. Send it on WhatsApp or by email. Your CA checks it before filing.',
          'एक बार दबाने पर रिपोर्ट बनती है। WhatsApp या ईमेल से भेजें। फाइल करने से पहले CA जांच करता है।',
          'एकदा दाबले की अहवाल बनतो. WhatsApp किंवा ईमेलने पाठवा. फाइल करण्यापूर्वी CA तपासतो.',
        ),
        spots: [
          TourSpot.text((t) => [t.gstExportReport]),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Employees
  static final _employees = TourModule(
    id: 'employees',
    module: AppModule.employees,
    icon: Icons.groups_rounded,
    name: const TourText('Employees', 'कर्मचारी', 'कर्मचारी'),
    about: const TourText(
      'Logins For Your Staff',
      'आपके कर्मचारियों के लॉगिन',
      'तुमच्या कर्मचाऱ्यांचे लॉगिन',
    ),
    steps: [
      const TourStep(
        Icons.groups_rounded,
        TourText(
          'Your Staff, Your Rules',
          'आपके कर्मचारी, आपके नियम',
          'तुमचे कर्मचारी, तुमचे नियम',
        ),
        TourText(
          'Give an employee a login of their own. They see only the parts of the app that you allow.',
          'कर्मचारी को अपना लॉगिन दें। वह ऐप के सिर्फ वही हिस्से देखता है जिनकी आप अनुमति दें।',
          'कर्मचाऱ्याला स्वतःचा लॉगिन द्या. तुम्ही परवानगी दिलेले भागच त्याला दिसतात.',
        ),
        flow: [
          (Icons.person_add_rounded, TourText('Add', 'जोड़ें', 'जोडा')),
          (
            Icons.checklist_rounded,
            TourText('Allow', 'अनुमति दें', 'परवानगी द्या'),
          ),
          (
            Icons.login_rounded,
            TourText('They Log In', 'वे लॉगिन करें', 'ते लॉगिन करतात'),
          ),
        ],
      ),
      TourStep(
        Icons.person_add_rounded,
        const TourText('Add An Employee', 'कर्मचारी जोड़ें', 'कर्मचारी जोडा'),
        const TourText(
          'Press here. Write the name and login, then tick the modules they may use.',
          'यहां दबाएं। नाम और लॉगिन लिखें, फिर जिन मॉड्यूल की अनुमति देनी है उन्हें चुनें।',
          'इथे दाबा. नाव आणि लॉगिन लिहा, मग परवानगी द्यायची ती मॉड्यूल निवडा.',
        ),
        spots: [
          TourSpot.text((t) => [t.addEmployee, 'Add employee']),
        ],
        opens: true,
      ),
      TourStep(
        Icons.toggle_on_rounded,
        const TourText(
          'Active Or Inactive',
          'सक्रिय या निष्क्रिय',
          'सक्रिय किंवा निष्क्रिय',
        ),
        const TourText(
          'Someone left the job? Set them to inactive and they cannot log in any more. Their old bills stay.',
          'किसी ने काम छोड़ा? उसे निष्क्रिय करें, फिर वह लॉगिन नहीं कर सकता। उसके पुराने बिल बने रहते हैं।',
          'कोणी काम सोडले? त्याला निष्क्रिय करा, मग तो लॉगिन करू शकत नाही. त्याची जुनी बिले तशीच राहतात.',
        ),
        spots: [
          TourSpot.text((t) => ['Inactive']),
        ],
      ),
    ],
  );

  // ---------------------------------------------------------------- Account
  static final _account = TourModule(
    id: 'account',
    icon: Icons.manage_accounts_rounded,
    name: const TourText(
      'Account & Settings',
      'खाता और सेटिंग्स',
      'खाते आणि सेटिंग्ज',
    ),
    about: const TourText(
      'Profile, Language, Theme And Security',
      'प्रोफ़ाइल, भाषा, थीम और सुरक्षा',
      'प्रोफाइल, भाषा, थीम आणि सुरक्षा',
    ),
    steps: [
      TourStep(
        Icons.person_rounded,
        const TourText('Profile', 'प्रोफ़ाइल', 'प्रोफाइल'),
        const TourText(
          'Your name, phone and address. The name you save here is shown in the menu.',
          'आपका नाम, फोन और पता। यहां सेव किया नाम मेनू में दिखता है।',
          'तुमचे नाव, फोन आणि पत्ता. इथे सेव्ह केलेले नाव मेनूमध्ये दिसते.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => [t.profile]),
        ],
      ),
      TourStep(
        Icons.lock_rounded,
        const TourText('Change Password', 'पासवर्ड बदलें', 'पासवर्ड बदला'),
        const TourText(
          'Change it when someone else knows your password.',
          'किसी और को पासवर्ड पता चले तो इसे बदल दें।',
          'दुसऱ्या कोणाला पासवर्ड कळला तर तो बदला.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => [t.changePassword]),
        ],
      ),
      if (TwoStepVerificationService.offered)
        TourStep(
          Icons.verified_user_rounded,
          const TourText(
            'Two-Step Verification',
            'दो-चरण सत्यापन',
            'दोन-टप्पे पडताळणी',
          ),
          const TourText(
            'Extra safety. After the password, a code is asked at login.',
            'अतिरिक्त सुरक्षा। लॉगिन पर पासवर्ड के बाद एक कोड पूछा जाता है।',
            'अतिरिक्त सुरक्षा. लॉगिन करताना पासवर्डनंतर एक कोड विचारला जातो.',
          ),
          place: TourPlace.menu,
          spots: [
            TourSpot.text((t) => [t.twoStepVerification]),
          ],
        ),
      TourStep(
        Icons.language_rounded,
        const TourText('Language', 'भाषा', 'भाषा'),
        const TourText(
          'Use the app in English, Hindi or Marathi.',
          'ऐप को अंग्रेजी, हिंदी या मराठी में चलाएं।',
          'ॲप इंग्रजी, हिंदी किंवा मराठीत वापरा.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => [t.language]),
        ],
      ),
      TourStep(
        Icons.palette_rounded,
        const TourText('Theme', 'थीम', 'थीम'),
        const TourText(
          'Light or dark, your favourite colour, and the font.',
          'लाइट या डार्क, आपका पसंदीदा रंग और फॉन्ट।',
          'लाइट किंवा डार्क, तुमचा आवडता रंग आणि फॉन्ट.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => ['Theme']),
        ],
      ),
      TourStep(
        Icons.notifications_rounded,
        const TourText('Notifications', 'सूचनाएं', 'सूचना'),
        const TourText(
          'The phone reminds you of orders and of goods that run low.',
          'फोन आपको ऑर्डर और कम होते माल की याद दिलाता है।',
          'फोन तुम्हाला ऑर्डर आणि कमी होणाऱ्या मालाची आठवण करून देतो.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => [t.notifications]),
        ],
        on: TourOn.phone,
      ),
      TourStep(
        Icons.school_rounded,
        const TourText('App Tour', 'ऐप टूर', 'ॲप टूर'),
        const TourText(
          'All tours are here. Watch them again whenever you like.',
          'सभी टूर यहां हैं। जब चाहें फिर से देखें।',
          'सर्व टूर इथे आहेत. हवे तेव्हा पुन्हा पाहा.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => ['App Tour', 'ऐप टूर', 'ॲप टूर']),
        ],
      ),
      TourStep(
        Icons.logout_rounded,
        const TourText('Logout', 'लॉगआउट', 'लॉगआउट'),
        const TourText(
          'Log out when someone else uses this phone or computer.',
          'कोई और यह फोन या कंप्यूटर चलाए तो लॉगआउट करें।',
          'दुसरे कोणी हा फोन किंवा कॉम्प्युटर वापरणार असेल तर लॉगआउट करा.',
        ),
        place: TourPlace.menu,
        spots: [
          TourSpot.text((t) => [t.logout, 'Logout']),
        ],
      ),
    ],
  );
}
