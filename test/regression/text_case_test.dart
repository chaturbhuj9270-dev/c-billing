import 'dart:io';

import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:c_billing/features/authentication/presentation/widgets/auth_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Types [text] one letter at a time, as a user does.
String type(TextCapitalization capitalization, String text) {
  final formatters = AppTextCase.formatters(capitalization);
  var value = TextEditingValue.empty;
  for (final letter in text.split('')) {
    final typed = value.text + letter;
    var next = TextEditingValue(
      text: typed,
      selection: TextSelection.collapsed(offset: typed.length),
      composing: TextRange(start: 0, end: typed.length),
    );
    for (final f in formatters) {
      next = f.formatEditUpdate(value, next);
    }
    expect(next.selection.baseOffset, typed.length);
    expect(next.composing.end, typed.length);
    value = next;
  }
  return value.text;
}

String read(String path) => File('lib/features/$path').readAsStringSync();

void main() {
  test('every word gets a capital letter, typed or pasted', () {
    const cases = {
      'rahul hajare': 'Rahul Hajare',
      'a.b. patil': 'A.B. Patil',
      'smith-jones (pune)': 'Smith-Jones (Pune)',
      'GST led bulb': 'GST Led Bulb',
      'LED TV': 'LED TV',
      'sugar 500 gm': 'Sugar 500 gm',
      'rice 5 kg bag': 'Rice 5 kg Bag',
      'oil 1 ltr': 'Oil 1 ltr',
      'pen 10 pcs': 'Pen 10 pcs',
      'milk 500ml': 'Milk 500ml',
      '5 green chairs': '5 Green Chairs',
      '10 kites': '10 Kites',
      'battery 5000 mAh': 'Battery 5000 mAh',
      'राहुल पाटील': 'राहुल पाटील',
    };
    cases.forEach((typed, expected) {
      expect(type(TextCapitalization.words, typed), expected);
      expect(AppTextCase.words(typed), expected);
    });
  });

  test('notes get a capital letter at the start of a sentence only', () {
    expect(
      type(TextCapitalization.sentences, 'call first. pay later\nthank you'),
      'Call first. Pay later\nThank you',
    );
    expect(
      type(TextCapitalization.sentences, 'visit www.cbillings.com'),
      'Visit www.cbillings.com',
    );
  });

  test('other fields are not changed, and a letter can be corrected', () {
    expect(AppTextCase.formatters(TextCapitalization.none), isEmpty);
    String edit(String before, String after) =>
        AppTextCase.formatters(TextCapitalization.words).single
            .formatEditUpdate(
              TextEditingValue(text: before),
              TextEditingValue(text: after),
            )
            .text;
    // A small letter put back stays, also when the user types on.
    expect(edit('e Souza', 'de Souza'), 'de Souza');
    expect(edit('de Souza', 'de Souza p'), 'de Souza P');
    expect(edit('Phone', 'iPhone'), 'iPhone');
    expect(edit('iPhone', 'iPhones'), 'iPhones');
    // Words saved earlier are not touched; replaced text is.
    expect(edit('old name', 'old name n'), 'old name N');
    expect(edit('Old long name', 'asha'), 'Asha');
    expect(edit('', 'iPhone 5000 mAh cover'), 'iPhone 5000 mAh Cover');
    expect(edit('Old Name', 'Old'), 'Old');
  });

  testWidgets('sign up name changes, email stays as typed', (tester) async {
    final name = TextEditingController();
    final email = TextEditingController();
    addTearDown(name.dispose);
    addTearDown(email.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AuthTextField(
                key: const ValueKey('name'),
                controller: name,
                label: 'Name',
                icon: Icons.person,
                textCapitalization: TextCapitalization.words,
              ),
              AuthTextField(
                key: const ValueKey('email'),
                controller: email,
                label: 'Email',
                icon: Icons.email,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('name')), 'asha patil');
    await tester.enterText(find.byKey(const ValueKey('email')), 'asha@x.com');
    expect(name.text, 'Asha Patil');
    expect(email.text, 'asha@x.com');
  });

  test('codes, email, UPI, tax numbers, units and search never change', () {
    final protected = RegExp(
      r'controller: \w*(email|upi|ifsc|gst|code|barcode|batch|password|otp|'
      r'licen|search|unit|contact(?!Person)|phone|reference|hsn|govId)\w*,\s*'
      r'textCapitalization: TextCapitalization\.(words|sentences)',
      caseSensitive: false,
    );
    for (final file
        in Directory('lib/features')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      expect(
        protected.stringMatch(file.readAsStringSync()),
        isNull,
        reason: file.path,
      );
    }
  });

  test('clearing the description of a saved order or quotation is saved', () {
    for (final (path, call) in [
      (
        'event_order/presentation/pages/event_order_screen.dart',
        'cubit.updateEventOrder(',
      ),
      (
        'quotation/presentation/pages/quotation_screen.dart',
        'controller.updateQuotation(',
      ),
    ]) {
      final source = read(path);
      final start = source.indexOf(call);
      final update = source.substring(start, source.indexOf('} else {', start));
      for (final field in [
        'description: _descriptionController',
        'eventLocation: _locationController',
        'notes: _notesController',
        'customerAddress: _customerAddressController',
      ]) {
        expect(update, contains('$field.text.trim(),'), reason: path);
      }
    }
  });

  test('description fields have no sample text', () {
    for (final (path, sample) in [
      ('billing/presentation/pages/billing_page.dart', 'e.g. Labour'),
      ('expense/presentation/pages/expenses_page.dart', 'Additional details'),
      (
        'event_order/presentation/pages/event_order_screen.dart',
        'serviceDescriptionHint',
      ),
      (
        'quotation/presentation/pages/quotation_screen.dart',
        'serviceDescriptionHint',
      ),
      (
        'inventory_management/presentation/pages/purchase_page.dart',
        'addNotesAboutPurchase',
      ),
      (
        'supplier/presentation/pages/supplier_transactions_page.dart',
        'hintText: _localizations.manualPayableEntry',
      ),
    ]) {
      expect(read(path), isNot(contains(sample)), reason: path);
    }
  });

  test('ledger and saving code does not change text', () {
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !f.path.contains('/presentation/'))
            .where((f) => !f.path.endsWith('app_text_case.dart'))) {
      expect(
        file.readAsStringSync(),
        isNot(contains('AppTextCase')),
        reason: file.path,
      );
    }
  });
}
