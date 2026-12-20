package ${YYAndroidPackageName};

import ${YYAndroidPackageName}.GMExtWire.GMFunction;

import android.app.Activity;
import android.app.Application;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.DisplayMetrics;
import android.util.Log;
import android.view.DisplayCutout;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.FrameLayout;

import com.applovin.mediation.MaxAd;
import com.applovin.mediation.MaxAdExpirationListener;
import com.applovin.mediation.MaxAdFormat;
import com.applovin.mediation.MaxAdRevenueListener;
import com.applovin.mediation.MaxAdViewAdListener;
import com.applovin.mediation.MaxAdViewConfiguration;
import com.applovin.mediation.MaxError;
import com.applovin.mediation.MaxReward;
import com.applovin.mediation.MaxRewardedAdListener;
import com.applovin.mediation.ads.MaxAdView;
import com.applovin.mediation.ads.MaxAppOpenAd;
import com.applovin.mediation.ads.MaxInterstitialAd;
import com.applovin.mediation.ads.MaxRewardedAd;
import com.applovin.sdk.AppLovinMediationProvider;
import com.applovin.sdk.AppLovinPrivacySettings;
import com.applovin.sdk.AppLovinSdk;
import com.applovin.sdk.AppLovinSdkConfiguration;
import com.applovin.sdk.AppLovinSdkInitializationConfiguration;
import com.applovin.sdk.AppLovinSdkSettings;
import com.applovin.sdk.AppLovinSdkUtils;
import com.applovin.sdk.AppLovinTermsAndPrivacyPolicyFlowSettings;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

// GMAdMediation on Android: the AppLovin MAX SDK. The contract is in source/spec.gmidl. Every entry point runs on
// GameMaker's thread; the SDK's ads are only touched on Android's main thread. GMFunction.call only queues the call: the
// game gets it on its own thread, in the next frame (while a full-screen ad covers the game, when the ad is gone).
public class GMAdMediation extends GMAdMediationInternal {

    private static final String TAG = "GMAdMediation";
    private static final int BANNER = 1, MREC = 2, INTERSTITIAL = 3, REWARDED = 4, APP_OPEN = 5;
    private static final int APPLOVIN_VENDOR = 1301; // AppLovin's number in the IAB's list of companies
    private static final int NO_ACTIVITY = -5, NOT_READY = -24, SDK_ERROR = -100;
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private volatile GMFunction listener;
    private final Map<Integer, Entry> ads = new ConcurrentHashMap<>();
    private FrameLayout host;             // main thread: holds the banners, over the game
    private boolean watchingApp;
    private int startedActivities;
    private long leftAt;
    private volatile String screenJson = "";

    private interface Work { void run() throws Exception; }
    private interface AdWork { void run(Entry e) throws Exception; }

    // ------------------------------------------------------------------------------------------------------- helpers

    private static Activity activity() {
        Activity a = RunnerActivity.CurrentActivity;
        return (a == null || a.isFinishing() || a.isDestroyed()) ? null : a;
    }

    private static Context context() {
        Activity a = RunnerActivity.CurrentActivity;
        return a == null ? null : a.getApplicationContext();
    }

    private static void main(final String what, final Work work) {
        MAIN.post(() -> {
            try { work.run(); } catch (Throwable t) { Log.e(TAG, what + " failed", t); }
        });
    }

    private void withAd(final String what, final int ad, final AdWork work) {
        main(what, () -> { Entry e = ads.get(ad); if (e != null && !e.dead) work.run(e); });
    }

    private void emit(String kind, int ad, JSONObject data) {
        GMFunction f = listener;
        if (f != null) f.call(kind, (double) ad, data == null ? "{}" : data.toString());
    }

    private static JSONObject error(JSONObject o, int code, String message, int networkCode, String networkMessage) {
        put(o, "code", code); put(o, "message", message);
        put(o, "network_code", networkCode); put(o, "network_message", networkMessage);
        return o;
    }

