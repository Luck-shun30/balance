# Balance — App Store launch and retention checklist

Planning document, plus the two submission blockers that are now fixed in code.
On 14 December 2026 the privacy manifest was added to all four targets, and two
Info.plist keys were added to the app target.
Scope: Balance, an iOS app that reads Screen Time through Family Controls,
Device Activity, a report extension and Home Screen widgets.
Researched 14 December 2026. Every rule below has a source link. Apple changes
these rules often, so re-check each item on the day you submit.

How to read the tags:
- **MUST** — Apple blocks the build or rejects the app without it.
- **SHOULD** — not a hard rule, but a known cause of rejection or of bad reviews.
- **RETENTION** — earns you returning users.

---

## Part 0 — The four items that set your launch date

Do these first. Three of them have a wait you cannot shorten.

| # | Item | Why it decides the date |
|---|------|-------------------------|
| 1 | Family Controls distribution entitlement | Apple reviews each request by hand. Forum reports run from 1 day to 6+ weeks, and one 2026 report shows no answer after months. Budget 4 weeks minimum. |
| 2 | Bundle ID and App Group rename | Must happen before the first upload, or you ship a `.dev` identity that you cannot cleanly change later. |
| 3 | Deployment target | It is iOS 26.5. Only phones already on 26.5 can install. That caps your market on day one. |
| 4 | Reviewer demo path inside the app | Reviewers cannot pass launch arguments. If they cannot see the app work, they reject it. |

---

## Part 1 — MUST do to get approved

### 1.1 Family Controls entitlement (start today)

- [ ] **MUST — Request distribution permission.** `com.apple.developer.family-controls` is a *managed capability*. A development profile works in Xcode. TestFlight and the App Store need permission from Apple. The Account Holder must request it, either with the form or in Certificates, Identifiers & Profiles → Capability Requests.
  Source: https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement
  Form: https://developer.apple.com/contact/request/family-controls-distribution
- [ ] **MUST — Request it for every extension, not just the app.** A `DeviceActivityReport` extension and a `DeviceActivityMonitor` extension each need the entitlement. You have both (`BalanceActivityReport`, `BalanceDeviceMonitor`). Name all targets in the request.
- [ ] **MUST — Write the reason in Apple's language.** Say: Balance shows a person their own Screen Time totals as a work-to-relax ratio. It does not block apps, does not set limits, and does not monitor another person. Read-only use is the easiest case to approve.
- [ ] **MUST — After approval, enable the capability on each App ID and regenerate every provisioning profile.** A stale profile fails the upload.
- [ ] **SHOULD — Expect the automated check.** Reviewers run a scan that flags "uses Screen Time APIs without the Family Controls entitlement" under Guideline 2.5.1. This fires on some builds that do have the entitlement. If it fires, reply in the resolution centre with the capability status screenshot; do not resubmit blindly.
  Source: https://developer.apple.com/app-store/review/guidelines/

### 1.2 Identifiers and build settings

- [ ] **MUST — Change the bundle ID** from `com.projectstreak.balance.dev` to `com.projectstreak.balance`. Do it now, before the first upload. After release the bundle ID is permanent.
- [ ] **MUST — Match all four targets** to the new ID: app, `BalanceActivityReport`, `BalanceWidgets`, `BalanceDeviceMonitor`.
- [ ] **MUST — Rename the App Group** from `group.com.projectstreak.balance.dev` to `group.com.projectstreak.balance`. Change it in all five `.entitlements` files and in `WidgetBridgeStore.appGroupIdentifier`. One missed string means empty widgets.
- [ ] **MUST — Set versions.** Marketing version 1.0.0, build 1. Raise the build number on every upload. Duplicate numbers are rejected at upload.
- [ ] **MUST — Build with Xcode 26 or later and the iOS 26 SDK.** Apple requires this for all uploads since 28 April 2026.
  Source: https://developer.apple.com/support/upcoming-requirements
- [ ] **MUST — Launch screen.** App Store Connect checks for `UILaunchScreen` in any build made with the iOS 27 SDK. You use `INFOPLIST_KEY_UILaunchScreen_Generation = YES`, which satisfies this. Re-check if you switch to an explicit plist.
  Source: https://developer.apple.com/documentation/technotes/tn3208-preparing-your-apps-launch-screen-to-meet-app-store-requirements
