// GMAdMediation on iOS: the AppLovin MAX SDK (the pod AppLovinSDK). The contract is in spec.gmidl.
// The SDK is only touched on the main thread. GMFunction::call only queues the call: the game gets it in its next frame.

#pragma clang diagnostic ignored "-Wgnu-conditional-omitted-operand" // a ?: b
#import "GMAdMediation_ios.h"

#import <AppLovinSDK/AppLovinSDK.h>
#import <UIKit/UIKit.h>

#include <mutex>
#include <string>

using gm::wire::GMFunction;

namespace
{
    enum : int { kBanner = 1, kMrec = 2, kInterstitial = 3, kRewarded = 4, kAppOpen = 5 };
    enum : int { kNoScreen = -5, kNotReady = -24, kSdkError = -100 };
    constexpr NSInteger kAppLovinVendor = 1301; // AppLovin's number in the IAB's list of companies

    std::mutex gMutex;
    GMFunction gListener;

    std::string toStd(NSString* s)
    {
        const char* c = s.UTF8String;
        return c ? std::string(c) : std::string();
    }

    NSString* toNS(std::string_view s)
    {
        NSString* r = [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding];
        return r ? r : @"";
    }

    NSDictionary* parse(std::string_view s)
    {
        id o = [NSJSONSerialization JSONObjectWithData:[toNS(s) dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
        return [o isKindOfClass:NSDictionary.class] ? o : @{};
    }

    std::string json(NSDictionary* d)
    {
        NSData* data = [NSJSONSerialization isValidJSONObject:d] ? [NSJSONSerialization dataWithJSONObject:d options:0 error:nil] : nil;
        return data ? std::string(static_cast<const char*>(data.bytes), data.length) : std::string("{}");
    }

    NSString* text(NSDictionary* d, NSString* k) { id v = d[k]; return [v isKindOfClass:NSString.class] ? v : @""; }
    BOOL flag(NSDictionary* d, NSString* k) { id v = d[k]; return [v respondsToSelector:@selector(boolValue)] && [v boolValue]; }

    void emit(const char* kind, int ad, NSDictionary* data)
    {
        GMFunction f;
        { std::lock_guard<std::mutex> lock(gMutex); f = gListener; }
        if (f) f.call(std::string(kind), static_cast<double>(ad), json(data));
    }

    NSMutableDictionary* withError(NSMutableDictionary* d, NSInteger code, NSString* message, NSInteger netCode, NSString* netMessage)
    {
        d[@"code"] = @(code); d[@"message"] = message ?: @"";
        d[@"network_code"] = @(netCode); d[@"network_message"] = netMessage ?: @"";
        return d;
    }

    // Always queued, also from the main thread: calls stay in the order the game made them
    void onMain(dispatch_block_t work) { dispatch_async(dispatch_get_main_queue(), work); }

    template <typename F> auto fromMain(F f) -> decltype(f())
    {
        if (NSThread.isMainThread) return f();
        __block decltype(f()) result{};
        dispatch_sync(dispatch_get_main_queue(), ^{ result = f(); });
        return result;
    }

    UIWindow* window()
    {
        UIWindow* any = nil;
        for (UIScene* s in UIApplication.sharedApplication.connectedScenes)
        {
            if (![s isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow* w in ((UIWindowScene*)s).windows) { if (w.isKeyWindow) return w; if (!any && w.rootViewController) any = w; }
        }
        if (any) return any;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow* w in UIApplication.sharedApplication.windows) if (w.rootViewController) return w;
#pragma clang diagnostic pop
        return nil;
    }

    UIView* gameView() { return window().rootViewController.view; }
    CGFloat density() { UIWindow* w = window(); CGFloat s = w ? w.screen.scale : UIScreen.mainScreen.scale; return s > 0 ? s : 1; }
    BOOL tablet() { return UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad; }
}

// ---------------------------------------------------------------------------------------------------------------- an ad

@interface GMAdMediationEntry : NSObject <MARewardedAdDelegate, MAAdViewAdDelegate, MAAdRevenueDelegate, MAAdExpirationDelegate>
@property (nonatomic) BOOL displayed;
@property(nonatomic) int ad;
@property(nonatomic) int format;
@property(nonatomic, copy) NSString* unit;
@property(nonatomic) BOOL dead;
@property(nonatomic, strong) MAInterstitialAd* interstitial;
@property(nonatomic, strong) MARewardedAd* rewarded;
@property(nonatomic, strong) MAAppOpenAd* appOpen;
@property(nonatomic, strong) MAAdView* view;
@property(nonatomic) BOOL refreshing;
@end

@implementation GMAdMediationEntry

- (BOOL)isView { return self.format == kBanner || self.format == kMrec; }

- (NSMutableDictionary*)info:(MAAd*)ad
{
    NSMutableDictionary* o = [NSMutableDictionary dictionary];
    o[@"unit"] = self.unit;
    if (!ad) return o;
    o[@"format"] = ad.format.label ?: @"";
    o[@"network"] = ad.networkName ?: @"";
    o[@"network_placement"] = ad.networkPlacement ?: @"";
    o[@"placement"] = ad.placement ?: @"";
    o[@"creative"] = ad.creativeIdentifier ?: @"";
    o[@"width"] = @(ad.size.width);
    o[@"height"] = @(ad.size.height);
    o[@"revenue"] = isfinite(ad.revenue) ? @(ad.revenue) : @(-1);
    o[@"precision"] = ad.revenuePrecision ?: @"";
    o[@"latency"] = @(round(ad.requestLatency * 1000));
    o[@"dsp"] = ad.DSPName ?: @"";
    return o;
}

- (void)send:(const char*)kind data:(NSDictionary*)data { if (!self.dead) emit(kind, self.ad, data); }

- (void)didLoadAd:(MAAd*)ad { [self send:"loaded" data:[self info:ad]]; }
- (void)didFailToLoadAdForAdUnitIdentifier:(NSString*)adUnitIdentifier withError:(MAError*)e
{
    [self send:"load_failed" data:withError([self info:nil], e.code, e.message, e.mediatedNetworkErrorCode, e.mediatedNetworkErrorMessage)];
}
// a banner's "shown" and "hidden" come from the game's own calls
- (void)didDisplayAd:(MAAd*)ad { self.displayed = YES; if (!self.isView) [self send:"shown" data:[self info:ad]]; }
- (void)didHideAd:(MAAd*)ad { self.displayed = NO; if (!self.isView) [self send:"hidden" data:[self info:ad]]; }
- (void)didClickAd:(MAAd*)ad { [self send:"clicked" data:[self info:ad]]; }
- (void)didFailToDisplayAd:(MAAd*)ad withError:(MAError*)e
{
    self.displayed = NO;
    [self send:"show_failed" data:withError([self info:ad], e.code, e.message, e.mediatedNetworkErrorCode, e.mediatedNetworkErrorMessage)];
}
- (void)didRewardUserForAd:(MAAd*)ad withReward:(MAReward*)reward
{
    NSMutableDictionary* o = [self info:ad];
    o[@"label"] = reward.label ?: @"";
    o[@"amount"] = @(reward.amount);
    [self send:"reward" data:o];
}
- (void)didPayRevenueForAd:(MAAd*)ad { [self send:"revenue" data:[self info:ad]]; }
- (void)didReloadExpiredAd:(MAAd*)expiredAd withNewAd:(MAAd*)newAd { [self send:"reloaded" data:[self info:newAd]]; }
- (void)didExpandAd:(MAAd*)ad { [self send:"expanded" data:[self info:ad]]; }
- (void)didCollapseAd:(MAAd*)ad { [self send:"collapsed" data:[self info:ad]]; }

- (void)createAdaptive:(int)adaptive width:(int)width maxHeight:(int)maxHeight extra:(NSDictionary*)extra
{
    switch (self.format)
    {
        case kInterstitial:
            self.interstitial = [[MAInterstitialAd alloc] initWithAdUnitIdentifier:self.unit];
            self.interstitial.delegate = self; self.interstitial.revenueDelegate = self; self.interstitial.expirationDelegate = self;
            break;
        case kRewarded:
            self.rewarded = [MARewardedAd sharedWithAdUnitIdentifier:self.unit];
            self.rewarded.delegate = self; self.rewarded.revenueDelegate = self; self.rewarded.expirationDelegate = self;
            break;
        case kAppOpen:
            self.appOpen = [[MAAppOpenAd alloc] initWithAdUnitIdentifier:self.unit];
            self.appOpen.delegate = self; self.appOpen.revenueDelegate = self; self.appOpen.expirationDelegate = self;
            break;
        default:
        {
            if (adaptive == 0)
                self.view = [[MAAdView alloc] initWithAdUnitIdentifier:self.unit
                                                              adFormat:self.format == kMrec ? MAAdFormat.mrec : (tablet() ? MAAdFormat.leader : MAAdFormat.banner)];
            else
            {
                CGFloat s = density();
                MAAdViewConfiguration* c = [MAAdViewConfiguration configurationWithBuilderBlock:^(MAAdViewConfigurationBuilder* b) {
                    b.adaptiveType = adaptive == 1 ? MAAdViewAdaptiveTypeAnchored : MAAdViewAdaptiveTypeInline;
                    b.adaptiveWidth = width / s;
                    if (adaptive == 2 && maxHeight > 0) b.inlineMaximumHeight = maxHeight / s;
                }];
                self.view = [[MAAdView alloc] initWithAdUnitIdentifier:self.unit adFormat:self.format == kMrec ? MAAdFormat.mrec : MAAdFormat.banner configuration:c];
            }
            self.view.delegate = self; self.view.revenueDelegate = self;
            self.view.hidden = YES;
            // no new ads while nobody sees it: refresh starts with the first show
            [self.view setExtraParameterForKey:@"allow_pause_auto_refresh_immediately" value:@"true"];
            [self.view stopAutoRefresh];
        }
    }
    id target = self.interstitial ? (id)self.interstitial : self.rewarded ? (id)self.rewarded : self.appOpen ? (id)self.appOpen : (id)self.view;
    for (NSString* k in extra) [target setExtraParameterForKey:k value:[NSString stringWithFormat:@"%@", extra[k]]];
}

- (void)load
{
    [self.interstitial loadAd]; [self.rewarded loadAd]; [self.appOpen loadAd]; [self.view loadAd];
}

- (BOOL)ready { return self.interstitial.ready || self.rewarded.ready || self.appOpen.ready; }

- (int)state
{
    // SDK 13.5.0 and older do not have these two properties, and a game may use such a version (beside GMEXT-AdMob)
    BOOL loading = NO, showing = self.displayed;
    if ([MAInterstitialAd instancesRespondToSelector:@selector(isShowing)])
    {
        loading = self.interstitial.loading || self.rewarded.loading || self.appOpen.loading;
        showing = self.interstitial.showing || self.rewarded.showing || self.appOpen.showing;
    }
    return (self.ready ? 1 : 0) | (loading ? 2 : 0) | (showing ? 4 : 0);
}

- (void)showPlacement:(NSString*)placement custom:(NSString*)custom
{
    if (!window().rootViewController) { [self send:"show_failed" data:withError([self info:nil], kNoScreen, @"The game has no window now", 0, @"")]; return; }
    if (!self.ready) { [self send:"show_failed" data:withError([self info:nil], kNotReady, @"The ad is not ready", 0, @"")]; return; }
    NSString* p = placement.length ? placement : nil;
    NSString* c = custom.length ? custom : nil;
    [self.interstitial showAdForPlacement:p customData:c];
    [self.rewarded showAdForPlacement:p customData:c];
    [self.appOpen showAdForPlacement:p customData:c];
}

- (void)layout:(CGRect)px visible:(BOOL)visible refresh:(BOOL)refresh
{
    UIView* parent = gameView();
    if (!self.view || !parent) return;
    if (self.view.superview != parent) { [self.view removeFromSuperview]; [parent addSubview:self.view]; }
    CGFloat s = density();
    self.view.frame = CGRectMake(px.origin.x / s, px.origin.y / s, MAX(1, px.size.width / s), MAX(1, px.size.height / s));
    self.view.hidden = !visible;
    if (visible) [parent bringSubviewToFront:self.view];
    if (refresh != self.refreshing)
    {
        self.refreshing = refresh;
        if (refresh) [self.view startAutoRefresh]; else [self.view stopAutoRefresh];
    }
}

- (void)destroy
{
    self.dead = YES;
    self.interstitial.delegate = nil; self.interstitial.revenueDelegate = nil; self.interstitial.expirationDelegate = nil;
    // the SDK keeps one rewarded ad per ad unit: a new entry may already use it
    if (self.rewarded.delegate == self) { self.rewarded.delegate = nil; self.rewarded.revenueDelegate = nil; self.rewarded.expirationDelegate = nil; }
    self.appOpen.delegate = nil; self.appOpen.revenueDelegate = nil; self.appOpen.expirationDelegate = nil;
    if (self.view)
    {
        [self.view stopAutoRefresh];
        [self.view removeFromSuperview];
        self.view.delegate = nil; self.view.revenueDelegate = nil;
    }
    self.interstitial = nil; self.rewarded = nil; self.appOpen = nil; self.view = nil;
}

@end

// --------------------------------------------------------------------------------------------------------- the extension

@implementation GMAdMediation
{
    NSMutableDictionary<NSNumber*, GMAdMediationEntry*>* _ads; // main thread
    NSString* _screen;                                         // main thread: the last one sent
    BOOL _watching;
    NSDate* _leftAt;
}

- (NSMutableDictionary<NSNumber*, GMAdMediationEntry*>*)ads
{
    if (!_ads) _ads = [NSMutableDictionary dictionary];
    return _ads;
}

- (NSString*)measure
{
    UIView* v = gameView();
    CGFloat s = density();
    CGSize size = v ? v.bounds.size : UIScreen.mainScreen.bounds.size;
    UIEdgeInsets in = v ? v.safeAreaInsets : UIEdgeInsetsZero;
    return toNS(json(@{ @"width": @(round(size.width * s)), @"height": @(round(size.height * s)), @"density": @(s), @"left": @(round(in.left * s)),
        @"top": @(round(in.top * s)), @"right": @(round(in.right * s)), @"bottom": @(round(in.bottom * s)), @"tablet": @(tablet()) }));
}

// UIKit tells only the views themselves when their size or safe area changes: look twice a second, it costs nothing
- (void)watch
{
    if (_watching) return;
    _watching = YES;
    NSTimer* t = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer*) {
        NSString* now = [self measure];
        if ([now isEqualToString:self->_screen]) return;
        self->_screen = now;
        emit("screen", 0, @{});
    }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
    NSNotificationCenter* n = NSNotificationCenter.defaultCenter;
    [n addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*) {
        self->_leftAt = NSDate.date;
        emit("background", 0, @{});
    }];
    [n addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*) {
        if (!self->_leftAt) return; // it was only a system question or the control centre
        NSTimeInterval away = -self->_leftAt.timeIntervalSinceNow;
        self->_leftAt = nil;
        emit("foreground", 0, @{ @"away": @(MAX(0, away)) });
    }];
}

