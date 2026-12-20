# GMAdMediation: the guide

1. [What you need from AppLovin](#1-what-you-need-from-applovin)
2. [Put it into your game](#2-put-it-into-your-game)
3. [The first ads](#3-the-first-ads)
4. [Consent and privacy](#4-consent-and-privacy)
5. [More ad networks](#5-more-ad-networks)
6. [Other ad extensions in the same game](#6-other-ad-extensions-in-the-same-game)
7. [Fake ads on computers and in the browser](#7-fake-ads-on-computers-and-in-the-browser)
8. [Revenue for Adjust, AppsFlyer and GameAnalytics](#8-revenue-for-adjust-appsflyer-and-gameanalytics)
9. [Every function](#9-every-function)
10. [Events, states and errors](#10-events-states-and-errors)
11. [When something does not work](#11-when-something-does-not-work)

## 1. What you need from AppLovin

Nothing for the fake ads. For real ones:

1. An AppLovin account with MAX. AppLovin decides who gets one, and its terms are between you and AppLovin.
2. Your **SDK key** (dashboard: Account > General > Keys). Put it into the option **SDK key** of the extension.
3. One **ad unit** for each kind of ad and each system (MAX > Ad Units). Put the IDs into the options too.
4. For tests: the mediation debugger, `ad_mediation_show_debugger()`. It shows what is set up wrong, and turns on test
   ads for your phone. **Never tap your own real ads.**

AppLovin publishes no test key and no test ad units for everyone, so nothing real shows without an account.

AppLovin's terms don't allow its SDK in games for children. Read them: this guide is not legal advice.

## 2. Put it into your game

Import the package (Tools > Import Local Package) with everything in the folder `GMAdMediation`, and `ExtensionCore`
(only once per project: other extensions of this kind bring the same one).

- **Android:** 7.0 (API 24) or later. Set *Minimum SDK* to 24 in the Android game options.
- **iOS:** 15 or later. CocoaPods must be installed on the Mac. AppLovin's library is downloaded by your build.

### The options of the extension

Double-click the extension `GMAdMediation`.

| Option | What it does |
|---|---|
| SDK key | Your key. The same for Android and iOS |
| ... ad unit ID | Used when you give no ad unit to `ad_mediation_create` |
| Fake test ads | *Run from the IDE*, *Always* or *Never*. For computers and the browser only |
| Add Google's consent form (UMP) | For the SDK's own consent flow, see part 4 |
| Android: remove the advertising ID permission | For games that must not use the ID. Ads then earn less |
| iOS: write the tracking text, tracking text | The text of Apple's tracking question |
| iOS: write the SKAdNetwork IDs | Lets Apple tell the ad networks about installs. AppLovin's list of 2026-12-19 |
| Write the AdMob app ID, Android / iOS app ID | Needed with Google AdMob, Google Ad Manager or the consent form |
| Versions of the AppLovin SDK | 13.7.1 was tested. Change it only beside another extension with AppLovin, see part 6 |
| More ad networks | Part 5 |

On iOS the privacy manifest of AppLovin's SDK comes with its library. In App Store Connect and in Google Play's data
safety form, you must still say what your game and the ad networks collect.

## 3. The first ads

```gml
/// Create event of an object that lives for the whole game
ad_mediation_set_listener(function(_event)               // everything that happens, from every ad
{
    show_debug_message($"{_event.type_name} {_event.format_name} {_event.message}");
});
ad_mediation_start(function(_result)
{
    show_debug_message(_result.success ? "ads are ready to load" : _result.message);
});

// Make the ads once, early. They load by themselves, also again after each show and after a failed load.
global.ad_break = ad_mediation_create(AdMediationFormat.Interstitial);
global.ad_gift = ad_mediation_create(AdMediationFormat.Rewarded);
global.ad_strip = ad_mediation_create(AdMediationFormat.Banner);
```

**Interstitial**, at a natural break:

```gml
// on_closed is always called once, also when no ad could be shown: the game never hangs
ad_mediation_show(global.ad_break, "level_end", "", function(_result) { room_goto_next(); });
```

**Rewarded**, when the player asks for it:

```gml
if (ad_mediation_is_ready(global.ad_gift) && gift_button_pressed)
    ad_mediation_show(global.ad_gift, "gift", "", function(_result) { if (_result.rewarded) global.coins += 10; });
```

Give the reward in `on_closed` **or** in the event `Reward`, never in both.

**Banner** or **MREC** (a box of 300 x 250):

```gml
ad_mediation_show(global.ad_strip);                      // from now on, as soon as there is an ad
ad_mediation_set_position(global.ad_strip, AdMediationPosition.Top);
ad_mediation_hide(global.ad_strip);
```

A banner lies over the game. Leave room for it: `ad_mediation_get_rect(ad)` says where it is. Its `x1, y1, x2, y2` go from
0 to 1 of the screen, so multiply them by the size of your GUI layer.

**App open**, when the player comes back to the game:

```gml
global.ad_open = ad_mediation_create(AdMediationFormat.AppOpen);
ad_mediation_set_app_open_on_return(global.ad_open, 60); // only after a minute away
```

Good to know:

- While a full-screen ad is open, `ad_mediation_is_showing()` is true: stop your game and its sound then. On Android the
  game stands still behind the ad anyway, and its events arrive when the ad is closed.
- A failed load is normal (`NoFill`: nobody has an ad now). The next try comes after 2, 4, 8... up to 64 seconds, as
  AppLovin advises. Banners are tried again by the SDK itself.
- **Native ads** (parts of an ad drawn in the style of your game) are not here. They need real buttons and pictures of the
  phone's system, which the ad network watches; GameMaker can't draw those in its own picture. A MREC is the closest thing.

## 4. Consent and privacy

Ask the player **before** `ad_mediation_start`. There are two ways; use one.

**A consent extension of its own**, such as GMUMP (Google's form). The SDK reads the answer that the form saved (IAB TCF)
by itself. Wait until the form is done, then start:

```gml
ump_gather_consent(function(_r)
{
    if (!ump_can_request_ads()) return;
    ad_mediation_set_consent(ump_for_applovin()); // also "do not sell" of the US states
    ad_mediation_start(on_started);
});
```

Leave the option *Add Google's consent form* off then: the form would be there twice.

**The SDK's own consent flow.** It shows Google's form in Europe and your terms elsewhere, and asks Apple's tracking
question on iOS. Turn on the options *Add Google's consent form*, *Write the AdMob app ID* (with your own IDs) and
*iOS: write the tracking text*, and publish a message in AdMob. Then:

```gml
ad_mediation_start(on_started, { consent_flow: { privacy_url: "https://example.com/privacy", terms_url: "https://example.com/terms" } });
// a button in your settings, for players who change their mind
if (ad_mediation_get_privacy().has_form) ad_mediation_show_consent_form();
```

**With your own question:** `ad_mediation_set_has_user_consent(true / false)` and `ad_mediation_set_do_not_sell(true / false)`.

`ad_mediation_get_privacy()` shows what the SDK knows.

## 5. More ad networks

MAX sells each ad to the network that pays most. AppLovin's own network is always there. For more of them, turn on the
network in the options of the extension: your build then gets AppLovin's adapter and the network's library. Set the
network up in AppLovin's dashboard too, with your account at that network.

| Option | Also needed |
|---|---|
| Google AdMob, Google Ad Manager | *Write the AdMob app ID* with your own IDs. **Without an app ID Google's library stops the game at the start** |
| BidMachine, BIGO Ads, Chartboost, DT Exchange, InMobi, ironSource, Liftoff Monetize, Meta, Mintegral, Moloco, Ogury, Pangle, Unity Ads, Verve, Yandex | |

The versions next to each network are the ones that AppLovin had on 2026-12-19. Write a newer one there when you want it.
Each network makes the game bigger. Use few. With all 17, the iOS test app grew from 17 to 156 MB.

**Yandex on iOS:** its library 8.7.1 stopped the test app at the start of the SDK, in the iOS simulator. The same app without
Yandex ran. Nobody has tried it on a real iPhone: try it early if you need this network.

Amazon is not in the list: it needs extra calls in the game, which this extension does not have.

## 6. Other ad extensions in the same game

GMEXT-AdMob and GMEXT-LevelPlay of YoYo Games can be in the same project. Only one of them should show an ad at a time. Some
entries may exist only once in the game, so turn them off here when the other extension writes them:

| The other extension | Turn off in GMAdMediation |
|---|---|
| GMEXT-AdMob | *Write the AdMob app ID*, *iOS: write the SKAdNetwork IDs*, *Add Google's consent form* |
| GMEXT-LevelPlay | *iOS: write the SKAdNetwork IDs* |
| GMUMP | *Write the AdMob app ID*, *Add Google's consent form* |
| Any that writes a tracking text | *iOS: write the tracking text* |

Gradle takes the newest of two versions of a library. CocoaPods does not: when two extensions ask for different versions of
the same pod, change the version in the options. That matters most for AppLovin's own SDK: YoYo's AppLovin parts
(`AdMobAppLovin`, `LevelPlay_AppLovin`) each ask for one exact version, so write that one into *Versions of the AppLovin SDK >
iOS version*. `pod install` says which.

| On iOS, beside | Write |
|---|---|
| `LevelPlay_AppLovin` (adapter 5.8.0) | AppLovin SDK 13.6.4 |
| GMEXT-AdMob 2.0.2 with `AdMobAppLovin` | AppLovin SDK 13.5.0, the newest that fits its Google library 12.0.0 |
| GMEXT-AdMob 2.0.2, and our network *Google AdMob* is on | iOS adapter version 12.0.0.0, because that extension asks for Google's library 12.0.0 |

On iOS, YoYo's two AppLovin parts ask for different versions of the AppLovin SDK (13.5.0 at most, and 13.6.4), so they can't be
in one game, with or without this extension.

What was tried is in the [README](../README.md#test-results).

## 7. Fake ads on computers and in the browser

Windows, macOS, Linux and HTML5 have no AppLovin SDK. Simple fake ads take its place: the same calls, the same events. They
say FAKE AD and earn nothing; every event has `fake: true`.

They are on when you run the game from the IDE. An exported game has none, unless you choose *Always*. **On Android and iOS
they can't run at all.**

Try what can go wrong:

```gml
ad_mediation_fake_setup({ network: false });      // no network
ad_mediation_fake_setup({ fail_shows: 1 });       // the next show fails
ad_mediation_fake_setup({ load_seconds: 10 });    // a slow network
ad_mediation_fake_leave(120);                     // the player was away for two minutes
```

There, "pixels of the screen" are units of your GUI layer.

## 8. Revenue for Adjust, AppsFlyer and GameAnalytics

The event `Revenue` comes once for each shown ad, with `revenue` in US dollars (-1 = not known), `network`, `ad_unit`,
`placement` and `precision`. These helpers give it the form the other extensions want. None of them is needed.

```gml
// in your listener
if (_event.type == AdMediationEvent.Revenue)
{
    // GMAdjust
    var _a = ad_mediation_revenue_for_adjust(_event, new AdjustAdRevenue());
    if (!is_undefined(_a)) adjust_track_ad_revenue(_a);

    // GMAppsFlyer
    var _f = ad_mediation_revenue_for_appsflyer(_event);
    if (!is_undefined(_f)) appsflyer_log_ad_revenue(_f.monetization_network, _f.mediation_network, _f.currency, _f.revenue, _f.extra_json);

    // GMGameAnalytics
    var _g = ad_mediation_revenue_for_gameanalytics(_event);
    if (!is_undefined(_g)) gameanalytics_add_impression_event(_g.ad_network_name, _g.ad_network_version, _g.impression_json);
}
```

They give `undefined` when there is nothing to send: another event, revenue not known, or a fake ad.

## 9. Every function

**Start and settings**

| Function | What it does |
|---|---|
| `ad_mediation_start([callback], [options])` | Starts the SDK. `callback(result)` is called once: `success, code, code_name, message, country, european` (1, 0, -1 not known)`, tracking` (Apple's answer: 0 not asked, 1 restricted, 2 denied, 3 allowed; -1 elsewhere)`, test_mode, sdk_version, fake`. Options below |
| `ad_mediation_is_started()` | Has the SDK started? |
| `ad_mediation_is_supported()` | Are there ads here, real or fake? |
| `ad_mediation_is_fake()` | Are they fake? |
| `ad_mediation_set_listener(listener)` | The one function that gets every event. Events before it are kept, the last 64 |
| `ad_mediation_set_muted(muted)` | Ads without sound. Not every network follows it |
| `ad_mediation_set_user_id(text)` | Your own name for the player, for rewards that your server checks. No e-mail, no real name |
| `ad_mediation_set_verbose(on)` | The SDK writes a lot into the log |
| `ad_mediation_set_extra_parameter(name, value)` | Special settings from AppLovin's documentation |
| `ad_mediation_show_debugger([creative])` | The SDK's test screen. `true`: the one to report a bad ad |
| `ad_mediation_get_version()`, `ad_mediation_get_sdk_version()` | Versions |

Options of `ad_mediation_start`, all optional: `sdk_key`, `user_id`, `muted`, `verbose`, `test_devices` (an array of
advertising IDs that get test ads), `ad_units` (an array: only these are prepared), `extra_parameters` (a struct),
`has_user_consent`, `do_not_sell`, `consent_flow: { privacy_url, terms_url, show_in_gdpr, pretend_europe }`. `pretend_europe` is
for tests. An unknown name is an error, so a typing mistake does not stay hidden.

**Privacy**

| Function | What it does |
|---|---|
| `ad_mediation_set_consent(struct)` | Takes `{ ready, has_user_consent, do_not_sell }`, such as GMUMP's `ump_for_applovin()`. `false`: no answer yet |
| `ad_mediation_set_has_user_consent(yes)` | Did the player agree to personal ads? |
| `ad_mediation_set_do_not_sell(yes)` | "Do not sell or share my data" (USA) |
| `ad_mediation_get_privacy()` | `{ has_user_consent, do_not_sell, european_form, has_form }`: 1 yes, 0 no, -1 not set |
| `ad_mediation_show_consent_form([callback])` | Opens the form of the SDK's own consent flow again |

**Ads**

| Function | What it does |
|---|---|
| `ad_mediation_create(format, [ad_unit], [options])` | Makes an ad and loads it. Gives a number, or -1 (the log says why). One full-screen ad per ad unit: a second call gives the same number |
| `ad_mediation_load(ad)` | Loads by hand: with `auto_load: false`, or to try again now |
| `ad_mediation_is_ready(ad)` | Can it be shown? |
| `ad_mediation_show(ad, [placement], [custom_data], [on_closed])` | Shows it. Gives `AdMediationError.None` or the reason. `on_closed(result)`, for full-screen ads, once: `success, rewarded, reward_label, reward_amount, ad, code, code_name, message` |
| `ad_mediation_hide(ad)` | Banners and MRECs |
| `ad_mediation_destroy(ad)` | Frees it. An ad that is open goes when the player closes it |
| `ad_mediation_exists(ad)`, `ad_mediation_get_state(ad)`, `ad_mediation_get_info(ad)` | Is it there, what does it do, what was loaded |
| `ad_mediation_is_showing()` | Is a full-screen ad open? |
| `ad_mediation_set_app_open_on_return(ad, [min_seconds])` | Shows an app open ad when the player comes back. `0` as ad: no more |
| `ad_mediation_get_default_ad_unit(format)` | The ad unit ID in the options |

Options of `ad_mediation_create`: `auto_load` (true), `auto_retry` (true), `extra_parameters`. Banners and MRECs also:
`position`, `offset_x`, `offset_y`, `safe_area` (true: keeps clear of cameras and round corners), `adaptive` (banners: true, as
wide as the safe area and as high as fits best; false: 320 x 50, on tablets 728 x 90), `width` (pixels), `max_height` (pixels: lets
an ad be up to so high), `background` (a colour), `placement`, `custom_data`, `show` (true: shown from the start).

**Places** (banners and MRECs)

| Function | What it does |
|---|---|
| `ad_mediation_set_position(ad, position, [offset_x], [offset_y])` | An edge, a corner or the middle. It stays there when the phone is turned |
| `ad_mediation_set_position_xy(ad, x, y)` | The top left corner, in pixels of the screen |
| `ad_mediation_get_rect(ad)` | `{ x, y, width, height }` in pixels and `{ x1, y1, x2, y2 }` from 0 to 1 of the screen |
| `ad_mediation_set_auto_refresh(ad, on)` | Does it fetch new ads by itself? |
| `ad_mediation_get_banner_height([width])` | How high an adaptive banner will be, in pixels |
| `ad_mediation_get_screen()` | `{ width, height, density, left, top, right, bottom, tablet }` |

**Revenue**: `ad_mediation_revenue_for_adjust(event, [into], [with_fake])`,
`ad_mediation_revenue_for_appsflyer(event, [with_fake])`, `ad_mediation_revenue_for_gameanalytics(event, [with_fake])`. See part 8.

**Fake ads**

| Function | What it does |
|---|---|
| `ad_mediation_fake_enable(on)` | On or off by hand. `false` on Android and iOS, always |
| `ad_mediation_fake_setup(struct)` | `start_seconds, load_seconds, show_seconds, refresh_seconds, network, fail_loads, fail_shows, revenue, reward_label, reward_amount, country, left, top, right, bottom` |
| `ad_mediation_fake_press(what, [ad])` | `AdMediationFakePress.Click`, `.Close` or `.Finish` (the countdown ends), for automatic tests |
| `ad_mediation_fake_leave(seconds)` | As if the player had left the game |

**Names** for logs: `ad_mediation_event_name`, `ad_mediation_format_name`, `ad_mediation_state_name`, `ad_mediation_error_name`.

## 10. Events, states and errors

Every event has every field: `type, type_name, ad, format, format_name, ad_unit, placement, custom_data, network,
network_placement, creative, dsp, latency` (seconds)`, revenue, currency, precision, reward_label, reward_amount, code, code_name,
message, network_code, network_message, retry_in, away, fake`.

| `AdMediationEvent` | When |
|---|---|
| `Started` | The SDK has started |
| `Loaded`, `LoadFailed` | `retry_in`: seconds until the next try |
| `Shown`, `ShowFailed`, `Hidden` | For banners: your own calls of show and hide |
| `Clicked` | |
| `Reward` | `reward_label`, `reward_amount` as in the dashboard |
| `Revenue` | One shown ad and what it earned |
| `Expanded`, `Collapsed` | A banner opened to the whole screen, and closed |
| `Reloaded` | A full-screen ad got too old before it was shown, and there is a new one |
| `Background`, `Foreground` | The player left the game and came back; `away` = seconds |

`AdMediationState`: `None` (no such ad), `Idle`, `Waiting` (for the start or the next try), `Loading`, `Ready`, `Showing`.

| `AdMediationError` | Meaning |
|---|---|
| `NoFill` 204 | No network has an ad now. Normal |
| `NoNetwork` -1009, `Network` -1000, `NetworkTimeout` -1001 | The connection |
| `AdLoadFailed` -5001, `InvalidAdUnit` -5603 | The ad unit ID is wrong, or not of this app or kind |
| `NotReady` -24, `AlreadyShowing` -23 | |
| `NotStarted`, `StartTimeout`, `NoSdkKey` | About `ad_mediation_start` |
| `NoAdUnit` | You gave no ad unit, and the option for it is empty |
| `NotSupported` | No ads on this platform |
| `Destroyed`, `WrongFormat`, `InvalidArgument`, `NoActivity`, `SdkError`, `Unspecified` | Read `message` |

Other numbers come from the SDK as they are (`code_name` is `Other`). `network_code` and `network_message` are the ad
network's own.

## 11. When something does not work

- **`NoSdkKey`:** the option *SDK key* is empty.
- **The start never answers:** you get `StartTimeout` after 30 seconds. Look at the log with `verbose: true`: a wrong key is told
  there. The ads load as soon as the SDK starts later.
- **Only `NoFill` or `InvalidAdUnit`:** new ad units need a while. Open `ad_mediation_show_debugger()`.
- **The game stops at once with a Google network on:** the AdMob app ID is missing. See part 5.
- **The iOS build says a pod was not found:** run `pod repo update` on the Mac.
- **The simulator build fails in `IronSourceAdQualitySDK`:** that library of LevelPlay has no part for the simulator of Macs with
  Apple chips. Build for an iPhone.
- **The iOS build says two keys in Info.plist:** two extensions write the same entry. See part 6.
