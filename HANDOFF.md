# GMAdMediation: for the next person who works on it

## How it is built

- **A thin native layer.** `source/spec.gmidl` has 18 private functions `__ad_mediation_sdk_*` and one callback with events.
  Android: `AndroidSource/Java/GMAdMediation.java`. iOS: `source/src/ios/GMAdMediation_ios.mm`.
- **Everything else is GML:** the public functions, checks, retries, places, the fake ads. So there is no library for Windows,
  macOS, Linux and HTML5: `__ad_mediation_native()` is false there, and the fake is never on where it is true.
- Change `spec.gmidl`, run extgen (`extgen --config config.json` in `extensions/GMAdMediation/source`), then
  `python tools/make_ext_yy.py`, which writes GMAdMediation.yy: options, Gradle lines, Podfile lines, Info.plist.
- **The ad networks and their versions** are in `tools/networks.py`. After a change run `make_ext_yy.py` and build with
  `tests/make_project.py <folder> Nets=all`.
- After a change of the iOS code: `tools/mac/fetch_adm_ios.sh` (AppLovin's headers), then `tools/mac/build_xcframework.sh`.
  Keep the new `iOSSourceFromMac/GMAdMediation.zip`. AppLovin's library is not inside: CocoaPods links it.

## The rules about AppLovin

- Its licence (legal.applovin.com/eula, 18 December 2025) does not allow to pass the SDK on, or to use its name with one's
  own product. So: **no AppLovin file in this repository**, not even a header, and the extension has a name of its own.
- `third_party/adm_ios` (headers for building) is in `.gitignore`.

## Tests

| What | How |
|---|---|
| Windows PC | `tools/windows/on_windowspc.sh` |
| Mac | `tools/mac/adm_run_mac.sh` |
| Linux | `tools/linux/run_linux.sh` |
| Web | `tools/web/run_web_pc.sh` |
| iOS simulator | `tools/mac/adm_ios_build.sh sim`, then `tools/mac/run_simulator.sh` (`OFFLINE=1`: no network) |
| Android | `tools/android/on_windowspc.sh <output> <project>`, then `tools/android/run_emulator.sh` on the Mac |
| Beside other extensions, with networks | `tests/make_project.py`, then build that project with the same scripts |

The configuration `Autotest` starts the self-test by itself; `-autotest`, `GMADM_AUTOTEST=1` and `?autotest=1` do too.
Marks: `[any]` everywhere, `[fake]` the fake ads, `[sdk]` AppLovin's real SDK with a made-up key, `[beside]` other extensions.
When the log says `READY FOR THE SCREEN`, the scripts turn the phone and leave the game.

## Traps

- With a made-up key the real SDK **says that it started**, and all loads fail. `success` in the start's result does not mean
  that the key is right.
- On Android the game stands still while a full-screen ad covers it: events wait and come when the ad is closed.
- An ad that is gone without an event is closed after 4 seconds of running game (`__AD_MEDIATION_LOST_SECONDS`).
- GML uses a parameter's default when the caller passes `undefined`. In a struct literal, `{ t: self }` is the *new* struct.
- A constructor's statics are set while its body runs the first time: call them only below their lines.
- Igor leaves `Fw/` empty when it runs on the Mac itself: `adm_ios_build.sh` unpacks the framework.
- Apps linked with the iOS 27 SDK need UIKit scenes, which GameMaker 2024.14 lacks. The script marks test apps as iOS 18.
- The Android SDK copy on an exFAT disk makes Gradle extremely slow. Build on an NTFS disk.

- **Depth -16000 draws nothing on Windows**, also in the GUI events, but it does on a Mac. The fake ads are at -15000 for that.
  The checks cannot see this: look at the `..._window_...png` pictures, which are copies of the real window.
- **`"$GMExtension":"v1"`** (GMEXT-AdMob 2.0.2, saved by a newer GameMaker) stops Igor 2024.14 on the command line: "Cannot start
  process because a file name has not been provided". `tests/make_project.py` changes it in the test copies.
- **LevelPlay's `IronSourceAdQualitySDK`** has no part for the iOS simulator on Apple chips: build that project for `device`.
- **YoYo's `AdMobAppLovin` and `LevelPlay_AppLovin` come switched off** (`"copyToTargets":0`). `make_project.py` switches them on:
  without that, a build beside them proves nothing.
- **Older iOS SDKs:** 13.5.0 has no `loading` and `showing` on the ads, and a call to them stops the game. After a change in
  `src/ios`, compile it against the headers of 13.5.0 too, and guard what is missing at run time.
- **Meta on Android stays at 6.21.0.0:** from 6.22 on it wants `androidx.browser` 1.9.0, which needs Android Gradle plugin 8.9.1.
  GameMaker 2024.14 has 8.8.0.
- **Yandex 8.7.1** crashed the iOS simulator app at the start of the SDK, inside its own library.

## Open points

- CocoaPods takes no new versions any more. Later AppLovin versions for iOS come by Swift Package Manager only, which GameMaker
  2024.14 does not offer to extensions. 13.7.1 stays available.
- The revenue for other services was checked on 2026-12-20, but no server of theirs was tried:
  - GameAnalytics: the fields against github.com/GameAnalytics/data-export-s3-docs (`Raw_Export_Schemas.md`), the formats
    against `GAMaxIntegration.cs` of their Unity package, seen in two public projects (it is not in their GitHub repo, and
    docs.gameanalytics.com does not list the names). The field is `network_name`, not `network`; interstitial is `INTER`.
  - Adjust: `applovin_max_sdk` against dev.adjust.com (ad revenue, Android and iOS).
  - AppsFlyer: 3 = `ApplovinMax` in `AFAdRevenueData.cs` of their Unity plugin. GMAppsFlyer turns it into `APPLOVIN_MAX` on
    Android and hands the number on as it is on iOS.
- Amazon's network needs extra calls in the game and is left out. Native ads: see the README.
- What only a real key can show: the checklist in the README.
