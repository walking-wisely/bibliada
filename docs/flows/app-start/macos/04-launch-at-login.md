---

covers:

- App/LaunchAtLogin.swift
- App/SettingsView.swift
- Shared/Localization.swift

---

# Launch at login

## Login item status is read

- Comes after: the person opens the General tab of Settings (`onAppear`).
- Does: reads `SMAppService.mainApp.status`. The toggle shows on for `enabled` and for `requiresApproval`; the latter adds an orange hint pointing to System Settings → General → Login Items.
- Runs as: main thread, app process; the status comes from the OS login-items service.
- Reads / writes: OS login-item registration (read).
- State move: none.

## Login item is registered or removed

- Comes after: Login item status is read; the person flips the toggle.
- Does: calls `register()` or `unregister()` on the main-app service, shows any thrown error in red, then re-reads the status. Off by default: nothing registers without this toggle.
- Runs as: main thread; the OS service does the registration.
- Reads / writes: OS login-item registration (write).
- State move: login item: not registered ↔ enabled or requires approval.

## App starts at login

- Comes after: Login item is registered or removed (on), then a later login.
- Does: macOS launches the app through the same path as Process starts. The first-launch flag is already set, so nothing opens; the card and menu bar item appear and the launch refresh draws a new verse.
- Runs as: the app process, started by the OS at login.
- Reads / writes: as in Boot.
- State move: as in Boot.
