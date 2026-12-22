# Failures: widget, macOS

The graph in `../../graph-v2/` has no nodes for this flow's steps (only `step:start.widget_reload`,
where the app asks for a reload), so its failure modes live here, at the graph's claimed level, in
the graph's naming style. Node ids name the steps of this flow as `step:widget.<step>`. Statuses are
the graph's: `open` (the owner decides), `handled` (a test pins the promise that rules it out),
`accepted`, `later`. `handled_by` is `path#function`, separated by `;`.

None of these rows has an owner ruling. Rows marked `default` carry a decision taken without the
owner, conservatively, and are listed again at the end.

## Rows

| id | node | mechanism | local effect | end effect | signal | status | handled_by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `fl:widget.reload_loop:step:widget.timeline_returned` | `step:widget.timeline_returned` | At the daily cadence a timeline has one entry, and the policy was `.after(last entry date)`, which is now. | WidgetKit is asked for a new timeline at once, every time; each reload keeps the cached verse and asks again. | The widget burns its reload budget all day and shows the same verse; other widgets of the app may get fewer reloads. | None on screen; only the extension's CPU and the system's widget log. | handled | `Tests/Widget/WidgetTimelineTests.swift#aOneEntryTimelineIsNotAskedForAgainAtOnce`; `Tests/Widget/WidgetTimelineTests.swift#theNextTimelineIsAskedForAtTheRefreshAfterTheLastEntry` |
| `fl:widget.last_entry_cut:step:widget.timeline_returned` | `step:widget.timeline_returned` | With several entries the reload came at the last entry's date. | The last entry is replaced by a new timeline as soon as it shows. | At the 12-hour cadence the second verse of each timeline is barely seen. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#theNextTimelineIsAskedForAtTheRefreshAfterTheLastEntry` |
| `fl:widget.missing_translation:step:widget.first_verse` | `step:widget.first_verse` | The settings name a translation this build does not bundle (written by a newer version, or one since removed). Draws fall back to the default translation, but the keep test compared the cached verse with the settings translation. | Every timeline reload draws again although nothing is due: the bag advances and the cache is rewritten. | The widget's and the app's verse change on every reload instead of once per interval. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#aCachedVerseInTheDefaultTranslationIsKeptWhenTheSettingsTranslationIsNotBundled` |
| `fl:widget.missing_translation_app:step:start.refresh_due` | `step:start.refresh_due` | The app's own refresh compares the cached verse with the settings translation in the same way. | The app's schedule finds every launch due for an unbundled settings translation. | A launch draws a new verse though one is not due. | None. | open | |
| `fl:widget.unreadable_settings:step:widget.settings_resolved` | `step:widget.settings_resolved` | The settings blob in the shared suite cannot be read. | The widget runs on defaults for the fields it cannot read. | Widget shows the default theme or cadence until the app writes readable settings. | Only the app's kept-copy alert. | handled | `Tests/Settings/SettingsStoreNewerDataTests.swift#readingSettingsANewerVersionStoredWritesNothing` |
| `fl:widget.unreadable_cache:step:widget.first_verse` | `step:widget.first_verse` | The cached verse cannot be read, or none is stored. | It reads as no cached verse. | The timeline draws once and shows the new verse; nothing is lost (the verse cache keeps an unreadable value). | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#aMissingDueOrOtherTranslationCachedVerseIsReplacedByExactlyOneDraw`; `Tests/Verses/VerseProviderUnreadableTests.swift#aDrawKeepsAnUnreadableCachedVerse` |
| `fl:widget.draw_when_kept:step:widget.first_verse` | `step:widget.first_verse` | A reload right after the app's own draw draws again. | The bag deals a second verse. | Widget and app show different verses. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#theFirstEntryIsDatedNowAndKeepsACachedVerseThatIsNotDueWithoutDrawing` |
| `fl:widget.empty_pool:step:widget.first_verse` | `step:widget.first_verse` | The active pool resolves to no verse any enabled translation has. | The draw falls back to a curated verse. | A verse still shows. | None. | handled | `Tests/Verses/VerseProviderTests.swift#aPoolTheTranslationLacksEntirelyGivesACuratedVerseInThatTranslation` |
| `fl:widget.empty_rotation:step:widget.rotation_filled` | `step:widget.rotation_filled` | The first verse's translation has no other curated verse. | Later entries have nothing to show. | Every entry repeats the first verse; the timeline is never empty. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#withNoOtherCuratedVerseEveryEntryShowsTheFirstVerse` |
| `fl:widget.rotation_repeats:step:widget.rotation_filled` | `step:widget.rotation_filled` | Later entries could repeat a verse, or the first verse, before the others came. | The same verse comes twice in a day. | The rotation looks stuck. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#laterEntriesShowOtherCuratedVersesInTheFirstVersesTranslationEachOnceBeforeAnyRepeats`; `Tests/Widget/WidgetTimelineTests.swift#laterEntriesAreShuffled` |
| `fl:widget.rotation_ignores_pool:step:widget.rotation_filled` | `step:widget.rotation_filled` | Later entries come from the curated set, not from the active pool, and not through the shuffle bag. | A person with a custom pool sees curated verses in the widget between reloads. | The widget does not follow the chosen pool after its first entry; the app may later show a verse the widget already showed. | None. | open | |
| `fl:widget.clock_behind:step:widget.rotation_filled` | `step:widget.rotation_filled` | The clock is behind the last fetch (set back, or a fetch dated in the future). | Elapsed time is negative. | Entries still start now and ascend, the next one interval from now; the verse is kept until the clock passes the fetch, as `RefreshTiming` promises. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#withTheClockBehindTheLastFetchEntriesStillStartNowAndAscend`; `Tests/Verses/RefreshTimingTests.swift#withTheClockBehindTheNextRefreshIsOneIntervalFromNow` |
| `fl:widget.clock_ahead:step:widget.first_verse` | `step:widget.first_verse` | The clock jumps forward or the Mac wakes after a long sleep. | A refresh is due. | One draw, then entries spaced from now. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#aMissingDueOrOtherTranslationCachedVerseIsReplacedByExactlyOneDraw` |
| `fl:widget.entry_count:step:widget.rotation_filled` | `step:widget.rotation_filled` | A cadence longer than a day, or a very short one, gives zero or too many entries. | An empty or oversized timeline. | WidgetKit shows nothing, or holds more than a day. | None. | handled | `Tests/Widget/WidgetTimelineTests.swift#aTimelineHoldsADaysWorthOfEntriesFromOneToTwentyFour`; `Tests/Widget/WidgetTimelineTests.swift#aBuiltTimelineHasTheCountItsIntervalGives` |
| `fl:widget.frequency_mapping:step:widget.settings_resolved` | `step:widget.settings_resolved` | A widget's own cadence is laid over the settings as minutes and read back through `widgetFrequency`. | Rounding could give a shorter cadence than chosen. | The widget changes more or less often than its choice. | None. | handled | `Tests/Widget/VerseWidgetConfigurationTests.swift#aWidgetCadenceWrittenAsWholeMinutesReadsBackAsThatCadence`; `Tests/Widget/VerseWidgetConfigurationTests.swift#eachFrequencyChoiceButMatchTheAppIsTheCadenceOfTheSameName` |
| `fl:widget.stored_choice_renamed:step:widget.instance_configured` | `step:widget.instance_configured` | A frequency case, the sentinel id or a preset name is renamed. | WidgetKit hands back a value the widget no longer knows. | Placed widgets lose their choice. | None. | handled | `Tests/Widget/VerseWidgetConfigurationTests.swift#frequencyChoicesKeepTheRawValuesPlacedWidgetsStored`; `Tests/Widget/VerseWidgetConfigurationTests.swift#theMatchTheAppThemeKeepsTheIDPlacedWidgetsStored`; `Tests/Widget/VerseWidgetConfigurationTests.swift#everyPresetNamePlacedWidgetsMayHaveStoredStillNamesAPreset`; `Tests/Widget/VerseWidgetConfigurationTests.swift#aWidgetWithNoStoredChoiceFollowsTheAppAndShowsTheReference` |
| `fl:widget.removed_preset:step:widget.settings_resolved` | `step:widget.settings_resolved` | A widget's stored theme names a preset this version no longer has. | No preset matches. | The widget follows the app's theme. | None. | handled | `Tests/Widget/VerseWidgetConfigurationTests.swift#matchTheAppOrAPresetNoLongerShippedGivesTheAppTheme`; `Tests/Widget/VerseWidgetConfigurationTests.swift#storedThemeIDsResolveToTheirEntitiesAndUnknownOnesToNone` |
| `fl:widget.snapshot_translation:step:widget.snapshot` | `step:widget.snapshot` | The snapshot shows the cached verse in whatever translation it has; the timeline would draw one in the settings translation. | The gallery or Edit Widget preview shows another translation than the placed widget will. | Briefly misleading preview. | None. | open | |
| `fl:widget.placeholder:step:widget.placeholder` | `step:widget.placeholder` | Bundled curated list or translation missing. | `TranslationCatalog` returns its hard-coded verse. | The placeholder still shows a verse. Bundled resources are signed, so this needs a broken build. | None. | accepted | |
| `fl:widget.long_text:step:widget.card_drawn` | `step:widget.card_drawn` | The longest verse at the small family, a large font scale or a wide font. | Text shrinks to half size at most, then is cut. | Part of the verse is not shown. | Visible truncation. | open | |
| `fl:widget.voiceover:step:widget.card_drawn` | `step:widget.card_drawn` | The reference is drawn upper-cased and the card is two separate text elements. | VoiceOver may read the reference oddly and reads verse and reference as two items. | The widget is harder to follow with VoiceOver. | None. | open | |
| `fl:widget.font_missing:step:widget.card_drawn` | `step:widget.card_drawn` | The chosen font family was uninstalled. | SwiftUI falls back to the system font. | Card shows in the system font. | Visible. | accepted | |
| `fl:widget.corner_opacity:step:widget.card_drawn` | `step:widget.card_drawn` | The card applies the app's corner radius and opacity inside the system's widget shape. | Corners of the card and the widget differ; a low opacity shows the container gradient through. | The widget looks unlike the desktop card or doubly rounded. | Visible. | open | |
| `fl:widget.stale_pools:step:widget.first_verse` | `step:widget.first_verse` | The widget process kept the pools it loaded first. | Draws come from an old pool. | Widget ignores a pool the app switched to. | None. | later | Taken by the widget store re-read work on its own branch. |