- (void)__ad_mediation_sdk_set_listener:(GMFunction)callback
{
    { std::lock_guard<std::mutex> lock(gMutex); gListener = callback; }
    onMain(^{ [self watch]; });
}

- (void)__ad_mediation_sdk_start:(std::string_view)config
{
    NSDictionary* o = parse(config);
    onMain(^{
        @try
        {
            ALSdkSettings* s = ALSdk.shared.settings;
            s.muted = flag(o, @"muted");
            s.verboseLoggingEnabled = flag(o, @"verbose");
            if (text(o, @"user_id").length) s.userIdentifier = text(o, @"user_id");
            NSDictionary* extra = o[@"extra"];
            if ([extra isKindOfClass:NSDictionary.class]) for (NSString* k in extra) [s setExtraParameterForKey:k value:[NSString stringWithFormat:@"%@", extra[k]]];
            NSDictionary* flow = o[@"consent_flow"];
            if ([flow isKindOfClass:NSDictionary.class] && flag(flow, @"enabled"))
            {
                ALTermsAndPrivacyPolicyFlowSettings* f = s.termsAndPrivacyPolicyFlowSettings;
                f.enabled = YES;
                f.privacyPolicyURL = [NSURL URLWithString:text(flow, @"privacy_url")];
                if (text(flow, @"terms_url").length) f.termsOfServiceURL = [NSURL URLWithString:text(flow, @"terms_url")];
                f.showTermsAndPrivacyPolicyAlertInGDPR = flag(flow, @"show_in_gdpr");
                if (flag(flow, @"pretend_europe")) f.debugUserGeography = ALConsentFlowUserGeographyGDPR;
            }
            NSArray* (^strings)(NSString*) = ^NSArray*(NSString* k) {
                NSMutableArray* a = [NSMutableArray array];
                if ([o[k] isKindOfClass:NSArray.class]) for (id v in o[k]) if ([v isKindOfClass:NSString.class] && [v length]) [a addObject:v];
                return a;
            };
            ALSdkInitializationConfiguration* c = [ALSdkInitializationConfiguration configurationWithSdkKey:text(o, @"key")
                                                                                              builderBlock:^(ALSdkInitializationConfigurationBuilder* b) {
                b.mediationProvider = ALMediationProviderMAX;
                b.pluginVersion = text(o, @"plugin_version");
                if (strings(@"test_devices").count) b.testDeviceAdvertisingIdentifiers = strings(@"test_devices");
                if (strings(@"ad_units").count) b.adUnitIdentifiers = strings(@"ad_units");
            }];
            [ALSdk.shared initializeWithConfiguration:c completionHandler:^(ALSdkConfiguration* r) {
                int geography = r.consentFlowUserGeography == ALConsentFlowUserGeographyGDPR ? 1 : r.consentFlowUserGeography == ALConsentFlowUserGeographyOther ? 2 : 0;
                emit("started", 0, @{ @"country": r.countryCode ?: @"", @"geography": @(geography), @"tracking": @(r.appTrackingTransparencyStatus), @"test_mode": @(r.testModeEnabled) });
            }];
        }
        @catch (NSException* e) { emit("started_failed", 0, withError([NSMutableDictionary dictionary], kSdkError, e.reason, 0, @"")); }
    });
}

