import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart'
    show FontAwesomeIcons;

import '../../core/localization/app_localizations.dart';
import 'tour_models.dart';
import 'tour_words.dart';

/// Explains one kind of field or button wherever it stands in the app.
class TourWord {
  /// Labels as the page shows them.
  final List<String> Function(AppLocalizations t) names;

  /// For buttons without a text.
  final List<IconData> icons;
  final TourWordOn on;
  final TourText text;

  /// Heading of the card. Null: the label of the page is used.
  final TourText? title;

  const TourWord(
    this.names,
    this.text, {
    this.icons = const [],
    this.on = TourWordOn.any,
    this.title,
  });
}

enum TourWordOn { any, field, press, toggle }

/// First sentence about a drawer, popup or page.
class TourIntro {
  final List<String> Function(AppLocalizations t) names;
  final IconData icon;
  final TourText text;

  const TourIntro(this.names, this.icon, this.text);
}

/// Word book of the tours: every label is explained once and used everywhere.
/// The first word that fits is taken.
class TourBook {
  static final List<TourWord> words = [
    TourWord(
      (t) => [t.compactRows],
      const TourText(
        'Makes the rows smaller, so you see more at once. Press again to go back.',
        'पंक्तियां छोटी होती हैं, एक साथ ज्यादा दिखता है। वापस जाने के लिए फिर दबाएं।',
        'ओळी लहान होतात, एकाच वेळी जास्त दिसते. परत जाण्यासाठी पुन्हा दाबा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.tableColumns],
      const TourText(
        'Choose which columns the table shows. The app remembers it.',
        'चुनें कि तालिका में कौन से कॉलम दिखें। ऐप इसे याद रखता है।',
        'तक्त्यात कोणते कॉलम दिसावेत ते निवडा. ॲप ते लक्षात ठेवते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.allSuppliers],
      const TourText(
        'Choose one supplier to see only what you bought there.',
        'एक आपूर्तिकर्ता चुनें, फिर सिर्फ उससे की गई खरीद दिखेगी।',
        'एक पुरवठादार निवडा, मग फक्त त्याच्याकडून केलेली खरेदी दिसेल.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.searchProducts,
        t.searchProductOrCompany,
        t.searchCompanies,
        t.searchCustomers,
        'Search employees',
        t.searchEventsOrOrders,
        'Search expenses',
        'Search expenses...',
        t.searchBills,
        t.searchSupplier,
        t.searchSuppliers,
        t.searchQuotations,
        'Search reports',
        t.searchUnits,
        'Search by name, company or code',
        'Search by name, company or code...',
        t.searchCustomerHint,
        t.searchByNameOrPhone,
        t.searchBatches,
        t.searchByCompany,
        t.searchBySupplier,
        t.searchByProduct,
        t.waSearch,
      ],
      const TourText(
        'Type a few letters. The list then shows only what matches.',
        'कुछ अक्षर लिखें। सूची में सिर्फ मिलते हुए नाम दिखेंगे।',
        'काही अक्षरे लिहा. यादीत फक्त जुळणारी नावे दिसतील.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.billSearchHint,
        'Product code or barcode',
        'Product code or name',
        t.quickAddByCodeOrSearch,
      ],
      const TourText(
        'Scan a barcode, or type the name or code of a product. Then pick it to add it.',
        'बारकोड स्कैन करें, या उत्पाद का नाम या कोड लिखें। फिर चुनकर जोड़ें।',
        'बारकोड स्कॅन करा, किंवा उत्पादनाचे नाव किंवा कोड लिहा. मग निवडून जोडा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Waiting for scan'],
      const TourText(
        'With a barcode reader, scan now. The code appears here by itself.',
        'बारकोड रीडर से अभी स्कैन करें। कोड यहां अपने आप आएगा।',
        'बारकोड रीडरने आता स्कॅन करा. कोड इथे आपोआप येतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Enter barcode number',
        'Enter barcode...',
        'Enter custom barcode...',
      ],
      const TourText(
        'Type the number printed below the barcode.',
        'बारकोड के नीचे छपा नंबर लिखें।',
        'बारकोडखाली छापलेला नंबर लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.companyName, t.enterCompanyName],
      const TourText(
        'The name of the company that makes or brands the product.',
        'उत्पाद बनाने वाली कंपनी का नाम।',
        'उत्पादन बनवणाऱ्या कंपनीचे नाव.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Company Code (Optional)', t.companyCode, t.supplierCode],
      const TourText(
        'A short code, so that you find it faster in long lists.',
        'छोटा कोड, ताकि लंबी सूची में जल्दी मिले।',
        'छोटा कोड, म्हणजे लांब यादीत पटकन सापडेल.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.agencyName, t.enterAgencyName],
      const TourText(
        'The name of the agency or shop you buy from. It is shown on purchases and in the supplier ledger.',
        'जिस एजेंसी या दुकान से खरीदते हैं उसका नाम। यह खरीद और सप्लायर के खाते में दिखता है।',
        'ज्या एजन्सी किंवा दुकानातून घेता तिचे नाव. ते खरेदीत आणि सप्लायरच्या खात्यात दिसते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Contact Person (Optional)',
        t.contactPerson,
        t.supplierPerson,
        t.enterSupplierPerson,
      ],
      const TourText(
        'The name of the person you talk to there.',
        'वहां जिनसे आप बात करते हैं उनका नाम।',
        'तिथे तुम्ही ज्यांच्याशी बोलता त्यांचे नाव.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Contact Number (Optional)',
        t.contactNumber,
        t.phone,
        'Phone (optional)',
        t.enterTenDigitNumber,
        '10 digit number',
        t.phoneNumber,
        t.phoneNumberOptional,
        t.enterShopPhone,
        t.enterPhoneNumberProfile,
        t.mobile,
        t.pdfBillMobileColon,
        t.pdfBillMobilePrefix,
        t.contact,
      ],
      const TourText(
        'The 10-digit mobile number, without +91. Used for calls and WhatsApp.',
        '10 अंकों का मोबाइल नंबर, +91 के बिना। कॉल और WhatsApp के लिए।',
        '10 अंकी मोबाइल नंबर, +91 शिवाय. कॉल आणि WhatsApp साठी.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Email Address (Optional)',
        t.emailAddress,
        t.enterShopEmail,
        t.yourEmail,
      ],
      const TourText(
        'The email address, for example name@gmail.com.',
        'ईमेल पता, जैसे name@gmail.com।',
        'ईमेल पत्ता, उदा. name@gmail.com.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Address (Optional)',
        t.address,
        t.enterShopAddress,
        t.enterAddress,
      ],
      const TourText(
        'House, street and area, so that you can find the place later.',
        'मकान, गली और इलाका, ताकि बाद में जगह मिल सके।',
        'घर, गल्ली आणि परिसर, म्हणजे नंतर जागा सापडेल.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterPincode, t.pincode, 'PIN code'],
      const TourText(
        'The 6-digit PIN code of the area.',
        'इलाके का 6 अंकों का पिन कोड।',
        'परिसराचा 6 अंकी पिन कोड.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.name, t.customerName, t.fullName, t.enterFullName, t.firstName],
      const TourText(
        'Write the name here. It is shown in lists and on bills.',
        'यहां नाम लिखें। यह सूची और बिल पर दिखता है।',
        'इथे नाव लिहा. ते यादीत आणि बिलावर दिसते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.lastName],
      const TourText(
        'The family name. It helps when two people have the same first name.',
        'उपनाम। एक ही नाम के दो लोग हों तो काम आता है।',
        'आडनाव. एकाच नावाचे दोन जण असतील तर उपयोगी पडते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Birth date (Optional)', t.customerBirthDate, 'Date of birth'],
      const TourText(
        'Press and pick the date of birth from the calendar.',
        'दबाएं और कैलेंडर से जन्म तारीख चुनें।',
        'दाबा आणि कॅलेंडरमधून जन्मतारीख निवडा.',
      ),
    ),
    TourWord(
      (t) => ['Login email'],
      const TourText(
        'The employee signs in to the app with this email address.',
        'कर्मचारी इस ईमेल पते से ऐप में साइन इन करता है।',
        'कर्मचारी या ईमेल पत्त्याने ॲपमध्ये साइन इन करतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Temporary password'],
      const TourText(
        'A first password for the employee. Ask them to change it later.',
        'कर्मचारी का पहला पासवर्ड। बाद में बदलने को कहें।',
        'कर्मचाऱ्याचा पहिला पासवर्ड. नंतर बदलायला सांगा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Gov ID type'],
      const TourText(
        'Choose which ID card the employee showed you.',
        'चुनें कि कर्मचारी ने कौन सा पहचान पत्र दिखाया।',
        'कर्मचाऱ्याने कोणते ओळखपत्र दाखवले ते निवडा.',
      ),
    ),
    TourWord(
      (t) => ['Gov ID number / proof'],
      const TourText(
        'The number written on that ID card.',
        'उस पहचान पत्र पर लिखा नंबर।',
        'त्या ओळखपत्रावरील नंबर.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Salary (₹)', t.gstSalaryCost],
      const TourText(
        'How much this employee is paid. The salary slip uses it.',
        'इस कर्मचारी का वेतन। वेतन पर्ची में यही आता है।',
        'या कर्मचाऱ्याचा पगार. पगार पावतीत हाच येतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.salaryEmployeePf, t.salaryEmployerPf],
      const TourText(
        'The provident fund amount for this month. Leave it empty when there is none.',
        'इस महीने की PF राशि। न हो तो खाली छोड़ें।',
        'या महिन्याची PF रक्कम. नसेल तर रिकामे ठेवा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.salaryEmployeeEsi, t.salaryEmployerEsi],
      const TourText(
        'The ESI amount for this month. Leave it empty when there is none.',
        'इस महीने की ESI राशि। न हो तो खाली छोड़ें।',
        'या महिन्याची ESI रक्कम. नसेल तर रिकामे ठेवा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.salaryTds],
      const TourText(
        'Income tax that you keep back from the salary.',
        'वेतन से काटा गया आयकर।',
        'पगारातून कापलेला आयकर.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Token number', 'Token #', t.employeeTokenQty],
      const TourText(
        'The number of the employee who made this sale.',
        'जिस कर्मचारी ने यह बिक्री की उसका नंबर।',
        'ज्या कर्मचाऱ्याने ही विक्री केली त्याचा नंबर.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.orderName],
      const TourText(
        'A name you recognise, for example: Wedding of Asha.',
        'पहचान का नाम, जैसे: आशा की शादी।',
        'ओळखता येईल असे नाव, उदा.: आशाचे लग्न.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.descriptionOptional, t.description, t.serviceDescription],
      const TourText(
        'Write a few words more if you want. You may leave it empty.',
        'चाहें तो कुछ और शब्द लिखें। खाली भी छोड़ सकते हैं।',
        'हवे असल्यास आणखी काही शब्द लिहा. रिकामेही ठेवू शकता.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.locationVenueOptional],
      const TourText(
        'Where the goods must be delivered or the order takes place.',
        'सामान कहां पहुंचाना है या ऑर्डर कहां होगा।',
        'माल कुठे पोहोचवायचा किंवा ऑर्डर कुठे आहे.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Additional Order Charges',
        t.serviceChargesAmountLabel,
        'Charges',
        'Service Charges',
        '0.00',
      ],
      const TourText(
        'Extra money for delivery, setup or service. It is added to the total.',
        'डिलीवरी, सेटअप या सेवा का अतिरिक्त पैसा। यह कुल में जुड़ता है।',
        'डिलिव्हरी, सेटअप किंवा सेवेचे जादा पैसे. ते एकूण रकमेत जोडले जातात.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Charge name', 'e.g., Setup, Delivery, Pickup'],
      const TourText(
        'What the extra charge is for, for example: Delivery.',
        'अतिरिक्त शुल्क किस लिए है, जैसे: डिलीवरी।',
        'जादा शुल्क कशासाठी आहे, उदा.: डिलिव्हरी.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Advance Amount Received', t.financeAdvance, t.dashEventsAdvance],
      const TourText(
        'Money the customer has already paid. The rest stays pending.',
        'ग्राहक जो पैसा पहले दे चुका है। बाकी रकम बकाया रहती है।',
        'ग्राहकाने आधीच दिलेले पैसे. उरलेली रक्कम बाकी राहते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Additional Notes (Optional)',
        t.notes,
        t.expNotesLabel,
        'Notes (Optional)',
      ],
      const TourText(
        'A note for yourself. You may leave it empty.',
        'आपके लिए नोट। खाली छोड़ सकते हैं।',
        'तुमच्यासाठी नोंद. रिकामे ठेवू शकता.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.cancelOrderReasonLabel, t.cancelOrderReasonHint],
      const TourText(
        'Write why the order is cancelled, so you remember it later.',
        'ऑर्डर क्यों रद्द हुआ लिखें, ताकि बाद में याद रहे।',
        'ऑर्डर का रद्द झाली ते लिहा, म्हणजे नंतर लक्षात राहील.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterProductName, t.productName, t.scanInvoiceProductName],
      const TourText(
        'The name of the product as you want it on the bill.',
        'उत्पाद का नाम, जैसा बिल पर चाहिए।',
        'उत्पादनाचे नाव, जसे बिलावर हवे तसे.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Purchase Price (Optional)', t.purchasePrice],
      const TourText(
        'What you pay the supplier for one. The app uses it to count your profit.',
        'एक के लिए आप सप्लायर को क्या देते हैं। इससे ऐप मुनाफा गिनता है।',
        'एका नगासाठी तुम्ही सप्लायरला काय देता. यावरून ॲप नफा मोजते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.salesPrice, 'Sale Price', 'Selling Price'],
      const TourText(
        'What the customer pays for one.',
        'एक के लिए ग्राहक क्या देता है।',
        'एका नगासाठी ग्राहक काय देतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Rate / pcs', t.rate],
      const TourText(
        'The price of one. Change it here only for this bill.',
        'एक की कीमत। यहां सिर्फ इस बिल के लिए बदलें।',
        'एका नगाची किंमत. इथे फक्त या बिलासाठी बदला.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Discount %', t.discount],
      const TourText(
        'Write how much you give off. The total becomes smaller at once.',
        'कितनी छूट देनी है लिखें। कुल रकम तुरंत कम हो जाती है।',
        'किती सूट द्यायची ते लिहा. एकूण रक्कम लगेच कमी होते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.pdfBillMrp],
      const TourText(
        'The highest price printed on the packet.',
        'पैकेट पर छपी अधिकतम कीमत।',
        'पाकिटावर छापलेली जास्तीत जास्त किंमत.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Size'],
      const TourText(
        'The size, for example: M, L or 42.',
        'साइज, जैसे: M, L या 42।',
        'साइज, उदा.: M, L किंवा 42.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Color'],
      const TourText(
        'The colour, to tell similar products apart.',
        'रंग, ताकि एक जैसे उत्पाद पहचान सकें।',
        'रंग, म्हणजे सारखी उत्पादने ओळखता येतील.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.category],
      const TourText(
        'The group it belongs to, for example: Tablets or Shirts.',
        'यह किस समूह में है, जैसे: गोलियां या शर्ट।',
        'हे कोणत्या गटात आहे, उदा.: गोळ्या किंवा शर्ट.',
      ),
    ),
    TourWord(
      (t) => ['Composition'],
      const TourText(
        'What the medicine contains, for example: Paracetamol 500 mg.',
        'दवा में क्या है, जैसे: पैरासिटामोल 500 mg।',
        'औषधात काय आहे, उदा.: पॅरासिटामॉल 500 mg.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Drug schedule (H / H1 / X)', t.drugSchedule],
      const TourText(
        'Fill this in for medicines that need a prescription. H1 medicines go into their own register.',
        'पर्ची वाली दवाओं के लिए भरें। H1 दवाएं अलग रजिस्टर में जाती हैं।',
        'प्रिस्क्रिप्शन लागणाऱ्या औषधांसाठी भरा. H1 औषधे वेगळ्या नोंदवहीत जातात.',
      ),
    ),
    TourWord(
      (t) => [t.hsnCode],
      const TourText(
        'The tax code of the product. Your supplier\'s bill shows it.',
        'उत्पाद का टैक्स कोड। यह सप्लायर के बिल पर होता है।',
        'उत्पादनाचा कर कोड. तो सप्लायरच्या बिलावर असतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.initialStock],
      const TourText(
        'How many you have in the shop right now.',
        'अभी दुकान में कितने हैं।',
        'आत्ता दुकानात किती आहेत.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.minStockLevel],
      const TourText(
        'When the stock falls to this number, the app tells you to buy more.',
        'स्टॉक इस संख्या तक घटने पर ऐप और खरीदने को कहता है।',
        'स्टॉक या आकड्यापर्यंत कमी झाल्यावर ॲप आणखी खरेदी करायला सांगते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'CGST % (= SGST %)',
        'CGST %',
        'SGST %',
        'IGST %',
        t.cgstPercent,
        t.sgstPercent,
        t.igstPercent,
        t.otherTaxPercent,
      ],
      const TourText(
        'The tax rate in percent. If you are not sure, ask your CA.',
        'टैक्स की दर प्रतिशत में। पक्का न हो तो अपने CA से पूछें।',
        'कराचा दर टक्क्यांमध्ये. खात्री नसेल तर तुमच्या CA ला विचारा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.otherTaxName],
      const TourText(
        'The name of this tax as it should stand on the bill.',
        'इस टैक्स का नाम, जैसा बिल पर चाहिए।',
        'या कराचे नाव, जसे बिलावर हवे तसे.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        'Column Name',
        'Column For',
        'Placeholder (optional)',
        'Hint text for the field',
        'Default Value (optional)',
      ],
      const TourText(
        'You can make your own box. Give it a name. The hint and the first value are your choice.',
        'अपना खाना बना सकते हैं। उसे नाम दें। संकेत और पहला मान आपकी मर्जी से।',
        'स्वतःचा रकाना बनवू शकता. त्याला नाव द्या. सूचना आणि पहिले मूल्य तुमच्या इच्छेने.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Data Type'],
      const TourText(
        'Choose what may be written in the box: text, a number, or yes and no.',
        'चुनें कि खाने में क्या लिखा जाए: शब्द, संख्या, या हां और नहीं।',
        'रकान्यात काय लिहायचे ते निवडा: शब्द, संख्या, किंवा हो आणि नाही.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Dropdown Options', 'Comma separated: Option1, Option2, Option3'],
      const TourText(
        'Write the choices with a comma between them, for example: Red, Blue, Green.',
        'विकल्प कॉमा लगाकर लिखें, जैसे: लाल, नीला, हरा।',
        'पर्याय स्वल्पविराम देऊन लिहा, उदा.: लाल, निळा, हिरवा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.amount, t.employeeTokenAmount, t.enterAmount, t.amountDue],
      const TourText(
        'Write the amount in rupees.',
        'राशि रुपये में लिखें।',
        'रक्कम रुपयांत लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Expense Title', t.expTitleHint],
      const TourText(
        'What you spent the money on, for example: Electricity bill.',
        'पैसा किस पर खर्च हुआ, जैसे: बिजली का बिल।',
        'पैसे कशावर खर्च झाले, उदा.: वीज बिल.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.expPaidToOptional, 'e.g., State Electricity Board'],
      const TourText(
        'The person or office that got the money.',
        'जिस व्यक्ति या दफ्तर को पैसा मिला।',
        'ज्या व्यक्तीला किंवा कार्यालयाला पैसे मिळाले.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Stock units per 1', 'Stock units per 1 (→ Pcs)'],
      const TourText(
        'How many small ones are inside one big one. Example: 1 strip has 10 tablets, so write 10.',
        'एक बड़े में कितने छोटे हैं। जैसे: 1 पत्ते में 10 गोलियां, तो 10 लिखें।',
        'एका मोठ्यात किती लहान आहेत. उदा.: 1 स्ट्रिपमध्ये 10 गोळ्या, तर 10 लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.addCustomUnitHint, t.subunitRequiredHint],
      const TourText(
        'The name of the unit, for example: Carton.',
        'इकाई का नाम, जैसे: कार्टन।',
        'एककाचे नाव, उदा.: कार्टन.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.unit,
        t.buyingUnitLabel,
        t.soldUnitLabel,
        t.defaultUnitTitle,
        t.defaultPurchaseUnit,
        t.defaultSalesUnit,
        t.alsoSellInLabel,
        t.pdfBillItem,
        t.qty,
        'Kg',
        'Grams',
        'mg',
        'Feet',
        'Meter',
        'inches',
        'cm',
        'Ltr',
        'Ml',
        t.bottleSize500ml,
        t.bottleSize1Ltr,
        'Pcs',
        'Tablet',
      ],
      const TourText(
        'The unit you count in: pieces, kilos, litres or metres. Choose the one that fits.',
        'आप किसमें गिनते हैं: पीस, किलो, लीटर या मीटर। सही वाला चुनें।',
        'तुम्ही कशात मोजता: नग, किलो, लिटर किंवा मीटर. योग्य ते निवडा.',
      ),
      title: const TourText('Choose The Unit', 'इकाई चुनें', 'एकक निवडा'),
    ),
    TourWord(
      (t) => ['Strip → Tablet', 'Bag → Kg', 'Box → Pcs', 'Dozen → Pcs'],
      const TourText(
        'A big pack with small ones inside. You buy the pack and may sell one by one.',
        'बड़ा पैक जिसमें छोटे होते हैं। पैक खरीदें और एक-एक बेच सकते हैं।',
        'मोठा पॅक ज्यात लहान असतात. पॅक खरेदी करा आणि एकेक विकू शकता.',
      ),
      title: const TourText('Packs', 'पैक', 'पॅक'),
    ),
    TourWord(
      (t) => [t.masterUnitsTitle, t.subunitsTitle],
      const TourText(
        'A master unit is a pack, for example a box. A subunit is what is inside it, for example a piece.',
        'मास्टर इकाई पैक है, जैसे डिब्बा। सब इकाई उसके अंदर की चीज है, जैसे पीस।',
        'मास्टर एकक म्हणजे पॅक, उदा. बॉक्स. सब एकक म्हणजे त्यातील वस्तू, उदा. नग.',
      ),
      title: const TourText('Pack Or Single', 'पैक या एक', 'पॅक किंवा एक'),
    ),
    TourWord(
      (t) => [t.enterShopName, t.shopName],
      const TourText(
        'The name of your shop. It is printed large at the top of every bill.',
        'आपकी दुकान का नाम। यह हर बिल पर ऊपर बड़ा छपता है।',
        'तुमच्या दुकानाचे नाव. ते प्रत्येक बिलावर वर मोठे छापले जाते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterOwnerName, t.ownerName],
      const TourText(
        'The name of the shop owner.',
        'दुकान के मालिक का नाम।',
        'दुकानाच्या मालकाचे नाव.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterGstNumber, t.gstNumber, 'GST Number (Optional)'],
      const TourText(
        'The 15-letter GST number. Leave it empty if there is none.',
        '15 अक्षरों का GST नंबर। न हो तो खाली छोड़ें।',
        '15 अक्षरी GST नंबर. नसेल तर रिकामे ठेवा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterBankName, t.bankName],
      const TourText(
        'The name of your bank. It is printed on the bill.',
        'आपके बैंक का नाम। यह बिल पर छपता है।',
        'तुमच्या बँकेचे नाव. ते बिलावर छापले जाते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterAccountNumber, t.accountNumber],
      const TourText(
        'Your bank account number. Read it twice before you save.',
        'आपका बैंक खाता नंबर। सेव करने से पहले दो बार पढ़ें।',
        'तुमचा बँक खाते नंबर. सेव्ह करण्यापूर्वी दोनदा वाचा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterIfscCode, t.ifscCode],
      const TourText(
        'The code of your bank branch. It is on your cheque book.',
        'आपकी बैंक शाखा का कोड। यह चेक बुक पर होता है।',
        'तुमच्या बँक शाखेचा कोड. तो चेकबुकवर असतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterAccountHolderName, t.accountHolderName],
      const TourText(
        'The name in which the bank account is kept.',
        'बैंक खाता किसके नाम पर है।',
        'बँक खाते कोणाच्या नावावर आहे.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.upiIdHint, t.upiId],
      const TourText(
        'Your UPI ID. The payment QR on bills is made from it.',
        'आपकी UPI ID। बिल का भुगतान QR इसी से बनता है।',
        'तुमची UPI ID. बिलावरील पेमेंट QR यातूनच बनतो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterInvoiceTerms, t.pdfBillTermsAndConditions],
      const TourText(
        'Your shop rules. They are printed at the bottom of the bill.',
        'आपकी दुकान के नियम। ये बिल के नीचे छपते हैं।',
        'तुमच्या दुकानाचे नियम. ते बिलाच्या खाली छापले जातात.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.enterDrugLicenceNo, t.drugLicenceNo],
      const TourText(
        'The licence number of your medical shop. It is printed on the bill.',
        'आपकी मेडिकल दुकान का लाइसेंस नंबर। यह बिल पर छपता है।',
        'तुमच्या मेडिकल दुकानाचा परवाना नंबर. तो बिलावर छापला जातो.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Choose your shop category'],
      const TourText(
        'Choose what kind of shop you have. The forms then show the right boxes.',
        'चुनें कि आपकी दुकान किस तरह की है। फिर फॉर्म में सही खाने आते हैं।',
        'तुमचे दुकान कोणत्या प्रकारचे आहे ते निवडा. मग फॉर्ममध्ये योग्य रकाने येतात.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Number of labels to print'],
      const TourText(
        'How many stickers you want to print.',
        'कितने स्टिकर छापने हैं।',
        'किती स्टिकर छापायचे आहेत.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.widthMmLabel, t.heightMmLabel],
      const TourText(
        'Measure your sticker with a ruler and write the size in millimetres.',
        'स्टिकर को स्केल से नापें और नाप मिलीमीटर में लिखें।',
        'स्टिकर पट्टीने मोजा आणि माप मिलिमीटरमध्ये लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.selectProduct, t.scanInvoiceMatchProduct, 'Assign to Product'],
      const TourText(
        'Choose the product this is for.',
        'चुनें कि यह किस उत्पाद के लिए है।',
        'हे कोणत्या उत्पादनासाठी आहे ते निवडा.',
      ),
    ),
    TourWord(
      (t) => ['Select batch', t.batch],
      const TourText(
        'One batch is one lot you bought. It can have its own number and expiry date.',
        'एक बैच यानी एक बार खरीदा माल। उसका अपना नंबर और एक्सपायरी तारीख हो सकती है।',
        'एक बॅच म्हणजे एकदा खरेदी केलेला माल. त्याचा स्वतःचा नंबर आणि एक्सपायरी तारीख असू शकते.',
      ),
    ),
    TourWord(
      (t) => [
        t.scanInvoiceBatchNumber,
        'Batch / Lot No.',
        'Manufacturer batch or lot number',
      ],
      const TourText(
        'The batch number printed on the packet.',
        'पैकेट पर छपा बैच नंबर।',
        'पाकिटावर छापलेला बॅच नंबर.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.medicineCompartment,
        t.medicineCompartmentHint,
        t.stockRackLabel,
      ],
      const TourText(
        'Where it is kept in the shop, for example: Rack A-2.',
        'दुकान में कहां रखा है, जैसे: रैक A-2।',
        'दुकानात कुठे ठेवले आहे, उदा.: रॅक A-2.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.enterQuantity,
        t.quantity,
        'e.g. 7.250',
        'e.g. 7 or 7.250',
        t.returnQty,
        t.returnQtyLabel,
      ],
      const TourText(
        'How many, or how much. For goods sold by weight you may write 7.250.',
        'कितना या कितने। वजन वाले सामान में 7.250 लिख सकते हैं।',
        'किती नग किंवा किती वजन. वजनाच्या मालासाठी 7.250 लिहू शकता.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.productionDate,
        'Manufacturing Date',
        t.mfgDate,
        t.expiryDate,
        t.expiry,
      ],
      const TourText(
        'Pick the date that is printed on the packet.',
        'पैकेट पर छपी तारीख चुनें।',
        'पाकिटावर छापलेली तारीख निवडा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.purchaseDate, t.eventOrderDate, t.pdfBillEventDateColon],
      const TourText(
        'The day it happened. Press to choose another day.',
        'जिस दिन हुआ वह तारीख। दूसरा दिन चुनने के लिए दबाएं।',
        'ज्या दिवशी झाले तो दिवस. दुसरा दिवस निवडण्यासाठी दाबा.',
      ),
    ),
    TourWord(
      (t) => [
        t.warrantyMonths,
        t.warrantyPeriod,
        'Default Warranty',
        'Enter warranty in months',
      ],
      const TourText(
        'For how many months you give a warranty.',
        'कितने महीने की वारंटी देते हैं।',
        'किती महिन्यांची वॉरंटी देता.',
      ),
    ),
    TourWord(
      (t) => [t.oldPassword, t.enterOldPassword],
      const TourText(
        'The password you use now.',
        'अभी जो पासवर्ड है।',
        'आत्ता वापरता तो पासवर्ड.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [
        t.newPassword,
        t.enterNewPassword,
        t.confirmPassword,
        t.reenterNewPassword,
      ],
      const TourText(
        'Choose a new password with at least 6 letters or numbers. Write the same one in both boxes.',
        'कम से कम 6 अक्षर या अंक का नया पासवर्ड चुनें। दोनों खानों में वही लिखें।',
        'किमान 6 अक्षरे किंवा अंकांचा नवीन पासवर्ड निवडा. दोन्ही रकान्यांत तोच लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.emailOrContact],
      const TourText(
        'The email address or the mobile number you signed up with.',
        'जिस ईमेल या मोबाइल नंबर से खाता बनाया।',
        'ज्या ईमेल किंवा मोबाइल नंबरने खाते उघडले.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.password],
      const TourText(
        'Your password. Press the eye to see what you typed.',
        'आपका पासवर्ड। लिखा हुआ देखने के लिए आंख दबाएं।',
        'तुमचा पासवर्ड. लिहिलेले पाहण्यासाठी डोळा दाबा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['••••••', t.enterSixDigitCode],
      const TourText(
        'Write the 6-digit code that was sent to you.',
        'आपको भेजा गया 6 अंकों का कोड लिखें।',
        'तुम्हाला पाठवलेला 6 अंकी कोड लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => ['Reference Number', 'Transaction ID / Cheque No.'],
      const TourText(
        'The number of the UPI payment or the cheque. It helps you to find the payment later.',
        'UPI भुगतान या चेक का नंबर। बाद में भुगतान ढूंढने में मदद करता है।',
        'UPI पेमेंट किंवा चेकचा नंबर. नंतर पेमेंट शोधायला मदत होते.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.billOrMobileHint],
      const TourText(
        'Write the bill number, or the mobile number of the customer.',
        'बिल नंबर या ग्राहक का मोबाइल नंबर लिखें।',
        'बिल नंबर किंवा ग्राहकाचा मोबाइल नंबर लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.ledgerCreditAmount],
      const TourText(
        'The amount the supplier owes you for the returned goods.',
        'लौटाए माल के लिए सप्लायर पर आपकी रकम।',
        'परत केलेल्या मालासाठी सप्लायरकडून येणारी रक्कम.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.reminderTime],
      const TourText(
        'The time of day when the reminder comes.',
        'दिन में याद दिलाने का समय।',
        'दिवसात आठवण येण्याची वेळ.',
      ),
    ),
    TourWord(
      (t) => ['Acme · Stock'],
      const TourText(
        'How many the customer takes. The stock you have is written beside it.',
        'ग्राहक कितना ले रहा है। आपका स्टॉक पास में लिखा है।',
        'ग्राहक किती घेतो. तुमचा स्टॉक शेजारी लिहिलेला आहे.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.downloadAction, 'Download PDF', 'Download CSV'],
      const TourText(
        'Saves it as a file on this device. You can open or send it later.',
        'इसे इस डिवाइस पर फाइल के रूप में सेव करता है। बाद में खोल या भेज सकते हैं।',
        'हे या डिव्हाइसवर फाइल म्हणून सेव्ह होते. नंतर उघडू किंवा पाठवू शकता.',
      ),
      icons: const [
        Icons.file_download_outlined,
        Icons.file_download_rounded,
        Icons.download_rounded,
      ],
      title: const TourText('Download', 'डाउनलोड', 'डाउनलोड'),
    ),
    TourWord(
      (t) => [t.reportSettings, t.printColumnSettings],
      const TourText(
        'Choose which columns are shown in the list and in the report.',
        'चुनें कि सूची और रिपोर्ट में कौन से कॉलम दिखें।',
        'यादीत आणि अहवालात कोणते कॉलम दिसावेत ते निवडा.',
      ),
      icons: const [Icons.view_column_outlined, Icons.view_column_rounded],
      title: const TourText('Choose Columns', 'कॉलम चुनें', 'कॉलम निवडा'),
    ),
    TourWord(
      (t) => [
        t.settings,
        t.billSettings,
        t.purchaseSettings,
        'Product Settings',
        t.barcodeSettings,
        t.quotationSettings,
      ],
      const TourText(
        'Opens the settings of this page.',
        'इस पेज की सेटिंग्स खोलता है।',
        'या पेजच्या सेटिंग्ज उघडते.',
      ),
      icons: const [
        Icons.tune_rounded,
        Icons.settings_rounded,
        Icons.settings_outlined,
      ],
      on: TourWordOn.press,
      title: const TourText('Settings', 'सेटिंग्स', 'सेटिंग्ज'),
    ),
    TourWord(
      (t) => [t.close],
      const TourText(
        'Closes this window or clears the box. Nothing more is saved.',
        'यह विंडो बंद करता है या खाना खाली करता है। और कुछ सेव नहीं होता।',
        'ही विंडो बंद होते किंवा रकाना रिकामा होतो. आणखी काही सेव्ह होत नाही.',
      ),
      icons: const [Icons.close_rounded, Icons.close, Icons.cancel_rounded],
      on: TourWordOn.press,
      title: const TourText('Close', 'बंद करें', 'बंद करा'),
    ),
    TourWord(
      (t) => [t.backToLogin, 'Back'],
      const TourText(
        'Goes back to the page before.',
        'पिछले पेज पर ले जाता है।',
        'मागील पेजवर नेते.',
      ),
      icons: const [
        Icons.arrow_back_rounded,
        Icons.arrow_back,
        Icons.arrow_back_ios_new_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Back', 'पीछे', 'मागे'),
    ),
    TourWord(
      (t) => [t.reset, t.resetToDefaults],
      const TourText(
        'Puts everything back as it was at the start.',
        'सब कुछ शुरू जैसा कर देता है।',
        'सर्व काही सुरुवातीसारखे करते.',
      ),
      icons: const [Icons.restart_alt_rounded],
      on: TourWordOn.press,
      title: const TourText('Reset', 'रीसेट', 'रीसेट'),
    ),
    TourWord(
      (t) => [],
      const TourText(
        'The plus adds a new one that is not in the list yet.',
        'प्लस से नया जोड़ें जो अभी सूची में नहीं है।',
        'प्लसने नवीन जोडा जे अजून यादीत नाही.',
      ),
      icons: const [
        Icons.add_rounded,
        Icons.add,
        Icons.add_circle_outline_rounded,
        Icons.add_circle_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Add A New One', 'नया जोड़ें', 'नवीन जोडा'),
    ),
    TourWord(
      (t) => [],
      const TourText(
        'Plus makes the number bigger. Minus makes it smaller.',
        'प्लस से संख्या बढ़ती है, माइनस से घटती है।',
        'प्लसने आकडा वाढतो, मायनसने कमी होतो.',
      ),
      icons: const [Icons.remove_rounded, Icons.remove],
      on: TourWordOn.press,
      title: const TourText(
        'Plus And Minus',
        'प्लस और माइनस',
        'प्लस आणि मायनस',
      ),
    ),
    TourWord(
      (t) => [t.edit, t.scanInvoiceEditItem, t.editCompany, t.editPurchase],
      const TourText(
        'Opens this entry so that you can change it.',
        'इसे खोलता है ताकि आप बदल सकें।',
        'हे उघडते म्हणजे तुम्ही बदलू शकता.',
      ),
      icons: const [Icons.edit_outlined, Icons.edit_rounded, Icons.edit],
      on: TourWordOn.press,
      title: const TourText('Change It', 'बदलें', 'बदला'),
    ),
    TourWord(
      (t) => [
        t.delete,
        t.removeQrCode,
        t.scanInvoiceRemove,
        t.deleteCompany,
        t.deleteCustomer,
        'Delete Supplier',
        t.deleteProduct,
        t.deletePurchase,
        'Delete Order?',
      ],
      const TourText(
        'Takes this entry away. Press it only when you are sure.',
        'इसे हटाता है। पक्का हो तभी दबाएं।',
        'हे काढून टाकते. खात्री असेल तरच दाबा.',
      ),
      icons: const [
        Icons.delete_outline_rounded,
        Icons.delete_rounded,
        Icons.delete_outline,
      ],
      on: TourWordOn.press,
      title: const TourText('Delete', 'हटाएं', 'हटवा'),
    ),
    TourWord(
      (t) => [t.expandAction],
      const TourText(
        'Shows it large on the whole screen.',
        'इसे पूरी स्क्रीन पर बड़ा दिखाता है।',
        'हे पूर्ण स्क्रीनवर मोठे दाखवते.',
      ),
      icons: const [Icons.fullscreen_rounded, Icons.open_in_full_rounded],
      on: TourWordOn.press,
      title: const TourText('Large View', 'बड़ा दिखाएं', 'मोठे दाखवा'),
    ),
    TourWord(
      (t) => [t.callSupport],
      const TourText(
        'Starts a phone call to this number.',
        'इस नंबर पर फोन लगाता है।',
        'या नंबरवर फोन लावते.',
      ),
      icons: const [Icons.call_rounded, Icons.call],
      on: TourWordOn.press,
      title: const TourText('Call', 'कॉल करें', 'कॉल करा'),
    ),
    TourWord(
      (t) => ['WhatsApp', t.shareOnWhatsApp],
      const TourText(
        'Opens WhatsApp with the message ready. You only press send there.',
        'तैयार संदेश के साथ WhatsApp खोलता है। वहां बस भेजें दबाएं।',
        'तयार संदेशासह WhatsApp उघडते. तिथे फक्त पाठवा दाबा.',
      ),
      icons: [Icons.chat_rounded, FontAwesomeIcons.whatsapp.data],
      on: TourWordOn.press,
      title: const TourText('WhatsApp', 'WhatsApp', 'WhatsApp'),
    ),
    TourWord(
      (t) => ['SMS'],
      const TourText(
        'Opens an SMS to this number. You only press send there.',
        'इस नंबर के लिए SMS खोलता है। वहां बस भेजें दबाएं।',
        'या नंबरसाठी SMS उघडते. तिथे फक्त पाठवा दाबा.',
      ),
      icons: const [Icons.message_rounded],
      on: TourWordOn.press,
      title: const TourText('SMS', 'SMS', 'SMS'),
    ),
    TourWord(
      (t) => [t.notifications],
      const TourText(
        'Choose what the app reminds you of, such as orders and low stock.',
        'चुनें कि ऐप किसकी याद दिलाए, जैसे ऑर्डर और कम स्टॉक।',
        'ॲपने कशाची आठवण द्यावी ते निवडा, उदा. ऑर्डर आणि कमी स्टॉक.',
      ),
      icons: const [
        Icons.notification_add_outlined,
        Icons.notifications_outlined,
        Icons.notifications_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Reminders', 'याद दिलाना', 'आठवणी'),
    ),
    TourWord(
      (t) => [t.customerWallet, t.viewBalance],
      const TourText(
        'Shows how much was billed, how much was paid and what is still pending.',
        'कितना बिल हुआ, कितना मिला और कितना बाकी है, यह दिखाता है।',
        'किती बिल झाले, किती मिळाले आणि किती बाकी आहे ते दाखवते.',
      ),
      icons: const [
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Balance', 'बैलेंस', 'बॅलन्स'),
    ),
    TourWord(
      (t) => [
        t.supplierLedger,
        t.financeHistory,
        t.customerHistory,
        t.returnHistory,
      ],
      const TourText(
        'Opens the list of everything given and received, with dates.',
        'दिए और मिले सब लेन-देन की सूची तारीख के साथ खोलता है।',
        'दिलेल्या आणि मिळालेल्या सर्व व्यवहारांची तारखेसह यादी उघडते.',
      ),
      icons: const [Icons.swap_horiz_rounded, Icons.history_rounded],
      on: TourWordOn.press,
      title: const TourText('Ledger', 'लेजर', 'लेजर'),
    ),
    TourWord(
      (t) => [t.retry],
      const TourText(
        'Loads the newest data again.',
        'नया डेटा फिर से लाता है।',
        'नवीन माहिती पुन्हा आणते.',
      ),
      icons: const [Icons.refresh_rounded, Icons.sync_rounded],
      on: TourWordOn.press,
      title: const TourText('Refresh', 'रीफ्रेश', 'रीफ्रेश'),
    ),
    TourWord(
      (t) => [
        'Show insights',
        'Collapse insights',
        t.expandOverview,
        t.collapseOverview,
        'See details',
      ],
      const TourText(
        'Opens or closes the small box with the totals.',
        'कुल रकम वाला छोटा बॉक्स खोलता या बंद करता है।',
        'एकूण रकमेचा छोटा बॉक्स उघडतो किंवा बंद करतो.',
      ),
      icons: const [Icons.insights_outlined, Icons.insights_rounded],
      on: TourWordOn.press,
      title: const TourText('Totals', 'कुल', 'एकूण'),
    ),
    TourWord(
      (t) => [
        t.scrollTabsRight,
        t.scrollTabsLeft,
        'Next month',
        'Previous month',
      ],
      const TourText(
        'Moves to the next or the previous part.',
        'अगले या पिछले हिस्से पर ले जाता है।',
        'पुढील किंवा मागील भागावर नेते.',
      ),
      icons: const [
        Icons.keyboard_double_arrow_right_rounded,
        Icons.chevron_right_rounded,
        Icons.chevron_left_rounded,
        Icons.keyboard_double_arrow_left_rounded,
        Icons.chevron_left,
        Icons.chevron_right,
      ],
      on: TourWordOn.press,
      title: const TourText('Next Part', 'अगला हिस्सा', 'पुढील भाग'),
    ),
    TourWord(
      (t) => [
        t.generateReport,
        'Generate PDF',
        t.previewAndGenerate,
        'Preview & Generate PDF',
        t.scanInvoiceUploadPdf,
        'Excel',
        'CSV (Excel)',
      ],
      const TourText(
        'Makes a report you can read, print or send. PDF is for reading, Excel is for counting.',
        'रिपोर्ट बनाता है जिसे पढ़, छाप या भेज सकते हैं। PDF पढ़ने के लिए, Excel हिसाब के लिए।',
        'अहवाल बनवते जो वाचू, छापू किंवा पाठवू शकता. PDF वाचण्यासाठी, Excel हिशोबासाठी.',
      ),
      icons: const [
        Icons.summarize_rounded,
        Icons.description_outlined,
        Icons.description_rounded,
        Icons.picture_as_pdf_rounded,
        Icons.assessment_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Make A Report', 'रिपोर्ट बनाएं', 'अहवाल बनवा'),
    ),
    TourWord(
      (t) => [t.share, 'Send'],
      const TourText(
        'Sends it with WhatsApp, email or another app.',
        'इसे WhatsApp, ईमेल या दूसरे ऐप से भेजता है।',
        'हे WhatsApp, ईमेल किंवा दुसऱ्या ॲपने पाठवते.',
      ),
      icons: const [Icons.share_rounded, Icons.ios_share_rounded],
      on: TourWordOn.press,
      title: const TourText('Share', 'शेयर करें', 'शेअर करा'),
    ),
    TourWord(
      (t) => [t.print, t.printOrder, t.printBill],
      const TourText(
        'Prints it on your printer. Switch the printer on first.',
        'इसे प्रिंटर पर छापता है। पहले प्रिंटर चालू करें।',
        'हे प्रिंटरवर छापते. आधी प्रिंटर चालू करा.',
      ),
      icons: const [Icons.print_rounded, Icons.print_outlined],
      on: TourWordOn.press,
      title: const TourText('Print', 'प्रिंट', 'प्रिंट'),
    ),
    TourWord(
      (t) => ['Search'],
      const TourText(
        'Opens the search, to find something by name.',
        'नाम से ढूंढने के लिए खोज खोलता है।',
        'नावाने शोधण्यासाठी शोध उघडतो.',
      ),
      icons: const [Icons.search_rounded],
      on: TourWordOn.press,
      title: const TourText('Search', 'खोजें', 'शोधा'),
    ),
    TourWord(
      (t) => [t.scanBill],
      const TourText(
        'Scan the barcode at the end of a printed bill. That bill then opens.',
        'छपे बिल के अंत का बारकोड स्कैन करें। फिर वही बिल खुलता है।',
        'छापील बिलाच्या शेवटचा बारकोड स्कॅन करा. मग तेच बिल उघडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.paymentType, t.allPayments],
      const TourText(
        'How the money was received: cash, UPI, card, online or cheque. Choose one to see only those bills.',
        'पैसे कैसे मिले: नकद, UPI, कार्ड, ऑनलाइन या चेक। एक चुनें, सिर्फ वही बिल दिखेंगे।',
        'पैसे कसे मिळाले: रोख, UPI, कार्ड, ऑनलाइन किंवा चेक. एक निवडा, फक्त तीच बिले दिसतील.',
      ),
    ),
    TourWord(
      (t) => [t.changePaymentType],
      const TourText(
        'Corrects how the money of this bill was received. The amount stays the same.',
        'इस बिल के पैसे कैसे मिले, यह सुधारता है। राशि वही रहती है।',
        'या बिलाचे पैसे कसे मिळाले ते दुरुस्त करते. रक्कम तीच राहते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.billCode],
      const TourText(
        'The code printed below the barcode of the bill. Type it when you cannot scan.',
        'बिल के बारकोड के नीचे छपा कोड। स्कैन न हो तो इसे लिखें।',
        'बिलाच्या बारकोडखाली छापलेला कोड. स्कॅन होत नसेल तर तो लिहा.',
      ),
      on: TourWordOn.field,
    ),
    TourWord(
      (t) => [t.openBill],
      const TourText(
        'Opens the bill with this code.',
        'इस कोड का बिल खोलता है।',
        'या कोडचे बिल उघडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.scanBarcodeAction, t.scanInvoiceScanAgain, t.scanInvoiceTitle],
      const TourText(
        'Opens the camera or reader. Hold the code in front of it.',
        'कैमरा या रीडर खोलता है। कोड को उसके सामने रखें।',
        'कॅमेरा किंवा रीडर उघडतो. कोड त्याच्या समोर धरा.',
      ),
      icons: const [Icons.barcode_reader, Icons.qr_code_scanner_rounded],
      on: TourWordOn.press,
      title: const TourText('Scan', 'स्कैन करें', 'स्कॅन करा'),
    ),
    TourWord(
      (t) => ['Flash'],
      const TourText(
        'Switches on the light of the phone when it is dark.',
        'अंधेरे में फोन की लाइट जलाता है।',
        'अंधारात फोनचा लाइट लावते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Manual'],
      const TourText(
        'The code does not scan? Type the number here.',
        'कोड स्कैन नहीं हो रहा? यहां नंबर लिखें।',
        'कोड स्कॅन होत नाही? इथे नंबर लिहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.paymentQr,
        t.viewQr,
        t.showPaymentQr,
        t.scanToPay,
        t.pdfBillScanToPay,
      ],
      const TourText(
        'Shows the payment QR. The customer scans it and pays with any UPI app.',
        'भुगतान का QR दिखाता है। ग्राहक स्कैन करके किसी भी UPI ऐप से देता है।',
        'पेमेंट QR दाखवते. ग्राहक स्कॅन करून कोणत्याही UPI ॲपने पैसे देतो.',
      ),
      icons: const [Icons.qr_code_2_rounded, Icons.qr_code_rounded],
      on: TourWordOn.press,
      title: const TourText('Payment QR', 'भुगतान QR', 'पेमेंट QR'),
    ),
    TourWord(
      (t) => ['More', t.expMoreDetails, t.options],
      const TourText(
        'More buttons are hidden here. Press to see them.',
        'यहां और बटन छिपे हैं। देखने के लिए दबाएं।',
        'इथे आणखी बटणे लपलेली आहेत. पाहण्यासाठी दाबा.',
      ),
      icons: const [Icons.more_vert_rounded, Icons.more_horiz_rounded],
      on: TourWordOn.press,
      title: const TourText('More', 'और', 'आणखी'),
    ),
    TourWord(
      (t) => [t.quickActions],
      const TourText(
        'Opens a list of all parts of the app.',
        'ऐप के सभी हिस्सों की सूची खोलता है।',
        'ॲपच्या सर्व भागांची यादी उघडते.',
      ),
      icons: const [Icons.apps_rounded],
      on: TourWordOn.press,
      title: const TourText('All Parts', 'सभी हिस्से', 'सर्व भाग'),
    ),
    TourWord(
      (t) => [t.remoteQrHelp],
      const TourText(
        'Shows a short explanation.',
        'छोटी जानकारी दिखाता है।',
        'थोडक्यात माहिती दाखवते.',
      ),
      icons: const [
        Icons.info_outline_rounded,
        Icons.info_outline,
        Icons.help_outline_rounded,
      ],
      on: TourWordOn.press,
      title: const TourText('Information', 'जानकारी', 'माहिती'),
    ),
    TourWord(
      (t) => [],
      const TourText(
        'Shows or hides the password you typed.',
        'लिखा हुआ पासवर्ड दिखाता या छिपाता है।',
        'लिहिलेला पासवर्ड दाखवते किंवा लपवते.',
      ),
      icons: const [
        Icons.visibility_rounded,
        Icons.visibility_off_rounded,
        Icons.visibility_outlined,
        Icons.visibility_off_outlined,
      ],
      on: TourWordOn.press,
      title: const TourText('Show Password', 'पासवर्ड दिखाएं', 'पासवर्ड दाखवा'),
    ),
    TourWord(
      (t) => ['Copy barcode'],
      const TourText(
        'Copies it, so that you can paste it somewhere else.',
        'कॉपी करता है, ताकि कहीं और पेस्ट कर सकें।',
        'कॉपी करते, म्हणजे दुसरीकडे पेस्ट करता येते.',
      ),
      icons: const [Icons.copy_rounded],
      on: TourWordOn.press,
      title: const TourText('Copy', 'कॉपी', 'कॉपी'),
    ),
    TourWord(
      (t) => [t.returns, t.startPurchaseReturn, t.newReturn],
      const TourText(
        'Opens the goods that were given back.',
        'लौटाया गया माल खोलता है।',
        'परत आलेला माल उघडतो.',
      ),
      icons: const [Icons.assignment_returned_rounded],
      on: TourWordOn.press,
      title: const TourText('Returns', 'वापसी', 'परतावा'),
    ),
    TourWord(
      (t) => [],
      const TourText(
        'This entry is protected. Press to read more.',
        'यह सुरक्षित है। और पढ़ने के लिए दबाएं।',
        'हे सुरक्षित आहे. अधिक वाचण्यासाठी दाबा.',
      ),
      icons: const [Icons.security_rounded],
      on: TourWordOn.press,
      title: const TourText('Protected', 'सुरक्षित', 'सुरक्षित'),
    ),
    TourWord(
      (t) => [
        'Sort',
        t.newest,
        t.oldest,
        t.highest,
        t.lowest,
        t.stockCodeLabel,
        t.name,
        t.date,
        t.dateRequired,
        t.pdfBillDateColon,
        t.contact,
        t.price,
      ],
      const TourText(
        'Changes the order of the list. Press again to turn it around.',
        'सूची का क्रम बदलता है। उलटा करने के लिए फिर दबाएं।',
        'यादीचा क्रम बदलतो. उलटा करण्यासाठी पुन्हा दाबा.',
      ),
      icons: const [Icons.arrow_downward_rounded, Icons.arrow_upward_rounded],
      on: TourWordOn.press,
      title: const TourText('Order Of The List', 'सूची का क्रम', 'यादीचा क्रम'),
    ),
    TourWord(
      (t) => [
        t.today,
        t.expYesterday,
        t.thisWeek,
        t.thisMonth,
        t.gstLastMonth,
        'Last 7 days',
        'पिछले 7 दिन',
        'मागील 7 दिवस',
        t.thisYear,
        t.lastYear,
        t.allTime,
        'Week',
        t.birthDateMonthStep,
        t.year,
        'Next Week',
        'Next Month',
        'Passed',
        t.gstThisQuarter,
        t.gstThisFy,
        t.customRange,
        'Select range',
        'रेंज चुनें',
        'श्रेणी निवडा',
      ],
      const TourText(
        'Choose the days you want to see. The list and totals change at once.',
        'चुनें कि किन दिनों का देखना है। सूची और कुल रकम तुरंत बदलती है।',
        'कोणते दिवस पाहायचे ते निवडा. यादी आणि एकूण रक्कम लगेच बदलते.',
      ),
      on: TourWordOn.press,
      title: const TourText('Choose The Days', 'दिन चुनें', 'दिवस निवडा'),
    ),
    TourWord(
      (t) => [t.custom],
      const TourText(
        'Set your own days or your own size here.',
        'यहां अपने दिन या अपना साइज लगाएं।',
        'इथे तुमचे दिवस किंवा तुमचे माप लावा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.shopTypeOther],
      const TourText(
        'Choose this when nothing else fits.',
        'जब और कुछ सही न लगे तो इसे चुनें।',
        'दुसरे काही योग्य वाटत नसेल तर हे निवडा.',
      ),
    ),
    TourWord(
      (t) => [
        t.all,
        t.active,
        t.activeLabel,
        'Inactive',
        t.pending,
        t.syncPending,
        t.confirmed,
        t.cancelled,
        t.pdfBillPaid,
        t.partial,
        t.salaryUnpaid,
        t.inStock,
        t.lowStock,
        t.outOfStock,
        t.expired,
        t.allCategories,
        t.pendingAmount,
        t.qrAmountPending,
        t.clearStatus,
        t.unsynced,
        t.waResultTitle,
      ],
      const TourText(
        'Shows only one group of the list. Press All to see everything again.',
        'सूची का एक ही समूह दिखाता है। सब देखने के लिए "सभी" दबाएं।',
        'यादीतील एकच गट दाखवते. सर्व पाहण्यासाठी "सर्व" दाबा.',
      ),
      on: TourWordOn.press,
      title: const TourText('Show One Group', 'एक समूह दिखाएं', 'एक गट दाखवा'),
    ),
    TourWord(
      (t) => [t.clear, t.clearText, t.clearBalance, t.clearFilters],
      const TourText(
        'Takes away your choice, so everything is shown again.',
        'आपका चुनाव हटाता है, फिर सब दिखता है।',
        'तुमची निवड काढते, मग सर्व दिसते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        'Apply range',
        'रेंज लागू करें',
        'श्रेणी लागू करा',
        t.apply,
        t.employeeLoginLimitOk,
        t.done,
      ],
      const TourText(
        'Press here when you are ready. Your choice is used.',
        'तैयार हों तो यहां दबाएं। आपका चुनाव लागू होगा।',
        'तयार झाल्यावर इथे दाबा. तुमची निवड लागू होते.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'Use My Choice',
        'चुनाव लागू करें',
        'निवड लागू करा',
      ),
    ),
    TourWord(
      (t) => [t.cancelOrder],
      const TourText(
        'The order will not happen. It stays in the list as cancelled.',
        'ऑर्डर नहीं होगा। वह सूची में रद्द के रूप में रहता है।',
        'ऑर्डर होणार नाही. ती यादीत रद्द म्हणून राहते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.cancel, t.notNow],
      const TourText(
        'Stops here. Nothing is saved or changed.',
        'यहीं रुकें। कुछ भी सेव या बदला नहीं जाता।',
        'इथेच थांबा. काहीही सेव्ह होत नाही किंवा बदलत नाही.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        'Save',
        t.saveShopDetails,
        'Save Order',
        'Update Order',
        t.saveQuotation,
        t.waScheduleSave,
        t.waSaveAgreement,
        t.update,
        'Create employee',
        t.payAndSave,
        t.returnAndUpdateLedger,
        t.saveChanges,
      ],
      const TourText(
        'Press this at the end. Only now is your work saved.',
        'आखिर में इसे दबाएं। तभी आपका काम सेव होता है।',
        'शेवटी हे दाबा. तेव्हाच तुमचे काम सेव्ह होते.',
      ),
      on: TourWordOn.press,
      title: const TourText('Save', 'सेव करें', 'सेव्ह करा'),
    ),
    TourWord(
      (t) => [
        'Switch to input',
        'Switch to text input mode',
        'Switch to calendar',
      ],
      const TourText(
        'Type the date or time instead of picking it.',
        'चुनने के बजाय तारीख या समय लिखें।',
        'निवडण्याऐवजी तारीख किंवा वेळ लिहा.',
      ),
      on: TourWordOn.press,
      title: const TourText('Type It', 'लिखें', 'लिहा'),
    ),
    TourWord(
      (t) => ['AM', 'PM'],
      const TourText(
        'AM is morning. PM is afternoon and evening.',
        'AM यानी सुबह। PM यानी दोपहर और शाम।',
        'AM म्हणजे सकाळ. PM म्हणजे दुपार आणि संध्याकाळ.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'Morning Or Evening',
        'सुबह या शाम',
        'सकाळ किंवा संध्याकाळ',
      ),
    ),
    TourWord(
      (t) => ['Select date', t.timeRequired, t.pdfBillTime, 'Mfg'],
      const TourText(
        'Press and pick it from the calendar or clock.',
        'दबाएं और कैलेंडर या घड़ी से चुनें।',
        'दाबा आणि कॅलेंडर किंवा घड्याळातून निवडा.',
      ),
    ),
    TourWord(
      (t) => [
        t.addProduct,
        t.addNewProduct,
        '+ Add',
        t.addItemAction,
        t.addItems,
        t.addToOrder,
        t.addToBill,
        t.add,
        'Add Schedule Item',
        'Add to bill & ledger',
        t.addServiceChargeSubtitle,
      ],
      const TourText(
        'Press here to add one more.',
        'एक और जोड़ने के लिए यहां दबाएं।',
        'आणखी एक जोडण्यासाठी इथे दाबा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addCustomer, t.addNewCustomer],
      const TourText(
        'Write down a new customer once, with name and mobile number.',
        'नया ग्राहक एक बार लिखें, नाम और मोबाइल नंबर के साथ।',
        'नवीन ग्राहक एकदा लिहा, नाव आणि मोबाइल नंबरसह.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.selectCustomer,
        t.enterCustomerManually,
        t.customer,
        t.customerColon,
        t.nameOrPhoneHint,
      ],
      const TourText(
        'Choose the customer from the list, or write a new name and number.',
        'सूची से ग्राहक चुनें, या नया नाम और नंबर लिखें।',
        'यादीतून ग्राहक निवडा, किंवा नवीन नाव आणि नंबर लिहा.',
      ),
      icons: const [
        Icons.person_rounded,
        Icons.person_outline_rounded,
        Icons.person_search_rounded,
      ],
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addCompany, t.addNewCompany],
      const TourText(
        'Write down a company you sell products of.',
        'जिस कंपनी के उत्पाद बेचते हैं उसे लिखें।',
        'ज्या कंपनीची उत्पादने विकता ती लिहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.selectCompany, t.scanInvoiceSelectCompanyOptional, t.company],
      const TourText(
        'Choose the company. Not in the list? Add a new one here.',
        'कंपनी चुनें। सूची में नहीं है? यहां नई जोड़ें।',
        'कंपनी निवडा. यादीत नाही? इथे नवीन जोडा.',
      ),
    ),
    TourWord(
      (t) => [t.addSupplier, t.addNewSupplier],
      const TourText(
        'Write down an agency you buy goods from, and the person you talk to there.',
        'जिस एजेंसी से माल खरीदते हैं और वहां जिनसे बात करते हैं, उनका नाम लिखें।',
        'ज्या एजन्सीकडून माल घेता आणि तिथे ज्यांच्याशी बोलता, त्यांचे नाव लिहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.selectSupplier,
        t.selectSupplierToPurchase,
        t.supplier,
        t.pleaseSelectSupplier,
        t.scanInvoiceSelectSupplier,
      ],
      const TourText(
        'Choose who you buy from. Not in the list? Add a new one here.',
        'चुनें कि आप किससे खरीदते हैं। सूची में नहीं है? यहां नया जोड़ें।',
        'तुम्ही कोणाकडून खरेदी करता ते निवडा. यादीत नाही? इथे नवीन जोडा.',
      ),
    ),
    TourWord(
      (t) => [t.addEmployee],
      const TourText(
        'Adds a person who works in your shop.',
        'आपकी दुकान में काम करने वाले व्यक्ति को जोड़ता है।',
        'तुमच्या दुकानात काम करणाऱ्या व्यक्तीला जोडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addPurchase],
      const TourText(
        'Write down goods that you bought. The stock goes up.',
        'खरीदा हुआ माल लिखें। स्टॉक बढ़ता है।',
        'खरेदी केलेला माल लिहा. स्टॉक वाढतो.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addExpense],
      const TourText(
        'Write down money you spent, such as rent or light bill.',
        'खर्च किया पैसा लिखें, जैसे किराया या बिजली बिल।',
        'खर्च केलेले पैसे लिहा, उदा. भाडे किंवा वीज बिल.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.newOrder],
      const TourText(
        'Write an order for a later day.',
        'बाद के दिन का ऑर्डर लिखें।',
        'नंतरच्या दिवसाची ऑर्डर लिहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.newQuotation],
      const TourText(
        'Make a price offer for a customer. It is not a bill yet.',
        'ग्राहक के लिए कीमत का प्रस्ताव बनाएं। यह अभी बिल नहीं है।',
        'ग्राहकासाठी किमतीचा प्रस्ताव बनवा. हे अजून बिल नाही.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addAlternateUnit, t.addCustomUnitTitle],
      const TourText(
        'Sell the same product in another unit, for example strip and tablet.',
        'एक ही उत्पाद दूसरी इकाई में बेचें, जैसे पत्ता और गोली।',
        'तेच उत्पादन दुसऱ्या एककात विका, उदा. स्ट्रिप आणि गोळी.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addColumn, 'Add First Column', t.customFields],
      const TourText(
        'Makes a box of your own in the form.',
        'फॉर्म में आपका अपना खाना बनाता है।',
        'फॉर्ममध्ये तुमचा स्वतःचा रकाना बनवते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        'Dropdown',
        'Text',
        'Number (Integer)',
        'Decimal Number',
        'Yes/No',
      ],
      const TourText(
        'Choose what may be written in the box.',
        'चुनें कि खाने में क्या लिखा जाए।',
        'रकान्यात काय लिहायचे ते निवडा.',
      ),
      on: TourWordOn.press,
      title: const TourText('What Kind Of Box', 'कैसा खाना', 'कोणता रकाना'),
    ),
    TourWord(
      (t) => ['Add Custom Warranty', 'Warranty Periods'],
      const TourText(
        'Adds a warranty time of your own, for example 18 months.',
        'अपनी वारंटी अवधि जोड़ता है, जैसे 18 महीने।',
        'तुमची वॉरंटी मुदत जोडते, उदा. 18 महिने.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addServiceCharge, t.otherServiceCharges, 'Other charges'],
      const TourText(
        'Add extra money for delivery or service to the total.',
        'डिलीवरी या सेवा का अतिरिक्त पैसा कुल में जोड़ें।',
        'डिलिव्हरी किंवा सेवेचे जादा पैसे एकूण रकमेत जोडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.addSupplierPayable],
      const TourText(
        'Write down money that you still have to pay the supplier.',
        'सप्लायर को जो पैसा देना बाकी है वह लिखें।',
        'सप्लायरला देणे बाकी असलेले पैसे लिहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.recordSupplierPayment,
        'Receive Payment',
        'Collect',
        t.tableCollect,
        t.tablePay,
        t.markSalaryPaid,
        t.salaryPaymentDone,
      ],
      const TourText(
        'Write down money that was paid now. The pending amount goes down.',
        'अभी दिया गया पैसा लिखें। बकाया रकम कम होती है।',
        'आत्ता दिलेले पैसे लिहा. बाकी रक्कम कमी होते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.salaryPayCash,
        'UPI',
        'Card',
        'Online Transfer',
        'Bank Transfer',
        'Cheque',
        t.online,
      ],
      const TourText(
        'How was it paid? Choose one.',
        'कैसे भुगतान हुआ? एक चुनें।',
        'पैसे कसे दिले? एक निवडा.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'How It Was Paid',
        'भुगतान का तरीका',
        'पैसे कसे दिले',
      ),
    ),
    TourWord(
      (t) => [t.full, t.fullPayment, t.partialPayment],
      const TourText(
        'Full means all is paid. Partial means only a part is paid and the rest stays pending.',
        'फुल यानी पूरा मिला। पार्शियल यानी कुछ मिला और बाकी बकाया।',
        'फुल म्हणजे पूर्ण मिळाले. पार्शियल म्हणजे काही मिळाले आणि उरलेले बाकी.',
      ),
      on: TourWordOn.press,
      title: const TourText('Full Or Part', 'पूरा या कुछ', 'पूर्ण किंवा काही'),
    ),
    TourWord(
      (t) => [t.returnThisBill],
      const TourText(
        'The customer brings goods back. Choose what and how many.',
        'ग्राहक माल लौटाता है। क्या और कितना, चुनें।',
        'ग्राहक माल परत करतो. काय आणि किती ते निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.replaceProducts],
      const TourText(
        'Take goods back and give other ones in the same step.',
        'माल वापस लें और उसी समय दूसरा दें।',
        'माल परत घ्या आणि त्याच वेळी दुसरा द्या.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.previewBill, 'Preview', t.viewDetails],
      const TourText(
        'Look at it before you print or send it.',
        'छापने या भेजने से पहले देखें।',
        'छापण्यापूर्वी किंवा पाठवण्यापूर्वी पाहा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Invoice'],
      const TourText(
        'Opens the invoice of this order.',
        'इस ऑर्डर का इनवॉइस खोलता है।',
        'या ऑर्डरचे इनव्हॉइस उघडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.scheduleH1Register],
      const TourText(
        'The list of H1 medicines sold. The drug inspector may ask for it.',
        'बेची गई H1 दवाओं की सूची। दवा निरीक्षक इसे मांग सकता है।',
        'विकलेल्या H1 औषधांची यादी. औषध निरीक्षक ती मागू शकतो.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['EAN13', 'EAN8', 'UPCA', 'CODE128', 'CODE39', 'QRCODE'],
      const TourText(
        'The kind of barcode. Not sure? Keep CODE128.',
        'बारकोड का प्रकार। पक्का नहीं? CODE128 रहने दें।',
        'बारकोडचा प्रकार. खात्री नाही? CODE128 राहू द्या.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'Kind Of Barcode',
        'बारकोड का प्रकार',
        'बारकोडचा प्रकार',
      ),
    ),
    TourWord(
      (t) => [t.changeLabelSettings],
      const TourText('Choose another one.', 'दूसरा चुनें।', 'दुसरे निवडा.'),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Generate Barcode'],
      const TourText(
        'Makes the barcode. You see it at once and can print it.',
        'बारकोड बनाता है। तुरंत दिखता है और छाप सकते हैं।',
        'बारकोड बनवते. लगेच दिसतो आणि छापता येतो.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.subEvents],
      const TourText(
        'Switch it on when the order has several parts on different days or times.',
        'ऑर्डर के कई हिस्से अलग दिन या समय पर हों तो चालू करें।',
        'ऑर्डरचे अनेक भाग वेगळ्या दिवशी किंवा वेळी असतील तर चालू करा.',
      ),
      on: TourWordOn.toggle,
    ),
    TourWord(
      (t) => [t.subEvents],
      const TourText(
        'Order boxes are filled in once. Schedule boxes repeat for every day of the order.',
        'ऑर्डर के खाने एक बार भरते हैं। शेड्यूल के खाने ऑर्डर के हर दिन के लिए होते हैं।',
        'ऑर्डरचे रकाने एकदाच भरतात. शेड्यूलचे रकाने ऑर्डरच्या प्रत्येक दिवसासाठी असतात.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'Order Or Schedule',
        'ऑर्डर या शेड्यूल',
        'ऑर्डर किंवा शेड्यूल',
      ),
    ),
    TourWord(
      (t) => [
        'Utilities',
        'Shop & Tools',
        'Rent',
        t.gstSalaryCost,
        'Transport',
        'Marketing',
        'Supplies',
      ],
      const TourText(
        'What was the money for? Choose the nearest one.',
        'पैसा किस लिए था? सबसे नजदीकी चुनें।',
        'पैसे कशासाठी होते? सर्वात जवळचे निवडा.',
      ),
      on: TourWordOn.press,
      title: const TourText('Choose The Kind', 'प्रकार चुनें', 'प्रकार निवडा'),
    ),
    TourWord(
      (t) => [t.gstTabSummary, t.gstTabSales, t.gstTabPurchases, t.gstTabHsn],
      const TourText(
        'Each button shows one part of your tax. Overview is the short version.',
        'हर बटन आपके टैक्स का एक हिस्सा दिखाता है। ओवरव्यू छोटा सार है।',
        'प्रत्येक बटण तुमच्या कराचा एक भाग दाखवते. ओव्हरव्ह्यू म्हणजे थोडक्यात.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'Parts Of Your Tax',
        'टैक्स के हिस्से',
        'कराचे भाग',
      ),
    ),
    TourWord(
      (t) => [t.gstSimpleWords, t.gstCaTerms],
      const TourText(
        'Read the same page in simple words or in the words your CA uses.',
        'वही पेज आसान शब्दों में या CA की भाषा में पढ़ें।',
        'तेच पेज सोप्या शब्दांत किंवा CA च्या भाषेत वाचा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.gstSeeTheseBills, t.gstFixTheseNow],
      const TourText(
        'Shows the bills where something is missing, so you can fill it in.',
        'वे बिल दिखाता है जिनमें कुछ कमी है, ताकि आप भर सकें।',
        'ज्या बिलांत काही कमी आहे ती दाखवते, म्हणजे तुम्ही भरू शकता.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.gstSeeTaxDetails],
      const TourText(
        'Opens all tax figures in detail for your CA.',
        'आपके CA के लिए टैक्स के सभी आंकड़े खोलता है।',
        'तुमच्या CA साठी कराचे सर्व आकडे उघडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.gstExportReport, t.gstMoreFormats],
      const TourText(
        'Choose the kind of file your CA wants and send it.',
        'CA को जैसी फाइल चाहिए चुनें और भेजें।',
        'CA ला हवी ती फाइल निवडा आणि पाठवा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.gstExportNilConfirm],
      const TourText(
        'Makes a report for a month without any sale.',
        'बिना बिक्री वाले महीने की रिपोर्ट बनाता है।',
        'विक्री नसलेल्या महिन्याचा अहवाल बनवते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Flat View', 'Grouped View'],
      const TourText(
        'One long list, or products put together by company.',
        'एक लंबी सूची, या कंपनी के हिसाब से समूह।',
        'एक लांब यादी, किंवा कंपनीनुसार गट.',
      ),
      on: TourWordOn.press,
      title: const TourText('How The List Looks', 'सूची का रूप', 'यादीचे रूप'),
    ),
    TourWord(
      (t) => [t.uploadQrCode, t.uploadLogo],
      const TourText(
        'Choose a picture from this device. It is printed on your bills.',
        'इस डिवाइस से तस्वीर चुनें। यह बिल पर छपती है।',
        'या डिव्हाइसमधून चित्र निवडा. ते बिलावर छापले जाते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.uploadSignature],
      const TourText(
        'Sign with your finger or mouse. It is printed on your bills.',
        'उंगली या माउस से हस्ताक्षर करें। यह बिल पर छपता है।',
        'बोटाने किंवा माउसने सही करा. ती बिलावर छापली जाते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.scanInvoiceCamera, t.scanInvoiceGallery],
      const TourText(
        'Take a photo of the bill now, or choose one you already have.',
        'बिल का फोटो अभी लें, या पहले से रखा चुनें।',
        'बिलाचा फोटो आत्ता काढा, किंवा आधीचा निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.excludingGst,
        t.includingGst,
        t.includeGstInTotal,
        t.excludeGstFromTotal,
        t.applyGst,
        t.excludeGstToggle,
        t.billWithoutGst,
      ],
      const TourText(
        'Including: the tax is already in the price. Excluding: the tax is added on top.',
        'शामिल: टैक्स कीमत में है। अलग: टैक्स ऊपर से जुड़ता है।',
        'समाविष्ट: कर किमतीत आहे. वेगळे: कर वरून जोडला जातो.',
      ),
      title: const TourText('GST In The Price', 'कीमत में GST', 'किमतीत GST'),
    ),
    TourWord(
      (t) => [t.enableCgst, t.enableSgst, 'Enable IGST', t.enableOtherTax],
      const TourText(
        'Switch it on to add this tax to every bill. CGST and SGST are for sales in your state, IGST is for other states.',
        'चालू करें तो यह टैक्स हर बिल में जुड़ेगा। CGST और SGST आपके राज्य के लिए, IGST दूसरे राज्यों के लिए।',
        'चालू केल्यास हा कर प्रत्येक बिलात जोडला जातो. CGST आणि SGST तुमच्या राज्यासाठी, IGST इतर राज्यांसाठी.',
      ),
    ),
    TourWord(
      (t) => [
        t.price,
        t.labelShowPrice,
        'Include price',
        t.companyName,
        'Include company',
      ],
      const TourText(
        'Choose if this is printed or shown.',
        'चुनें कि यह छपे या दिखे।',
        'हे छापावे किंवा दिसावे ते निवडा.',
      ),
      on: TourWordOn.toggle,
    ),
    TourWord(
      (t) => [t.availability],
      const TourText(
        'How many of each product you have now.',
        'हर उत्पाद अभी कितना है।',
        'प्रत्येक उत्पादन आत्ता किती आहे.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.dashboard,
        t.billing,
        t.invoices,
        t.gstInvoicesWord,
        t.customers,
        t.products,
        t.purchase,
        t.suppliers,
        t.companies,
        t.orders,
        t.quotations,
        t.barcode,
        t.dashExpenses,
        'Availability',
        t.employees,
        t.inventory,
        'Accounts',
        t.sales,
        t.purchases,
        t.gstPurchases,
        t.businessReports,
        t.gstModuleTitle,
        t.purchaseReturnShort,
        t.purchaseReturn,
      ],
      const TourText(
        'Each of these is one part of the app. Press one to choose it.',
        'इनमें से हर एक ऐप का एक हिस्सा है। चुनने के लिए दबाएं।',
        'यातील प्रत्येक ॲपचा एक भाग आहे. निवडण्यासाठी दाबा.',
      ),
      on: TourWordOn.press,
      title: const TourText('Parts Of The App', 'ऐप के हिस्से', 'ॲपचे भाग'),
    ),
    TourWord(
      (t) => [t.shopDetails],
      const TourText(
        'Name, address, GST and bank of your shop, as printed on bills.',
        'दुकान का नाम, पता, GST और बैंक, जैसा बिल पर छपता है।',
        'दुकानाचे नाव, पत्ता, GST आणि बँक, जसे बिलावर छापले जाते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.profile, t.myProfile],
      const TourText(
        'Your own name, phone number and address.',
        'आपका अपना नाम, फोन नंबर और पता।',
        'तुमचे स्वतःचे नाव, फोन नंबर आणि पत्ता.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.changePassword],
      const TourText(
        'Choose a new password for signing in.',
        'साइन इन के लिए नया पासवर्ड चुनें।',
        'साइन इनसाठी नवीन पासवर्ड निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.twoStepVerification],
      const TourText(
        'Makes your account safer. After the password the app also asks for a code.',
        'खाता और सुरक्षित करता है। पासवर्ड के बाद ऐप कोड भी पूछता है।',
        'खाते अधिक सुरक्षित करते. पासवर्डनंतर ॲप कोडही विचारते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['App Tour'],
      const TourText(
        'All tours of the app. You can watch each one again.',
        'ऐप के सभी टूर। हर एक फिर देख सकते हैं।',
        'ॲपचे सर्व टूर. प्रत्येक पुन्हा पाहू शकता.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [TourWords.help.en, TourWords.help.hi, TourWords.help.mr],
      const TourText(
        'Shows step by step again what the open page does.',
        'खुला पेज क्या करता है, यह फिर एक-एक कदम दिखाता है।',
        'उघडे पेज काय करते ते पुन्हा टप्प्याटप्प्याने दाखवते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.language],
      const TourText(
        'Read the app in English, Hindi or Marathi.',
        'ऐप अंग्रेजी, हिंदी या मराठी में पढ़ें।',
        'ॲप इंग्रजी, हिंदी किंवा मराठीत वाचा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.themeTitle, 'Custom accent'],
      const TourText(
        'Choose light or dark and the colour of the app.',
        'हल्का या गहरा और ऐप का रंग चुनें।',
        'फिकट किंवा गडद आणि ॲपचा रंग निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.remoteQr,
        t.remoteQrShowPairingQr,
        t.enableRemoteQr,
        t.remoteQrPairTitle,
        t.remoteQrDownloadAgent,
      ],
      const TourText(
        'Shows the payment QR on a second phone at your counter. The second phone needs the QR agent app.',
        'काउंटर पर दूसरे फोन पर भुगतान QR दिखाता है। दूसरे फोन पर QR एजेंट ऐप चाहिए।',
        'काउंटरवरील दुसऱ्या फोनवर पेमेंट QR दाखवते. दुसऱ्या फोनवर QR एजंट ॲप हवे.',
      ),
    ),
    TourWord(
      (t) => ['Privacy Policy', 'Terms of Service', 'Open on web'],
      const TourText(
        'The rules of the app and how your data is kept.',
        'ऐप के नियम और आपका डेटा कैसे रखा जाता है।',
        'ॲपचे नियम आणि तुमची माहिती कशी ठेवली जाते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.logout],
      const TourText(
        'Signs you out of this device. Your saved data stays.',
        'इस डिवाइस से साइन आउट करता है। सेव डेटा बना रहता है।',
        'या डिव्हाइसमधून साइन आउट करते. सेव्ह केलेली माहिती राहते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Delete account', 'Delete via website'],
      const TourText(
        'Removes your account for ever. Press this only when you are sure.',
        'आपका खाता हमेशा के लिए हटाता है। पक्का हो तभी दबाएं।',
        'तुमचे खाते कायमचे काढते. खात्री असेल तरच दाबा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Report Issue', t.debug, t.reportIssue, t.emailSupport],
      const TourText(
        'Something does not work? Tell us here.',
        'कुछ काम नहीं कर रहा? हमें यहां बताएं।',
        'काही चालत नाही? आम्हाला इथे सांगा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.generateSalarySlip],
      const TourText(
        'Makes a salary paper for this employee, ready to print.',
        'इस कर्मचारी की वेतन पर्ची बनाता है, छापने के लिए तैयार।',
        'या कर्मचाऱ्याची पगार पावती बनवते, छापण्यासाठी तयार.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.waSchedule, t.waStop, t.waReminders],
      const TourText(
        'Reminds customers of their pending amount by WhatsApp. You choose who and when.',
        'ग्राहकों को बकाया रकम की याद WhatsApp से दिलाता है। किसे और कब, आप चुनें।',
        'ग्राहकांना बाकी रकमेची आठवण WhatsApp वर देते. कोणाला आणि कधी ते तुम्ही निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.sendTestNotification],
      const TourText(
        'Sends one reminder now, so you see that it works.',
        'अभी एक सूचना भेजता है, ताकि आप देखें कि काम करता है।',
        'आत्ता एक सूचना पाठवते, म्हणजे चालते का ते कळते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.payWithGooglePlay, t.restorePurchases],
      const TourText(
        'Pay for the app, or bring back what you already paid.',
        'ऐप का भुगतान करें, या पहले का भुगतान वापस लाएं।',
        'ॲपचे पैसे द्या, किंवा आधी दिलेले परत आणा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [
        t.continueAction,
        t.signupContinue,
        t.createAccount,
        t.signOutOtherDeviceAndContinue,
        'Log in',
        'Login',
        t.signIn,
      ],
      const TourText(
        'Press here to go on to the next step.',
        'अगले चरण पर जाने के लिए दबाएं।',
        'पुढील पायरीवर जाण्यासाठी दाबा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => [t.forgotPasswordQuestion, t.forgotPassword],
      const TourText(
        'Get a new password by email.',
        'ईमेल से नया पासवर्ड पाएं।',
        'ईमेलने नवीन पासवर्ड मिळवा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Profit', t.quantity, t.order, 'Return Order'],
      const TourText(
        'Choose what the chart shows.',
        'चुनें कि चार्ट क्या दिखाए।',
        'चार्ट काय दाखवेल ते निवडा.',
      ),
      on: TourWordOn.press,
      title: const TourText(
        'What The Chart Shows',
        'चार्ट क्या दिखाए',
        'चार्ट काय दाखवेल',
      ),
    ),
    TourWord(
      (t) => [
        t.topProducts,
        t.pendingPayments,
        t.lowStockItems,
        t.upcomingEvents,
      ],
      const TourText(
        'Opens the full list behind this number.',
        'इस संख्या की पूरी सूची खोलता है।',
        'या आकड्याची पूर्ण यादी उघडते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Copies', t.selectUnit],
      const TourText(
        'Choose one from the list.',
        'सूची से एक चुनें।',
        'यादीतून एक निवडा.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Hold bill', 'Enable hold bill'],
      const TourText(
        'Puts this bill aside, so you can serve the next customer. You open it again later.',
        'यह बिल अलग रखता है, ताकि अगले ग्राहक को देख सकें। बाद में फिर खोलें।',
        'हे बिल बाजूला ठेवते, म्हणजे पुढील ग्राहकाला पाहता येते. नंतर पुन्हा उघडा.',
      ),
    ),
    TourWord(
      (t) => ['+ Add stock', 'Adjust'],
      const TourText(
        'Makes the stock right when the number in the shop is different.',
        'दुकान की गिनती अलग हो तो स्टॉक सही करता है।',
        'दुकानातील मोजणी वेगळी असेल तर स्टॉक दुरुस्त करते.',
      ),
      on: TourWordOn.press,
    ),
    TourWord(
      (t) => ['Print Barcodes'],
      const TourText(
        'Make and print barcode stickers for your products.',
        'उत्पादों के बारकोड स्टिकर बनाएं और छापें।',
        'उत्पादनांचे बारकोड स्टिकर बनवा आणि छापा.',
      ),
      icons: const [CupertinoIcons.barcode],
      on: TourWordOn.press,
      title: const TourText('Barcodes', 'बारकोड', 'बारकोड'),
    ),
    TourWord(
      (t) => [],
      const TourText(
        'This one is chosen now. Press to choose another.',
        'अभी यह चुना है। दूसरा चुनने के लिए दबाएं।',
        'आत्ता हे निवडलेले आहे. दुसरे निवडण्यासाठी दाबा.',
      ),
      icons: const [Icons.check_circle_rounded],
      on: TourWordOn.press,
      title: const TourText('Chosen Now', 'अभी चुना हुआ', 'आत्ता निवडलेले'),
    ),
  ];

  static final List<TourIntro> intros = [
    TourIntro(
      (t) => [t.addNewProduct, t.editProduct],
      Icons.inventory_2_rounded,
      const TourText(
        'Here you write down one product: name, price, unit and stock. After that you can sell it.',
        'यहां एक उत्पाद लिखते हैं: नाम, कीमत, इकाई और स्टॉक। फिर उसे बेच सकते हैं।',
        'इथे एक उत्पादन लिहिता: नाव, किंमत, एकक आणि स्टॉक. मग ते विकू शकता.',
      ),
    ),
    TourIntro(
      (t) => [t.addNewCustomer, t.editCustomer],
      Icons.person_add_rounded,
      const TourText(
        'Save a customer once. After that you find them in every bill by name or number.',
        'ग्राहक एक बार सेव करें। फिर हर बिल में नाम या नंबर से मिलेंगे।',
        'ग्राहक एकदा सेव्ह करा. मग प्रत्येक बिलात नावाने किंवा नंबरने सापडतील.',
      ),
    ),
    TourIntro(
      (t) => [t.addNewCompany, t.editCompany],
      Icons.business_rounded,
      const TourText(
        'A company makes or brands your products. Only the name is needed.',
        'कंपनी आपके उत्पाद बनाती है। सिर्फ नाम जरूरी है।',
        'कंपनी तुमची उत्पादने बनवते. फक्त नाव आवश्यक आहे.',
      ),
    ),
    TourIntro(
      (t) => [t.addNewSupplier, t.editSupplier],
      Icons.local_shipping_rounded,
      const TourText(
        'A supplier is the person you buy goods from. Only the first boxes are needed.',
        'सप्लायर वह है जिससे आप माल खरीदते हैं। सिर्फ पहले खाने जरूरी हैं।',
        'सप्लायर म्हणजे ज्याच्याकडून तुम्ही माल घेता. फक्त पहिले रकाने आवश्यक आहेत.',
      ),
    ),
    TourIntro(
      (t) => [t.addExpense, 'Expense'],
      Icons.receipt_long_rounded,
      const TourText(
        'Write down money that left the shop. Your profit is then right.',
        'दुकान से गया पैसा लिखें। तभी मुनाफा सही दिखेगा।',
        'दुकानातून गेलेले पैसे लिहा. तेव्हाच नफा बरोबर दिसेल.',
      ),
    ),
    TourIntro(
      (t) => [t.addEmployee, 'Edit employee', 'Employee details'],
      Icons.badge_rounded,
      const TourText(
        'Write down who works for you and what they may open in the app.',
        'लिखें कि कौन काम करता है और ऐप में क्या खोल सकता है।',
        'कोण काम करते आणि ॲपमध्ये काय उघडू शकते ते लिहा.',
      ),
    ),
    TourIntro(
      (t) => [t.addPurchase, t.editPurchase],
      Icons.shopping_cart_rounded,
      const TourText(
        'Write down goods you bought. The stock goes up by itself.',
        'खरीदा माल लिखें। स्टॉक अपने आप बढ़ता है।',
        'खरेदी केलेला माल लिहा. स्टॉक आपोआप वाढतो.',
      ),
    ),
    TourIntro(
      (t) => [t.addSupplierPayable],
      Icons.request_quote_rounded,
      const TourText(
        'Write down what you still owe this supplier.',
        'लिखें कि इस सप्लायर को कितना देना बाकी है।',
        'या सप्लायरला किती देणे बाकी आहे ते लिहा.',
      ),
    ),
    TourIntro(
      (t) => [t.recordSupplierPayment, 'Receive Payment', t.payment],
      Icons.payments_rounded,
      const TourText(
        'Write down a payment. The pending amount becomes smaller.',
        'भुगतान लिखें। बकाया रकम कम होती है।',
        'पेमेंट लिहा. बाकी रक्कम कमी होते.',
      ),
    ),
    TourIntro(
      (t) => [t.newOrder, t.editOrder],
      Icons.event_note_rounded,
      const TourText(
        'Write an order for a later day: who, what, when, and the advance.',
        'बाद के दिन का ऑर्डर लिखें: कौन, क्या, कब और एडवांस।',
        'नंतरच्या दिवसाची ऑर्डर लिहा: कोण, काय, कधी आणि ॲडव्हान्स.',
      ),
    ),
    TourIntro(
      (t) => [t.newQuotation, 'Edit Quotation'],
      Icons.request_quote_rounded,
      const TourText(
        'Make a price offer. The customer can say yes later.',
        'कीमत का प्रस्ताव बनाएं। ग्राहक बाद में हां कह सकता है।',
        'किमतीचा प्रस्ताव बनवा. ग्राहक नंतर हो म्हणू शकतो.',
      ),
    ),
    TourIntro(
      (t) => [t.newBillTitle],
      Icons.receipt_long_rounded,
      const TourText(
        'A bill in three steps: choose the customer, add products, print.',
        'तीन चरण में बिल: ग्राहक चुनें, उत्पाद जोड़ें, प्रिंट करें।',
        'तीन पायऱ्यांत बिल: ग्राहक निवडा, उत्पादने जोडा, प्रिंट करा.',
      ),
    ),
    TourIntro(
      (t) => [t.addItems],
      Icons.playlist_add_rounded,
      const TourText(
        'Search the products and press them one by one. They go straight into your list.',
        'उत्पाद ढूंढें और एक-एक दबाएं। वे सीधे आपकी सूची में जाते हैं।',
        'उत्पादने शोधा आणि एकेक दाबा. ती थेट तुमच्या यादीत जातात.',
      ),
    ),
    TourIntro(
      (t) => ['Add Custom Column', 'Edit Custom Column'],
      Icons.view_column_rounded,
      const TourText(
        'Make your own box for something the app does not ask.',
        'जो ऐप नहीं पूछता, उसके लिए अपना खाना बनाएं।',
        'जे ॲप विचारत नाही त्यासाठी स्वतःचा रकाना बनवा.',
      ),
    ),
    TourIntro(
      (t) => [t.customColumns, t.customFields],
      Icons.view_column_rounded,
      const TourText(
        'All boxes you made yourself are listed here.',
        'आपके बनाए सभी खाने यहां हैं।',
        'तुम्ही बनवलेले सर्व रकाने इथे आहेत.',
      ),
    ),
    TourIntro(
      (t) => [t.addCustomUnitTitle, t.addAlternateUnit, t.selectUnit],
      Icons.straighten_rounded,
      const TourText(
        'A unit is how you count: piece, box, kilo. Here you add another one.',
        'इकाई यानी आप कैसे गिनते हैं: पीस, डिब्बा, किलो। यहां एक और जोड़ें।',
        'एकक म्हणजे तुम्ही कसे मोजता: नग, बॉक्स, किलो. इथे आणखी एक जोडा.',
      ),
    ),
    TourIntro(
      (t) => ['Edit Price', t.pricing],
      Icons.sell_rounded,
      const TourText(
        'Change the price only for this line. The product itself stays the same.',
        'सिर्फ इस लाइन की कीमत बदलें। उत्पाद वैसा ही रहता है।',
        'फक्त या ओळीची किंमत बदला. उत्पादन तसेच राहते.',
      ),
    ),
    TourIntro(
      (t) => [t.otherServiceCharges],
      Icons.add_card_rounded,
      const TourText(
        'Extra money that is not a product, such as delivery.',
        'अतिरिक्त पैसा जो उत्पाद नहीं है, जैसे डिलीवरी।',
        'जादा पैसे जे उत्पादन नाही, उदा. डिलिव्हरी.',
      ),
    ),
    TourIntro(
      (t) => [t.selectCustomer, t.chooseFromExisting],
      Icons.person_search_rounded,
      const TourText(
        'Find the customer and press the name.',
        'ग्राहक ढूंढें और नाम दबाएं।',
        'ग्राहक शोधा आणि नाव दाबा.',
      ),
    ),
    TourIntro(
      (t) => [t.selectCompany, t.selectSupplier, t.selectSupplierToPurchase],
      Icons.search_rounded,
      const TourText(
        'Find the name and press it. You can also add a new one.',
        'नाम ढूंढें और दबाएं। नया भी जोड़ सकते हैं।',
        'नाव शोधा आणि दाबा. नवीनही जोडू शकता.',
      ),
    ),
    TourIntro(
      (t) => [
        'Select date',
        'Select range',
        'रेंज चुनें',
        'श्रेणी निवडा',
        'Select time',
      ],
      Icons.calendar_month_rounded,
      const TourText(
        'Press the day or time you want, then press the button below.',
        'मनचाहा दिन या समय दबाएं, फिर नीचे का बटन दबाएं।',
        'हवा तो दिवस किंवा वेळ दाबा, मग खालील बटण दाबा.',
      ),
    ),
    TourIntro(
      (t) => [t.scanBarcodeAction, 'Barcode reader'],
      Icons.qr_code_scanner_rounded,
      const TourText(
        'Hold the barcode in front of the camera or the reader. The product is found by itself.',
        'बारकोड को कैमरे या रीडर के सामने रखें। उत्पाद अपने आप मिल जाता है।',
        'बारकोड कॅमेऱ्यासमोर किंवा रीडरसमोर धरा. उत्पादन आपोआप सापडते.',
      ),
    ),
    TourIntro(
      (t) => [t.barcode, 'Barcode Generator'],
      Icons.qr_code_2_rounded,
      const TourText(
        'Make stickers with a code, so you can scan products while billing.',
        'कोड वाले स्टिकर बनाएं, ताकि बिल बनाते समय स्कैन कर सकें।',
        'कोडचे स्टिकर बनवा, म्हणजे बिल करताना स्कॅन करता येईल.',
      ),
    ),
    TourIntro(
      (t) => ['Barcode Preview'],
      Icons.print_rounded,
      const TourText(
        'This is how your stickers will look. Choose the printer you have.',
        'आपके स्टिकर ऐसे दिखेंगे। जो प्रिंटर है वह चुनें।',
        'तुमचे स्टिकर असे दिसतील. तुमच्याकडील प्रिंटर निवडा.',
      ),
    ),
    TourIntro(
      (t) => [
        t.bills,
        'Bill preview',
        t.previewBill,
        'Order Invoice',
        t.reportPreview,
      ],
      Icons.visibility_rounded,
      const TourText(
        'See the page as it will be printed. Then print, save or send it. On a computer the buttons are at the top right.',
        'छपने वाला पेज देखें। फिर प्रिंट, सेव या भेजें। कंप्यूटर पर बटन ऊपर दाईं ओर हैं।',
        'छापले जाणारे पेज पाहा. मग प्रिंट, सेव्ह करा किंवा पाठवा. संगणकावर बटणे वर उजवीकडे आहेत.',
      ),
    ),
    TourIntro(
      (t) => [
        t.billReport,
        t.generateReport,
        'Generate Order Report',
        t.businessReports,
      ],
      Icons.summarize_rounded,
      const TourText(
        'Choose the days and the kind of file. The app makes the report for you.',
        'दिन और फाइल का प्रकार चुनें। रिपोर्ट ऐप बनाता है।',
        'दिवस आणि फाइलचा प्रकार निवडा. अहवाल ॲप बनवते.',
      ),
    ),
    TourIntro(
      (t) => ['Bill Print Settings', t.reportSettings, 'Stock Report Settings'],
      Icons.view_column_rounded,
      const TourText(
        'Switch columns on or off. Only the ones switched on are printed.',
        'कॉलम चालू या बंद करें। सिर्फ चालू वाले छपते हैं।',
        'कॉलम चालू किंवा बंद करा. फक्त चालू असलेले छापले जातात.',
      ),
    ),
    TourIntro(
      (t) => [
        t.settings,
        t.purchaseSettings,
        'Product Settings',
        t.barcodeSettings,
        t.quotationSettings,
        t.billSettings,
      ],
      Icons.settings_rounded,
      const TourText(
        'Set this once so that it suits your shop. You can change it any time.',
        'इसे एक बार अपनी दुकान के हिसाब से लगाएं। कभी भी बदल सकते हैं।',
        'हे एकदा तुमच्या दुकानाला साजेसे लावा. कधीही बदलू शकता.',
      ),
    ),
    TourIntro(
      (t) => [t.resetToDefaults],
      Icons.restart_alt_rounded,
      const TourText(
        'The app asks if everything should be as at the start.',
        'ऐप पूछता है कि क्या सब शुरू जैसा कर दें।',
        'ॲप विचारते की सर्व सुरुवातीसारखे करायचे का.',
      ),
    ),
    TourIntro(
      (t) => [
        t.deleteCompany,
        t.deleteCustomer,
        'Delete Supplier',
        t.deleteProduct,
        'Delete Order?',
        t.deletePurchase,
        'Delete Expense?',
        'Delete Column?',
        'Delete Transaction?',
        'Delete Schedule Item?',
      ],
      Icons.delete_rounded,
      const TourText(
        'The app asks once more before it deletes. Press Cancel if you pressed by mistake.',
        'हटाने से पहले ऐप फिर पूछता है। गलती से दबाया हो तो रद्द करें दबाएं।',
        'हटवण्यापूर्वी ॲप पुन्हा विचारते. चुकून दाबले असेल तर रद्द करा दाबा.',
      ),
    ),
    TourIntro(
      (t) => [t.cancelOrderTitle],
      Icons.event_busy_rounded,
      const TourText(
        'A cancelled order stays in the list, but it is no longer open.',
        'रद्द ऑर्डर सूची में रहता है, पर खुला नहीं रहता।',
        'रद्द ऑर्डर यादीत राहते, पण खुली राहत नाही.',
      ),
    ),
    TourIntro(
      (t) => [t.customerHistory, t.financeHistory, t.supplierLedger],
      Icons.menu_book_rounded,
      const TourText(
        'Every bill and payment is listed here. The app writes it by itself.',
        'हर बिल और भुगतान यहां है। ऐप इसे खुद लिखता है।',
        'प्रत्येक बिल आणि पेमेंट इथे आहे. ॲप ते स्वतः लिहिते.',
      ),
    ),
    TourIntro(
      (t) => [t.waReminders],
      Icons.notifications_active_rounded,
      const TourText(
        'Ask customers for their pending amount by WhatsApp.',
        'ग्राहकों से बकाया रकम WhatsApp पर मांगें।',
        'ग्राहकांकडून बाकी रक्कम WhatsApp वर मागा.',
      ),
    ),
    TourIntro(
      (t) => [t.quickActions, t.options],
      Icons.apps_rounded,
      const TourText(
        'Shortcuts are listed here. Press one to open it.',
        'यहां शॉर्टकट हैं। खोलने के लिए दबाएं।',
        'इथे शॉर्टकट आहेत. उघडण्यासाठी दाबा.',
      ),
    ),
    TourIntro(
      (t) => ['Account'],
      Icons.account_circle_rounded,
      const TourText(
        'Everything about you and the app is here: shop, staff, language and logout.',
        'आप और ऐप की सभी बातें यहां: दुकान, कर्मचारी, भाषा और लॉगआउट।',
        'तुमच्या आणि ॲपच्या सर्व गोष्टी इथे: दुकान, कर्मचारी, भाषा आणि लॉगआउट.',
      ),
    ),
    TourIntro(
      (t) => [t.signature],
      Icons.draw_rounded,
      const TourText(
        'Sign in the white box with your finger or mouse, then save.',
        'सफेद बॉक्स में उंगली या माउस से हस्ताक्षर करें, फिर सेव करें।',
        'पांढऱ्या चौकटीत बोटाने किंवा माउसने सही करा, मग सेव्ह करा.',
      ),
    ),
    TourIntro(
      (t) => [t.gstTaxDetailsTitle],
      Icons.account_balance_rounded,
      const TourText(
        'All tax figures for your CA. You only need to look, not to type.',
        'आपके CA के लिए टैक्स के आंकड़े। सिर्फ देखना है, लिखना नहीं।',
        'तुमच्या CA साठी कराचे आकडे. फक्त पाहायचे, लिहायचे नाही.',
      ),
    ),
    TourIntro(
      (t) => [t.gstExportReport, t.gstExportNilTitle],
      Icons.send_rounded,
      const TourText(
        'Choose the file your CA asked for. The app makes it and you send it.',
        'CA ने जो फाइल मांगी है चुनें। ऐप बनाता है और आप भेजें।',
        'CA ने मागितलेली फाइल निवडा. ॲप बनवते आणि तुम्ही पाठवा.',
      ),
    ),
    TourIntro(
      (t) => [t.gstFixIssuesTitle],
      Icons.build_rounded,
      const TourText(
        'Bills with something missing are listed here. Fill them in before you file GST.',
        'जिन बिलों में कमी है वे यहां हैं। GST भरने से पहले पूरा करें।',
        'कमी असलेली बिले इथे आहेत. GST भरण्यापूर्वी पूर्ण करा.',
      ),
    ),
    TourIntro(
      (t) => [t.scanToPay, t.pdfBillScanToPay, t.paymentReceipt],
      Icons.qr_code_2_rounded,
      const TourText(
        'Show this QR to the customer. Write down the payment when it has come.',
        'यह QR ग्राहक को दिखाएं। पैसा आने पर भुगतान लिखें।',
        'हा QR ग्राहकाला दाखवा. पैसे आल्यावर पेमेंट लिहा.',
      ),
    ),
    TourIntro(
      (t) => [t.remoteQrPairTitle, t.remoteQr],
      Icons.cast_rounded,
      const TourText(
        'Connect a second phone that shows the payment QR to your customers.',
        'दूसरा फोन जोड़ें जो ग्राहकों को भुगतान QR दिखाए।',
        'दुसरा फोन जोडा जो ग्राहकांना पेमेंट QR दाखवेल.',
      ),
    ),
    TourIntro(
      (t) => [t.notifications],
      Icons.notifications_rounded,
      const TourText(
        'Choose what the app should remind you of.',
        'चुनें कि ऐप किसकी याद दिलाए।',
        'ॲपने कशाची आठवण द्यावी ते निवडा.',
      ),
    ),
    TourIntro(
      (t) => [t.myProfile, t.profile],
      Icons.person_rounded,
      const TourText(
        'Your own details. Keep the phone number right.',
        'आपका विवरण। फोन नंबर सही रखें।',
        'तुमची माहिती. फोन नंबर बरोबर ठेवा.',
      ),
    ),
    TourIntro(
      (t) => [
        t.changePassword,
        t.forgotPassword,
        t.createAccount,
        t.twoStepVerification,
      ],
      Icons.lock_rounded,
      const TourText(
        'Your account and password are kept safe here.',
        'आपका खाता और पासवर्ड यहां सुरक्षित रहता है।',
        'तुमचे खाते आणि पासवर्ड इथे सुरक्षित राहतो.',
      ),
    ),
    TourIntro(
      (t) => [t.themeTitle, 'Custom accent'],
      Icons.palette_rounded,
      const TourText(
        'Choose how the app looks. Nothing else changes.',
        'चुनें कि ऐप कैसा दिखे। और कुछ नहीं बदलता।',
        'ॲप कसे दिसावे ते निवडा. दुसरे काही बदलत नाही.',
      ),
    ),
    TourIntro(
      (t) => [t.language],
      Icons.translate_rounded,
      const TourText(
        'Choose the language you read best.',
        'जो भाषा सबसे अच्छी पढ़ते हैं वह चुनें।',
        'जी भाषा सर्वात चांगली वाचता ती निवडा.',
      ),
    ),
    TourIntro(
      (t) => [t.scanInvoiceTitle],
      Icons.document_scanner_rounded,
      const TourText(
        'Take a photo of your supplier\'s bill. The app reads the products from it.',
        'सप्लायर के बिल का फोटो लें। ऐप उसमें से उत्पाद पढ़ता है।',
        'सप्लायरच्या बिलाचा फोटो काढा. ॲप त्यातून उत्पादने वाचते.',
      ),
    ),
    TourIntro(
      (t) => [t.scheduleH1Register],
      Icons.medication_rounded,
      const TourText(
        'Every sold H1 medicine is listed here with the patient and doctor.',
        'बेची गई हर H1 दवा मरीज और डॉक्टर के साथ यहां है।',
        'विकलेले प्रत्येक H1 औषध रुग्ण आणि डॉक्टरसह इथे आहे.',
      ),
    ),
    TourIntro(
      (t) => ['Privacy Policy', 'Terms of Service'],
      Icons.policy_rounded,
      const TourText(
        'The rules of the app, to read in peace.',
        'ऐप के नियम, आराम से पढ़ने के लिए।',
        'ॲपचे नियम, निवांत वाचण्यासाठी.',
      ),
    ),
    TourIntro(
      (t) => [t.billsHistory],
      Icons.receipt_long_rounded,
      const TourText(
        'All old bills, newest first. Press one to open, print or return it.',
        'सभी पुराने बिल, नए पहले। खोलने, छापने या वापसी के लिए दबाएं।',
        'सर्व जुनी बिले, नवीन आधी. उघडण्यासाठी, छापण्यासाठी किंवा परतीसाठी दाबा.',
      ),
    ),
    TourIntro(
      (t) => [t.myCompanies],
      Icons.business_rounded,
      const TourText(
        'The companies whose products you sell.',
        'जिन कंपनियों के उत्पाद आप बेचते हैं।',
        'ज्या कंपन्यांची उत्पादने तुम्ही विकता.',
      ),
    ),
    TourIntro(
      (t) => [t.mySuppliers],
      Icons.local_shipping_rounded,
      const TourText(
        'The people you buy from, and what you still owe them.',
        'जिनसे आप खरीदते हैं और उन्हें कितना देना बाकी है।',
        'ज्यांच्याकडून खरेदी करता आणि त्यांना किती देणे बाकी आहे.',
      ),
    ),
    TourIntro(
      (t) => [t.scanInvoiceEditItem],
      Icons.edit_rounded,
      const TourText(
        'Correct this line, then save it.',
        'इस लाइन को सही करें, फिर सेव करें।',
        'ही ओळ दुरुस्त करा, मग सेव्ह करा.',
      ),
    ),
  ];
}