- [ ] **SHOULD — Lower the deployment target.** See Part 2.1. This is the single biggest lever on how many people can install.

### 1.3 Required Info.plist keys

Your app target uses `GENERATE_INFOPLIST_FILE = YES`, so keys are set as
`INFOPLIST_KEY_…` build settings. Two were added on 14 December 2026, in both the
Debug and Release configurations.

- [x] **DONE — `CFBundleDisplayName = Balance`.** Added as `INFOPLIST_KEY_CFBundleDisplayName`.
- [x] **DONE — `ITSAppUsesNonExemptEncryption = false`.** Added as `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO`. The app makes no network calls and uses no custom cryptography. This answer skips the export-compliance question on every upload.
  Source: https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations
- [ ] **SKIP — `NSFamilyControlsUsageDescription`.** The earlier version of this list called it a MUST. That was wrong. The key is not in Apple's Information Property List reference, and the Family Controls alert uses fixed system text with no purpose string. An unknown key changes nothing and blocks nothing.
  Source: https://developer.apple.com/documentation/familycontrols/authorizationcenter
- [ ] **SHOULD — Rename the extension display names.** They read "BalanceWidgets", "Balance Activity Report", "Balance Device Monitor". Use "Balance Widgets" and so on. Users see these in some system screens.
- [ ] **SKIP — `NSSupportsLiveActivities`.** There is no ActivityKit code. Leave the key out.

### 1.4 Privacy manifest

- [x] **DONE — `PrivacyInfo.xcprivacy` in all four targets.** Added on 14 December 2026 to `Balance/`, `BalanceWidgets/`, `BalanceActivityReport/` and `BalanceDeviceMonitor/`. Each target folder is a synchronized group, so the file ships as a resource in each bundle without a project edit.
  Source: https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest
- [x] **DONE — Declare "no tracking" and no collected data.** `NSPrivacyTracking = false`, an empty `NSPrivacyCollectedDataTypes`, and an empty `NSPrivacyTrackingDomains`.
- [x] **DONE — One accessed-API entry: `UserDefaults`, reason `CA92.1`.** This is the only required-reason API in the code. The code reads no file dates, so there is no File Timestamp entry. Do not add one you cannot justify: a wrong reason is as bad as a missing one.
- [ ] **MUST — Check each bundle after a build.** Open the built `.app` and each `.appex` and confirm `PrivacyInfo.xcprivacy` is inside. A target that misses it fails upload.
- [ ] **MUST — Keep the manifest true.** If you add an analytics SDK, a crash reporter or a network call, this file and the App Privacy answers both change.

### 1.5 App Privacy answers in App Store Connect

- [ ] **MUST — Answer "No, we do not collect data from this app".** Apple defines "collect" as sending data off the device so you or a partner can read it later. On-device processing is not collection.
  Source: https://developer.apple.com/app-store/app-privacy-details
- [ ] **MUST — Keep this true in the code.** Screen Time data must stay on device. If you add a crash reporter or an analytics SDK later, this answer and the manifest both change.
- [ ] **SHOULD — Confirm the app makes no network request.** One `URLSession` call to a logging endpoint breaks the "Data Not Collected" answer and needs a new disclosure.

### 1.6 Legal pages (minimum set)

- [ ] **MUST — Privacy policy at a public URL.** Required for every app, including one that collects nothing. Enter it in App Store Connect → App Privacy.
  Source: https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy
- [ ] **MUST — The same policy linked inside the app,** "in an easily accessible manner". Settings is the natural place. You have no such row today.
  Source: https://developer.apple.com/app-store/review/guidelines/ (5.1.1(i))
- [ ] **MUST — Support URL.** A page with a real, monitored contact method. Email is enough. A FAQ with no contact route does not meet the rule.
  Source: https://developer.apple.com/app-store/review/guidelines/ (1.5)
