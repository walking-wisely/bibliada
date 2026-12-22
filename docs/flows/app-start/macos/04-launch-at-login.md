---

covers:

- App/Settings/General/LaunchAtLogin.swift
- App/Settings/General/SystemLoginItem.swift
- App/Settings/General/GeneralSettingsTab.swift
- Shared/Localization/Localization.swift

---

# Launch at login

## Login item status is read

- Comes after: the person opens the General tab of Settings (`onAppear`), or the app becomes active while the tab exists (`NSApplication.didBecomeActiveNotification`), for example on coming back from System Settings.
- Does: reads the status through `LoginItemService` (`SystemLoginItem` wraps `SMAppService.mainApp`). The toggle shows on only for `enabled`. For `requiresApproval` it shows off, with an orange hint and an "Open Login Items…" button that calls `SMAppService.openSystemSettingsLoginItems()`. A re-read that finds another status drops an earlier failure message.
- Runs as: main thread, app process; the status comes from the OS login-items service.
- Reads / writes: OS login-item registration (read).
- State move: none.

## Login item is registered or removed

- Comes after: Login item status is read; the person flips the toggle.
- Does: calls `register()` or `unregister()` on the main-app service, shows any thrown error in red, then re-reads the status. Off by default: nothing registers without this toggle. While approval is pending the toggle shows off, so flipping it registers again rather than withdrawing the request.
- Runs as: main thread; the OS service does the registration.
- Reads / writes: OS login-item registration (write).
- State move: login item: not registered ↔ enabled or requires approval.

## App starts at login

- Comes after: Login item is registered or removed (on), then a later login.
- Does: macOS launches the app through the same path as Process starts. The first-launch flag is already set, so nothing opens; the card and menu bar item appear and the launch refresh draws a new verse.
- Runs as: the app process, started by the OS at login.
- Reads / writes: as in Boot.
- State move: as in Boot.

## Not unit-tested: check by hand

`SystemLoginItem` is the only part that talks to macOS; `Tests/Login/LaunchAtLoginTests.swift` covers
everything around it with a scripted service. Check these on a signed build in `/Applications`:

- Turning the toggle on in a fresh account: macOS either enables it or reports approval needed; the toggle and hint match System Settings → General → Login Items.
- "Open Login Items…" opens System Settings at Login Items on each supported macOS version.
- Approving or removing Bibliada in Login Items, then clicking back into Settings: the toggle follows without reopening the window.
- A refused register (for example the app run from a translocated or disk-image path) shows the red message.
- A slow or stuck login item service: the calls are synchronous on the main thread.
- After turning it on and logging out and in, the app starts with no window and draws a verse.

## Taken without the owner, for review

- The status is re-read when the app becomes active, not polled. A change made by another process while Bibliada stays active is still not shown.
- A failure message stays until the next attempt or until a re-read finds another status.
- A status value newer than this build knows counts as `notFound`, so the toggle shows off.
- `notFound` shows the toggle off with no message of its own, as before.
- The first-launch "Open Bibliada at login" button is not built: the About tab may not use the General tab's types, and `ServiceManagement` may be imported only in `App/Settings/General`, so it needs a layering decision.
- `register`, `unregister` and `status` stay synchronous on the main thread; moving them off it is left for a decision.
- The failure caption still shows macOS's own error text after the translated prefix.
