"""The ad networks that the extension's options can add: the adapters that AppLovin publishes, with the versions checked
on 2026-12-19 (docs: support.axon.ai, "Preparing mediated networks"). Used by make_ext_yy.py and the guide.
(option, name shown, Android adapter, version, iOS pod, version, extra Maven repository)"""
NETWORKS = [
    ("AdMob", "Google AdMob / bidding", "google-adapter", "25.6.0.0", "AppLovinMediationGoogleAdapter", "13.13.0.0", ""),
    ("AdManager", "Google Ad Manager", "google-ad-manager-adapter", "25.6.0.0", "AppLovinMediationGoogleAdManagerAdapter", "13.13.0.0", ""),
    ("BidMachine", "BidMachine", "bidmachine-adapter", "3.8.0.1", "AppLovinMediationBidMachineAdapter", "3.8.2.0.0", "https://artifactory.bidmachine.io/bidmachine"),
    ("Bigo", "BIGO Ads", "bigoads-adapter", "6.3.0.0", "AppLovinMediationBigoAdsAdapter", "6.2.0.0", ""),
    ("Chartboost", "Chartboost", "chartboost-adapter", "9.14.1.1", "AppLovinMediationChartboostAdapter", "9.14.2.0", "https://cboost.jfrog.io/artifactory/chartboost-ads/"),
    ("DTExchange", "DT Exchange (Fyber)", "fyber-adapter", "8.5.2.0", "AppLovinMediationFyberAdapter", "8.5.2.0", ""),
    ("InMobi", "InMobi", "inmobi-adapter", "11.6.0.0", "AppLovinMediationInMobiAdapter", "11.5.0.0", ""),
    ("IronSource", "ironSource", "ironsource-adapter", "9.8.0.0.0", "AppLovinMediationIronSourceAdapter", "9.8.0.0.0", "https://android-sdk.is.com/"),
    ("Liftoff", "Liftoff Monetize (Vungle)", "vungle-adapter", "7.8.1.0", "AppLovinMediationVungleAdapter", "7.8.0.0", ""),
    ("Meta", "Meta Audience Network", "facebook-adapter", "6.21.0.0", "AppLovinMediationFacebookAdapter", "6.22.1.0", ""),
    ("Mintegral", "Mintegral", "mintegral-adapter", "17.2.31.0", "AppLovinMediationMintegralAdapter", "8.1.9.0.0", "https://dl-maven-android.mintegral.com/repository/mbridge_android_sdk_oversea"),
    ("Moloco", "Moloco", "moloco-adapter", "4.15.0.0", "AppLovinMediationMolocoAdapter", "4.12.0.0", ""),
    ("Ogury", "Ogury", "ogury-presage-adapter", "6.4.0.0", "AppLovinMediationOguryPresageAdapter", "5.4.0.0", "https://maven.ogury.co"),
    ("Pangle", "Pangle (ByteDance)", "bytedance-adapter", "8.5.0.3.0", "AppLovinMediationByteDanceAdapter", "8.4.0.9.0", "https://artifact.bytedance.com/repository/pangle"),
    ("UnityAds", "Unity Ads", "unityads-adapter", "4.22.0.0", "AppLovinMediationUnityAdsAdapter", "4.22.0.0", ""),
    ("Verve", "Verve (HyBid)", "verve-adapter", "3.10.0.0", "AppLovinMediationVerveAdapter", "3.9.3.0", "https://verve.jfrog.io/artifactory/verve-gradle-release"),
    ("Yandex", "Yandex Ads", "yandex-adapter", "8.6.0.0", "AppLovinMediationYandexAdapter", "8.7.1.0", ""),
]
