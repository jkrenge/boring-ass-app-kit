# Boring Ass App Kit: guide for coding agents

This file is for a coding agent that is adding the kit to an iOS or macOS app, or working on this repo. People should start with the [README](README.md).

The kit gives an app crash reporting, usage analytics, handled-error reports, a feedback sheet and an update prompt. All of it goes to the user's own Cloudflare Worker, which is in `api/`. The Swift module is `BoringKit`.

## Adding it to an app

### 0. Get the Worker URL

You need the URL of the user's deployed Worker, such as `https://boring-api.<subdomain>.workers.dev`. If the user hasn't given you one, ask for it. Don't invent one. If they haven't deployed a Worker yet, point them to the setup guide, https://github.com/jkrenge/boring-ass-app-kit/blob/main/docs/adding-to-your-apps.md. That step needs their Cloudflare login and an Apple key, so they have to do it themselves.

The Worker accepts only apps signed by the Apple team whose DeviceCheck key it holds. If you can see the app's team (`DEVELOPMENT_TEAM`), tell the user it must match that key, because an app from another team can't register and sends nothing.

For local testing only, `http://127.0.0.1:8787` works in the Simulator, or in a Mac app, while this repo's Worker runs with `pywrangler dev` and `ALLOW_UNATTESTED=true`. The deployed Worker rejects the Simulator, because the Simulator can't make DeviceCheck tokens. Never ship the local URL.

### 1. Add the package

The package is `https://github.com/jkrenge/boring-ass-app-kit`, its product is `BoringKit`, and it needs iOS 16 or macOS 14 or later. Until 1.0, pin it with "up to next minor".

- **App built from a `Package.swift`:**
  ```swift
  .package(url: "https://github.com/jkrenge/boring-ass-app-kit", .upToNextMinor(from: "0.3.0")),
  // in the app target's dependencies:
  .product(name: "BoringKit", package: "boring-ass-app-kit"),
  ```
- **XcodeGen (`project.yml`):** add the package, list it in the app target's dependencies, then run `xcodegen generate`:
  ```yaml
  packages:
    BoringKit:
      url: https://github.com/jkrenge/boring-ass-app-kit
      minorVersion: 0.3.0
  targets:
    MyApp:
      dependencies:
        - package: BoringKit
  ```
- **Tuist:** add it there, then regenerate the project.
- **Plain `.xcodeproj`:** edit `project.pbxproj` only if you can do it cleanly. You need an `XCRemoteSwiftPackageReference` (kind `upToNextMinorVersion`, minimumVersion `0.3.0`), an `XCSwiftPackageProductDependency` for `BoringKit`, an entry in the app target's `packageProductDependencies`, and a `PBXBuildFile` in its Frameworks phase, all with unique IDs. Otherwise ask the user to add it in Xcode (File → Add Package Dependencies…) and carry on with the code meanwhile.

**A Mac app:** link BoringKit to the Mac target too. If the app is sandboxed, it needs the Outgoing Connections (Client) entitlement, `com.apple.security.network.client`. Without it, every request fails and nothing reports an error. Add it if it's missing, and tell the user.

**watchOS, tvOS or visionOS targets:** BoringKit doesn't build for them. Link it to the iOS and Mac targets only, and in a single multiplatform target, set the dependency's platform filter. In files those other targets also compile, put `import BoringKit` and every kit call inside `#if os(iOS) || os(macOS)`.

Then run `xcodebuild -resolvePackageDependencies` and build.

Don't add `aptabase-swift` or `KSCrash` to the app separately. BoringKit brings them in, aptabase-swift at exactly 0.4.0 and KSCrash at any 2.6.x, and `import BoringKit` re-exports Aptabase.

### 2. Start it at launch

Call `BoringKit.start(api:)` once, as early as possible, on the main actor. It installs the crash reporter, so anything that runs before it can crash unseen.

```swift
import BoringKit
import SwiftUI

@main
struct MyApp: App {
    init() {
        BoringKit.start(api: URL(string: "https://boring-api.<subdomain>.workers.dev")!)
    }

    var body: some Scene {
        WindowGroup {
            ContentView().updatePrompt()   // asks users on an old version to update
        }
    }
}
```

In a UIKit app, call it first thing in `application(_:didFinishLaunchingWithOptions:)`, and in an AppKit app in `applicationDidFinishLaunching(_:)`.

### 3. Track what matters

```swift
Aptabase.shared.trackEvent("export_tapped", with: ["format": "pdf", "pages": 3])
```

- Track a handful of events that answer real product questions, such as screens opened, key actions finished, or a paywall shown. Don't track every tap.
- Name events in `snake_case`, at most 200 characters. Prop values can be `String`, `Int`, `Double`, `Float` or `Bool`.
- **No personal data in names or props:** no names, emails, free text people typed, account IDs, or anything else that identifies a person. The App Store privacy label this kit recommends says the data isn't linked to the user.
- Aptabase sends events in batches, so you don't need to throttle normal use.

### 4. Report handled errors

Call this in a `catch` for an error you didn't expect, such as a failed save or a decoding error:

```swift
do { try save() } catch {
    Aptabase.shared.trackError(error)
    // ...show the user something
}
```

