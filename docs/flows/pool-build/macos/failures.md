# Failure modes: pool building and exchange, macOS

The graph in `../../graph-v2/` has no nodes for the steps of this flow or of
[pool-exchange](../../pool-exchange/macos/README.md), so their failure modes are kept here. All are
derived from the step pages and the code, at the level the graph calls `claimed`: nobody has
watched them happen in the running app. Each row names the test that pins it, or why none can.

Status: `handled` (the code survives it and a test pins that), `accepted` (it stays as it is, for
the reason given), `later` (needs the owner's ruling or a feature that does not exist yet).

## Pool list

| # | Step | What goes wrong | Status | Pinned by |
|---|---|---|---|---|
| L1 | Open the Verses tab | `activePoolID` names a pool that is not stored (deleted elsewhere, settings from another machine): the highlight started on that missing id, so Edit opened Curated under a blank selection and Duplicate did nothing | handled | `Tests/PoolEditor/PoolListTests.swift#theHighlightStartsOnCuratedWhenSettingsNameNoPoolOrOneNotStored`; the buttons are disabled for an id `store.pool(id:)` does not find |
| L2 | Delete a pool | the active pool is deleted and settings keep naming it | handled | `PoolListTests#deletingTheActivePoolMakesCuratedActiveAndRemovesItFromStorage`, `#deletingAnotherPoolLeavesTheActiveOneActive` |
| L3 | Delete a pool | Curated, or a pool already gone, is deleted | handled | `PoolListTests#curatedAndPoolsThatAreNotStoredCannotBeDeleted` |
| L4 | Choose the active pool | a chosen pool with no verses shows as active while draws use Curated | handled | `PoolListTests#aChosenPoolWithNoVersesShowsCuratedAsActive` (the circle follows `activePool`) |
| L5 | Create, Rename | a blank name gives a blank row, a blank menu item and a blank window title | handled | `Tests/PoolEditor/PoolNamingTests.swift#aBlankNameIsLabelledAndExportedAsTheUntitledName`; the name stays stored as typed |
| L6 | Create, Rename | two pools share a name | accepted | owner's call left open; names are labels and ids keep pools apart. `PoolEditorModelTests#aNameIsStoredAsTypedBlankAndSharedOnesIncluded` |
| L7 | Duplicate a pool | the copy is named "<name> copy" with the English word in every language | accepted | unchanged; the store already pins the copy (`VersePoolStoreTests#aDuplicateIsStoredAsAnEditableCopyWithTheSameRulesAndANewId`) |

## Editor

| # | Step | What goes wrong | Status | Pinned by |
|---|---|---|---|---|
| E1 | Open the editor | the pool is deleted while its window is open: the window showed Curated's rules, read-only, under the deleted pool's title | handled | `Tests/PoolEditor/PoolEditorModelTests.swift#aPoolDeletedWhileItsEditorIsOpenShowsAsDeletedAndRefusesEveryEdit`; the window now says the pool was deleted |
| E2 | Add by reference | the add is refused (pool deleted since the window drew) and the omnibar clears what was typed | handled | `Tests/PoolEditor/PoolEditorPartsTests.swift#aRefusedCommitKeepsEverythingTyped` |
| E3 | Edit the rule table | the rules change underneath (another window on the same pool, a menu add) and the Include/Exclude switch, bound to a position taken at draw time, flips another rule or traps past the end | handled | `PoolEditorModelTests#aRuleIsReachedByIdAfterTheRulesChangedUnderneath`, `#switchingARuleThatIsGoneChangesNothingAndSaysSo`. The old binding lived in the view, so no red test against it was possible |
| E4 | Rename, Add | two windows on the same pool, or a window and a menu add, write over each other | handled | `PoolEditorModelTests#twoEditorsOnOnePoolNeverUndoEachOther` |
| E5 | any edit | an edit reaches the built-in pool | handled | `PoolEditorModelTests#theCuratedPoolRefusesEveryEditAndNothingIsStored` |
| E6 | Add by reference, browsing, search | nothing parsed or selected, yet a write happens | handled | `PoolEditorModelTests#addingNoRangesChangesNothingAndSaysSo` |
| E7 | Add | a rule already in the pool is added again | accepted | kept as its own row, as an explicit add; later rules win, so dropping it could change what the pool selects. `PoolEditorModelTests#aRuleAlreadyInThePoolIsAddedAgainAndChangesNoCount`; import reports such rules |
| E8 | Add by search | "Add checked" appended the checked hits in hash order, different on every run | handled | `PoolEditorPartsTests#checkedSearchHitsAreAddedInHitOrder` |
| E9 | Watch the count | the warning thresholds drift | handled | `PoolEditorModelTests#theCountHintIsEmptyAtNoVersesFewBelowTenAndEnoughFromTen` |
| E10 | Preview | the preview shows a verse outside the pool or in another translation | handled | `PoolEditorPartsTests#thePreviewDrawsOnlyAPoolVerseInTheEditorsTranslation`, `#thePreviewDrawsNothingFromAPoolWithNoVersesOrNoneInTheTranslation` |
| E11 | Edit the rule table | rules cannot be reordered, though order decides what wins | later | a new feature; owner's call |
| E12 | any edit | no undo | later | a new feature; owner's call |

## In context

| # | Step | What goes wrong | Status | Pinned by |
|---|---|---|---|---|
| C1 | Add the shown verse, Exclude the shown verse | the shown reference, in a translation's own book names, does not parse back to its verse, and nothing happens | handled | `Tests/PoolEditor/ShownVerseRulesTests.swift#everyShownVerseInEveryTranslationNamesItsOwnVerse` (first and last verse of every book in every bundled translation) |
| C2 | Exclude the shown verse | the exclusion lands in Curated, or in the pool from a stale settings snapshot | handled | `ShownVerseRulesTests#excludingIsUnavailableWhileCuratedIsActiveAndChangesNothing`; the card now reads the live settings |
| C3 | Add the shown verse | the pool picked was deleted since the menu opened | handled | `ShownVerseRulesTests#addingToAPoolDeletedSinceTheMenuOpenedOrToCuratedChangesNothing` |
| C4 | both | a reference that is not one verse is silently ignored | accepted | after C1 no shown verse hits it; `ShownVerseRulesTests#aReferenceThatDoesNotNameExactlyOneVerseAddsNothing` |
| C5 | Add the shown verse | adding the same verse twice gives two rules | accepted | as E7; `ShownVerseRulesTests#addingTheSameVerseTwiceAppendsTwoRules` |

## Take effect

| # | Step | What goes wrong | Status | Pinned by |
|---|---|---|---|---|
| T1 | Resolve the active pool | an edit to the active pool is not what the next draw reads | handled | `Tests/PoolEditor/PoolEditTakesEffectTests.swift#anEditToTheActivePoolIsWhatTheAppAndTheWidgetDrawFromNext`; the provider side is `Tests/Verses/VerseProviderSourceTests.swift` |
| T2 | Widget reads the pools | the widget read the pools once per process: a pool created and chosen in the app was unknown to it, so it drew from Curated, and edits never reached it until macOS restarted the extension | handled | `Widget/WidgetStores.swift#activePool` reloads the pool store before each draw. The widget target has no tests; `PoolEditTakesEffectTests#aPoolCreatedAndChosenInTheAppIsWhatTheWidgetDrawsFromAfterItsReload` pins the store side; manual check M6 |
| T3 | Resolve the active pool | removing every rule of the active pool | handled | `PoolEditTakesEffectTests#removingEveryRuleOfTheActivePoolMakesTheNextDrawUseCurated`; the editor warns |
| T4 | Choose, Edit | the verse on screen does not change until the next draw | accepted | as the step page says; no draw is asked for |

## Exchange

| # | Step | What goes wrong | Status | Pinned by |
|---|---|---|---|---|
| X1 | Export a pool | a blank name suggested the hidden file `.bibliadapool`; `/` or `:` in a name made a path or an odd Finder name | handled | `PoolNamingTests#aSuggestedFileNameKeepsTheNameButNoPathSeparatorColonLeadingDotOrControlCharacter`, `#aSuggestedFileNameIsNeverBlankOrHidden`, `#aLongNameIsCutToTheByteLimitOnACharacterBoundary` |
| X2 | Export a pool | a blank-named pool exported a document that import refuses for its missing name | handled | `Tests/PoolEditor/PoolInterchangeTests.swift#anExportedDocumentImportsBackUnderItsNameSelectingTheSameVerses` |
| X3 | Export a pool | a pool with no rules, or none that select a verse, exports a file that import refuses | accepted | importing a pool with no verses is refused by design; the export is still the person's file |
| X4 | Open a pool file from outside the app | several files at once: one that cannot be read or is refused stops the rest, or a report comes outside its file's access | handled | `PoolInterchangeTests#severalOpenedFilesAreEachImportedAndReportedInsideTheirOwnAccessInOrder` |
| X5 | Read a pool document | `.BIBLIADAPOOL` in capitals is read as plain text | handled | `PoolInterchangeTests#aFileWithThePoolExtensionInAnyCaseIsReadAsAPoolDocument` |
| X6 | Read a plain-text list | the pool is not named after the file | handled | `PoolInterchangeTests#anyOtherFileIsReadAsAPlainTextListNamedAfterTheFile` |
| X7 | Validate and add the pool | a refused or unreadable file still adds a pool or writes storage | handled | `PoolInterchangeTests#aFileThatCannotBeReadOrIsRefusedAddsNothingAndIsReported` |
| X8 | Report the outcome | the reported id is not the stored one when the id was taken | handled | `PoolInterchangeTests#anImportedPoolIsReportedUnderTheIDTheStoreGaveIt` |
| X9 | Take text from the clipboard | oversized pasted text is imported | handled | `PoolInterchangeTests#pastedTextPastTheSizeLimitIsRefusedAndAddsNothing` |
| X10 | Export a pool | a failed write is swallowed | handled | `PoolInterchangeTests#aFailedWriteIsReportedAsAFailedExport`; plain text's applied exclusions: `#aPlainTextExportImportsBackToTheSameVersesAndSaysItAppliedTheExclusions` |
| X11 | Open a pool file from outside the app | a file opened while the app is still starting is lost | handled in code, not testable here | `App/Launch/AppDelegate.swift#application(_:open:)` holds the URLs until the stores exist; manual check M3 |

## Manual checks

What unit tests cannot reach: real panels, Launch Services, drag and drop and SwiftUI drawing.

| # | Check |
|---|---|
| M1 | Import… opens the panel with `.bibliadapool`, text and `.md` files enabled; Cancel adds nothing |
| M2 | Export… suggests `<name>.bibliadapool` or `<name>.txt`; a blank-named pool suggests "Untitled Pool"; a name with `/` suggests `-` |
| M3 | With the app quit, double-click a `.bibliadapool` in Finder: the app starts, then one alert reports the import |
| M4 | Drag two pool files onto the Dock icon, and use Open With: one alert per file, in order, and a bad file does not stop the next |
| M5 | Open a pool's editor, delete the pool in the Verses tab: the window says it was deleted, every control is disabled, the omnibar text stays |
| M6 | Create a pool, add verses, choose it, then reload the widget (or wait for its timeline): the widget's first verse comes from the new pool |
| M7 | Two editor windows on one pool: switching Include/Exclude in one while deleting rows in the other changes only the rule clicked |
| M8 | "Add current verse to" from the popover and from the card in Ukrainian with Kulish shown: the rule appears in the editor |
| M9 | A blank-named pool shows "Untitled Pool" in the list, both menus and the editor title; VoiceOver reads the same |

## Decisions taken without the owner

The owner was not available. Each is the option that changes least and loses nothing:

- Names are stored as typed, blank and duplicate ones included; only how a blank one is shown and exported changed (L5, L6, X2).
- A duplicate rule is kept, from the editor and from the menus (E7, C5).
- Reordering rules and undo are not added (E11, E12).
- Exporting an empty pool is not blocked (X3).
- The widget reads the pools again before each draw, like the settings it already reloads (T2).
