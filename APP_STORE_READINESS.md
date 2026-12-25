# Balance — App Store readiness checklist

Planning only. No code for this list has been changed.
This list is specific to Balance: an iOS app that reads Screen Time through
Family Controls, Device Activity, a report extension and Home Screen widgets.

---

## 1. Apple approval (do this first — it has the longest wait)

Checked against Apple's documentation on 2026-12-25.

- [ ] **Settle the app name and the bundle IDs (section 2) before you send anything.**
  Each request is tied to one bundle ID, and Apple says to re-request special
  entitlements after a bundle ID change
  ([Changing the bundle identifier](https://developer.apple.com/documentation/xcode/changing-the-bundle-identifier)).
- [ ] **Register the final App IDs** in Certificates, Identifiers & Profiles, with
  the Family Controls and App Groups capabilities. Use explicit IDs, not wildcards.
- [ ] **Request Family Controls (Distribution) three times: once per target that
  carries the entitlement.** Approval of the app does not cover its extensions.
  Apple's instruction is to "submit the same request for the extension"
  ([Requesting the Family Controls entitlement](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement)),
  and Apple DTS [confirms it](https://developer.apple.com/forums/thread/813073).

  | Target | Needs a request | Why |
  | --- | --- | --- |
  | `Balance` | Yes | Asks for authorization, shows the activity picker, starts monitoring |
  | `BalanceActivityReport` | Yes | Device Activity Report extension |
  | `BalanceDeviceMonitor` | Yes | Device Activity Monitor extension |
  | `BalanceWidgetsExtension` | No | App Group only; uses no Screen Time API |
  | `BalanceTests`, `BalanceUITests` | No | Not distributed |

- [ ] **Send the requests as the Account Holder.** No other role can. Use either
  the [request form](https://developer.apple.com/contact/request/family-controls-distribution)
  or Identifiers > (App ID) > Capability Requests > Request
  ([steps](https://developer.apple.com/help/account/capabilities/capability-requests/)).
- [ ] **Watch the status** in the same Capability Requests tab. Approved shows as
  "Assigned". Click the info button and check that Provisioning Support lists App
  Store distribution. Apple publishes no review time. Developers report from about
  four business days to more than a month, so do not set a release date yet.
- [ ] **State the Screen Time reason clearly in each request.** Balance shows a
  Work-to-Relax ratio. It does not block apps or set limits. Say this in the form.
- [ ] **Limit the reports to the person's own data before you claim that Balance
  shows nobody else's.** Four `DeviceActivityFilter` calls (three in
  `ScreenTimeService.swift`, one in `AppClassificationSheet.swift`) pass `users: .all`. Apple defines that as
  [all users the current iCloud user has permission to report on](https://developer.apple.com/documentation/deviceactivity/deviceactivityfilter/users-swift.struct),
  which can include children in a Family Sharing group. The initializer without
  `users` filters for the current user.
- [ ] **Do not request `com.apple.developer.family-controls.app-and-website-usage`.**
  It is a separate entitlement for direct data access. Balance does not use it.
- [ ] **Keep the reviewer demo path.** App Review must be able to use the app
  without their own Screen Time data. See section 7.

## 2. Identifiers and build settings

Current IDs in `project.pbxproj` (Debug and Release match) and the proposed final
IDs. **Proposed, not decided. Nothing in the project has been changed.**

| Target | Current | Proposed |
| --- | --- | --- |
| `Balance` | `com.projectstreak.balance.dev` | `com.projectstreak.balance` |
| `BalanceActivityReport` | `com.projectstreak.balance.dev.activityreport` | `com.projectstreak.balance.activityreport` |
| `BalanceDeviceMonitor` | `com.projectstreak.balance.dev.devicemonitor` | `com.projectstreak.balance.devicemonitor` |
| `BalanceWidgetsExtension` | `com.projectstreak.balance.dev.balancewidgets` | `com.projectstreak.balance.widgets` |
| `BalanceTests` | `balance.BalanceTests` | No change needed |
| `BalanceUITests` | `balance.BalanceUITests` | No change needed |
| App Group | `group.com.projectstreak.balance.dev` | `group.com.projectstreak.balance` |

- [ ] **Choose the final IDs.** The bundle ID cannot change after the first build is
  uploaded to App Store Connect. People do not see it in the store, so it can stay
  `balance` even if the store name changes.
- [ ] **Change every target together.** Each extension ID must start with the app's ID.
- [ ] **Rename the App Group everywhere:** all five entitlements files
  (`Balance-FamilyControls.entitlements` is not used by a target but holds it too)
  and three constants: `AppDataStore.swift`, `WidgetModels.swift` and
  `ScreenTimeMonitorBridge.swift`. Data in the old group does not move, so
  development installs start empty.
- [ ] **Set the version.** Marketing version 1.0.0, build number 1, and raise the
  build number on every upload.
- [ ] **Decide the deployment target.** It is iOS 26.5 for the app and 17.0 for the
  extensions. Only people on 26.5 or later can install. Lower the app's target if you
  want a wider audience.

## 3. Required Info.plist keys (currently missing)

- [ ] **`NSFamilyControlsUsageDescription`** — a short sentence shown when the app
  asks for Screen Time access. Example: "Balance reads your Screen Time totals to
  show your Work to Relax ratio. All data stays on this device."
- [ ] **`NSSupportsLiveActivities`**: the repo has no ActivityKit code, so leave this
  key out. Add it only if a Live Activity ships before submission.
- [ ] **Confirm `CFBundleDisplayName`** on the app target is "Balance".
- [ ] **Check the four extension Info.plists** (`-Info.plist` files already exist).

## 4. Privacy — Apple requires these now

- [ ] **Privacy manifest `PrivacyInfo.xcprivacy` in the app target (absent today).**
  The app uses required-reason APIs: `UserDefaults` (CA92.1) and file timestamps
  if you read or write dates on files. Add the manifest with those reasons.
- [ ] **Add the manifest to each extension** that touches the same APIs
  (report extension, widgets, device monitor). The widget extension ships in the
  same upload, so it needs its own copy.
- [ ] **App Privacy answers in App Store Connect.** Balance collects nothing and
  sends nothing off the device. Answer "Data Not Collected". Be exact: Screen Time
  data never leaves the device.
- [ ] **Privacy policy URL.** App Store Connect requires one even when you collect
  no data. It must be a public web page. Cover: what Screen Time data is read, that
  it stays on device, the app group use, no analytics, no accounts, how to delete
  data (Settings > Reset Local Data), and a contact address.
- [ ] **Support URL.** A page with a contact email. Required.
- [ ] **No tracking.** Do not add an ad or analytics SDK before launch, or the
  privacy answers and the manifest must change.

## 5. Store listing content

- [ ] **Choose a more distinct store name.** "Balance" is crowded, including in this
  app's own area: [Balance: Meditation & Sleep](https://apps.apple.com/us/app/id1361356590)
  (121K ratings), [Balance: Screen Time Control](https://apps.apple.com/us/app/id6747970375)
  and [Balance: Focus & Time Tracker](https://apps.apple.com/us/app/id1637311725).
  Search the USPTO/UK IPO records for the chosen name, then reserve it in App Store
  Connect. Only App Store Connect shows whether a name is free.
- [ ] **App name** (30 characters) and **subtitle** (30 characters).
- [ ] **Description**: what the ratio is, how to read it, that it is private.
- [ ] **Keywords** (100 characters).
- [ ] **Category**: Productivity (primary), Health & Fitness is a second option.
  Do not claim medical or mental-health benefits.
- [ ] **Age rating questionnaire.** Expect 4+. Screen Time data is not mature content.
- [ ] **Screenshot hygiene.** Take the screenshots in sample / manual mode, or
  reset local data first. Never show your own Screen Time apps, device names or
  times in a store image. A reviewer will treat that as a privacy leak.
- [ ] **Screenshots.** The app declares iPhone and iPad
  (`TARGETED_DEVICE_FAMILY = 1,2`), so you need both:
  - iPhone 6.9-inch (required)
  - iPhone 6.5-inch (if you keep it)
  - iPad 13-inch (required while iPad is supported)
  Show: Overview dial, the Classify / Split Time sheet, Trends, Goals, the widget.
- [ ] **App preview video** (optional).
- [ ] **App icon**: 1024×1024, no transparency, no rounded corners baked in.

## 6. Build and upload

- [ ] **Archive** with the Release configuration for "Any iOS Device".
- [ ] **Export compliance**: the app uses only Apple's standard encryption (HTTPS
  is not used at all). Answer "No" to the export question, or add the exemption.
- [ ] **Upload to App Store Connect**, wait for processing, then use TestFlight.
- [ ] **Test on a real device from TestFlight**, not only Xcode. Check the Screen
  Time prompt, the report extension, and the widgets.

## 7. App Review notes (write these in the notes box)

- [ ] **Say how to use the app without Screen Time data.** Onboarding has no sample
  option today: it always ends in live Screen Time mode. Sample data is a picker in
  the Screen Time screen that opens from Settings. Test that path on a release build,
  or add a sample choice to onboarding, and then write the exact steps here.
- [ ] **Say what the app does and does not do.** Balance reads totals and shows a
  ratio. It does not block apps or set limits. Add "or report on another person" only
  after the `users: .all` change in section 1.
- [ ] **Add the demo account or build flag** the review notes mention, so both
  agree.

## 8. What the reviewer will test (fix these before you submit)

These are open defects from the device walkthrough. They are not store blockers by
rule, but a reviewer who cannot read the numbers will reject the app.

- [ ] The widget shows different totals from the app. Make one source of numbers.
- [ ] Some app rows show a bundle ID as the name and a blank icon (`Label(token)`
  falls back to the bundle ID for apps without a localised name, such as Mac apps
  seen through Screen Time). Give those rows a name or hide them.
- [ ] Re-check the Settings rows "App Classes", "Daily Targets" and "Widgets
  Preview" on a release build on a real device.
- [ ] Re-check that a split can be set on an app with 0 minutes in the window.
- [ ] The App Classes list on a real device is drawn by the report extension and is
  limited to the last 7 days. It cannot show the multi-select bulk actions. Say so
  in the release notes if that stays.

## 9. Legal and support pages (minimum set)

- [ ] Privacy policy (required).
- [ ] Support page (required).
- [ ] Terms of use (not required without purchases, but useful).
- [ ] A contact email that a person answers.

## 10. Things Balance does not need

- No in-app purchase or subscription setup (no purchases in the app).
- No account or login system.
- No server, database or push certificate.
- No ATT prompt (no tracking).
- No App Clip.

## 11. Screen Time data-use text (use this in the policy, the listing and the review notes)

- What is read: per-app Screen Time minutes and pickups, by hour and day, for the
  apps and categories the person selects. Read on device through Apple's Family
  Controls and Device Activity frameworks.
- Where it goes: nowhere. No account, no server, no analytics, no advertising, no
  third-party SDK. Data is stored in the app container and in an App Group used by
  the app, its widgets and its report extension on the same device.
- What is not done: no app blocking, no downtime schedules, no limits. "No reports on
  another person" is true only after the `users: .all` change in section 1. Balance is a personal dashboard, not parental control.
- Deletion: Settings > Reset Local Data resets the app's own store. It does **not**
  yet clear the saved app selections, category overrides or the monitor's daily log
  in the App Group (`deleteAllLocalData` in `AppDataStore.swift`). Fix that before the
  privacy policy says that a reset deletes everything.
- Entitlement justification for the request form: `com.apple.developer.family-controls`
  is needed to show the person their own Screen Time totals in a Work-to-Relax
  ratio. The report extension needs it to draw those totals, and the monitor
  extension needs it to receive usage milestones. Each has its own request. No other
  use.
- Reviewer note: write it once the sample-data steps in section 7 are tested. Do not
  say that sample data can be chosen on first launch; it cannot today.
