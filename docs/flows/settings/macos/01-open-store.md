---

covers:

- Shared/AppGroup.swift
- Shared/SettingsStore.swift
- Shared/AppSettings.swift
- App/Bibliada.entitlements
- Widget/BibliadaWidget.entitlements
- project.yml

---

# Open the store

## The store picks its domain

- Comes after: the first read of `SettingsStore.shared` in a process (app: `AppState` init or the menu bar; widget: first snapshot or timeline)
- Does: builds the suite name from the `com.apple.developer.team-identifier` entitlement (`<team>.group.com.bibliada.shared`, or the bare group name when there is none); writes, reads back and removes a probe key there; uses that domain if the round trip works, else `UserDefaults.standard`
- Runs as: app process and widget extension process, each sandboxed, as the logged-in user, each with its own store instance
- Reads / writes: shared domain: probe key written and removed
- State move: `isShared` set once for the life of the process; the app's General tab shows a warning when it is false

## Stored settings are decoded

- Comes after: The store picks its domain
- Does: reads the settings blob (JSON `StoredSettings`) and decodes it; fills fields added later (`font`, `language`, `activePoolID`, `positionLocked`) and migrates legacy `frequency` and `enabledTranslationIDs`
- Runs as: same process as the previous step
- Reads / writes: reads the settings key of the chosen domain
- State move: in-memory settings become the decoded value; a missing blob, a missing required key or a type error all give `AppSettings.default`, with nothing logged; values are not range-checked on read