Skip expected errors like user cancellation or `CancellationError`. `trackError` sends the error's message, and errors from server APIs and SDKs often carry IDs or email addresses in it. Don't send those raw; track an event such as `sync_failed` with a status code instead. Crashes are caught automatically and need no code.

### 5. Offer feedback

Add an entry point, such as a row in settings or a menu item. `FeedbackButton` opens the sheet and shows a dot while a reply is unread:

```swift
FeedbackButton()   // or FeedbackButton("Contact Us")
```

`FeedbackView` asks for no email: it shows the developer's replies, which they set in D1 (see "Replying to feedback" in the README). To present the sheet yourself, use `.sheet(isPresented: $showFeedback) { FeedbackView() }`. For a badge elsewhere, such as on a Settings tab, use `await BoringKit.hasUnreadReply()`; it costs no request. For your own UI, `await BoringKit.sendFeedback(message)` returns `true` once the message is sent, and `await BoringKit.feedbackReplies()` returns the replies, with `isNew` on ones not shown before.

### 6. Update prompt

`.updatePrompt()` goes on the root view, once. When the Worker reports a newer version, it shows an alert with **Update**, which opens the App Store, and **Not now**. For custom UI, `await BoringKit.availableUpdate()` returns an `AppUpdate?` with `version` and `url`. On a Mac, `.updatePrompt()` opens the Mac App Store app; a custom UI should open `url` with its scheme changed to `macappstore`, because the `https` link opens a web page.

The prompt only appears for apps that have a row in the `apps` table of the user's D1 database. Tell the user to set one when they release, with the version and the App Store URL `https://apps.apple.com/app/id<number>`. A Mac app gets its own row with `platform` set to `macOS`, even when it shares its iPhone app's bundle ID. The command is under "Telling users about an update" in the README, and it needs no deploy.

### 7. Finish up

- Build the app. The kit adds no warnings.
- Tell the user what to declare in the App Store privacy label: Crash Data, Performance Data, Product Interaction and Other Diagnostic Data, none linked to the user's identity. Add Email Address only if their own feedback UI asks for one. KSCrash and Aptabase ship their own privacy manifests.
- Find every claim that the app collects nothing, has no analytics or crash reporting, talks to no server or uses no third-party code: its privacy policy, website, README, App Store text, contributor rules and `PrivacyInfo.xcprivacy`. Propose new wording, saying the app sends crash reports, usage events and feedback to the developer's own server, and get the user's OK before committing it.
- Add a short note to the app's own `AGENTS.md` or `CLAUDE.md` so future sessions keep using the kit. For example: *"Analytics: `Aptabase.shared.trackEvent` (via BoringKit), no personal data in props. Unexpected errors: `Aptabase.shared.trackError`. Feedback: `FeedbackView`."*

### Don'ts

- Don't add a second crash reporter, such as Crashlytics, Sentry or Bugsnag. Crash reporters fight over the same signal handlers.
- Don't call KSCrash directly or change its configuration. `BoringKit.start` owns it.
- Don't put the Worker URL behind a feature flag or remote config. The crash reporter needs it at launch.

## Public API

| API | What it does |
|---|---|
| `BoringKit.start(api: URL)` | Installs crash reporting, registers the device, starts analytics, uploads pending crash reports, checks for updates. |
| `BoringKit.sendFeedback(_ message: String, email: String? = nil) async -> Bool` | Sends feedback right away. |
| `BoringKit.availableUpdate() async -> AppUpdate?` | The newer version the Worker offers, if any. Waits for the launch ping. |
| `BoringKit.feedbackReplies() async -> [FeedbackReply]` | The developer's replies to this device's feedback, newest first, and marks them read. |
| `BoringKit.hasUnreadReply() async -> Bool` | Whether a reply is waiting. Waits for the launch ping. |
| `FeedbackButton(_ title:)` | A button that opens `FeedbackView`, with a dot while a reply is unread. |
| `FeedbackView()` | A SwiftUI feedback sheet that also shows replies. |
| `View.updatePrompt()` | An alert offering the update, shown once per launch. |
| `Aptabase.shared.trackEvent(_:with:)` | Re-exported from aptabase-swift. |
| `Aptabase.shared.trackError(_:)` | Re-exported. Sends a handled error. |

## Working on this repo

Read [CONTRIBUTING.md](CONTRIBUTING.md). The essentials:

- `api/src/kit.py` holds the pure logic and has pytest tests (`cd api && uv run pytest`). `api/src/entry.py` is the Worker glue. Validate everything devices send in `kit.py`.
- Keep the Worker API additive-only, because old app versions keep calling it.
- Keep per-deployment settings out of the code, in D1, Worker secrets or GitHub variables, so people's copies of the repo take updates without conflicts.
- Build the Swift package for both platforms, with `-destination "generic/platform=iOS Simulator"` and `-destination "generic/platform=macOS"` on `xcodebuild build -scheme BoringKit`. It must have no warnings under Swift 6 strict concurrency.
- `scripts/integration-test.sh` runs the full app-to-D1 path against a local Worker.
- Don't deploy, push, or run anything with `--remote` unless the user asks. Secrets go through `pywrangler secret put`, never into files.
