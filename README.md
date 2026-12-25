# VidCruise

VidCruise is a native iPhone app that browses and searches YouTube with the official YouTube Data API v3, saves favorites, local playlists, and watch history, and plays videos only on the iPhone when the vehicle is parked. It also contains a browse-only CarPlay scene built with supported CarPlay templates.

- **Minimum OS:** iOS 27.0
- **Language:** Swift 6, SwiftUI, Observation, async/await
- **Persistence:** SwiftData
- **Project:** `VidCruise.xcodeproj`, shared scheme `VidCruise`
- **Bundle ID:** `com.example.VidCruise` (placeholder; change it for your account)

> **Verification status:** This repository was written on Windows, where `xcodebuild` and the iOS SDK are not available. The Swift code passes a Swift 6 syntax parse, and the project, plist, entitlement, scheme, and asset files pass structural checks. The app has **not** been compiled, run, or tested in Xcode, on an iPhone, or in CarPlay Simulator. See [Verification status](#verification-status).

---

## 1. What the app does

### iPhone

- **Home:** featured trending video, trending shelf, local-interest recommendations, recently watched videos, favorite channels, vehicle state pill, pull-to-refresh.
- **Search:** video and channel search, sort order, duration filter, upload-date filter, pagination.
- **Library:** favorite videos, favorite channels, local playlists (create, rename, delete, add/remove videos, reorder, swipe to delete), and watch history.
- **Video details:** thumbnail, title, channel, duration, description, favorite, add-to-playlist, and a parked-only playback gate.
- **Player:** full-screen cover. It shows the official YouTube IFrame player in a `WKWebView`, with the thumbnail loaded by the player, title/channel/description below it, and Play/Pause/Replay and Reload controls below the player. If the vehicle state leaves `parked`, the player stops and closes.
- **Settings:** Keychain-backed YouTube Data API v3 key, Google Cloud setup steps, quota note, legal links, and CarPlay status text.
- **Appearance:** dark only, black background, white type, YouTube-red accent, rounded cards, and short animations.

### CarPlay (only after Apple approval)

The CarPlay scene is **browse-only** and uses only standard templates:

- **Home:** trending, favorite channels, recently accessed.
- **Search:** `CPSearchTemplate` for video search; blocked with an alert while the vehicle limits the keyboard.
- **Favorites:** saved videos.
- **Saved Playlists:** local playlists and their videos.
- **Recently Accessed:** videos opened on iPhone or in CarPlay.

Selecting a video in CarPlay records the access and shows a `CPAlertTemplate` that tells the person to watch on the iPhone when parked. There is **no** video playback, **no** `CPNowPlayingTemplate`, **no** stream extraction, and **no** video view on the CarPlay display. Parked state never enables video in CarPlay.

### Vehicle safety gate

`VehicleStateMonitor` fails closed:

- `parked` requires Core Motion activity with medium/high confidence, `stationary == true`, and no automotive, walking, running, or cycling classification for 8 continuous seconds.
- While CarPlay is connected, a limited keyboard interface forces `driving` and blocks confirmation.
- Any automotive, walking, running, or cycling activity sets `driving`.
- Low confidence, no data yet, denied/restricted permission, unavailable sensors, or unknown activity keep the state at `unknown`.
- Only `parked` on the iPhone shows the Play controls. `driving` and `unknown` always lock video. The player also stops when the app leaves the foreground.

**Limits of this gate:** Core Motion classification is not a legal or physical guarantee that the vehicle is safe to stop. A vehicle stopped in traffic can still report stationary/automotive data. The gate stays conservative on purpose: if the app cannot confirm that the iPhone is parked outside a moving vehicle, video stays locked. This app is not a substitute for local traffic laws or the driver's judgment.

---

## 2. Important limits and Apple approval

### CarPlay is not available without Apple's approval

The project declares the **CarPlay Video App** entitlement:

```xml
<key>com.apple.developer.carplay-video</key>
<true/>
```

This entitlement is managed by Apple. It requires **written approval** through [developer.apple.com/contact/carplay](https://developer.apple.com/contact/carplay). Until Apple adds the entitlement to your developer account, the app **does not appear in CarPlay**, and it cannot be installed for CarPlay use.

Do not claim CarPlay support in the App Store, marketing, or release notes before Apple approves the app and entitlement.

### This browse-only CarPlay design may not meet Apple's Video App criteria

Apple's documentation describes the CarPlay Video app type as an app that **plays video content** through the CarPlay interface, starting playback with a video framework such as AVKit or AVFoundation. The entitlement description says it permits playing video content with an audio component and cannot be used for audio-only content. In iOS 26.3 and later, this entitlement cannot be combined with other CarPlay entitlements.

VidCruise deliberately does **not** play video in CarPlay because it uses YouTube's official embedded player and respects CarPlay's safety model. Therefore:

- Apple may deny the entitlement request for this design.
- If Apple approves the entitlement, the CarPlay scene in this project still stays browse-only unless you change it.
- If Apple denies the entitlement, the iPhone app works without the CarPlay scene. Do not ship or describe CarPlay support.
- A future CarPlay video feature would need Apple-approved video content that can play through a supported framework, plus review of the CarPlay App Programming Guide.

Official references:

- [CarPlay Video](https://developer.apple.com/documentation/carplay/video)
- [CarPlay Video App entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.carplay-video)
- [Preparing your iOS app for CarPlay development](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development)
- [Building your app's initial CarPlay interface](https://developer.apple.com/documentation/carplay/building-your-apps-initial-carplay-interface)
- [Testing your app in CarPlay Simulator](https://developer.apple.com/documentation/carplay/testing-your-app-in-carplay-simulator)
- [CarPlay App Programming Guide (PDF)](https://developer.apple.com/carplay/documentation/CarPlay-App-Programming-Guide.pdf)

### AVKit is not used

YouTube Data API v3 does not provide AVPlayer-compatible stream URLs. Extracting or proxying YouTube streams would break YouTube's terms and the "do not bypass restrictions" requirement. Playback therefore uses YouTube's official IFrame Player API inside `WKWebView`. AVKit/AVPlayer would be the right choice only for content you are authorized to stream in that form.

### Other limits

- Recommendations come from local signals (favorite channels and recently watched channels). They do not use YouTube account history and do not use OAuth.
- Playlists are local to this app. They are not YouTube account playlists.
- The app is independent and is not affiliated with YouTube or Google.
- Videos can fail in the embedded player when embedding is disabled by the owner, or when a video is private, removed, region-restricted, age-restricted, or a live event. The app shows an error and an "Open on YouTube" link.

---

## 3. Requirements

- A Mac with **Xcode 27** and the **iOS 27 SDK** (deployment target is 27.0).
- Apple Developer Program membership for device testing, distribution, and any CarPlay entitlement request.
- A Google Cloud project with **YouTube Data API v3** enabled and an API key.
- For CarPlay testing: an approved entitlement, a manual provisioning profile, a real iPhone on iOS 27, and the CarPlay Simulator app (available through Device Hub or Additional Tools for Xcode).

---

## 4. Project layout

```text
VidCruise.xcodeproj/            Xcode project (folder-synchronized groups, objectVersion 77)
  xcshareddata/xcschemes/       Shared VidCruise scheme
Config/
  Info.plist                    Scene manifest, motion usage text, dark style, launch screen, icon name
  VidCruise.entitlements        CarPlay Video App entitlement
VidCruise/
  App/                          Entry point, dependency graph, settings, root tab view
  Models/                       Domain models, formatters, error messages
  Persistence/                  SwiftData models and LibraryStore
  Services/                     Keychain, YouTube API client and DTOs, vehicle state monitor
  ViewModels/                   Home, Search, Channel, Player state and view models
  Views/
    Components/                 Theme, images, cards, empty/error/loading states
    Home/ Search/ Library/ Channel/ Video/ Settings/
  CarPlay/                      CarPlay scene delegate and browse-only coordinator
  Resources/
    YouTubePlayer.html          Official IFrame player host page
    Assets.xcassets/            Accent color, launch background, app icon
README.md
.gitignore
```

Architecture:

- **MVVM** with `@Observable` view models for Home, Search, Channel, and the player bridge.
- **`AppDependencies`** is a shared `@MainActor` object graph used by both the iPhone and CarPlay scenes, including the same SwiftData container and Keychain.
- **`LibraryStore`** is the only type that writes favorites, playlists, and history. It saves through `ModelContext` and publishes snapshots plus revision counters.
- **`YouTubeAPIClient`** implements `YouTubeService` with read-only, documented endpoints only: `videos.list` (`chart=mostPopular`, `id`), and `search.list` (`type=video`, `type=channel`, `channelId`).

File groups under `VidCruise/` are synchronized with Xcode, so new `.swift` files, the asset catalog, and `YouTubePlayer.html` are picked up by the target automatically. `Config/` is referenced outside the synchronized group.

---

## 5. Setup

### 5.1 Open and sign the project

1. Open `VidCruise.xcodeproj` in Xcode 27.
2. Select the `VidCruise` target and replace the placeholder bundle ID `com.example.VidCruise` with your own reverse-DNS identifier in **Signing & Capabilities** (or build settings). Use one that is unique to your team.
3. If you change the bundle ID, also update the Keychain service string `com.example.VidCruise.credentials` in `VidCruise/Services/KeychainStore.swift`. You do not need to change it for a quick local test, but use a matching service before release.
4. Choose your Apple Developer team.
5. Keep automatic signing only while testing the iPhone app without the CarPlay entitlement. After CarPlay approval, switch to the manual provisioning profile described in section 6.

> The project has `GENERATE_INFOPLIST_FILE = NO`, `INFOPLIST_FILE = Config/Info.plist`, and `INFOPLIST_KEY_UIApplicationSceneManifest_Generation = NO`. Keep these values. If Xcode generates its own scene manifest, the CarPlay scene delegate is dropped and CarPlay cannot connect to the app.

### 5.2 Create and save the YouTube Data API v3 key

1. In [Google Cloud Console](https://console.cloud.google.com/), create or select a project.
2. Open **APIs & Services > Library**, find **YouTube Data API v3**, and enable it.
3. Open **APIs & Services > Credentials** and create an **API key**.
4. Restrict the key:
   - **Application restrictions:** iOS apps, and add your bundle ID.
   - **API restrictions:** YouTube Data API v3.
5. In Xcode, copy the key (not into source code or the README).
6. Run the app, open Home, tap the gear button, paste the key, and tap **Save in Keychain**.

The key is stored as a generic password in Keychain with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. It is never hardcoded, placed in `Info.plist`, written to `UserDefaults`, committed, or logged. The app sends it to `https://www.googleapis.com/youtube/v3` as the `key` query parameter, as the YouTube Data API requires, over HTTPS.

Quota note: the default YouTube Data API quota is 10,000 units per day. `search.list` costs 100 units per call; `videos.list` costs 1. Home's first load costs trending plus up to two channel searches (about 200+ units) and each pull-to-refresh spends more. Video search spends 100 units per page plus 1 unit for duration enrichment. If quota runs out, the app shows a quota error and keeps existing content visible where possible.

---

## 6. Apple Developer and CarPlay entitlement configuration

Required for any CarPlay functionality. Do this only if you intend to ship or test the CarPlay scene.

### 6.1 Request the entitlement

1. Go to [https://developer.apple.com/contact/carplay](https://developer.apple.com/contact/carplay).
2. Enter your organization details.
3. Select the CarPlay app type that matches the app (video). Review the app type descriptions first: Apple describes CarPlay video apps as apps that play video content.
4. Agree to the terms.
5. Submit and wait for Apple's review. Approval is at Apple's discretion and is not guaranteed. Apple's review criteria may reject this browse-only design; review section 2 before spending release effort on the CarPlay scene.

While you wait, you can build the iPhone app. CarPlay will not list the app before approval.

### 6.2 After Apple approves the entitlement

1. On [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/), open **Identifiers**, select your App ID, open **Capabilities**, enable the **CarPlay Video App** capability, and save.
2. Open **Profiles**, click **+**, and create a development (or distribution) provisioning profile for that App ID. Select the certificate and test devices the profile needs, then generate it.
3. In Xcode, open the target's **Signing & Capabilities** tab.
4. Uncheck **Automatically manage signing**.
5. Choose your team and select or download the provisioning profile that contains the CarPlay entitlement.
6. Add the **CarPlay Video App** capability in Xcode if it is not already shown. The project's `Config/VidCruise.entitlements` already contains `com.apple.developer.carplay-video`, so keep that key and do not add a different CarPlay entitlement. In iOS 26.3 and later, the video entitlement cannot be combined with other CarPlay entitlements.
7. Keep automatic signing off for device builds; Apple's documentation states that iOS does not install the CarPlay app when automatic signing is used instead of a CarPlay provisioning profile.

### 6.3 Without approval

- CarPlay is unavailable. The CarPlay scene code compiles but CarPlay never launches it.
- Device signing with automatic signing and the unapproved entitlement fails. For iPhone-only device testing before approval, remove the `com.apple.developer.carplay-video` key from `Config/VidCruise.entitlements` (leave an empty `<dict/>`) and use normal automatic signing. Restore the key after approval. Simulator builds with `CODE_SIGNING_ALLOWED=NO` also work without approval.
- Do not submit App Store metadata that claims CarPlay support until Apple approves the app and its CarPlay entitlement.

---

## 7. Build and run

### 7.1 Xcode

1. Select the `VidCruise` scheme and an iPhone simulator or a connected iPhone.
2. Press **Run**.
3. On a real iPhone, grant **Motion & Fitness** access when asked. Without it, video stays locked, but browsing, favorites, playlists, and history work.
4. Keep the iPhone stationary for at least 8 seconds and let Core Motion report non-automotive stationary activity before playback unlocks. If Core Motion continues to classify the phone as automotive (for example, while sitting in a car), the app keeps video locked on purpose.

### 7.2 Command line

Run these on a Mac with Xcode 27 selected (`xcode-select` points to Xcode 27).

Simulator build without signing:

```bash
xcodebuild \
  -project VidCruise.xcodeproj \
  -scheme VidCruise \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Real iPhone with automatic signing (iPhone-only testing; remove the CarPlay entitlement from `Config/VidCruise.entitlements` first if Apple has not approved it):

```bash
xcodebuild \
  -project VidCruise.xcodeproj \
  -scheme VidCruise \
  -configuration Debug \
  -destination 'platform=iOS,id=<DEVICE_UDID>' \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM=<TEAM_ID> \
  build
```

Real iPhone after CarPlay approval, with a manual profile:

```bash
xcodebuild \
  -project VidCruise.xcodeproj \
  -scheme VidCruise \
  -configuration Debug \
  -destination 'platform=iOS,id=<DEVICE_UDID>' \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM=<TEAM_ID> \
  PROVISIONING_PROFILE_SPECIFIER='<profile name or UUID>' \
  build
```

`CODE_SIGNING_ALLOWED=NO` skips signing. It is fine for the iOS Simulator, but it does not validate entitlements or CarPlay signing.

---

## 8. Test the CarPlay Simulator (after approval)

Apple's current method for iOS 27 and later requires a connected iPhone and the CarPlay Simulator app:

1. Connect your development iPhone to your Mac with a cable. Trust the Mac and enable Developer Mode on the iPhone if asked.
2. In Xcode, set that iPhone as the run destination and build and run VidCruise on it. The app must be installed on the connected iPhone for CarPlay to install it.
3. Open **Device Hub**.
4. Select the connected iPhone in the device list.
5. Choose **Device > CarPlay Simulator**, or right-click the iPhone and choose **CarPlay Simulator**.
6. If the menu item is missing, download **Additional Tools for Xcode** from [developer.apple.com/download/all](https://developer.apple.com/download/all/?q=additional%20tools%20for%20xcode) and open CarPlay Simulator directly.
7. In the CarPlay Simulator window, choose a vehicle configuration that supports video playback. Apple's documentation notes that a video app needs a simulator configuration with video support; otherwise the app does not appear.
8. Use the simulator's vehicle controls and display controls to vary screen size and simulated events.
9. Launch VidCruise from the CarPlay home screen and check the browse-only flows in section 10.

If VidCruise does not appear, verify all items on Apple's checklist:

- The target has the CarPlay capability and `Config/VidCruise.entitlements` contains `com.apple.developer.carplay-video`.
- The provisioning profile contains the approved CarPlay entitlement and is selected manually (not automatic signing).
- The app supports multiple scenes and its Info.plist contains the CarPlay scene (`Config/Info.plist` already does).
- The app was built and run on the connected iPhone.
- The CarPlay Simulator vehicle configuration supports video.
- Rebuild with the CarPlay Simulator window open if the app still does not appear.

Older tutorials show Simulator's **I/O > External Displays > CarPlay** menu. That is not the current iOS 27 method; use the connected-iPhone flow above.

CarPlay Simulator is an initial check only. Apple recommends testing on a real vehicle or aftermarket CarPlay system before release. CarPlay support is not active without Apple's approval.

---

## 9. Debug vehicle-state override

Debug builds accept this launch argument:

```text
-debugVehicleState parked
-debugVehicleState driving
-debugVehicleState unknown
```

- In Xcode: **Product > Scheme > Edit Scheme > Run > Arguments**, add `-debugVehicleState` and the value (for example, `parked`) as two separate arguments.
- Or with a booted simulator:

```bash
xcrun simctl launch booted com.example.VidCruise -debugVehicleState parked
```

This override exists only inside `#if DEBUG`. It is compiled out of Release builds. It is for UI checks in the iOS Simulator, which has no real Core Motion activity data. It does not test the real parked-state gate, and it never enables video in CarPlay.

For safety testing on a real iPhone, test in a safe place: confirm video unlocks only while parked, start moving (as a passenger or in a controlled area) to confirm the player closes, background the app to confirm playback stops, and deny Motion & Fitness to confirm video stays locked.

---

## 10. Test checklist

### Build and launch

- [ ] Project opens in Xcode 27 and builds for the iOS 27 Simulator.
- [ ] App launches to the Home tab with a black background, white type, and red accent.
- [ ] Without an API key, Home and Search show the "Connect YouTube" guidance and Settings opens.
- [ ] Local library features work without a key.

### API key and YouTube data

- [ ] Settings shows "No API key saved" before adding a key.
- [ ] Empty input cannot be saved. A saved key produces a success message.
- [ ] An invalid key produces a clear error message.
- [ ] A valid key loads trending videos on Home. Pull-to-refresh reloads.
- [ ] The key persists after quitting and relaunching the app (Keychain). Removing the key returns Home and Search to the guidance state.
- [ ] Quota, network, permission, and invalid-key errors show useful messages and keep existing content where possible.

### Home, Search, Channel, Library

- [ ] Home shows Featured, Trending now, Recommended for you, Recently watched (after playback), and Favorite channels.
- [ ] Favorite channel or start playback for a channel; Recommended for you rebuilds from those local signals.
- [ ] Search videos for a phrase; check thumbnails, titles, channel names, and durations.
- [ ] Switch to Channels; search returns channels; open a channel and follow/unfollow it.
- [ ] Apply Sort, Duration, and Upload date filters; active filter chips appear; Clear resets them; new searches run automatically.
- [ ] Load more appends results; retry works after a pagination error.
- [ ] Favorite/unfavorite a video; it appears/disappears in Library > Favorites.
- [ ] Create, rename, delete a playlist. Add and remove a video from a playlist. Open a playlist, swipe to remove, and use Edit to reorder.
- [ ] Videos opened from detail appear in Recently Accessed on CarPlay; only videos that actually started playing appear in watch history.

### Player and safety gate

- [ ] In the Simulator with `-debugVehicleState parked`, video details show Play controls, the player opens full screen, and the official player loads.
- [ ] Play, pause, and replay work; a playback error shows a message, Reload player, and Open on YouTube.
- [ ] With `-debugVehicleState driving` or `unknown`, the play buttons are absent and the gate card explains the lock.
- [ ] No controls are drawn over the `WKWebView`; YouTube controls stay visible.
- [ ] On a real iPhone while parked, video unlocks after the 8-second confirmation, and the phone asks for Motion & Fitness access.
- [ ] When Core Motion reports movement (or CarPlay's limited keyboard signal fires), the player stops and dismisses.
- [ ] Sending the app to the background stops playback; returning requires the app to be active and parked again.
- [ ] Denying Motion & Fitness access keeps video locked and shows the Settings link.

### CarPlay (approved entitlement only)

- [ ] CarPlay Simulator shows VidCruise with a vehicle configuration that supports video.
- [ ] Root list shows Home, Search, Favorites, Saved Playlists, and Recently Accessed.
- [ ] Home loads trending; when the vehicle limits the keyboard, Search presents the unavailable alert.
- [ ] Favorites, playlists, and recent items match the iPhone's local data.
- [ ] Selecting a video shows the "Watch on iPhone" alert. No video appears on the CarPlay display.
- [ ] Selecting a video updates Recently Accessed.
- [ ] Disconnecting and reconnecting CarPlay rebuilds the root list without stale tasks.

### Persistence and resilience

- [ ] Favorites, playlists, playlist order, and history survive relaunch.
- [ ] If the disk store cannot be created, the app uses an in-memory store and shows the storage alert from the root view.

---

## 11. YouTube API and embedded player compliance

- Playback uses the official **YouTube IFrame Player API** loaded from bundled HTML (`VidCruise/Resources/YouTubePlayer.html`).
- The HTML is loaded with `loadHTMLString(_:baseURL:)` where `baseURL` is `https://<lowercased-bundle-id>`. This supplies the app's identity through the HTTP `Referer` header, as YouTube's Required Minimum Functionality requires for embedded players in apps. The page keeps `strict-origin-when-cross-origin` as its referrer policy.
- The player is a visible 16:9 `WKWebView` rectangle with no SwiftUI overlays, clipping, or replacement controls placed over it. YouTube's own controls, captions, and full-screen button stay available.
- Playback starts only from an explicit user action on the player screen. There is no background playback, no autoplay loop, and no audio-only extraction.
- Videos play only on the iPhone, only while the vehicle is confirmed parked and the app is active.
- The app does not download, record, proxy, decrypt, or extract YouTube media streams. It does not call undocumented endpoints. It does not block ads.
- Video pages include links to YouTube Terms of Service, the Google Privacy Policy, and the YouTube API Services Developer Policies where relevant. Settings names the app as independent of YouTube and Google.
- Error codes 101/150 show that the owner disabled embedded playback and offer to open the video on YouTube. Error 153 maps to a clear identity/connection message.

Official references:

- [YouTube Data API v3](https://developers.google.com/youtube/v3/docs)
- [YouTube IFrame Player API reference](https://developers.google.com/youtube/iframe_api_reference)
- [YouTube API Services Terms of Service](https://developers.google.com/youtube/terms/api-services-terms-of-service)
- [YouTube API Services Developer Policies](https://developers.google.com/youtube/terms/developer-policies)
- [Required Minimum Functionality (embedded player identity)](https://developers.google.com/youtube/terms/required-minimum-functionality)

The client is read-only and sends only GET requests to:

- `videos.list` with `chart=mostPopular` and `regionCode`
- `videos.list` with `id` for `contentDetails.duration`
- `search.list` with `type=video` or `type=channel`

---

## 12. Verification status

### What was checked while building this repository

- All 34 Swift source files pass `swiftc -frontend -parse` with Swift 6 (`swift:6.0` Docker image). This checks syntax only.
- `Config/Info.plist`, `Config/VidCruise.entitlements`, and `VidCruise.xcodeproj/xcshareddata/xcschemes/VidCruise.xcscheme` are well-formed XML.
- All asset catalog `Contents.json` files parse as JSON.
- `VidCruise.xcodeproj/project.pbxproj` parses with the npm `xcode` project parser and exposes one native target.
- `AppIcon.png` is a 1024×1024, 8-bit RGB PNG with no alpha channel.
- CarPlay, WebKit, SwiftUI, and Foundation API names and signatures used in the code were checked against Apple's or Google's current documentation where uncertainty existed (for example `CPListItem.handler`/`userInfo`/`maximumImageSize`, `CPListTemplate.maximumItemCount`, `CPSearchTemplateDelegate`, `CPSessionConfigurationDelegate`, `WKNavigationDelegate` decision and failure methods, `Date.RelativeFormatStyle`, and `SecCopyErrorMessageString`).

### What was not checked

- `xcodebuild` was not run. There is no macOS, Xcode, or iOS SDK on the build machine, so **type-checking, linking, asset compilation, Info.plist processing, and code signing were not tested**.
- The app was not launched in the iOS Simulator or on an iPhone.
- CarPlay Simulator was not run. Apple's approval process was not started.
- SwiftUI layout, animations, dark appearance, accessibility, and real-device performance were not viewed.
- YouTube Data API calls, Keychain persistence, SwiftData persistence, Core Motion gating, and embedded player playback were not exercised at runtime.
- Swift 6 strict-concurrency checking was not performed; Linux Swift syntax parsing cannot type-check Apple frameworks such as SwiftUI, SwiftData, CarPlay, WebKit, or Core Motion.

The first real build in Xcode 27 is the actual compile check. Expect to fix any compiler errors or warnings that appear there, then run the checklist in section 10.