- [ ] **MUST — Policy content, at minimum:**
  - what is read: per-app Screen Time minutes and pickups, by hour and day, for the apps the person selects;
  - where it goes: nowhere; no account, no server, no analytics, no advertising, no third-party SDK; stored in the app container and one App Group used by the app, its widgets and its report extension on the same device;
  - what is not done: no blocking, no limits, no reports on another person;
  - retention and deletion: Settings → Reset Local Data clears the store, the widget snapshot and the App Group files; deleting the app removes the rest;
  - your identity and a contact email;
  - how to withdraw Screen Time access (iOS Settings → Screen Time);
  - the date of the last change.
- [ ] **SHOULD — A postal address is not required** by Apple or by GDPR Article 13, which asks for "contact details". A working email is enough. Add an address if a local consumer law applies to you.
  Source: https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng
- [ ] **SHOULD — No custom EULA needed.** Apple's standard Licensed Application EULA applies automatically. You only need your own terms if you want different terms.
  Source: https://developer.apple.com/help/app-store-connect/manage-app-information/provide-a-custom-license-agreement
- [ ] **SHOULD — One static page is acceptable** for both URLs, with clear sections. Apple requires working public pages, not a named host. GitHub Pages or any static host is fine.
- [ ] **SHOULD — Add a Terms section or page** even though Apple does not require it. It costs one page and answers user questions.

### 1.7 Age rating

- [ ] **MUST — Complete the full questionnaire.** Apple added the 13+, 16+ and 18+ tiers in July 2025, and new required topics since: social media (from September 2026), Shared Location and Dating and Relationships (from 16–19 November 2026; required for all apps by 12 January 2027).
  Source: https://developer.apple.com/news?id=ks775ehf · https://developer.apple.com/news?id=yxkh08us
- [ ] **MUST — Answer "no" to medical or wellness claims** unless you make them. Expect 4+ or 13+. Do not describe the app as therapy or as a mental-health treatment.
- [ ] **SKIP — Age assurance.** The Declared Age Range API applies in specific regions where law requires it. A general productivity app with no social features does not need it now. Re-check before you market in Texas, Utah, Louisiana, Australia, Brazil or Singapore.

### 1.8 Compliance declarations

- [ ] **MUST — Declare EU trader status.** This is required on submission even if you do not ship in the EU. Apps without a declaration were removed from the EU store from 17 February 2025. A hobby app can be declared non-trader, but EU users then see a notice that consumer-protection rights do not apply. Choose deliberately.
  Source: https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements
- [ ] **SKIP — ATT prompt.** No tracking, no prompt.
- [ ] **SKIP — UK Online Safety Act work.** Ofcom states app stores are not regulated services under the Act, and a utility with no user-to-user content is out of scope.
  Source: https://www.ofcom.org.uk/online-safety/illegal-and-harmful-content/illegal-content-duties-under-the-online-safety-act

### 1.9 Store listing assets

- [ ] **MUST — Check the name first.** "Balance" is heavily used on the App Store. Search the store, the USPTO and the UK IPO, then reserve the name in App Store Connect. A taken name blocks the whole submission. Have a fallback ready (for example "Balance Ratio" or a distinct word).
- [ ] **MUST — Screenshots at the required sizes:** iPhone with Dynamic Island (6.9-inch) at minimum, and iPad 13-inch because `TARGETED_DEVICE_FAMILY = 1,2`. PNG or JPEG, no alpha channel, at least one image, up to 10.
  Source: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
- [ ] **MUST — Screenshot hygiene.** Take them in sample mode, or reset local data first. Never show your own apps, device name or real Screen Time. A reviewer treats that as a privacy leak.
- [ ] **MUST — App icon 1024×1024.** No transparency, no rounded corners baked in. Apple applies the mask.
- [ ] **MUST — Write the description, subtitle (30 characters), keywords (100 characters, comma-separated, no spaces) and category.** Primary: Productivity. Do not claim medical or mental-health benefits.
- [ ] **SHOULD — Make screenshots 1 to 3 the story.** Those three appear in search results. Use: (1) the ratio for a real-looking day, (2) the widget on a Home Screen, (3) the weekly view. No accolades, no "download now" text.
  Source: https://developer.apple.com/app-store/asset-best-practices

### 1.10 Reviewer notes and the demo path