- (bool)__ad_mediation_sdk_is_started { return fromMain([] { return static_cast<bool>(ALSdk.shared.initialized); }); }

- (std::string)__ad_mediation_sdk_version { return toStd(ALSdk.version); }

- (void)__ad_mediation_sdk_set:(std::string_view)name value:(std::string_view)value
{
    NSString* n = toNS(name);
    NSString* v = toNS(value);
    onMain(^{
        ALSdkSettings* s = ALSdk.shared.settings;
        BOOL on = [v isEqualToString:@"1"];
        if ([n isEqualToString:@"muted"]) s.muted = on;
        else if ([n isEqualToString:@"verbose"]) s.verboseLoggingEnabled = on;
        else if ([n isEqualToString:@"creative_debugger"]) s.creativeDebuggerEnabled = on;
        else if ([n isEqualToString:@"user_id"]) s.userIdentifier = v;
        else if ([n isEqualToString:@"consent"]) [ALPrivacySettings setHasUserConsent:on];
        else if ([n isEqualToString:@"do_not_sell"]) [ALPrivacySettings setDoNotSell:on];
        else if ([n hasPrefix:@"extra:"]) [s setExtraParameterForKey:[n substringFromIndex:6] value:v];
    });
}

- (std::string)__ad_mediation_sdk_privacy
{
    return fromMain([] {
        NSNumber* vendor = [ALPrivacySettings tcfVendorConsentStatusForIdentifier:kAppLovinVendor];
        return json(@{ @"consent_set": @([ALPrivacySettings isUserConsentSet]), @"consent": @([ALPrivacySettings hasUserConsent]),
            @"do_not_sell_set": @([ALPrivacySettings isDoNotSellSet]), @"do_not_sell": @([ALPrivacySettings isDoNotSell]),
            @"vendor": vendor ? @(vendor.boolValue ? 1 : 0) : @(-1), @"has_form": @([ALSdk.shared.cmpService hasSupportedCMP]) });
    });
}

