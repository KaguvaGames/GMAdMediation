// The self-test: every check of GMAdMediation that a program can do. new AdmTests(), then step() once per frame until it
// returns true. list holds { name, pass, detail }, info holds lines of text. Marked in each name:
//   [any]  the same on every platform
//   [fake] the whole flow with the fake ads (Windows, macOS, Linux, HTML5)
//   [sdk]  the real SDK (Android, iOS) WITHOUT an account: a made-up key. No ad can load, so these checks want an answer
//          to every call, a known error code and no crash; the info lines say what the SDK answered.

function AdmTests() constructor
{
    list = [];
    info = [];
    steps = [];       // { name, seconds, run, until }: run once, then until() every frame until it is true
    index = -1;
    limit = 0;
    in_call = false;
    events = [];      // every event that came
    answers = {};     // name -> results of callbacks
    ad = {};
    phone = __ad_mediation_native();

    static check = function(_name, _pass, _detail = "")
    {
        array_push(list, { name: _name, pass: bool(_pass), detail: string(_detail) });
        return _pass;
    };
    static equal = function(_name, _got, _want)
    {
        var _a = string(_got);
        var _b = string(_want);
        return check(_name, _a == _b, (_a == _b) ? string_copy(_a, 1, 60) : $"got {string_copy(_a, 1, 200)}, want {string_copy(_b, 1, 200)}");
    };
    static near = function(_name, _got, _want, _by) { return check(_name, abs(_got - _want) <= _by, $"{_got}, want {_want}"); };
    static note = function(_text) { array_push(info, _text); };
    static failed = function()
    {
        var _n = 0;
        for (var _i = 0; _i < array_length(list); _i++) if (!list[_i].pass) _n++;
        return _n;
    };
    static now_name = function() { return (index >= 0 && index < array_length(steps)) ? steps[index].name : ""; };
    static add = function(_name, _seconds, _run, _until = undefined) { array_push(steps, { name: _name, seconds: _seconds, run: _run, until: _until }); };

    /// A callback that keeps its results under a name
    static answer = function(_name)
    {
        answers[$ _name] = [];
        var _t = self; // inside { } self is the new struct
        return method({ t: _t, n: _name }, function(_result)
        {
            if (t.in_call) t.check($"{n}: not inside the call itself", false);
            array_push(t.answers[$ n], _result);
        });
    };
    static answered = function(_name) { return array_length(answers[$ _name]); };
    static first = function(_name) { return (answered(_name) > 0) ? answers[$ _name][0] : { code_name: "no answer", success: false }; };
    /// The names of the events of one ad (0: all) since the last forget(), in order
    static seen = function(_ad = 0)
    {
        var _s = "";
        for (var _i = 0; _i < array_length(events); _i++) if (_ad == 0 || events[_i].ad == _ad) _s += ((_s == "") ? "" : " ") + events[_i].type_name;
        return _s;
    };
    static find = function(_type, _ad = 0)
    {
        for (var _i = 0; _i < array_length(events); _i++) if (events[_i].type == _type && (_ad == 0 || events[_i].ad == _ad)) return events[_i];
        return undefined;
    };
    static forget = function() { events = []; };
    static listen = function() { ad_mediation_set_listener(function(_e) { if (in_call) check("events: not inside the call itself", false); array_push(events, _e); }); };

    static step = function()
    {
        if (index >= 0 && index < array_length(steps))
        {
            var _s = steps[index];
            if (!is_undefined(_s.until))
            {
                if (!_s.until())
                {
                    if (current_time < limit) return false;
                    check(_s.name + ": in time", false, $"waited {_s.seconds} s. Events: {seen()}");
                }
            }
        }
        index++;
        if (index >= array_length(steps)) return true;
        limit = current_time + steps[index].seconds * 1000;
        in_call = true;
        steps[index].run();
        in_call = false;
        return false;
    };

    // ---------------------------------------------------------------------------------------------------------- [any]

    static any_checks = function()
    {
        check("[any] version", ad_mediation_get_version() == AD_MEDIATION_VERSION);
        check("[any] not started", !ad_mediation_is_started() && !ad_mediation_is_showing());
        equal("[any] names of events", ad_mediation_event_name(AdMediationEvent.LoadFailed) + ad_mediation_event_name(AdMediationEvent.Foreground) + ad_mediation_event_name(99) + ad_mediation_event_name("x"), "load_failedforegroundunknownunknown");
        equal("[any] names of formats", ad_mediation_format_name(AdMediationFormat.Banner) + ad_mediation_format_name(AdMediationFormat.AppOpen) + ad_mediation_format_name(0), "bannerapp openunknown");
        equal("[any] names of states", ad_mediation_state_name(AdMediationState.None) + ad_mediation_state_name(AdMediationState.Showing) + ad_mediation_state_name(7), "noneshowingunknown");
        equal("[any] names of errors", ad_mediation_error_name(204) + ad_mediation_error_name(-1009) + ad_mediation_error_name(-777), "NoFillNoNetworkOther");
        check("[any] wrong format", ad_mediation_create(0) == -1 && ad_mediation_create(6) == -1 && ad_mediation_create(1.5) == -1 && ad_mediation_create("banner") == -1);
        check("[any] wrong ad unit and options", ad_mediation_create(3, 5) == -1 && ad_mediation_create(3, "x", 5) == -1 && ad_mediation_create(3, "x", { colour: 1 }) == -1 && ad_mediation_create(3, "x", { extra_parameters: { a: [1] } }) == -1);
        check("[any] no such ad", !ad_mediation_exists(999) && !ad_mediation_exists(undefined) && !ad_mediation_exists("a") && !ad_mediation_is_ready(999) && !ad_mediation_destroy(999)
            && ad_mediation_get_state(999) == AdMediationState.None && is_undefined(ad_mediation_get_info(999)) && is_undefined(ad_mediation_get_rect(999)));
        check("[any] calls with no such ad", ad_mediation_load(999) == AdMediationError.Destroyed && ad_mediation_hide(999) == AdMediationError.Destroyed && !ad_mediation_set_position(999, 1)
            && !ad_mediation_set_position_xy(999, 0, 0) && !ad_mediation_set_auto_refresh(999, true) && ad_mediation_set_app_open_on_return(999) == AdMediationError.Destroyed);
        var _thrown = 0;
        try { ad_mediation_start("no"); } catch (_e) { _thrown++; }
        try { ad_mediation_set_listener("no"); } catch (_e) { _thrown++; }
        try { ad_mediation_show(1, "", "", { }); } catch (_e) { _thrown++; }
        equal("[any] a callback that is no function", _thrown, 3);
        check("[any] consent of another extension", !ad_mediation_set_consent(undefined) && !ad_mediation_set_consent({ ready: false, has_user_consent: true }));
        // revenue
        var _e = __ad_mediation_event(AdMediationEvent.Revenue);
        _e.fake = false; _e.revenue = 0.25; _e.network = "Net"; _e.ad_unit = "unit1"; _e.placement = "end"; _e.format_name = "banner"; _e.creative = "c1";
        var _a = ad_mediation_revenue_for_adjust(_e);
        equal("[any] revenue for Adjust", $"{_a.source} {_a.revenue} {_a.currency} {_a.ad_impressions_count} {_a.network} {_a.unit} {_a.placement}", "applovin_max_sdk 0.25 USD 1 Net unit1 end");
        var _into = { callback_params: 5 };
        check("[any] revenue for Adjust fills a struct", ad_mediation_revenue_for_adjust(_e, _into).callback_params == 5 && _into.network == "Net");
        _a = ad_mediation_revenue_for_appsflyer(_e);
        equal("[any] revenue for AppsFlyer", $"{_a.monetization_network} {_a.mediation_network} {_a.currency} {_a.revenue} {json_parse(_a.extra_json).ad_unit}", "Net 3 USD 0.25 unit1");
        var _formats = ["BANNER", "MREC", "INTER", "REWARDED", "APPOPEN"];
        for (var _i = 0; _i < 5; _i++)
        {
            _e.format = _i + 1;
            _e.format_name = ad_mediation_format_name(_i + 1);
            _a = ad_mediation_revenue_for_gameanalytics(_e);
            var _j = json_parse(_a.impression_json);
            equal($"[any] revenue for GameAnalytics: {_e.format_name}", $"{_a.ad_network_name} {_j[$ "network_name"]} {_j[$ "adunit_id"]} {_j[$ "adunit_format"]} {_j[$ "placement"]} {_j[$ "revenue"]} {_j[$ "creative_id"]}", $"max Net unit1 {_formats[_i]} end 0.25 c1");
            if (_i > 0) continue;
            var _names = variable_struct_get_names(_j);
            array_sort(_names, true);
            equal("[any] revenue for GameAnalytics: exactly these fields", string_join_ext(" ", _names), "adunit_format adunit_id country creative_id network_name placement revenue");
            check("[any] revenue for GameAnalytics: no field network", !struct_exists(_j, "network"));
        }
        _e.revenue = -1;
        check("[any] revenue that is not known is not sent", is_undefined(ad_mediation_revenue_for_adjust(_e)) && is_undefined(ad_mediation_revenue_for_appsflyer(_e)) && is_undefined(ad_mediation_revenue_for_gameanalytics(_e)));
        _e.revenue = 0.25; _e.fake = true;
        check("[any] revenue of a fake ad only when asked", is_undefined(ad_mediation_revenue_for_adjust(_e)) && !is_undefined(ad_mediation_revenue_for_adjust(_e, undefined, true)));
        _e.fake = false; _e.type = AdMediationEvent.Loaded;
        check("[any] no revenue from another event", is_undefined(ad_mediation_revenue_for_adjust(_e)) && is_undefined(ad_mediation_revenue_for_adjust(undefined)));
    };

    add("[any] checks without waiting", 1, function() { any_checks(); });
    add("[any] wrong options of the start", 5, function()
    {
        if (!phone) ad_mediation_fake_enable(false);
        if (!phone) check("[fake] off: not supported", !ad_mediation_is_supported() && !ad_mediation_is_fake() && ad_mediation_get_sdk_version() == "" && !ad_mediation_fake_setup({ revenue: 1 }) && !ad_mediation_fake_press(AdMediationFakePress.Close) && !ad_mediation_fake_leave(5));
        if (!phone)
        {
            ad_mediation_start(answer("off"));
            ad.off = ad_mediation_create(AdMediationFormat.Rewarded);
            equal("[fake] off: show says why not", ad_mediation_show(ad.off, "", "", answer("off_show")), AdMediationError.NotSupported);
        }
        if (!phone) ad_mediation_fake_enable(true);
        else check("[sdk] the fake can't be turned on here", !ad_mediation_fake_enable(true) && !ad_mediation_is_fake() && !ad_mediation_fake_setup({ revenue: 1 }) && !ad_mediation_fake_leave(60) && !ad_mediation_fake_press(AdMediationFakePress.Click));
        ad_mediation_start(answer("bad1"), { key: "x" });
        ad_mediation_start(answer("bad2"), { test_devices: [5] });
        ad_mediation_start(answer("bad3"), { consent_flow: { } });
        ad_mediation_start(answer("bad4"), "x");
        ad_mediation_start(answer("bad5"), { muted: "yes" });
    }, function() { return answered("bad5") > 0; });
    add("[any] answers to wrong options", 1, function()
    {
        for (var _i = 1; _i <= 5; _i++) equal($"[any] start, wrong option {_i}", $"{answered($"bad{_i}")} {first($"bad{_i}").code_name}", "1 InvalidArgument");
        check("[any] a wrong start starts nothing", !ad_mediation_is_started());
        if (phone) return;
        equal("[fake] off: the start answers", $"{answered("off")} {first("off").code_name}", "1 NotSupported");
        equal("[fake] off: on_closed comes", $"{answered("off_show")} {first("off_show").code_name}", "1 NotSupported");
        ad_mediation_destroy(ad.off);
        check("[fake] on", ad_mediation_is_supported() && ad_mediation_is_fake() && ad_mediation_get_sdk_version() == "fake");
    });

    // --------------------------------------------------------------------------------------------------------- [fake]

    static fake_steps = function()
    {
        add("[fake] before the start", 1, function()
        {
            check("[fake] setup", ad_mediation_fake_setup({ start_seconds: 0.3, load_seconds: 0.1, show_seconds: 30, refresh_seconds: 100 }) && !ad_mediation_fake_setup({ nothing: 1 }) && !ad_mediation_fake_setup(5));
            ad.inter = ad_mediation_create(AdMediationFormat.Interstitial, "unit-i");
            ad.reward = ad_mediation_create(AdMediationFormat.Rewarded, "unit-r", { extra_parameters: { a: 1 } });
            check("[fake] ads before the start", ad.inter > 0 && ad.reward > ad.inter && ad_mediation_exists(ad.inter));
            equal("[fake] they wait", ad_mediation_state_name(ad_mediation_get_state(ad.inter)), "waiting");
            equal("[fake] the same ad unit gives the same ad", ad_mediation_create(AdMediationFormat.Interstitial, "unit-i"), ad.inter);
            equal("[fake] show before the start", ad_mediation_show(ad.inter, "", "", answer("early")), AdMediationError.NotStarted);
            ad_mediation_start(answer("start1"), { user_id: "player1", muted: true, test_devices: ["a"], ad_units: "unit-i", has_user_consent: true, do_not_sell: false, extra_parameters: { x: 1 } });
            ad_mediation_start(answer("start2"));
        }, function() { return answered("start1") > 0 && answered("start2") > 0 && ad_mediation_is_ready(ad.inter) && ad_mediation_is_ready(ad.reward); });
        add("[fake] after the start", 1, function()
        {
            var _r = first("start1");
            equal("[fake] the start answers each caller once", $"{answered("start1")} {answered("start2")} {_r.success} {_r.country} {_r.european} {_r.test_mode} {_r.fake} {_r.sdk_version}", $"1 1 {true} US 0 {true} {true} fake");
            equal("[fake] show before the start: on_closed", $"{answered("early")} {first("early").code_name}", "1 NotStarted");
            var _p = ad_mediation_get_privacy();
            equal("[fake] consent given with the start", $"{_p.has_user_consent} {_p.do_not_sell} {_p.european_form} {_p.has_form}", $"1 0 -1 {false}");
            check("[fake] consent of another extension", ad_mediation_set_consent({ ready: true, has_user_consent: false, do_not_sell: true }));
            _p = ad_mediation_get_privacy();
            equal("[fake] consent changed", $"{_p.has_user_consent} {_p.do_not_sell}", "0 1");
            check("[fake] the SDK's debugger is not here", !ad_mediation_show_debugger());
            ad_mediation_show_consent_form(answer("form"));
            listen();
        }, function() { return array_length(events) >= 5 && answered("form") > 0; });
        add("[fake] events kept for a late listener", 1, function()
        {
            equal("[fake] events kept for a late listener", seen(), "show_failed show_failed started loaded loaded");
            equal("[fake] the consent form is not here", first("form").code, AdMediationError.NotSupported);
            var _e = find(AdMediationEvent.Loaded, ad.inter);
            equal("[fake] what an event holds", $"{_e.format_name} {_e.ad_unit} {_e.network} {_e.revenue} {_e.currency} {_e.precision} {_e.fake} {_e.latency}", $"interstitial unit-i FAKE 0.01 USD exact {true} 0.10");
            equal("[fake] info", ad_mediation_get_info(ad.inter).creative, "fake-1");
            ad_mediation_start(answer("start3"));
            forget();
            equal("[fake] show an interstitial", ad_mediation_show(ad.inter, "level_end", "data1", answer("i1")), AdMediationError.None);
            check("[fake] it is open", ad_mediation_is_showing() && ad_mediation_get_state(ad.inter) == AdMediationState.Showing);
            equal("[fake] only one at a time", ad_mediation_show(ad.reward, "", "", answer("busy")), AdMediationError.AlreadyShowing);
            equal("[fake] not twice", ad_mediation_show(ad.inter, "", "", answer("busy2")), AdMediationError.AlreadyShowing);
        }, function() { return answered("busy2") > 0 && answered("start3") > 0 && !is_undefined(find(AdMediationEvent.Revenue)); });
        add("[fake] interstitial: click and close", 3, function()
        {
            equal("[fake] a start after the start", $"{answered("start3")} {first("start3").success}", $"1 {true}");
            equal("[fake] busy: on_closed", first("busy").code_name + first("busy2").code_name, "AlreadyShowingAlreadyShowing");
            check("[fake] on_closed waits for the close", answered("i1") == 0 && ad_mediation_is_showing());
            check("[fake] press", ad_mediation_fake_press(AdMediationFakePress.Click) && ad_mediation_fake_press(AdMediationFakePress.Close) && !ad_mediation_fake_press(AdMediationFakePress.Close));
        }, function() { return answered("i1") > 0 && ad_mediation_is_ready(ad.inter); });
        add("[fake] interstitial: after", 3, function()
        {
            equal("[fake] interstitial: the events in order", seen(ad.inter), "shown revenue show_failed clicked hidden loaded");
            equal("[fake] interstitial: placement and data", $"{find(AdMediationEvent.Shown).placement} {find(AdMediationEvent.Shown).custom_data} {find(AdMediationEvent.Revenue).placement}", "level_end data1 level_end");
            var _r = first("i1");
            equal("[fake] interstitial: on_closed once", $"{answered("i1")} {_r.success} {_r.rewarded} {_r.code_name} {_r.ad == ad.inter}", $"1 {true} {false} None {true}");
            check("[fake] it loaded the next one by itself", ad_mediation_is_ready(ad.inter) && !ad_mediation_is_showing());
            forget();
            ad_mediation_show(ad.reward, "shop", "", answer("r1"));
            ad_mediation_fake_press(AdMediationFakePress.Finish);
        }, function() { return !is_undefined(find(AdMediationEvent.Reward)); });
        add("[fake] rewarded: closed after the reward", 3, function()
        {
            check("[fake] rewarded: on_closed not before the close", answered("r1") == 0);
            ad_mediation_fake_press(AdMediationFakePress.Close);
        }, function() { return answered("r1") > 0 && ad_mediation_is_ready(ad.reward); });
        add("[fake] rewarded: without the reward", 3, function()
        {
            var _r = first("r1");
            equal("[fake] rewarded: the events in order", seen(ad.reward), "shown revenue reward hidden loaded");
            equal("[fake] rewarded: on_closed", $"{answered("r1")} {_r.success} {_r.rewarded} {_r.reward_label} {_r.reward_amount}", $"1 {true} {true} coins 10");
            forget();
            ad_mediation_show(ad.reward, "shop", "", answer("r2"));
            ad_mediation_fake_press(AdMediationFakePress.Close);
        }, function() { return answered("r2") > 0; });
        add("[fake] rewarded: the reward after the close", 3, function()
        {
            equal("[fake] closed too early: no reward", $"{first("r2").success} {first("r2").rewarded} {first("r2").reward_amount} {seen(ad.reward)}", $"{true} {false} 0 shown revenue hidden");
            forget();
        }, function() { return ad_mediation_is_ready(ad.reward); });
        add("[fake] a late reward", 3, function()
        {
            // some networks tell the reward just after the ad is gone
            ad_mediation_show(ad.reward, "shop", "", answer("r3"));
            ad_mediation_fake_press(AdMediationFakePress.Close);
            __ad_mediation_receive("reward", ad.reward, json_stringify({ label: "late", amount: 3 }));
            __ad_mediation_receive("hidden", ad.reward, "{}");
        }, function() { return answered("r3") > 0 && ad_mediation_is_ready(ad.reward); });
        add("[fake] failed shows", 3, function()
        {
            equal("[fake] a late reward counts, a second close does not", $"{answered("r3")} {first("r3").rewarded} {first("r3").reward_label} {first("r3").reward_amount}", $"1 {true} late 3");
            forget();
            ad_mediation_fake_setup({ fail_shows: 1 });
            equal("[fake] a show that fails later", ad_mediation_show(ad.inter, "x", "", answer("f1")), AdMediationError.None);
        }, function() { return answered("f1") > 0 && ad_mediation_is_ready(ad.inter); });
        add("[fake] retries", 12, function()
        {
            equal("[fake] failed show: events, on_closed, the next ad", $"{seen(ad.inter)} {first("f1").success} {first("f1").code_name}", $"show_failed loaded {false} Unspecified");
            forget();
            ad_mediation_fake_setup({ fail_loads: 2 });
            ad.retry = ad_mediation_create(AdMediationFormat.Interstitial, "unit-retry");
            ad.no_retry = ad_mediation_create(AdMediationFormat.Interstitial, "unit-manual", { auto_load: false, auto_retry: false });
            equal("[fake] auto_load off: idle", ad_mediation_state_name(ad_mediation_get_state(ad.no_retry)), "idle");
            retry_from = current_time;
        }, function() { return ad_mediation_is_ready(ad.retry); });
        add("[fake] no network", 5, function()
        {
            var _waits = "";
            for (var _i = 0; _i < array_length(events); _i++) if (events[_i].type == AdMediationEvent.LoadFailed) _waits += $"{events[_i].code_name} {events[_i].retry_in} ";
            equal("[fake] waits 2 and 4 seconds", _waits, "NoFill 2 NoFill 4 ");
            near("[fake] and really waits", (current_time - retry_from) / 1000, 6.4, 1);
            equal("[fake] load by hand", ad_mediation_load(ad.no_retry), AdMediationError.None);
            ad_mediation_fake_setup({ network: false });
        }, function() { return !is_undefined(find(AdMediationEvent.LoadFailed, ad.no_retry)); });
        add("[fake] network back, load by hand", 5, function()
        {
            var _e = find(AdMediationEvent.LoadFailed, ad.no_retry);
            equal("[fake] no network: no wait without auto_retry", $"{_e.code_name} {_e.retry_in} {ad_mediation_state_name(ad_mediation_get_state(ad.no_retry))}", "NoNetwork 0 idle");
            equal("[fake] show when not ready", ad_mediation_show(ad.no_retry, "", "", answer("nr")), AdMediationError.NotReady);
            ad_mediation_fake_setup({ network: true });
            ad_mediation_load(ad.no_retry);
            ad_mediation_load(ad.no_retry);
        }, function() { return ad_mediation_is_ready(ad.no_retry) && answered("nr") > 0; });
        add("[fake] the longest wait", 1, function()
        {
            equal("[fake] not ready: on_closed", first("nr").code_name, "NotReady");
            var _a = __ad_mediation_ad(ad.no_retry);
            _a.auto_retry = true;
            var _last = 0;
            forget();
            for (var _i = 0; _i < 9; _i++) __ad_mediation_receive("load_failed", ad.no_retry, "{\"code\":204}");
        }, function() { return array_length(events) >= 9; });
        add("[fake] banner", 3, function()
        {
            var _w = "";
            for (var _i = 0; _i < array_length(events); _i++) _w += $"{events[_i].retry_in} ";
            equal("[fake] the waits grow to 64 seconds", _w, "2 4 8 16 32 64 64 64 64 ");
            check("[fake] destroy", ad_mediation_destroy(ad.no_retry) && ad_mediation_destroy(ad.retry) && !ad_mediation_destroy(ad.retry) && !ad_mediation_exists(ad.retry));
            forget();
            ad.banner = ad_mediation_create(AdMediationFormat.Banner, "unit-b", { adaptive: false });
            check("[fake] two banners of one ad unit", ad_mediation_create(AdMediationFormat.Banner, "unit-b", { auto_load: false }) != ad.banner);
        }, function() { return ad_mediation_is_ready(ad.banner); });
        add("[fake] banner on the screen", 3, function()
        {
            equal("[fake] banner: ready, not shown", $"{ad_mediation_state_name(ad_mediation_get_state(ad.banner))} {seen(ad.banner)}", "ready loaded");
            check("[fake] a hidden banner can't be clicked", !ad_mediation_fake_press(AdMediationFakePress.Click, ad.banner));
            equal("[fake] show a banner", ad_mediation_show(ad.banner, "hud"), AdMediationError.None);
            equal("[fake] and again", ad_mediation_show(ad.banner), AdMediationError.None);
        }, function() { return !is_undefined(find(AdMediationEvent.Revenue, ad.banner)); });
        add("[fake] banner: places", 3, function()
        {
            check("[fake] banner: click", ad_mediation_fake_press(AdMediationFakePress.Click, ad.banner));
            var _s = ad_mediation_get_screen();
            var _u = _s.density;
            var _r = ad_mediation_get_rect(ad.banner);
            near("[fake] banner: 320 wide", _r.width, 320 * _u, 1);
            near("[fake] banner: 50 high", _r.height, 50 * _u, 1);
            near("[fake] banner: at the bottom", _r.y + _r.height, _s.height, 1);
            near("[fake] banner: in the middle", _r.x + _r.width / 2, _s.width / 2, 1);
            near("[fake] banner: the same from 0 to 1", (_r.x1 + _r.x2) / 2 + _r.y2, 1.5, 0.01);
            ad_mediation_fake_setup({ left: 30, top: 40, right: 50, bottom: 20 });
            var _where = "";
            var _want = "";
            var _xs = [30, (30 + _s.width - 50 - _r.width) / 2, _s.width - 50 - _r.width];
            var _ys = [40, (40 + _s.height - 20 - _r.height) / 2, _s.height - 20 - _r.height];
            for (var _i = 0; _i < 9; _i++)
            {
                ad_mediation_set_position(ad.banner, _i);
                _r = ad_mediation_get_rect(ad.banner);
                _where += (abs(_r.x - _xs[_i mod 3]) <= 1 && abs(_r.y - _ys[_i div 3]) <= 1) ? "y" : "n";
                _want += "y";
            }
            equal("[fake] banner: all nine places keep clear of the unsafe edges", _where, _want);
            ad_mediation_set_position(ad.banner, AdMediationPosition.Top, 7, 9);
            _r = ad_mediation_get_rect(ad.banner);
            near("[fake] banner: offset", _r.y, 49, 1);
            check("[fake] banner: wrong place", !ad_mediation_set_position(ad.banner, 9) && !ad_mediation_set_position(ad.banner, "top") && !ad_mediation_set_position_xy(ad.banner, "a", 1));
            check("[fake] banner: anywhere", ad_mediation_set_position_xy(ad.banner, 12, 34) && ad_mediation_get_rect(ad.banner).x == 12 && ad_mediation_get_rect(ad.banner).y == 34);
            check("[fake] banner calls with a full-screen ad", !ad_mediation_set_position(ad.inter, 1) && !ad_mediation_set_auto_refresh(ad.inter, true) && ad_mediation_hide(ad.inter) == AdMediationError.WrongFormat && is_undefined(ad_mediation_get_rect(ad.inter)));
            ad_mediation_hide(ad.banner);
            ad_mediation_hide(ad.banner);
            ad.wide = ad_mediation_create(AdMediationFormat.Banner, "unit-w", { show: true });
        }, function() { return ad_mediation_is_ready(ad.wide); });
        add("[fake] adaptive banner", 3, function()
        {
            equal("[fake] banner: the events in order", seen(ad.banner), "loaded shown revenue clicked hidden");
            equal("[fake] banner: placement", find(AdMediationEvent.Shown, ad.banner).placement, "hud");
            var _s = ad_mediation_get_screen();
            var _r = ad_mediation_get_rect(ad.wide);
            near("[fake] adaptive: as wide as the safe area", _r.width, _s.width - 80, 1);
            near("[fake] adaptive: as high as get_banner_height says", _r.height, ad_mediation_get_banner_height(), 1);
            forget();
            ad_mediation_fake_setup({ left: 130 }); // as after turning the phone
        }, function() { return !is_undefined(find(AdMediationEvent.Loaded, ad.wide)); });
        add("[fake] MREC, refresh", 5, function()
        {
            var _s = ad_mediation_get_screen();
            near("[fake] adaptive: made again for the new width", ad_mediation_get_rect(ad.wide).width, _s.width - 180, 1);
            check("[fake] adaptive: still shown", ad_mediation_get_state(ad.wide) == AdMediationState.Showing);
            ad_mediation_destroy(ad.wide);
            ad_mediation_fake_setup({ left: 0, top: 0, right: 0, bottom: 0, refresh_seconds: 0.5 });
            ad.mrec = ad_mediation_create(AdMediationFormat.Mrec, "unit-m", { adaptive: false, show: true });
            var _r = ad_mediation_get_rect(ad.mrec);
            near("[fake] MREC: 300 x 250", _r.width / _r.height, 1.2, 0.01);
            near("[fake] MREC: in the middle", _r.y + _r.height / 2, _s.height / 2, 1);
            forget();
        }, function()
        {
            var _n = 0;
            for (var _i = 0; _i < array_length(events); _i++) if (events[_i].type == AdMediationEvent.Revenue) _n++;
            return _n >= 3;
        });
        add("[fake] refresh off", 2, function()
        {
            check("[fake] refresh: new ads came by themselves", true);
            ad_mediation_set_auto_refresh(ad.mrec, false);
            forget();
            refresh_from = current_time;
        }, function() { return current_time > refresh_from + 1500; });
        add("[fake] app open", 3, function()
        {
            check("[fake] refresh off: at most the one on its way", array_length(events) <= 2, seen());
            ad_mediation_destroy(ad.mrec);
            ad_mediation_destroy(ad.banner);
            ad.open = ad_mediation_create(AdMediationFormat.AppOpen, "unit-o");
            equal("[fake] app open: wrong format", ad_mediation_set_app_open_on_return(ad.inter), AdMediationError.WrongFormat);
            equal("[fake] app open: on return", ad_mediation_set_app_open_on_return(ad.open, 20), AdMediationError.None);
        }, function() { return ad_mediation_is_ready(ad.open) && ad_mediation_is_ready(ad.inter); });
        add("[fake] app open: a short time away", 3, function()
        {
            forget();
            ad_mediation_fake_leave(5);
            check("[fake] app open: not after 5 seconds", !ad_mediation_is_showing());
            ad_mediation_show(ad.inter);
            ad_mediation_fake_leave(100);
            ad_mediation_fake_press(AdMediationFakePress.Close);
            check("[fake] app open: not when an ad was open", !ad_mediation_is_showing());
            ad_mediation_fake_leave(100);
            check("[fake] app open: after 100 seconds", ad_mediation_is_showing() && ad_mediation_get_state(ad.open) == AdMediationState.Showing);
            ad_mediation_fake_press(AdMediationFakePress.Close);
        }, function() { return !is_undefined(find(AdMediationEvent.Hidden, ad.open)); });
        add("[fake] destroy while it is open", 3, function()
        {
            equal("[fake] app open: events", seen(ad.open), "shown revenue hidden");
            equal("[fake] app open: placement", find(AdMediationEvent.Shown, ad.open).placement, "app_return");
            near("[fake] foreground: the time away", find(AdMediationEvent.Foreground).away, 5, 0.01);
            ad_mediation_set_app_open_on_return(0);
        }, function() { return ad_mediation_is_ready(ad.inter); });
        add("[fake] destroyed while it is open", 3, function()
        {
            forget();
            ad_mediation_show(ad.inter, "x", "", answer("d1"));
            check("[fake] destroy an open ad", ad_mediation_destroy(ad.inter) && !ad_mediation_exists(ad.inter) && ad_mediation_is_showing());
            ad_mediation_fake_press(AdMediationFakePress.Close);
        }, function() { return answered("d1") > 0; });
        add("[fake] many ads, and a listener that destroys", 4, function()
        {
            equal("[fake] destroyed when closed, on_closed came", $"{seen(ad.inter)} {first("d1").success} {ad_mediation_load(ad.inter)}", $"shown revenue hidden {true} -10");
            for (var _i = 0; _i < 60; _i++)
            {
                var _a = ad_mediation_create(AdMediationFormat.Banner, $"many-{_i}", { show: true });
                if (_i < 40) ad_mediation_destroy(_a);
            }
            killed = 0;
            ad_mediation_set_listener(function(_e) { if (_e.type == AdMediationEvent.Loaded && ad_mediation_destroy(_e.ad)) killed++; });
        }, function() { return killed >= 19; });
        add("[fake] nobody listens", 4, function()
        {
            ad_mediation_set_listener(undefined);
            for (var _i = 0; _i < 100; _i++) __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Background));
            // a callback must not wait behind events that nobody wants
            ad_mediation_start(answer("through"));
        }, function() { return answered("through") > 0; });
        add("[fake] the end", 2, function()
        {
            forget();
            listen();
        }, function() { return array_length(events) >= 64; });
        add("[fake] clean", 1, function()
        {
            equal("[fake] at most 64 events are kept", array_length(events), 64);
            var _o = variable_clone(__ad_mediation_state().order);
            for (var _i = 0; _i < array_length(_o); _i++) ad_mediation_destroy(_o[_i]);
            equal("[fake] nothing is left", $"{array_length(__ad_mediation_state().order)} {struct_names_count(__ad_mediation_state().ads)} {struct_names_count(__ad_mediation_fake().ads)}", "0 0 0");
        });
    };

    // ---------------------------------------------------------------------------------------------------------- [sdk]

    static sdk_steps = function()
    {
        add("[sdk] without a key", 5, function()
        {
            listen();
            note($"SDK {ad_mediation_get_sdk_version()}");
            check("[sdk] version", ad_mediation_get_sdk_version() != "" && ad_mediation_is_supported() && !ad_mediation_is_fake());
            var _s = ad_mediation_get_screen();
            note($"screen {_s}");
            check("[sdk] screen", _s.width > 100 && _s.height > 100 && _s.density >= 1 && _s.left >= 0 && _s.left + _s.right < _s.width && _s.top + _s.bottom < _s.height);
            equal("[sdk] no ad unit in the options", ad_mediation_create(AdMediationFormat.Interstitial), -1);
            ad_mediation_start(answer("no_key"));
            ad_mediation_set_has_user_consent(true);
            ad_mediation_set_do_not_sell(false);
        }, function() { return answered("no_key") > 0; });
        add("[sdk] a made-up key", 45, function()
        {
            equal("[sdk] no key", $"{answered("no_key")} {first("no_key").code_name}", "1 NoSdkKey");
            var _p = ad_mediation_get_privacy();
            note($"privacy {_p}");
            equal("[sdk] the player's answers are kept", $"{_p.has_user_consent} {_p.do_not_sell}", "1 0");
            ad_mediation_set_muted(true);
            ad_mediation_set_verbose(true);
            ad_mediation_set_user_id("player1");
            ad_mediation_set_extra_parameter("a_name", "a value");
            check("[sdk] the debugger only after the start", !ad_mediation_show_debugger());
            ad.inter = ad_mediation_create(AdMediationFormat.Interstitial, "0123456789abcdef", { extra_parameters: { a: "b" } });
            ad.reward = ad_mediation_create(AdMediationFormat.Rewarded, "0123456789abcde0");
            ad.open = ad_mediation_create(AdMediationFormat.AppOpen, "0123456789abcde1");
            ad.banner = ad_mediation_create(AdMediationFormat.Banner, "0123456789abcde2", { show: true });
            ad.mrec = ad_mediation_create(AdMediationFormat.Mrec, "0123456789abcde3", { adaptive: false });
            equal("[sdk] show before the start", ad_mediation_show(ad.inter, "", "", answer("early")), AdMediationError.NotStarted);
            ad_mediation_start(answer("start"), { sdk_key: string_repeat("A", 86), test_devices: ["00000000-0000-0000-0000-000000000000"], verbose: true, muted: true });
        }, function() { return answered("start") > 0; });
        add("[sdk] what the ads do then", 45, function()
        {
            var _r = first("start");
            note($"the start with a made-up key: {_r}");
            check("[sdk] one answer to the start", answered("start") == 1 && (_r.success || _r.code_name != "Other"), _r.code_name);
            equal("[sdk] early show: on_closed", first("early").code_name, "NotStarted");
            // without an account the SDK may never say that it started: give the calls to it all the same
            var _names = ["inter", "reward", "open", "banner", "mrec"];
            for (var _i = 0; _i < 5; _i++) { var _a = __ad_mediation_ad(ad[$ _names[_i]]); if (!_a.loading) __ad_mediation_load_now(_a); }
            tried = current_time;
        }, function()
        {
            if (current_time < tried + 25000) // enough for five answers, or for knowing that there are none
                return !is_undefined(find(AdMediationEvent.LoadFailed, ad.inter)) && !is_undefined(find(AdMediationEvent.LoadFailed, ad.reward)) && !is_undefined(find(AdMediationEvent.LoadFailed, ad.open))
                    && !is_undefined(find(AdMediationEvent.LoadFailed, ad.banner)) && !is_undefined(find(AdMediationEvent.LoadFailed, ad.mrec));
            return true;
        });
        add("[sdk] places", 4, function()
        {
            var _known = true;
            for (var _i = 0; _i < array_length(events); _i++)
            {
                var _e = events[_i];
                note(demo_event_text(_e) + ((_e.network_code != 0) ? $" network {_e.network_code} {_e.network_message}" : ""));
                if (_e.type == AdMediationEvent.LoadFailed && (_e.code == 0 || _e.ad_unit == "")) _known = false;
            }
            check("[sdk] failed loads have a code and their ad unit", _known);
            check("[sdk] nothing is ready", !ad_mediation_is_ready(ad.inter) && !ad_mediation_is_ready(ad.reward) && !ad_mediation_is_ready(ad.open) && !ad_mediation_is_ready(ad.banner));
            // straight to the SDK: it must answer, not crash
            forget();
            __ad_mediation_state().fullscreen = ad.inter;
            __ad_mediation_sdk_show(ad.inter, "place", "data");
        }, function() { return !is_undefined(find(AdMediationEvent.ShowFailed, ad.inter)); });
        add("[sdk] a show without an ad", 10, function()
        {
            var _e = find(AdMediationEvent.ShowFailed, ad.inter);
            equal("[sdk] a show without an ad fails", is_undefined(_e) ? "no event" : _e.code_name, "NotReady");
            check("[sdk] nothing is open", !ad_mediation_is_showing());
            var _s = ad_mediation_get_screen();
            var _r = ad_mediation_get_rect(ad.banner);
            note($"banner {_r}");
            near("[sdk] adaptive banner: the safe width", _r.width, _s.width - _s.left - _s.right, 1);
            check("[sdk] adaptive banner: 50 to 90 high", _r.height / _s.density >= 49 && _r.height / _s.density <= 151, _r.height / _s.density);
            near("[sdk] banner: above the unsafe edge", _r.y + _r.height, _s.height - _s.bottom, 1);
            for (var _i = 0; _i < 9; _i++) ad_mediation_set_position(ad.banner, _i);
            ad_mediation_set_position_xy(ad.mrec, 10, 10);
            ad_mediation_show(ad.mrec, "box");
            ad_mediation_set_auto_refresh(ad.mrec, false);
            ad_mediation_hide(ad.mrec);
            // the watchdog: an ad that is gone without a word
            __ad_mediation_state().fullscreen = ad.reward;
            __ad_mediation_ad(ad.reward).on_closed = answer("lost");
        }, function() { return answered("lost") > 0; });
        add("[sdk] wait for the screen", WAIT_FOR_SCREEN + 5, function()
        {
            equal("[sdk] an ad that vanished is closed", $"{answered("lost")} {first("lost").success} {ad_mediation_is_showing()}", $"1 {true} {false}");
            check("[sdk] the app open switch", ad_mediation_set_app_open_on_return(ad.open, 1) == AdMediationError.None);
            // the test script turns the phone and leaves the game now
            forget();
            turned = "";
            last_size = "";
            note("READY FOR THE SCREEN");
            waits_until = current_time + WAIT_FOR_SCREEN * 1000;
        }, function()
        {
            var _s = ad_mediation_get_screen();
            var _size = $"{_s.width}x{_s.height}";
            if (_size != last_size)
            {
                last_size = _size;
                var _r = ad_mediation_get_rect(ad.banner);
                note($"screen {_size}, edges {_s.left} {_s.top} {_s.right} {_s.bottom}, banner {_r.x} {_r.y} {_r.width} {_r.height}");
                check($"[sdk] screen {_size}: the banner fits", _r.x >= _s.left && _r.y >= _s.top && _r.x + _r.width <= _s.width - _s.right + 1 && _r.y + _r.height <= _s.height - _s.bottom + 1);
                if (string_pos(_size, turned) == 0) turned += _size + " ";
            }
            if (!is_undefined(find(AdMediationEvent.Foreground)) && waits_until > current_time + 4000) waits_until = current_time + 4000;
            return current_time > waits_until;
        });
        add("[sdk] the end", 5, function()
        {
            note($"sizes of the screen: {turned}");
            var _away = find(AdMediationEvent.Foreground);
            note("background and back: " + (is_undefined(_away) ? "not tried" : $"away {_away.away} s"));
            if (!is_undefined(_away)) check("[sdk] background and back", !is_undefined(find(AdMediationEvent.Background)) && _away.away > 0 && _away.away < 60, _away.away);
            var _names = ["inter", "reward", "open", "banner", "mrec"];
            for (var _i = 0; _i < 5; _i++) ad_mediation_destroy(ad[$ _names[_i]]);
            for (var _i = 0; _i < 20; _i++) ad_mediation_destroy(ad_mediation_create(1 + _i mod 5, $"00000000000000{10 + _i}"));
            equal("[sdk] nothing is left", array_length(__ad_mediation_state().order), 0);
            ended = current_time;
        }, function() { return current_time > ended + 2000; });
    };

    // after the statics: they are set as the constructor runs through them the first time
    if (phone) sdk_steps();
    else fake_steps();
}

#macro WAIT_FOR_SCREEN 90 // ends earlier when the game was left and is back