- [ ] **MUST — Let a reviewer use the app with no Screen Time data, from inside the UI.** Today the only bypasses are launch arguments (`--skip-onboarding`, `--sample-mode`). Reviewers will not pass them. Add a visible "Explore with sample data" button on the first screen.
- [ ] **MUST — Paste this in the review notes:** "Balance works without Screen Time access. On first launch, choose the sample data to review every screen. The app reads Screen Time only to show the person their own work-to-relax ratio. Nothing leaves the device. It does not block apps, set limits, or monitor another person."
- [ ] **SHOULD — Say that the ratio needs a full day of data.** Explain the partial-day label so the reviewer does not read "—" as a broken screen.

### 1.11 Known rejection risks in this exact build

These are specific to the current code. Read them before the first submission.

- [ ] **MUST FIX — The fake system alert.** `OnboardingFlowView` shows a custom alert titled "“Balance” Would Like to Access Screen Time" with Allow / Don't Allow, before the real `FamilyControls` prompt. That copies Apple's permission dialog. Reviewers treat a simulated system prompt as deceptive design, and it also confuses users about which request is real.
  Fix: replace the alert with an in-app explainer screen and a normal button ("Allow Screen Time access") that calls `requestAuthorization` directly.
- [ ] **DECISION — Red for "relax" is on purpose.** You chose red as the relax colour, so this list does not ask you to change it. It appears in onboarding step 2 for a relax-heavy ratio, in the step 5 relax picker, and in the App Classes relax pill (`alertRed`). Keep the meanings apart: if red also means "error" and "over goal", the user cannot tell which one they see. The evidence in Part 3.5 stays on record as a risk to watch, not a defect to fix.
- [ ] **SHOULD FIX — "Productive" framing.** "Be more productive" and "work dominant" imply a moral judgement of leisure. That conflicts with the promise to avoid shaming, and it is the reason many users quit trackers.
- [ ] **SHOULD FIX — Seven onboarding steps.** Utilities complete onboarding about 90% of the time, but seven steps with a hold gesture and two full pickers is long. Cut to three steps to the first real screen (see Part 3.3).
- [ ] **SHOULD — Expect scrutiny under Guideline 4.2.** "Not particularly useful" and "no lasting value" are the rejection grounds for thin utilities. Your answer is depth: classification, goals, manual adjustments, trends, widgets, export. Say so in the notes.
  Source: https://developer.apple.com/app-store/review/guidelines/
- [ ] **MUST KNOW — Guideline 4.10 and money.** Apple's rules say you may not monetize built-in OS capabilities or Apple services and technologies, "such as … Screen Time APIs". A paywall whose value *is* Screen Time data is a policy risk. Keep the app free, or charge for something you build yourself (analysis, reports, export), and get advice before you add a subscription.
  Source: https://developer.apple.com/app-store/review/guidelines/

### 1.12 Device walkthrough defects

These came from the walkthrough on a real iPhone, not the simulator. The earlier
rewrite dropped the list. It is back, rebuilt from the code on 14 December 2026.

- [ ] **SHOULD FIX — The App Classes list can only show 7 days on a device.** In live mode the screen is drawn by `BalanceActivityReport`, and `AppClassificationSheet.liveAppClassListFilter` asks for `-6` days to now. Each row still prints "• 30d: 14h 48m" from `recentMinutes`. A 30-day figure cannot come from a 7-day filter. Widen the filter, or print the window you really read. A wrong label on a number is the fastest way to lose trust.
- [ ] **SHOULD FIX — Re-check every Settings row on the device.** Walk the list top to bottom on a real phone, first with Screen Time allowed and then denied: Screen Time Access, Replay Interactive Onboarding, App Classes, Daily Targets, Manual Adjustments, Widgets Preview, Appearance, Tactile Haptics, Reset Local Data. Two rows are known to fail. Tactile Haptics is `@State` only, so it does nothing and resets on relaunch. Replay Interactive Onboarding restarts the 7-step flow with no confirmation.
- [ ] **SHOULD FIX — Widget totals differ from the app.** On the Home Screen the widget showed a different total from the Overview screen for the same day. Use one source of numbers. A reviewer who sees two totals will not trust the app.
- [ ] **SHOULD FIX — Bundle IDs shown as app names.** `DailyBalanceReportScene.tokenLabel` uses `Label(token)`, which falls back to the bundle ID for apps with no localised name. Give those rows a readable name, or hide them.
- [ ] **SHOULD FIX — The App Classes count is wrong.** "Work Apps (0)" sat above three rows marked Work on the device, because the count uses system tokens only. Show the number of classified items.
- [ ] **SHOULD — Repeat the walkthrough after each fix.** The simulator cannot show the report extension, the widget refresh or a revoked permission. The device is the only proof.

