# Balance — App Store readiness checklist

Planning only. No code for this list has been changed.
This list is specific to Balance: an iOS app that reads Screen Time through
Family Controls, Device Activity, a report extension and Home Screen widgets.

---

## 1. Apple approval (do this first — it has the longest wait)

- [ ] **Request the Family Controls distribution entitlement.**
  The app uses `com.apple.developer.family-controls`. Apple grants this per team,
  and grants it for development only by default. Send the request form and wait for
  approval before you plan a release date. App Review rejects the app without it.
- [ ] **State the Screen Time reason clearly in the request.** Balance shows a
  Work-to-Relax ratio. It does not block apps, does not set limits and does not
  watch another person. Say this in the form.
- [ ] **Keep the reviewer demo path.** App Review must be able to use the app
  without their own Screen Time data. The app already has sample / manual mode;
  document the launch flag or setting for the reviewer.

## 2. Identifiers and build settings

- [ ] **Change the bundle ID.** It is `com.projectstreak.balance.dev`. A `.dev`
  suffix is allowed, but it looks like a test build and you must rename the App
  Group with it. Use `com.projectstreak.balance`.
- [ ] **Match every target to the new ID:** app, `BalanceActivityReport`,
  `BalanceWidgets`, `BalanceDeviceMonitor`.
- [ ] **Keep the App Group.** All targets use `group.com.projectstreak.balance.dev`.
  Rename it to match the new ID (for example `group.com.projectstreak.balance`)
  and change it in all four entitlements files and in `WidgetBridgeStore`.
- [ ] **Set the version.** Marketing version 1.0.0, build number 1, and raise the
  build number on every upload.
- [ ] **Decide the deployment target.** It is iOS 26.5. That is the current
  system, so only people on the newest iOS can install. Lower it if you want a
  wider audience.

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

- [ ] **Check the name and the trademark first.** "Balance" is a very common app
  name. Search the App Store and the USPTO/UK IPO records before you write the
  listing, and reserve the name in App Store Connect early. A taken name means
  the whole listing is blocked at submission.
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
- [x] **App icon**: 1024×1024, no transparency, no rounded corners baked in.

## 6. Build and upload

- [ ] **Archive** with the Release configuration for "Any iOS Device".
- [ ] **Export compliance**: the app uses only Apple's standard encryption (HTTPS
  is not used at all). Answer "No" to the export question, or add the exemption.
- [ ] **Upload to App Store Connect**, wait for processing, then use TestFlight.
- [ ] **Test on a real device from TestFlight**, not only Xcode. Check the Screen
  Time prompt, the report extension, and the widgets.

## 7. App Review notes (write these in the notes box)

- [ ] **Say how to use the app without Screen Time data.** For example: "The app
  works in sample mode. Tap Continue on the first screen to see example data.
  No Screen Time permission is needed to review the app." App Review rejects a
  Screen Time app it cannot open.
- [ ] **Say what the app does and does not do.** Balance reads totals and shows a
  ratio. It does not block apps, set limits, or report on another person.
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
- What is not done: no app blocking, no downtime schedules, no limits, no reports
  on another person. Balance is a personal dashboard, not parental control.
- Deletion: Settings > Reset Local Data clears the store, the widget snapshot and
  the App Group files. Removing the app removes the rest.
- Entitlement justification for the request form: `com.apple.developer.family-controls`
  is needed to show the person their own Screen Time totals in a Work-to-Relax
  ratio. The report extension needs the same entitlement to read the selected
  apps. No other use.
- Reviewer note to paste: "Balance works without Screen Time access. On first launch
  choose the sample data to review every screen. The app reads Screen Time only to
  show the person their own work/relax ratio; nothing leaves the device."