    private static void put(JSONObject o, String k, Object v) {
        try {
            if (v instanceof Double && (((Double) v).isNaN() || ((Double) v).isInfinite())) v = -1.0;
            o.put(k, v == null ? "" : v);
        } catch (JSONException ignored) { }
    }

    private static JSONObject parse(String s) {
        try { return new JSONObject(s); } catch (JSONException e) { return new JSONObject(); }
    }

    private static List<String> strings(JSONArray a) {
        List<String> l = new ArrayList<>();
        if (a != null) for (int i = 0; i < a.length(); i++) if (!a.optString(i).isEmpty()) l.add(a.optString(i));
        return l;
    }

    private static int dp(Context c, int px) { return Math.round(px / c.getResources().getDisplayMetrics().density); }
    private static int px(Context c, int dp) { return Math.round(dp * c.getResources().getDisplayMetrics().density); }

    // ----------------------------------------------------------------------------------------------------------- an ad

    private class Entry implements MaxRewardedAdListener, MaxAdViewAdListener, MaxAdRevenueListener, MaxAdExpirationListener {
        final int id, format;
        final String unit;
        volatile MaxInterstitialAd interstitial;
        volatile MaxRewardedAd rewarded;
        volatile MaxAppOpenAd appOpen;
        volatile MaxAdView view;
        volatile boolean dead;
        boolean refreshing;

        Entry(int id, int format, String unit) { this.id = id; this.format = format; this.unit = unit; }

        boolean isView() { return format == BANNER || format == MREC; }

        JSONObject info(MaxAd ad) {
            JSONObject o = new JSONObject();
            put(o, "unit", unit);
            if (ad == null) return o;
            put(o, "format", ad.getFormat() == null ? "" : ad.getFormat().getLabel());
            put(o, "network", ad.getNetworkName());
            put(o, "network_placement", ad.getNetworkPlacement());
            put(o, "placement", ad.getPlacement());
            put(o, "creative", ad.getCreativeId());
            put(o, "width", ad.getSize() == null ? 0 : ad.getSize().getWidth());
            put(o, "height", ad.getSize() == null ? 0 : ad.getSize().getHeight());
            put(o, "revenue", ad.getRevenue());
            put(o, "precision", ad.getRevenuePrecision());
            put(o, "latency", ad.getRequestLatencyMillis());
            put(o, "dsp", ad.getDspName());
            return o;
        }

        void send(String kind, JSONObject data) { if (!dead) emit(kind, id, data); }

        private void sendError(String kind, MaxAd ad, MaxError e) {
            send(kind, error(info(ad), e.getCode(), e.getMessage(), e.getMediatedNetworkErrorCode(), e.getMediatedNetworkErrorMessage()));
        }

        @Override public void onAdLoaded(MaxAd ad) { send("loaded", info(ad)); }
        @Override public void onAdLoadFailed(String adUnitId, MaxError e) { sendError("load_failed", null, e); }
        // a banner's "shown" and "hidden" come from the game's own calls
        @Override public void onAdDisplayed(MaxAd ad) { if (!isView()) send("shown", info(ad)); }
        @Override public void onAdHidden(MaxAd ad) { if (!isView()) send("hidden", info(ad)); }
        @Override public void onAdClicked(MaxAd ad) { send("clicked", info(ad)); }
        @Override public void onAdDisplayFailed(MaxAd ad, MaxError e) { sendError("show_failed", ad, e); }
        @Override public void onUserRewarded(MaxAd ad, MaxReward r) {
            JSONObject o = info(ad);
            put(o, "label", r == null ? "" : r.getLabel());
            put(o, "amount", r == null ? 0 : r.getAmount());
            send("reward", o);
        }
        @Override public void onAdRevenuePaid(MaxAd ad) { send("revenue", info(ad)); }
        @Override public void onExpiredAdReloaded(MaxAd old, MaxAd fresh) { send("reloaded", info(fresh)); }
        @Override public void onAdExpanded(MaxAd ad) { send("expanded", info(ad)); }
        @Override public void onAdCollapsed(MaxAd ad) { send("collapsed", info(ad)); }