---

## Part 2 — Recommended before launch

### 2.1 Reach: lower the deployment target

- [ ] **SHOULD — Move from iOS 26.5 to the oldest version your code supports.** The extensions already target 17.0. Test on 18.0 and 26.x. Liquid Glass and any new SwiftUI API must degrade. A 26.5 floor means most of the installed base cannot press Get. This directly limits installs and retention numbers.
- [ ] **SHOULD — Decide the iPad question.** `TARGETED_DEVICE_FAMILY = 1,2` adds a required iPad screenshot and an untested layout. If iPad is not tuned, ship iPhone-only for v1 and add iPad in a later version.

### 2.2 Real-device proof

- [ ] **SHOULD — Test a release build through TestFlight on a real device.** Check: the Screen Time prompt, the report extension, widget refresh, permission revocation, a time-zone change, and a daylight-saving day. The simulator does not exercise these.
- [ ] **SHOULD — Check the empty and stale states** with Screen Time denied, with zero usage, and with a report delivered hours late. These are the screens a reviewer reaches first.

### 2.3 Measurement you can trust

- [ ] **SHOULD — Turn on App Store Connect App Analytics.** It gives impressions, conversion, retention (D1/D7/D28), and source breakdowns without any SDK in the binary. This keeps "Data Not Collected" true.
  Source: https://developer.apple.com/help/app-store-connect-analytics/engagement/app-retention
- [ ] **SHOULD — Write down three numbers before launch:** install → first meaningful screen, install → widget added within 7 days, and D7. Everything in Part 3 is judged against those.
- [ ] **SKIP — Any third-party analytics SDK** for now. It costs you the clean privacy position, which is your main differentiator.

---

## Part 3 — Retention plan, in priority order

Benchmarks first, so you aim at the right number. Utility apps average D1 28.2%, D7 16.8%, D30 9.2% (OneSignal 2024). A stricter aggregate puts Utility and Productivity at D1 15.9%, D7 6.3%, D30 2.5%. A glanceable dashboard will look worse than it is by "app opened" measures. Track widget presence too.
Sources: https://onesignal.com/mobile-app-benchmarks-2024 · https://spreadcast.app/resources/app-retention-benchmarks

### 3.1 The widget is your retention product, not a bonus

- [ ] **RETENTION — Treat "widget on Home Screen" as the first-week goal.** Apple requires the app to be launched once before the widget appears in the gallery, so first run is the gate. Widget content must change during the day and must deep-link into the right view.
  Source: https://developer.apple.com/design/human-interface-guidelines/widgets
- [ ] **RETENTION — Show the add-widget step in onboarding, with a real widget image and the three taps** (long-press Home Screen → Edit → Add Widget). There is no API to add a widget, so this is the only lever.
- [ ] **RETENTION — Add timeline relevance scores** so the widget can enter Smart Stacks and Widget Suggestions. Apple documents this as a visibility lever.
  Source: https://developer.apple.com/documentation/widgetkit/widget-suggestions-in-smart-stacks
- [ ] **RETENTION — Write the gallery description as an action:** "See how much of today was work and how much was relax."
- [ ] **Measure it.** Cohort users by "widget added in 7 days" and compare D7 and D30. Evidence is self-selected, not causal: Duolingo reports much better retention for widget users; an Android case reports +25% for a mindfulness app. Treat the number as a signal, not proof.
  Sources: https://blog.duolingo.com/widget-feature · https://developer.android.com/blog/posts/gratitude-saw-25-higher-retention-for-widget-users

### 3.2 One reminder, asked for properly

