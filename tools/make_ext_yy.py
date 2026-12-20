"""Writes extensions/GMAdMediation/GMAdMediation.yy: the options and what they put into Gradle, the Podfile, the manifest
and Info.plist. The function list is extgen's: it is kept as it is.
Run before the first extgen run and when the options, networks or versions change:  python tools/make_ext_yy.py"""
import json, os, re, sys, uuid
sys.dont_write_bytecode = True
from networks import NETWORKS

N = "GMAdMediation"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YY = os.path.join(ROOT, "source", N + "_gml", "extensions", N, N + ".yy")
SDK_ANDROID, SDK_IOS = "13.7.1", "13.7.1"
UMP_ANDROID, UMP_IOS = "4.0.0", "3.1.0"
MOBILE = 4 | 8          # iOS, Android: nothing goes into a desktop or web build

old = {}
if os.path.exists(YY):
    old = json.loads(re.sub(r",(\s*[}\]])", r"\1", open(YY, encoding="utf-8").read()))
funcs = next((f["functions"] for f in old.get("files", []) if f["filename"] == N + ".ext"), [])
SKAN = [l.strip() for l in open(os.path.join(ROOT, "tools", "skadnetwork_ids.txt"), encoding="utf-8") if l.strip() and l[0] != "#"]

BOOL, STRING, LABEL, LIST = 0, 2, 5, 6


def opt(name, kind, default, display, desc="", items=()):
    return {"$GMExtensionOption": "", "%Name": name, "defaultValue": default, "description": desc, "displayName": display,
            "exportToINI": False, "extensionId": None, "guid": str(uuid.uuid5(uuid.NAMESPACE_URL, "gmadmediation-option-" + name)),
            "hidden": False, "listItems": list(items), "name": name, "optType": kind, "resourceType": "GMExtensionOption",
            "resourceVersion": "2.0"}


def label(name, text):
    return opt("__label_" + name, LABEL, "", text)


options = [
    label("account", "YOUR ACCOUNT"),
    opt("SdkKey", STRING, "", "SDK key", "From AppLovin's dashboard: Account > General > Keys. The same for Android and iOS. Not the report key or the management key."),
]
for p, title in (("Android", "ANDROID AD UNITS"), ("iOS", "IOS AD UNITS")):
    options.append(label("units_" + p, title))
    for f, shown in (("Banner", "Banner"), ("Mrec", "MREC"), ("Interstitial", "Interstitial"), ("Rewarded", "Rewarded"), ("AppOpen", "App open")):
        options.append(opt(p + f, STRING, "", shown + " ad unit ID", "From MAX > Ad Units in the dashboard. Empty: give it to ad_mediation_create."))
options += [
    label("test", "TEST ADS ON COMPUTERS AND IN THE BROWSER"),
    opt("FakeAds", LIST, "Run from the IDE", "Fake test ads", "Windows, macOS, Linux and HTML5 have no AppLovin SDK: simple fake ads take its place. "
        "'Run from the IDE': not in a game that you export. Never on Android and iOS.", ("Run from the IDE", "Always", "Never")),
    label("privacy", "PRIVACY"),
    opt("ConsentFlow", BOOL, "False", "Add Google's consent form (UMP)", "For the SDK's own consent flow (the consent_flow option of ad_mediation_start). "
        "Leave it off when another extension asks for consent, such as GMUMP."),
    opt("AndroidRemoveAdId", BOOL, "False", "Android: remove the advertising ID permission", "Takes com.google.android.gms.permission.AD_ID out of the game. Ads then earn less."),
    opt("iOSWriteTrackingText", BOOL, "False", "iOS: write the tracking text", "Writes NSUserTrackingUsageDescription to Info.plist. Needed when anything in the game asks "
        "Apple's tracking question, such as the consent flow. Off when another extension writes it."),
    opt("iOSTrackingText", STRING, "This uses device info for more personalized ads and content.", "iOS: tracking text", "Shown by Apple's tracking question."),
    opt("iOSWriteSkAdNetworks", BOOL, "True", "iOS: write the SKAdNetwork IDs", f"Writes SKAdNetworkItems ({len(SKAN)} ad networks, AppLovin's list) to Info.plist. "
        "Off when another extension writes it, such as GMEXT-AdMob or GMEXT-LevelPlay."),
    label("versions", "VERSIONS OF THE APPLOVIN SDK"),
    opt("SdkVersionAndroid", STRING, SDK_ANDROID, "Android version", "Gradle takes the newest version that anything in the game asks for."),
    opt("SdkVersioniOS", STRING, SDK_IOS, "iOS version", "CocoaPods wants one version for the whole game. Beside another extension with an AppLovin adapter, write the version that adapter needs."),
    label("admob", "ADMOB APP ID (needed with Google AdMob, Google Ad Manager or the consent form)"),
    opt("WriteAdMobAppId", BOOL, "False", "Write the AdMob app ID", "Without this ID Google's library stops the game at the start. Off when another extension writes it, such as GMEXT-AdMob or GMUMP."),
    opt("AndroidAdMobAppId", STRING, "ca-app-pub-3940256099942544~3347511713", "Android app ID", "From AdMob: ca-app-pub-...~... The default is Google's public sample, for tests only."),
    opt("iOSAdMobAppId", STRING, "ca-app-pub-3940256099942544~1458002511", "iOS app ID", "From AdMob: ca-app-pub-...~... The default is Google's public sample, for tests only."),
    label("networks", "MORE AD NETWORKS (set each one up in the dashboard too)"),
]
for key, shown, _, va, _, vi, _ in NETWORKS:
    options += [opt("Net" + key, BOOL, "False", shown, "Adds AppLovin's adapter and the network's own SDK to the game."),
                opt("Net" + key + "Android", STRING, va, "      Android version", "The version of AppLovin's adapter."),
                opt("Net" + key + "iOS", STRING, vi, "      iOS version", "The version of AppLovin's adapter.")]