        void create(int adaptive, int width, int maxHeight, JSONObject extra) {
            Context c = context();
            if (c == null) throw new IllegalStateException("The game has no Android activity now");
            switch (format) {
                case INTERSTITIAL: {
                    MaxInterstitialAd a = new MaxInterstitialAd(unit);
                    a.setListener(this); a.setRevenueListener(this); a.setExpirationListener(this);
                    interstitial = a;
                    break;
                }
                case REWARDED: {
                    MaxRewardedAd a = MaxRewardedAd.getInstance(unit);
                    a.setListener(this); a.setRevenueListener(this); a.setExpirationListener(this);
                    rewarded = a;
                    break;
                }
                case APP_OPEN: {
                    MaxAppOpenAd a = new MaxAppOpenAd(unit);
                    a.setListener(this); a.setRevenueListener(this); a.setExpirationListener(this);
                    appOpen = a;
                    break;
                }
                default: {
                    MaxAdView a;
                    if (adaptive == 0)
                        a = new MaxAdView(unit, format == MREC ? MaxAdFormat.MREC : (AppLovinSdkUtils.isTablet(c) ? MaxAdFormat.LEADER : MaxAdFormat.BANNER));
                    else {
                        MaxAdViewConfiguration.Builder b = MaxAdViewConfiguration.builder()
                            .setAdaptiveType(adaptive == 1 ? MaxAdViewConfiguration.AdaptiveType.ANCHORED : MaxAdViewConfiguration.AdaptiveType.INLINE)
                            .setAdaptiveWidth(dp(c, width));
                        if (adaptive == 2 && maxHeight > 0) b.setInlineMaximumHeight(dp(c, maxHeight));
                        a = new MaxAdView(unit, format == MREC ? MaxAdFormat.MREC : MaxAdFormat.BANNER, b.build());
                    }
                    a.setListener(this); a.setRevenueListener(this);
                    a.setVisibility(View.GONE);
                    // no new ads while nobody sees it: refresh starts with the first show
                    a.setExtraParameter("allow_pause_auto_refresh_immediately", "true");
                    a.stopAutoRefresh();
                    view = a;
                }
            }
            for (Iterator<String> it = extra.keys(); it.hasNext(); ) {
                String k = it.next(), v = extra.optString(k);
                if (interstitial != null) interstitial.setExtraParameter(k, v);
                if (rewarded != null) rewarded.setExtraParameter(k, v);
                if (appOpen != null) appOpen.setExtraParameter(k, v);
                if (view != null) view.setExtraParameter(k, v);
            }
        }

        void load() {
            if (interstitial != null) interstitial.loadAd();
            if (rewarded != null) rewarded.loadAd();
            if (appOpen != null) appOpen.loadAd();
            if (view != null) view.loadAd();
        }

        int state() { // also from the game's thread
            MaxInterstitialAd i = interstitial;
            if (i != null) return bits(i.isReady(), i.isLoading(), i.isShowing());
            MaxRewardedAd r = rewarded;
            if (r != null) return bits(r.isReady(), r.isLoading(), r.isShowing());
            MaxAppOpenAd o = appOpen;
            return o == null ? 0 : bits(o.isReady(), o.isLoading(), o.isShowing());
        }

        private int bits(boolean ready, boolean loading, boolean showing) { return (ready ? 1 : 0) | (loading ? 2 : 0) | (showing ? 4 : 0); }

        void show(String placement, String custom) {
            Activity a = activity();
            if (a == null) { send("show_failed", error(info(null), NO_ACTIVITY, "The game has no Android activity now", 0, "")); return; }
            if ((state() & 1) == 0) { send("show_failed", error(info(null), NOT_READY, "The ad is not ready", 0, "")); return; }
            String p = placement.isEmpty() ? null : placement, c = custom.isEmpty() ? null : custom;
            if (interstitial != null) interstitial.showAd(p, c, a);
            else if (rewarded != null) rewarded.showAd(p, c, a);
            else appOpen.showAd(p, c);
        }