- [ ] **RETENTION — Ship exactly one notification: a weekly recap.** No daily nags. "Your week: 6h work, 4h relax" with one tap to the trends screen.
- [ ] **RETENTION — Ask for permission from a Settings row the user taps,** not on first launch. Apple recommends in-context requests. In a 473-person study, an in-context request raised grant odds 1.48×, and adding a stated reason raised them 2.73× (74% → 92%). The sample was mock apps, so read it as direction.
  Sources: https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications · https://www.usenix.org/system/files/sec21-elbitar.pdf
- [ ] **RETENTION — Plan for half.** Utilities reach about 51.6% opt-in. Provisional authorization is a hedge, but results go both ways, so test it rather than assume.
- [ ] **Know the limit.** A micro-randomised trial found notifications raise the chance of opening the app in the next hour 3.5×, but do not change time to disengagement. Reminders pull a session forward; they do not fix churn.
  Source: https://mhealth.jmir.org/2023/1/e38342

### 3.3 Onboarding: three steps to a real number

- [ ] **RETENTION — Cut the path to value.** Welcome (with "use sample data" and "connect Screen Time") → Screen Time explanation and request → the ratio. Move app selection and goals to after the first real screen, as optional cards.
  Source: https://developer.apple.com/design/human-interface-guidelines/onboarding
- [ ] **RETENTION — Add one personal choice on the last screen.** In a large field experiment, asking users to pick a usage type on the final onboarding screen raised activity and visit frequency for months.
  Source: https://dl.acm.org/doi/full/10.1145/3746058.3758409
- [ ] **RETENTION — Make the empty state honest and useful.** "Your ratio appears after 6pm, once iOS has a full day" beats a row of zeros. Use `ContentUnavailableView`.
  Source: https://developer.apple.com/design/human-interface-guidelines/loading
- [ ] **Keep the privacy promise visible.** Say on the first screen: no account, data stays on this phone. That is the reason a cautious user installs this app instead of a blocker.

### 3.4 A weekly review ritual

- [ ] **RETENTION — One ritual, same day, framed as reflection.** "Your week: 62% work, 38% relax. What would you shift?" Not a score.
- [ ] **RETENTION — Ask for an implementation intention in week one.** "If it is Sunday morning, then I will open Balance." A meta-analysis of 642 tests found if-then plans work across outcomes (d = .27–.66), and effects are larger when the plan is rehearsed.
  Source: https://www.tandfonline.com/doi/abs/10.1080/10463283.2024.2334563
- [ ] **RETENTION — Attach the ritual to an event, not only a clock.** A habit study found reminders increase repetition but hinder habit formation, while event-based cues increased automaticity.
  Source: https://dl.acm.org/doi/10.1145/2702123.2702230
- [ ] **RETENTION — Keep feedback frequent and short.** Interventions with feedback beat those without (d = 0.29), and regular self-monitoring users stayed about 80% at 40 weeks versus about 60% for others.
  Sources: https://ijbnpa.biomedcentral.com/articles/10.1186/s12966-023-01555-6 · https://journals.plos.org/plosone/article?id=10.1371%2Fjournal.pone.0201166

### 3.5 Do not shame the user

This is the largest retention risk in a Screen Time app.

- [ ] **RETENTION — Test red for leisure, since you chose it.** You chose red for relax on purpose, so the app keeps it. The evidence is a caution: a relapse-management study found red graphs produced guilt and app hiding, and colour-coded "bad" categories led users to stop logging. Test it. Show five users the relax screen and ask what the red means. Or compare red against neutral grey on a small cohort.
  Source: https://pmc.ncbi.nlm.nih.gov/articles/PMC13777258
- [ ] **RETENTION — If you add streaks, let people repair them.** Intact streaks raise engagement; broken streaks reduce it, and the effect is weaker when a streak can be repaired. Frame any streak as daily, short-term and private.
  Source: https://academic.oup.com/jcr/article/49/6/1095/6623414
- [ ] **RETENTION — Write "welcome back", not "you missed 3 days".** Users in a JMIR study said they resisted features that induced guilt and kept using an app only while reminders did not make them feel bad.
  Source: https://mhealth.jmir.org/2026/1/e95414
- [ ] **RETENTION — Keep the copy factual.** "Work time is up 18 minutes from your 30-day average" is fine. "You failed your goal" is not.

