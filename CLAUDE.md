# C-Billing

## User stories

After any change that affects behaviour, run the `user-story-keeper` agent in UPDATE mode and give it a short summary of what changed and why. The task is not complete until it reports back. End the reply with "Stories updated: <IDs>" or "No story impact".

## App tour

The app tour (`lib/features/app_tour`) must always match the app. In the same task as any change to a page, drawer, popup, menu, setting, button, field, label or icon:

1. Update the tour where it is affected:
   - `tour_catalog.dart`: tours and their steps. Add a tour for a new module, add or change steps for changed features, remove steps for removed ones.
   - `tour_book.dart`: explanations of single fields, buttons, drawers and popups.
   - `tour_words.dart`: texts of the tour itself.
2. Steps find widgets by label, icon, key, type or image, so a rename or icon change can break a step without a compile error. Search the tour files for the old one.
3. Write every text in English, Hindi and Marathi, short and in everyday words.
4. The tour only explains. It must never press a button that saves, sends, prints or makes a file.
5. Do not break existing functionality: change app pages for the tour only when there is no other way, and run `flutter test test/regression/app_tour*_test.dart` plus the regression tests of the changed feature. Report any failure.

Do this before running `user-story-keeper`, and include the tour changes in its summary so `docs/user-stories/app-tour.md` is updated too. End the reply with "Tour updated: <what>" or "No tour impact", next to the story line.