        void layout(int x, int y, int w, int h, boolean show, boolean refresh) {
            FrameLayout parent = host();
            if (view == null || parent == null) return;
            FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(Math.max(1, w), Math.max(1, h), Gravity.TOP | Gravity.LEFT);
            lp.leftMargin = x; lp.topMargin = y;
            if (view.getParent() != parent) {
                if (view.getParent() instanceof ViewGroup) ((ViewGroup) view.getParent()).removeView(view);
                parent.addView(view, lp);
            } else view.setLayoutParams(lp);
            view.setVisibility(show ? View.VISIBLE : View.GONE);
            if (refreshing != refresh) {
                refreshing = refresh;
                if (refresh) view.startAutoRefresh(); else view.stopAutoRefresh();
            }
        }

        void destroy() {
            dead = true;
            if (interstitial != null) interstitial.destroy();
            if (rewarded != null) rewarded.destroy();
            if (appOpen != null) appOpen.destroy();
            if (view != null) {
                if (view.getParent() instanceof ViewGroup) ((ViewGroup) view.getParent()).removeView(view);
                view.destroy();
            }
            interstitial = null; rewarded = null; appOpen = null; view = null;
        }
    }

    // ------------------------------------------------------------------------------------------------------ the screen

    // The layer of the banners. Android can make a new activity for the game: then the layer and its banners move to it.
    private FrameLayout host() {
        Activity a = activity();
        if (a == null) return null;
        if (host != null && host.getContext() == a) return host;
        ViewGroup content = a.findViewById(android.R.id.content);
        if (content == null) return null;
        FrameLayout old = host, h = new FrameLayout(a);
        while (old != null && old.getChildCount() > 0) {
            View v = old.getChildAt(0);
            ViewGroup.LayoutParams lp = v.getLayoutParams();
            old.removeViewAt(0);
            h.addView(v, lp);
        }
        if (old != null && old.getParent() instanceof ViewGroup) ((ViewGroup) old.getParent()).removeView(old);
        host = h;
        content.addView(h, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        h.addOnLayoutChangeListener((v, l, t, r, b, ol, ot, or, ob) -> MAIN.post(this::screenChanged));
        return h;
    }

    private void screenChanged() {
        String now = measure();
        if (now.equals(screenJson)) return;
        screenJson = now;
        emit("screen", 0, null);
    }

    // The area the game draws in, and the edges that a camera, round corners or a system bar cover
    private String measure() {
        Activity a = activity();
        if (a == null) return screenJson.isEmpty() ? "{}" : screenJson;
        DisplayMetrics m = a.getResources().getDisplayMetrics();
        View root = a.getWindow().getDecorView(), area = a.findViewById(android.R.id.content);
        int w = area != null && area.getWidth() > 0 ? area.getWidth() : m.widthPixels;
        int h = area != null && area.getHeight() > 0 ? area.getHeight() : m.heightPixels;
        int l = 0, t = 0, r = 0, b = 0;
        WindowInsets in = root.getRootWindowInsets();
        if (in != null) {
            if (Build.VERSION.SDK_INT >= 30) {
                Insets i = in.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                l = i.left; t = i.top; r = i.right; b = i.bottom;
            } else if (Build.VERSION.SDK_INT >= 28 && in.getDisplayCutout() != null) {
                DisplayCutout i = in.getDisplayCutout();
                l = i.getSafeInsetLeft(); t = i.getSafeInsetTop(); r = i.getSafeInsetRight(); b = i.getSafeInsetBottom();
            }
            if (area != null && root.getWidth() > 0) { // only what lies inside the game's own area
                int[] p = new int[2], q = new int[2];
                area.getLocationInWindow(p); root.getLocationInWindow(q);
                int x = p[0] - q[0], y = p[1] - q[1];
                l = Math.max(0, l - x); t = Math.max(0, t - y);
                r = Math.max(0, r - (root.getWidth() - x - w)); b = Math.max(0, b - (root.getHeight() - y - h));
            }
        }
        JSONObject o = new JSONObject();
        put(o, "width", w); put(o, "height", h); put(o, "density", (double) m.density);
        put(o, "left", l); put(o, "top", t); put(o, "right", r); put(o, "bottom", b);
        put(o, "tablet", AppLovinSdkUtils.isTablet(a));
        return o.toString();
    }

    // Activities of ads belong to the app too: the app is away when no activity at all is on the screen
    private void watchApp() {
        Activity a = activity();
        if (watchingApp || a == null) return;
        watchingApp = true;
        startedActivities = 1;
        a.getApplication().registerActivityLifecycleCallbacks(new Application.ActivityLifecycleCallbacks() {
            @Override public void onActivityStarted(Activity x) { 
                if (startedActivities++ > 0) return;
                JSONObject o = new JSONObject();
                put(o, "away", (SystemClock.elapsedRealtime() - leftAt) / 1000.0);
                emit("foreground", 0, o);
            }
            @Override public void onActivityStopped(Activity x) {
                startedActivities = Math.max(0, startedActivities - 1);
                if (startedActivities > 0 || x.isChangingConfigurations()) return;
                leftAt = SystemClock.elapsedRealtime();
                emit("background", 0, null);
            }
            @Override public void onActivityCreated(Activity x, Bundle b) { }
            @Override public void onActivityResumed(Activity x) { }
            @Override public void onActivityPaused(Activity x) { }
            @Override public void onActivitySaveInstanceState(Activity x, Bundle b) { }
            @Override public void onActivityDestroyed(Activity x) { }
        });
    }

    // ----------------------------------------------------------------------------------------------------------- the SDK

    @Override
    public void __ad_mediation_sdk_set_listener(GMFunction callback) {
        listener = callback;
        main("set_listener", () -> { host(); watchApp(); screenChanged(); });
    }

    @Override
    public void __ad_mediation_sdk_start(final String config) {
        MAIN.post(() -> {
            Activity a = activity();
            if (a == null) { emit("started_failed", 0, error(new JSONObject(), NO_ACTIVITY, "The game has no Android activity now", 0, "")); return; }
            try {
                JSONObject o = new JSONObject(config);
                AppLovinSdk sdk = AppLovinSdk.getInstance(a);
                AppLovinSdkSettings s = sdk.getSettings();
                s.setMuted(o.optBoolean("muted"));
                s.setVerboseLogging(o.optBoolean("verbose"));
                if (!o.optString("user_id").isEmpty()) s.setUserIdentifier(o.optString("user_id"));
                JSONObject extra = o.optJSONObject("extra");
                if (extra != null) for (Iterator<String> it = extra.keys(); it.hasNext(); ) { String k = it.next(); s.setExtraParameter(k, extra.optString(k)); }
                JSONObject flow = o.optJSONObject("consent_flow");
                if (flow != null && flow.optBoolean("enabled")) {
                    AppLovinTermsAndPrivacyPolicyFlowSettings f = s.getTermsAndPrivacyPolicyFlowSettings();
                    f.setEnabled(true);
                    f.setPrivacyPolicyUri(Uri.parse(flow.optString("privacy_url")));
                    if (!flow.optString("terms_url").isEmpty()) f.setTermsOfServiceUri(Uri.parse(flow.optString("terms_url")));
                    f.setShowTermsAndPrivacyPolicyAlertInGdpr(flow.optBoolean("show_in_gdpr"));
                    if (flow.optBoolean("pretend_europe")) f.setDebugUserGeography(AppLovinSdkConfiguration.ConsentFlowUserGeography.GDPR);
                }
                AppLovinSdkInitializationConfiguration.Builder b = AppLovinSdkInitializationConfiguration.builder(o.optString("key"))
                    .setMediationProvider(AppLovinMediationProvider.MAX).setPluginVersion(o.optString("plugin_version"));
                List<String> devices = strings(o.optJSONArray("test_devices")), units = strings(o.optJSONArray("ad_units"));
                if (!devices.isEmpty()) b.setTestDeviceAdvertisingIds(devices);
                if (!units.isEmpty()) b.setAdUnitIds(units);
                sdk.initialize(b.build(), c -> {
                    JSONObject r = new JSONObject();
                    AppLovinSdkConfiguration.ConsentFlowUserGeography g = c.getConsentFlowUserGeography();
                    put(r, "country", c.getCountryCode());
                    put(r, "geography", g == AppLovinSdkConfiguration.ConsentFlowUserGeography.GDPR ? 1 : g == AppLovinSdkConfiguration.ConsentFlowUserGeography.OTHER ? 2 : 0);
                    put(r, "tracking", -1);
                    put(r, "test_mode", c.isTestModeEnabled());
                    emit("started", 0, r);
                });
            } catch (Throwable t) {
                Log.e(TAG, "start failed", t);
                emit("started_failed", 0, error(new JSONObject(), SDK_ERROR, t.toString(), 0, ""));
            }
        });
    }

    @Override
    public boolean __ad_mediation_sdk_is_started() {
        Context c = context();
        return c != null && AppLovinSdk.getInstance(c).isInitialized();
    }

    @Override
    public String __ad_mediation_sdk_version() { return AppLovinSdk.VERSION; }

    @Override
    public void __ad_mediation_sdk_set(final String name, final String value) {
        final Context c = context();
        if (c == null) return;
        final boolean on = value.equals("1");
        // the player's answers at once, so that a start right after it already sees them
        if (name.equals("consent")) { AppLovinPrivacySettings.setHasUserConsent(on, c); return; }
        if (name.equals("do_not_sell")) { AppLovinPrivacySettings.setDoNotSell(on, c); return; }
        main("set " + name, () -> {
            AppLovinSdkSettings s = AppLovinSdk.getInstance(c).getSettings();
            switch (name) {
                case "muted": s.setMuted(on); break;
                case "verbose": s.setVerboseLogging(on); break;
                case "creative_debugger": s.setCreativeDebuggerEnabled(on); break;
                case "user_id": s.setUserIdentifier(value); break;
                default: if (name.startsWith("extra:")) s.setExtraParameter(name.substring(6), value);
            }
        });
    }

    @Override
    public String __ad_mediation_sdk_privacy() {
        Context c = context();
        if (c == null) return "{}";
        JSONObject o = new JSONObject();
        put(o, "consent_set", AppLovinPrivacySettings.isUserConsentSet(c));
        put(o, "consent", AppLovinPrivacySettings.hasUserConsent(c));
        put(o, "do_not_sell_set", AppLovinPrivacySettings.isDoNotSellSet(c));
        put(o, "do_not_sell", AppLovinPrivacySettings.isDoNotSell(c));
        Boolean v = null;
        boolean form = false;
        // before the start the SDK may not answer these two
        try { v = AppLovinPrivacySettings.getTcfVendorConsentStatus(APPLOVIN_VENDOR); } catch (Throwable ignored) { }
        try { form = AppLovinSdk.getInstance(c).getCmpService().hasSupportedCmp(); } catch (Throwable ignored) { }
        put(o, "vendor", v == null ? -1 : v ? 1 : 0);
        put(o, "has_form", form);
        return o.toString();
    }

    @Override
    public String __ad_mediation_sdk_screen() {
        String s = screenJson;
        return s.isEmpty() ? measure() : s;
    }

    @Override
    public int __ad_mediation_sdk_adaptive_height(int width) {
        Context c = context();
        return c == null ? 0 : px(c, MaxAdFormat.BANNER.getAdaptiveSize(dp(c, width), c).getHeight());
    }

    // ----------------------------------------------------------------------------------------------------------- the ads

    @Override
    public void __ad_mediation_sdk_create(final int ad, final int format, final String ad_unit, final int adaptive, final int width, final int max_height, final String extra) {
        final Entry e = new Entry(ad, format, ad_unit);
        final Entry old = ads.put(ad, e);
        MAIN.post(() -> {
            if (old != null) old.destroy();
            if (ads.get(ad) != e) return; // destroyed or made again meanwhile
            try { e.create(adaptive, width, max_height, parse(extra)); }
            catch (Throwable t) {
                Log.e(TAG, "create failed", t);
                e.send("load_failed", error(e.info(null), SDK_ERROR, t.toString(), 0, ""));
            }
        });
    }

    @Override
    public void __ad_mediation_sdk_load(int ad) { withAd("load", ad, Entry::load); }

    @Override
    public int __ad_mediation_sdk_state(int ad) {
        Entry e = ads.get(ad);
        try { return e == null || e.dead ? 0 : e.state(); } catch (Throwable t) { return 0; }
    }

    @Override
    public void __ad_mediation_sdk_show(final int ad, final String placement, final String custom_data) {
        MAIN.post(() -> {
            Entry e = ads.get(ad);
            if (e == null || e.dead) return;
            try { e.show(placement, custom_data); }
            catch (Throwable t) {
                Log.e(TAG, "show failed", t);
                e.send("show_failed", error(e.info(null), SDK_ERROR, t.toString(), 0, ""));
            }
        });
    }

    @Override
    public void __ad_mediation_sdk_layout(int ad, int left, int top, int width, int height, boolean shown, boolean refresh) {
        withAd("layout", ad, e -> e.layout(left, top, width, height, shown, refresh));
    }

    @Override
    public void __ad_mediation_sdk_view_options(int ad, String placement, String custom_data, int color) {
        withAd("view_options", ad, e -> {
            if (e.view == null) return;
            e.view.setPlacement(placement.isEmpty() ? null : placement);
            e.view.setCustomData(custom_data.isEmpty() ? null : custom_data);
            // GameMaker's colours are blue, green, red
            e.view.setBackgroundColor(color < 0 ? Color.TRANSPARENT : Color.rgb(color & 255, (color >> 8) & 255, (color >> 16) & 255));
        });
    }

    @Override
    public void __ad_mediation_sdk_destroy(int ad) {
        Entry e = ads.remove(ad);
        if (e != null) main("destroy", e::destroy);
    }

    @Override
    public void __ad_mediation_sdk_show_debugger(boolean creative) {
        main("show_debugger", () -> {
            Activity a = activity();
            if (a == null) return;
            if (creative) AppLovinSdk.getInstance(a).showCreativeDebugger(); else AppLovinSdk.getInstance(a).showMediationDebugger();
        });
    }

    @Override
    public void __ad_mediation_sdk_show_consent_form() {
        MAIN.post(() -> {
            Activity a = activity();
            try {
                if (a == null) throw new IllegalStateException("The game has no Android activity now");
                AppLovinSdk.getInstance(a).getCmpService().showCmpForExistingUser(a, e -> {
                    JSONObject o = new JSONObject();
                    put(o, "code", e == null ? 0 : e.getCode().getValue());
                    put(o, "message", e == null ? "" : e.getMessage());
                    put(o, "form_code", e == null ? 0 : e.getCmpCode());
                    put(o, "form_message", e == null ? "" : e.getCmpMessage());
                    emit("consent_form", 0, o);
                });
            } catch (Throwable t) {
                Log.e(TAG, "consent form failed", t);
                emit("consent_form", 0, error(new JSONObject(), a == null ? NO_ACTIVITY : SDK_ERROR, t.toString(), 0, ""));
            }
        });
    }
}