### 3.6 Cheap, differentiated Apple surfaces

- [ ] **RETENTION — A Control Center control** (iOS 18+): "Open today's ratio". Apple positions controls for actions that help without launching the app.
  Source: https://developer.apple.com/design/human-interface-guidelines/controls
- [ ] **RETENTION — A Focus filter** so your notifications respect a Work Focus. Directly relevant here, and it removes an annoyance-based uninstall reason.
  Source: https://developer.apple.com/documentation/appintents/defining-your-app-s-focus-filter
- [ ] **RETENTION — TipKit for one feature only,** for example widget configuration. Apple says use tips sparingly.
- [ ] **SKIP — Live Activities.** Apple limits them to tasks with a defined end, up to 8 hours. A permanent dashboard does not fit.

---

## Part 4 — After launch: the growth loop

- [ ] **Ratings prompt.** Up to 3 per 365 days. Ask after the first weekly review is viewed, never at launch. A prompt triggered by a button tap is not allowed.
  Source: https://developer.apple.com/documentation/storekit/requesting-app-store-reviews
- [ ] **Respond to every review in the first month.** On a small app, this is visible and cheap.
- [ ] **Product page optimization.** Test icons and screenshots, up to 3 treatments. Results appear at 90% confidence after at least 5 first-time downloads.
  Source: https://developer.apple.com/app-store/product-page-optimization
- [ ] **Custom product pages.** Up to 70, each with its own URL and screenshots. Useful for a "digital wellbeing" angle versus a "focus" angle, and you can compare D7 by page.
- [ ] **One In-App Event, framed as a challenge** ("7-day balance challenge"), not a recurring recap. Apple lists repetitive daily tasks as a poor fit.
  Source: https://developer.apple.com/app-store/in-app-events
- [ ] **Nominate for featuring.** Free, in App Store Connect. Give 2 to 3 months of notice.
  Source: https://developer.apple.com/app-store/getting-featured
- [ ] **Watch the retention trap in conversion.** A promise that converts well can retain badly. Check D7 and D30 by acquisition source, not only conversion rate.

---

## Part 5 — Suggested order and timing

| When | Work |
|------|------|
| Week 0 | Request the Family Controls entitlement for all targets. Rename bundle IDs and App Group. Decide trader status. |
| Week 0–1 | Privacy policy and support pages live. Confirm the privacy manifest ships in all four targets. Remove the fake system alert. |
| Week 1–2 | Sample-data entry in the UI. Screenshots in sample mode. Listing text, icon, age rating. Lower the deployment target and test. |
| Week 2–3 | TestFlight on a real device. Work the walkthrough list in 1.12: widget totals, bundle-ID names, the 7-day App Classes label, and the Settings rows. Write review notes. |
| Week 3–4+ | Submit once the entitlement is assigned. Do not submit before it: that is an automatic 2.5.1. |
| First 7 days live | Watch crash-free sessions, D1, and widget adoption. Answer reviews. |
| Month 2 | Weekly recap notification, weekly review ritual, Control Center control. Then PPO and one In-App Event. |

---

## Part 6 — What I could not verify

- Apple publishes no turnaround time for Family Controls requests. The 1-day to 6-week range comes from forum reports.
- No Apple document requires a Screen Time app to work without permission. The need comes from Guideline 2.1 (reviewers must be able to use the app), and from reviewer behaviour that developers report.
- No Apple data proves widgets improve iOS retention. The published numbers are vendor case studies with self-selection.
- Apple's method behind the "2.5 percentage point" custom-product-page figure is not published.
- Whether you count as an EU trader is a legal question about your intent to commercialise, not a technical one.

---

## Part 7 — Open questions for you

1. **Free or paid?** Guideline 4.10 makes a subscription whose value is Screen Time data a policy risk. This changes the whole plan.
2. **Do you want the widget or the app to be the main habit?** I recommend the widget, which changes onboarding and the screenshots.
3. **Will you ship iPad in v1?** Saying no removes one required screenshot and one test surface.
4. **Do you have a domain for the policy and support pages?** If not, a static host is fine.
5. **Which iOS version can you drop to?** This needs one test run and decides your reachable market.
