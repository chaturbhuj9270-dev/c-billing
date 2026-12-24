# Shop Details (SHOP)

Coverage: partial. Only the drug licence number of a medical shop is described here. The other shop, tax, bank and terms fields, the logo, signature and QR pictures, the other effects of the shop type, and how shop details are loaded and saved in general are not written yet.

### US-SHOP-001: Add the drug licence number of a medical shop
Status: Implemented

As a shop owner of a medical shop, I want to enter my drug licence number, so that it can be printed on my bills.

Acceptance criteria:
- Success: Given I choose Medical as Shop type in Shop Details, when I look below it, then there is a field "Drug licence no. (DL)" with the line "Printed on your bills. For two licences, separate them with a comma."
- Success (finding it): Given another shop type is chosen, when I read the text at Shop type, then it says that Medical lets me add my drug licence number.
- Success (saving): Given I filled in the number, when I save, then "Shop details saved successfully" appears and the number is printed on bills (US-PRNT-009).
- Validation: None in code. The number may stay empty and its form is not checked.
- Errors: Given there is no connection, when I save, then an error says that the shop details could not be saved and that I should check my internet connection.
- Empty states: Given no number was saved, when I open Shop Details of a medical shop, then the field shows "Enter drug licence number".
- Permissions: Given I am an employee, when I look for Shop Details in the app, then it is not available to me. It cannot be given to an employee, and the cloud accepts changes only from the shop owner with an active subscription.

Business rules:
- The shop types are Medical, Hardware & electronics, Supermart and Other. Only Medical has this field, and it appears as soon as Medical is chosen, before saving.
- There is one field. Two licences are typed in it with a comma between them; the app does not split them.
- Spaces before and after the number are removed when saving.
- When the shop type is changed from Medical to another one, the field disappears but the number stays saved. It is no longer printed. After changing back to Medical it is there again.
- The texts are in the app language.

Source: `lib/features/shop/presentation/pages/shop_details_page.dart` (`_ShopDetailsPageState.build`, `_loadShopDetails`, `_saveShopDetails`), `lib/features/shop/domain/entities/shop_type.dart` (`ShopType.isPharmacyType`, `ShopType.resolve`), `lib/features/shop/domain/entities/shop.dart` (`Shop.drugLicenceNo`), `lib/core/access/app_module.dart` (`AppModule.ownerOnly`), `firestore.rules` (`shop_details`)

Inventory IDs: INV-SHOP-001, INV-SHOP-002, INV-SHOP-003