O = "${YYEXTOPT_" + N + "_"


def when(option, text):
    return f"<toExpand condition='{O}{option}}}'>\n{text}\n</toExpand>\n"


gradle = f"implementation 'com.applovin:applovin-sdk:{O}SdkVersionAndroid}}'\n" + when("ConsentFlow", f"implementation 'com.google.android.ump:user-messaging-platform:{UMP_ANDROID}'")
repos, pods = "", f"pod 'AppLovinSDK', '{O}SdkVersioniOS}}'\n" + when("ConsentFlow", f"pod 'GoogleUserMessagingPlatform', '{UMP_IOS}'")
for key, _, aa, _, pod, _, repo in NETWORKS:
    gradle += when("Net" + key, f"implementation 'com.applovin.mediation:{aa}:{O}Net{key}Android}}'")
    pods += when("Net" + key, f"pod '{pod}', '{O}Net{key}iOS}}'")
    if repo: repos += when("Net" + key, f"maven {{ url '{repo}' }}")
android = f"""
<YYAndroidTopLevelGradleAllprojectsRepositories>
{repos}</YYAndroidTopLevelGradleAllprojectsRepositories>

<YYAndroidGradleDependencies>
{gradle}</YYAndroidGradleDependencies>

<YYAndroidManifestManifestInject>
{when("AndroidRemoveAdId", '<uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove"/>')}</YYAndroidManifestManifestInject>

<YYAndroidManifestApplicationInject>
{when("WriteAdMobAppId", f'<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="{O}AndroidAdMobAppId}}"/>')}</YYAndroidManifestApplicationInject>
"""
skan = "<key>SKAdNetworkItems</key>\n<array>\n" + "\n".join(f"<dict><key>SKAdNetworkIdentifier</key><string>{i}</string></dict>" for i in SKAN) + "\n</array>"
ios = f"""
<YYIosCocoaPods>
{pods}</YYIosCocoaPods>

<YYIosPlist>
{when("WriteAdMobAppId", f"<key>GADApplicationIdentifier</key>{chr(10)}<string>{O}iOSAdMobAppId}}</string>")}{when("iOSWriteTrackingText", f"<key>NSUserTrackingUsageDescription</key>{chr(10)}<string>{O}iOSTrackingText}}</string>")}{when("iOSWriteSkAdNetworks", skan)}</YYIosPlist>
"""


def fw(name, weak=False):
    return {"$GMExtensionFrameworkEntry": "", "%Name": name, "embed": 0, "name": name, "resourceType": "GMExtensionFrameworkEntry",
            "resourceVersion": "2.0", "weakReference": weak}


d = {
    "$GMExtension": "", "%Name": N, "androidactivityinject": None, "androidclassname": N,
    "androidcodeinjection": android.replace("\n", "\r\n"), "androidinject": None, "androidmanifestinject": None,
    "androidPermissions": ["android.permission.INTERNET", "android.permission.ACCESS_NETWORK_STATE"], "androidProps": True,
    "androidsourcedir": "", "author": "Kaguva Games", "classname": N, "copyToTargets": MOBILE,
    "description": "Ads from many networks for Android and iOS; works with AppLovin MAX. Not made or endorsed by AppLovin.",
    "exportToGame": True, "extensionVersion": "1.0.0",
    "files": [{"$GMExtensionFile": "v1", "%Name": "", "constants": [], "copyToTargets": MOBILE, "filename": N + ".ext", "final": "",
               "functions": funcs, "init": "", "kind": 4, "name": "", "origname": "", "ProxyFiles": [],
               "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False}],
    "gradleinject": None, "hasConvertedCodeInjection": True, "helpfile": "", "HTML5CodeInjection": "", "html5Props": False,
    "IncludedResources": [], "installdir": "", "iosCocoaPodDependencies": "", "iosCocoaPods": "",
    "ioscodeinjection": ios.replace("\n", "\r\n"), "iosdelegatename": "", "iosplistinject": "", "iosProps": True,
    "iosSystemFrameworkEntries": [fw("UIKit.framework"), fw("AppTrackingTransparency.framework", True)],
    "iosThirdPartyFrameworkEntries": [fw(N + ".xcframework")],
    "license": "", "maccompilerflags": "", "maclinkerflags": "", "macsourcedir": "", "name": N, "options": options,
    "optionsFile": "options.json", "packageId": "", "parent": {"name": N, "path": "folders/" + N + ".yy"}, "productId": "",
    "resourceType": "GMExtension", "resourceVersion": "2.0", "sourcedir": "", "supportedTargets": -1, "tvosclassname": None,
    "tvosCocoaPodDependencies": "", "tvosCocoaPods": "", "tvoscodeinjection": "", "tvosdelegatename": None,
    "tvosmaccompilerflags": "", "tvosmaclinkerflags": "", "tvosplistinject": None, "tvosProps": False,
    "tvosSystemFrameworkEntries": [], "tvosThirdPartyFrameworkEntries": [],
}
with open(YY, "w", encoding="utf-8", newline="\n") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
print("wrote", YY, len(funcs), "functions", len(options), "options")
