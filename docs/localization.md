# Localization

Bibliada ships in English (`en`) and Ukrainian (`uk`). English is the base: the bundles declare
`en` as their development region and it is the fallback for everything.

## How a language is chosen

Three separate things pick a language. They do not follow one another.

| What | Picked by | Applies |
| ---- | --------- | ------- |
| Interface text of the app (menu bar menu, popover, Settings, alerts, panels, accessibility labels, main menu) | `AppSettings.language`, stored under the settings key `language` as `en` or `uk`. Absent or unreadable, it takes `AppLanguage.systemDefault`: the first of `Locale.preferredLanguages` the app has, else English | Live: every view reads `settings.language`; `MenuLanguageFollower` rebuilds the main menu when it changes |
| Text before settings are read (the "loading" tooltip of the menu-bar item) | `AppLanguage.systemDefault` | At launch only |
| Widget configuration UI ("Edit Widget", gallery name and description), the widget's theme names | The system language, through `Widget/<lang>.lproj/Localizable.strings`; theme names through `AppLanguage.systemDefault` | System-drawn; the in-app setting does not reach it |
| System-drawn app UI (open and save panels, text-field context menus, colour panel, standard buttons) | The system language, among the languages the app bundle lists in `CFBundleLocalizations` (`en`, `uk`) | System-drawn; the in-app setting does not reach it |
| Verse text | The chosen translation (`translationID`), not the interface language. Switching the interface offers to switch the translation to one in that language | |

A stored `language` of `en` or `uk` reads as before. A value the app does not know is replaced by
the system default under the settings salvage rule in `compatibility.md`; the raw values `en` and
`uk` must stay.

## What is translated

The app's own text lives in string tables in code, not in `.strings` files, so a language change
needs no relaunch. Each feature has its own key set, all `LocalizedKeySet`:
`Loc`, `PoolLoc`, `PoolBrowserLoc`, `PoolIOLoc`, `KeptCopyLoc` (the Save a Copy and Discard
modals), `MainMenuLoc`, `LaunchLoc`. Each key has an English and a Ukrainian text. Menu
titles, button titles of alerts, the login-item text, theme names, font names, language names and
the accessibility labels and hints are all in these sets.

The widget's text, the app's display name and the widget's display name are in `.lproj` folders:
`Widget/en.lproj`, `Widget/uk.lproj`, `App/en.lproj`, `App/uk.lproj`.

Left in English on purpose: the app name; the exact sentence "Jesus is King." the LICENSE requires;
the names of translations (`World English Bible`, `King James Version`, `Kulish (1903)`); names
of file formats and the field names of a `.bibliadapool` file (`name`, `rules`, `range`); font
family names the system lists. Text that comes from macOS, such as the reason a login item could
not change, follows the system language.

## Plurals

A counted phrase has four keys, one per plural category (`one`, `few`, `many`, `other`), grouped
as `PluralKeys` and read with `AppLanguage.t(_:count:)`. English uses `one` and `other`;
Ukrainian uses `one` (1, 21, 101, not 11), `few` (2 to 4, 22 to 24, not 12 to 14) and `many`
(everything else, including 0). The `other` key of a Ukrainian phrase repeats `many`, since the
counts are whole numbers. Never write "word(s)" or pick a form with `count == 1`.

## What the tests hold

`LocalizationCatalogTests` checks, for every key set: both languages present, the Ukrainian is
not the English left in, the format arguments match, no stray Latin words, no bracketed plural
endings, and every plural group has a form for each category. `WidgetStringsTests` checks that the
widget's Ukrainian strings cover the English keys. A new key or language fails these until it is
complete.

## Making Ukrainian the base language

Not done. Do these together, in this order, and stop at any step that fails.

1. **Default for new people.** Change the fallback of `AppLanguage.matching(preferredLanguages:)`
   from `.en` to `.uk`. This changes the language only of people with no stored `language` and
   no supported system language; people with a stored value keep it. It decides what a person
   sees in a language the app does not have, for example German.
2. **Development region.** Set `CFBundleDevelopmentRegion` to `uk` in `App/Info.plist` and
   `Widget/Info.plist`. This is the language a bundle falls back to when the system language is
   not in `CFBundleLocalizations`; with `uk` there, every unsupported system language gets
   Ukrainian system UI and widget text. Keep `en` in `CFBundleLocalizations`. In `project.yml`
   `options.developmentLanguage` is `en` by default; set it to `uk` so Xcode treats the `uk.lproj`
   files as the source.
3. **Widget fallback.** The widget draws its text from the `.lproj` of the system language and
   falls back to the development region. Check `Widget/uk.lproj/Localizable.strings` holds every
   key, and that the English literals in `Widget/VerseWidgetConfiguration.swift` and
   `BibliadaWidgetBundle.swift` are the keys; if the literals become Ukrainian, the key columns of
   both files change with them.
4. **Fallback order of lookups.** `AppLanguage.t` falls back to English, then to the raw key. Decide
   whether a missing Ukrainian-base key should fall back to Ukrainian. The tests make a missing
   key impossible today, so this only matters for a future key.
5. **Translation.** The default translation is `BundledTranslations.defaultID` (WEB). Decide
   whether a new person with a Ukrainian interface gets `KULISH`. Existing people keep their stored
   `translationID`.
6. **App Store.** The primary language of the app record in App Store Connect is set once per app
   and applies to the whole listing; changing it needs a new version. Prepare the Ukrainian name,
   subtitle, description, keywords and screenshots as the primary set and keep English as a
   second localization (`docs/publishing/store-listing-draft.md` has English only). The privacy
   policy at `docs/privacy-policy.html` should have a Ukrainian copy linked from the listing.
7. **Verify.** Run the tests, set the system language to Ukrainian, to English and to a third
   language, and check the menu bar menu, Settings tabs, each alert, the widget gallery and "Edit
   Widget", an open panel and VoiceOver on the Settings window.

## Risks

- **System-drawn text and in-app language disagree.** Panels, context menus and the widget follow
  the system language, while the app follows its own setting. A person whose system is English and
  whose app is Ukrainian sees both. This exists today and a Ukrainian base does not remove it.
- **Widget theme names** come from `AppLanguage.systemDefault`, not the app setting.
- **Machine-checked, not read by a native speaker.** The tests catch gaps, not wording. Terms
  to review with a native speaker: "набір" for pool (used throughout), "Системні налаштування →
  Загальні → Елементи входу" for the Login Items path, and the theme names.
- **Keys are the stored contract only where stated.** Keys of the `Loc` enums are not stored, so
  they may be renamed; `AppLanguage` raw values, theme preset names (widget configuration ids) and
  `translationID`s are stored and must not change.
- **Changing the App Store primary language** later is not a rename: plan the metadata before the
  submission that makes the switch.