- (std::string)__ad_mediation_sdk_screen { return fromMain([self] { return toStd([self measure]); }); }

- (std::int32_t)__ad_mediation_sdk_adaptive_height:(std::int32_t)width
{
    return fromMain([width] {
        CGFloat s = density();
        return static_cast<std::int32_t>(round([MAAdFormat.banner adaptiveSizeForWidth:width / s].height * s));
    });
}

- (void)__ad_mediation_sdk_create:(std::int32_t)ad format:(std::int32_t)format ad_unit:(std::string_view)ad_unit adaptive:(std::int32_t)adaptive
                            width:(std::int32_t)width max_height:(std::int32_t)max_height extra:(std::string_view)extra
{
    NSString* unit = toNS(ad_unit);
    NSDictionary* e = parse(extra);
    onMain(^{
        [self.ads[@(ad)] destroy];
        GMAdMediationEntry* x = [[GMAdMediationEntry alloc] init];
        x.ad = ad; x.format = format; x.unit = unit;
        self.ads[@(ad)] = x;
        @try { [x createAdaptive:adaptive width:width maxHeight:max_height extra:e]; }
        @catch (NSException* ex) { [x send:"load_failed" data:withError([x info:nil], kSdkError, ex.reason, 0, @"")]; }
    });
}

- (void)__ad_mediation_sdk_load:(std::int32_t)ad { onMain(^{ [self.ads[@(ad)] load]; }); }

