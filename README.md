# GMAdMediation

Ads for GameMaker games on Android and iOS, from many ad networks at once. It works with **AppLovin MAX**: each ad is sold
to the network that pays most.

- Banners, MRECs (boxes), interstitials, rewarded ads and app open ads. All look after themselves: they load, try again with
  growing waits, and load the next one after a show.
- 17 more ad networks (AdMob, Unity, Meta and others): turn one on in the extension's options. No Gradle or Pod files to edit.
- One function of yours gets every event, also the revenue of each ad, ready for Adjust, AppsFlyer and GameAnalytics.
- Simple **fake ads** on Windows, macOS, Linux and HTML5, with the same calls and events. They can't run on a phone.
- Consent: together with a consent extension such as GMUMP, or with the SDK's own flow.

**Not made or endorsed by AppLovin.** You need your own AppLovin account with MAX, and you agree to AppLovin's terms. Its
SDK is not in this repository: your build downloads it.

```gml
ad_mediation_start();
global.ad_gift = ad_mediation_create(AdMediationFormat.Rewarded);

// when the player asks for it
ad_mediation_show(global.ad_gift, "gift", "", function(_result) { if (_result.rewarded) global.coins += 10; });
```

**[Guide](docs/GUIDE.md)**: setup, every kind of ad, consent, networks, every function, errors.

## When to use it

**A good choice for:**

- Phone games that want several ad networks to compete for each ad through AppLovin MAX, with 17 more networks to turn on.
- Trying the ad moments of your game on a computer or in a browser with fake ads, before you have an account.

**Better with something else:**

- Games that only use Google's ads: YoYo's GMEXT-AdMob is simpler, with one account and one SDK.
- Web games: the ads there are fake ones for testing. Use the SDK of the site that hosts your game.
- A release right now: nobody has seen a real ad with it yet, only failed loads with a made-up key.

## Platforms

| Platform | What works |
|---|---|
| Android 7.0 (API 24) or later | AppLovin SDK 13.7.1, downloaded by Gradle |
| iOS 15 or later | AppLovin SDK 13.7.1, downloaded by CocoaPods |
| Windows, macOS, Linux, HTML5 | fake ads, for trying your game |

**Native ads are not supported.** They need the phone's own buttons and pictures, which GameMaker can't draw inside its
picture. A MREC is the closest thing.

## Test results

On 2026-12-19, GameMaker runtime 2024.14.4.268. **Nobody has seen a real ad with this extension yet**: that needs an account
at AppLovin, and AppLovin gives no test key for everyone. On phones the self-test uses the real SDK with a made-up key.

| Where | Checks | What ran |
|---|---|---|
| Windows | 117 passed, 0 failed | all functions, all kinds of fake ads |
| macOS | 111 passed, 0 failed | the same |
| Linux (Ubuntu 24.04) | 111 passed, 0 failed | the same |
| HTML5 (Edge) | 117 passed, 0 failed | the same |
| iOS simulator | 49 passed, 0 failed | the real SDK: start, failed loads, calls in the wrong order, turning, leaving the game |
| iOS simulator, no network | 49 passed, 0 failed | the same |
| Android 15 emulator | 49 passed, 0 failed | the same |
| Android emulator, no network | 49 passed, 0 failed | the same |

Windows and HTML5 ran again on 2026-12-20 with 6 more checks, for the revenue in GameAnalytics' form. The other rows are from
before that change, which is in GML only.

### Beside other extensions, and with networks

| Project | Android | iOS |
|---|---|---|
| All 17 networks on | builds (63 MB), each class once. In the emulator: 49 passed, 0 failed | builds (156 MB), one copy of each class. Runs in the simulator without Yandex: 49 passed. With Yandex it crashes there, inside Yandex's library |
| GMEXT-AdMob 2.0.2 with its AppLovin part, and GMUMP | all three, with both AppLovin parts, in one game: each class once. In the emulator: 51 passed, 0 failed | one copy of the SDK (13.5.0). In the simulator: 51 passed, 0 failed |
| GMEXT-LevelPlay with its AppLovin part | the same project | builds and links for iPhone with one copy of the SDK (13.6.4). Not run: LevelPlay's part has no simulator version |

YoYo's AppLovin parts come switched off; they were on in these projects.

### Not tried

- A real ad, click, reward or payment; the mediation debugger; the SDK's own consent flow; Apple's tracking question.
- A real Android phone or iPhone.
- That the servers of Adjust, AppsFlyer and GameAnalytics accept the revenue. Only the values are tested, and they were checked
  against:
  - Adjust, the source `applovin_max_sdk`: Adjust's own ad revenue pages for Android and iOS (dev.adjust.com).
  - AppsFlyer, the network number 3: the list in AppsFlyer's own Unity plugin, and what GMAppsFlyer makes of it on Android.
  - GameAnalytics, the names of the fields: GameAnalytics' raw export format (github.com/GameAnalytics/data-export-s3-docs). The
    short names of the formats (`BANNER`, `MREC`, `INTER`, `REWARDED`, `APPOPEN`): their file for Unity,
    `GAMaxIntegration.cs`, as it is in two public projects. Their documentation does not list these names.
- App Store and Google Play review.

### What a real key is needed for: a checklist

Make an account at AppLovin, an app and five ad units for each system, and write them into the extension's options. Then, on a
phone, with the demo:

1. `ad_mediation_start`: the log shows your country and no warning about the key.
2. "The SDK's test screen" opens and shows no red lines. Turn on test ads for your phone there.
3. Each page of the demo: the ad loads, shows, closes. The game and its sound go on after it.
4. Banner: nothing lies under the camera or round corners. Turn the phone: it fits again.
5. Rewarded: closed early gives nothing, watched to the end gives the reward once.
6. App open: leave the game for a while and come back.
7. Click an ad in test mode: the browser or store opens, and the way back works.
8. A `Revenue` event comes for each ad, and arrives in your analytics.
9. No network: the game goes on.
10. The consent form in Europe (`pretend_europe`), and Apple's tracking question.
11. Each network you turned on: "Initialized" in the test screen.

## The demo

`source/GMAdMediation_gml`: a page for each kind of ad with a log of the events, and a tiny game. The game shows an interstitial
after every second round, never while playing, and offers a rewarded ad for three more lives, once per round.

| ![Banner page](docs/pictures/banner.png) | ![Fake rewarded ad](docs/pictures/rewarded.png) |
|---|---|

## Files

| Folder | |
|---|---|
| `source/GMAdMediation_gml/extensions/GMAdMediation` | the extension: `source/spec.gmidl`, Java, Objective-C++ |
| `source/GMAdMediation_gml/scripts/GMAdMediation_*` | the GML side: functions, places, revenue, fake ads |
| `tests` | the projects beside other extensions, the helper for the iOS simulator |
| `tools` | the list of networks, build and test scripts |

[HANDOFF.md](HANDOFF.md) is for whoever works on the extension. Licence: [LICENSE](LICENSE),
[LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).

## Support

GMAdMediation is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.