## Only a real Mac can check

WidgetKit, the system's reload budget and real rendering are not unit-testable. Check these by
hand after a change to `Widget/` or `VerseCardView`, on a signed build with the App Group:

1. Add the widget at each family (small, medium, large, extra large); the card fills it and the
   verse shows. The debug log (`subsystem == "com.bibliada.widget"`) gives the sizes.
2. Joshua 24:15 in KJV at the small family with font scale at its largest: note whether text is cut.
3. Set "Change verse every" to "Once a day"; over an hour the extension does not reload again and
   again (Console, `chronod`, or the extension's CPU in Activity Monitor).
4. At "Every 12 hours", the second entry stays up until the next reload twelve hours later.
5. Edit Widget: the theme picker lists "Match the app" then every preset; a removed preset name
   shows the app's theme; turning off "Show verse reference" hides it.
6. VoiceOver on the widget: what it reads for verse and reference.
7. Gallery preview with no cached verse, and with one in another translation than the settings.
8. Change the theme, font and opacity in the app; the widget follows at its next reload.

## Decisions taken without the owner

- `default` The next timeline is asked for at the refresh after the last entry, for every cadence,
  rather than only for the one-entry daily case. Each entry then stays up one interval. Reverting
  to the last entry's date for several entries would bring back `fl:widget.last_entry_cut`.
- `default` A cached verse counts as in the right translation when it is in the translation a draw
  would use, so an unbundled settings translation no longer redraws on every reload. The app's
  same comparison (`fl:widget.missing_translation_app`) is outside this flow and left open.
- `default` The snapshot, the rotation's source, long text, VoiceOver and corner/opacity rows are
  left open with no change: each changes what the person sees and is the owner's call.