- (std::int32_t)__ad_mediation_sdk_state:(std::int32_t)ad
{
    return fromMain([self, ad] { GMAdMediationEntry* e = self.ads[@(ad)]; return static_cast<std::int32_t>(e ? [e state] : 0); });
}

- (void)__ad_mediation_sdk_show:(std::int32_t)ad placement:(std::string_view)placement custom_data:(std::string_view)custom_data
{
    NSString* p = toNS(placement);
    NSString* c = toNS(custom_data);
    onMain(^{
        GMAdMediationEntry* e = self.ads[@(ad)];
        @try { [e showPlacement:p custom:c]; }
        @catch (NSException* ex) { [e send:"show_failed" data:withError([e info:nil], kSdkError, ex.reason, 0, @"")]; }
    });
}

- (void)__ad_mediation_sdk_layout:(std::int32_t)ad left:(std::int32_t)left top:(std::int32_t)top width:(std::int32_t)width height:(std::int32_t)height
                          shown:(bool)shown refresh:(bool)refresh
{
    onMain(^{ [self.ads[@(ad)] layout:CGRectMake(left, top, width, height) visible:shown refresh:refresh]; });
}

- (void)__ad_mediation_sdk_view_options:(std::int32_t)ad placement:(std::string_view)placement custom_data:(std::string_view)custom_data color:(std::int32_t)color
{
    NSString* p = toNS(placement);
    NSString* c = toNS(custom_data);
    onMain(^{
        MAAdView* v = self.ads[@(ad)].view;
        v.placement = p.length ? p : nil;
        v.customData = c.length ? c : nil;
        // GameMaker's colours are blue, green, red
        v.backgroundColor = color < 0 ? UIColor.clearColor
            : [UIColor colorWithRed:(color & 255) / 255.0 green:((color >> 8) & 255) / 255.0 blue:((color >> 16) & 255) / 255.0 alpha:1];
    });
}

- (void)__ad_mediation_sdk_destroy:(std::int32_t)ad
{
    onMain(^{ [self.ads[@(ad)] destroy]; [self.ads removeObjectForKey:@(ad)]; });
}

- (void)__ad_mediation_sdk_show_debugger:(bool)creative
{
    onMain(^{ if (creative) [ALSdk.shared showCreativeDebugger]; else [ALSdk.shared showMediationDebugger]; });
}

- (void)__ad_mediation_sdk_show_consent_form
{
    onMain(^{
        [ALSdk.shared.cmpService showCMPForExistingUserWithCompletion:^(ALCMPError* e) {
            emit("consent_form", 0, @{ @"code": @(e ? e.code : 0), @"message": e.message ?: @"", @"form_code": @(e ? e.cmpCode : 0), @"form_message": e.cmpMessage ?: @"" });
        }];
    });
}

@end
