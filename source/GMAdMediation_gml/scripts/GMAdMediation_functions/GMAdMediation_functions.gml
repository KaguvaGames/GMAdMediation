// GMAdMediation_functions: ads from many networks for GameMaker. Works with AppLovin MAX. Not made or endorsed by AppLovin.
// Android and iOS show the SDK's real ads. Windows, macOS, Linux and HTML5 have no SDK: simple fake ads take its place
// (script GMAdMediation_fake), so a game can be tested anywhere with the same calls and the same events.
//
// An ad is a number that ad_mediation_create gives. Every event goes to the one function of ad_mediation_set_listener.
// Events and answers always come in a later frame, never inside the call that caused them.

#macro AD_MEDIATION_VERSION "1.0.0"

enum AdMediationFormat { Banner = 1, Mrec = 2, Interstitial = 3, Rewarded = 4, AppOpen = 5 }

enum AdMediationEvent
{
    Started = 1,       // the SDK answered ad_mediation_start
    Loaded = 2,
    LoadFailed = 3,    // it tries again by itself, see retry_in
    Shown = 4,
    ShowFailed = 5,
    Clicked = 6,
    Hidden = 7,
    Reward = 8,        // give the reward here (or in on_closed of ad_mediation_show, never in both)
    Revenue = 9,       // what one shown ad earned
    Expanded = 10,     // a banner was opened to the whole screen
    Collapsed = 11,
    Reloaded = 12,     // a full-screen ad got too old before it was shown: the SDK loaded a new one
    Background = 13,   // the player left the game
    Foreground = 14    // and came back: away = seconds
}

/// Numbers from 204 and below -20 come from the SDK, the small negative ones from this extension.
enum AdMediationError
{
    None = 0,
    Unspecified = -1,
    NotSupported = -2,       // no SDK here, and the fake ads are off
    InvalidArgument = -3,    // message says which one
    NoActivity = -5,         // the game is closing or not on the screen
    NotStarted = -6,         // ad_mediation_start was not called or has no answer yet
    NoSdkKey = -7,           // the option "SDK key" is empty
    StartTimeout = -8,       // no answer from the SDK. It may still come: wait for the event Started
    NoAdUnit = -9,           // the ad unit ID of this format is empty in the options
    Destroyed = -10,         // the ad was destroyed
    WrongFormat = -11,       // a call for banners with a full-screen ad, or the other way around
    AlreadyShowing = -23,    // one full-screen ad at a time
    NotReady = -24,
    SdkError = -100,         // read message
    NoFill = 204,            // no network has an ad now: normal
    Network = -1000,
    NetworkTimeout = -1001,
    NoNetwork = -1009,
    AdLoadFailed = -5001,
    InvalidAdUnit = -5603
}

enum AdMediationState
{
    None = -1,               // no such ad
    Idle = 0,
    Waiting = 1,             // loads when the SDK has started, or after the wait for the next try
    Loading = 2,
    Ready = 3,               // a full-screen ad can be shown; a banner has an ad
    Showing = 4
}

enum AdMediationPosition { TopLeft = 0, Top = 1, TopRight = 2, Left = 3, Center = 4, Right = 5, BottomLeft = 6, Bottom = 7, BottomRight = 8, Custom = 9 }

#macro __AD_MEDIATION_QUEUE 64        // events kept until a listener is set
#macro __AD_MEDIATION_START_SECONDS 30
#macro __AD_MEDIATION_REWARD_GRACE 0.5 // some networks send the reward just after the ad closed
#macro __AD_MEDIATION_LOST_SECONDS 4    // an ad that is not on the screen any more, without an event

// ------------------------------------------------------------------------------------------------------ private state

/// @ignore
function __ad_mediation_state()
{
    static _s = {
        started: false,
        starting: false,
        start_limit: 0,          // current_time of the time-out
        start_waiting: [],       // callbacks
        start_result: undefined,
        listener: undefined,
        queue: [],               // events on their way
        ads: {},                 // "handle" -> ad
        order: [],               // the handles, oldest first
        next_handle: 1,
        fullscreen: 0,           // the full-screen ad on the screen
        screen: undefined,
        ticking: false,
        native_listening: false,
        muted: false,
        app_open: { ad: 0, seconds: 30, skip: false },
        consent_form: undefined, // callback
        fake_wanted: undefined,  // ad_mediation_fake_enable
        fake: undefined
    };
    return _s;
}

/// @ignore Is the real SDK in this build?
function __ad_mediation_native()
{
    static _native = (os_type == os_android || os_type == os_ios) && os_browser == browser_not_a_browser && extension_exists("GMAdMediation");
    return _native;
}

/// @ignore
function __ad_mediation_option(_name)
{
    if (!extension_exists("GMAdMediation")) return "";
    var _v = extension_get_option_value("GMAdMediation", _name);
    return is_undefined(_v) ? "" : _v;
}

/// @ignore A switch of the options: a bool on some platforms, a text on others
function __ad_mediation_option_on(_name)
{
    var _v = __ad_mediation_option(_name);
    return is_string(_v) ? (string_lower(_v) == "true" || _v == "1") : bool(_v);
}

/// @ignore
function __ad_mediation_log(_text) { show_debug_message("GMAdMediation: " + _text); }

/// @ignore
function __ad_mediation_ad(_ad)
{
    return is_numeric(_ad) ? __ad_mediation_state().ads[$ string(floor(_ad))] : undefined;
}

/// @ignore
function __ad_mediation_is_view(_format) { return _format == AdMediationFormat.Banner || _format == AdMediationFormat.Mrec; }

/// @ignore
function __ad_mediation_check_callback(_callback, _name)
{
    if (!is_undefined(_callback) && !is_callable(_callback)) throw ($"{_name}: the callback must be a function");
}

/// @ignore Starts the work that needs time: retries, events, the fake ads. Once per game.
function __ad_mediation_wake()
{
    var _s = __ad_mediation_state();
    if (!_s.ticking)
    {
        _s.ticking = true;
        time_source_start(time_source_create(time_source_global, 1, time_source_units_frames, __ad_mediation_tick, [], -1));
    }
    if (__ad_mediation_native() && !_s.native_listening)
    {
        _s.native_listening = true;
        __ad_mediation_sdk_set_listener(function(_kind, _ad, _json) { __ad_mediation_receive(_kind, _ad, _json); });
    }
}

/// @ignore
function __ad_mediation_tick()
{
    var _s = __ad_mediation_state();
    if (!is_undefined(_s.fake)) __ad_mediation_fake_tick();
    if (_s.starting && current_time > _s.start_limit) __ad_mediation_start_failed(AdMediationError.StartTimeout, "The SDK did not answer yet");

    // a copy of the handles: a listener may create and destroy ads
    var _order = _s.order;
    var _n = array_length(_order);
    for (var _i = 0; _i < _n; _i++)
    {
        if (_i >= array_length(_order)) break;
        var _ad = __ad_mediation_ad(_order[_i]);
        if (is_undefined(_ad)) continue;
        if (_ad.retry_at > 0 && current_time >= _ad.retry_at) __ad_mediation_load_now(_ad);
        if (_ad.close_at > 0 && current_time >= _ad.close_at) __ad_mediation_finish(_ad, AdMediationError.None, "");
        if (_s.fullscreen == _ad.handle && __ad_mediation_native())
        {
            // at most 0.1 s for each frame: the game stands still while an ad covers it on Android
            _ad.lost = ((__ad_mediation_sdk_state(_ad.handle) & 4) != 0) ? 0 : _ad.lost + min(delta_time / 1000000, 0.1);
            if (_ad.lost > __AD_MEDIATION_LOST_SECONDS) __ad_mediation_receive("hidden", _ad.handle, "{}");
        }
    }

    // only the events that are here now: a listener may cause new ones. Events without a listener stay.
    var _count = array_length(_s.queue);
    var _at = 0;
    repeat (_count)
    {
        if (_at >= array_length(_s.queue)) break;
        var _e = _s.queue[_at];
        var _f = is_undefined(_e.target) ? _s.listener : _e.target;
        if (is_undefined(_f)) { _at = _at + 1; continue; }
        array_delete(_s.queue, _at, 1);
        _f(_e.value);
    }
}

/// @ignore Gives `_callback` its answer in a later frame
function __ad_mediation_later(_callback, _value)
{
    if (is_undefined(_callback)) return;
    __ad_mediation_wake();
    array_push(__ad_mediation_state().queue, { target: _callback, value: _value });
}

/// @ignore An event with every field, so that a listener may read any of them
function __ad_mediation_event(_type, _ad = undefined, _data = undefined)
{
    var _has = !is_undefined(_ad);
    var _d = _data ?? {};
    return {
        type: _type,
        type_name: ad_mediation_event_name(_type),
        ad: _has ? _ad.handle : 0,
        format: _has ? _ad.format : 0,
        format_name: _has ? ad_mediation_format_name(_ad.format) : "",
        ad_unit: _has ? _ad.unit : "",
        placement: _has ? ((is_string(_d[$ "placement"]) && _d[$ "placement"] != "") ? _d[$ "placement"] : _ad.placement) : "",
        custom_data: _has ? _ad.custom_data : "",
        network: _d[$ "network"] ?? "",
        network_placement: _d[$ "network_placement"] ?? "",
        creative: _d[$ "creative"] ?? "",
        dsp: _d[$ "dsp"] ?? "",
        latency: real(_d[$ "latency"] ?? 0) / 1000,
        revenue: real(_d[$ "revenue"] ?? -1),     // US dollars; -1 = not known
        currency: "USD",
        precision: _d[$ "precision"] ?? "",
        reward_label: _d[$ "label"] ?? "",
        reward_amount: real(_d[$ "amount"] ?? 0),
        code: real(_d[$ "code"] ?? 0),
        code_name: ad_mediation_error_name(real(_d[$ "code"] ?? 0)),
        message: _d[$ "message"] ?? "",
        network_code: real(_d[$ "network_code"] ?? 0),
        network_message: _d[$ "network_message"] ?? "",
        retry_in: 0,                              // seconds until the next try, 0 = none
        away: real(_d[$ "away"] ?? 0),
        fake: ad_mediation_is_fake()
    };
}

/// @ignore
function __ad_mediation_send(_event)
{
    var _q = __ad_mediation_state().queue;
    array_push(_q, { target: undefined, value: _event });
    if (!is_undefined(__ad_mediation_state().listener) || array_length(_q) <= __AD_MEDIATION_QUEUE) return;
    // nobody listens: the oldest event goes
    for (var _i = 0; _i < array_length(_q); _i++) if (is_undefined(_q[_i].target)) { array_delete(_q, _i, 1); return; }
}

/// @ignore Everything the SDK or the fake has to say comes in here
function __ad_mediation_receive(_kind, _handle, _json)
{
    var _s = __ad_mediation_state();
    var _d = {};
    try { _d = json_parse(_json); } catch (_e) { __ad_mediation_log($"unreadable event {_kind}"); }
    switch (_kind)
    {
        case "started": __ad_mediation_start_done(_d); return;
        case "started_failed":
            if (_s.starting) __ad_mediation_start_failed(real(_d[$ "code"] ?? AdMediationError.SdkError), _d[$ "message"] ?? "");
            return;
        case "screen": _s.screen = undefined; __ad_mediation_layout_all(); return;
        case "background":
            _s.app_open.skip = _s.fullscreen != 0;
            __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Background));
            return;
        case "foreground":
            _s.screen = undefined;
            __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Foreground, undefined, _d));
            __ad_mediation_app_open_return(real(_d[$ "away"] ?? 0));
            return;
        case "consent_form":
            var _callback = _s.consent_form;
            _s.consent_form = undefined;
            __ad_mediation_later(_callback, {
                success: real(_d[$ "code"] ?? 0) == 0, code: real(_d[$ "code"] ?? 0), message: _d[$ "message"] ?? "",
                form_code: real(_d[$ "form_code"] ?? 0), form_message: _d[$ "form_message"] ?? ""
            });
            return;
    }
    var _ad = __ad_mediation_ad(_handle);
    if (is_undefined(_ad)) return; // destroyed
    switch (_kind)
    {
        case "loaded":
            _ad.loading = false;
            _ad.ready = true;
            _ad.tries = 0;
            _ad.retry_at = 0;
            _ad.info = _d;
            var _e = __ad_mediation_event(AdMediationEvent.Loaded, _ad, _d);
            __ad_mediation_send(_e);
            _ad.info = _e;
            if (__ad_mediation_is_view(_ad.format))
            {
                if (_ad.adaptive == 2 && real(_d[$ "height"] ?? 0) > 0) _ad.ad_height = real(_d.height) * __ad_mediation_screen().density;
                __ad_mediation_layout(_ad);
            }
            break;
        case "load_failed":
            _ad.loading = false;
            _ad.ready = false;
            var _e = __ad_mediation_event(AdMediationEvent.LoadFailed, _ad, _d);
            // AppLovin's advice: 2, 4, 8, ... 64 seconds. Banners try again by themselves.
            if (_ad.auto_retry && !__ad_mediation_is_view(_ad.format))
            {
                _ad.tries = _ad.tries + 1;
                _e.retry_in = power(2, min(6, _ad.tries));
                _ad.retry_at = current_time + _e.retry_in * 1000;
            }
            __ad_mediation_send(_e);
            break;
        case "shown":
            _ad.lost = 0;
            __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Shown, _ad, _d));
            break;
        case "show_failed": __ad_mediation_show_failed(_ad, real(_d[$ "code"] ?? AdMediationError.Unspecified), _d[$ "message"] ?? "", _d); break;
        case "hidden":
            if (_s.fullscreen != _ad.handle) break; // told twice
            _s.fullscreen = 0;
            _ad.ready = false;
            __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Hidden, _ad, _d));
            if (_ad.format == AdMediationFormat.Rewarded && !_ad.rewarded) _ad.close_at = current_time + __AD_MEDIATION_REWARD_GRACE * 1000;
            else __ad_mediation_finish(_ad, AdMediationError.None, "");
            break;
        case "reward":
            var _e = __ad_mediation_event(AdMediationEvent.Reward, _ad, _d);
            _ad.rewarded = true;
            _ad.reward_label = _e.reward_label;
            _ad.reward_amount = _e.reward_amount;
            __ad_mediation_send(_e);
            if (_ad.close_at > 0) __ad_mediation_finish(_ad, AdMediationError.None, "");
            break;
        case "clicked": __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Clicked, _ad, _d)); break;
        case "revenue": __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Revenue, _ad, _d)); break;
        case "expanded": __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Expanded, _ad, _d)); break;
        case "collapsed": __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Collapsed, _ad, _d)); break;
        case "reloaded":
            var _e = __ad_mediation_event(AdMediationEvent.Reloaded, _ad, _d);
            _ad.info = _e;
            __ad_mediation_send(_e);
            break;
    }
}

/// @ignore The end of one ad_mediation_show: on_closed, then the next ad, or the end of the ad
function __ad_mediation_finish(_ad, _code, _message)
{
    _ad.close_at = 0;
    var _callback = _ad.on_closed;
    _ad.on_closed = undefined;
    __ad_mediation_later(_callback, {
        success: _code == AdMediationError.None, rewarded: _ad.rewarded, reward_label: _ad.reward_label, reward_amount: _ad.reward_amount,
        ad: _ad.handle, code: _code, code_name: ad_mediation_error_name(_code), message: _message
    });
    if (_ad.dying) __ad_mediation_remove(_ad);
    else if (_ad.auto_load) ad_mediation_load(_ad.handle);
}

/// @ignore
function __ad_mediation_show_failed(_ad, _code, _message, _data = undefined)
{
    var _s = __ad_mediation_state();
    if (_s.fullscreen == _ad.handle) _s.fullscreen = 0;
    _ad.ready = false;
    var _d = _data ?? {};
    _d[$ "code"] = _code;
    _d[$ "message"] = _message;
    __ad_mediation_send(__ad_mediation_event(AdMediationEvent.ShowFailed, _ad, _d));
    __ad_mediation_finish(_ad, _code, _message);
}

/// @ignore
function __ad_mediation_remove(_ad)
{
    var _s = __ad_mediation_state();
    struct_remove(_s.ads, string(_ad.handle));
    var _at = array_get_index(_s.order, _ad.handle);
    if (_at >= 0) array_delete(_s.order, _at, 1);
    if (_s.app_open.ad == _ad.handle) _s.app_open.ad = 0;
    if (!_ad.made) return;
    if (__ad_mediation_native()) __ad_mediation_sdk_destroy(_ad.handle);
    else __ad_mediation_fake_destroy(_ad.handle);
}

// -------------------------------------------------------------------------------------------------------------- start

/// @desc True where ads can show: Android and iOS, and anywhere else while the fake ads are on.
/// @returns {Bool}
function ad_mediation_is_supported() { return __ad_mediation_native() || __ad_mediation_fake_on(); }

/// @desc True when the ads are fake ones (computers and browser). Never on Android and iOS.
/// @returns {Bool}
function ad_mediation_is_fake() { return !__ad_mediation_native() && __ad_mediation_fake_on(); }

/// @desc True when the SDK has started: ads load from now on.
/// @returns {Bool}
function ad_mediation_is_started() { return __ad_mediation_state().started; }

/// @desc Starts the SDK. Ask the player for consent first. Call it once, early; ads may be created before the answer.
/// @param {Function,Undefined} _callback callback(result), always called once: { success, code, code_name, message, country,
/// european (1 yes, 0 no, -1 unknown), tracking (Apple's answer 0-3, -1 elsewhere), test_mode, sdk_version, fake }
/// @param {Struct,Undefined} _options Any of: sdk_key, user_id, muted, verbose, test_devices, ad_units, extra_parameters,
/// has_user_consent, do_not_sell, consent_flow { privacy_url, terms_url, show_in_gdpr, pretend_europe }
function ad_mediation_start(_callback = undefined, _options = undefined)
{
    __ad_mediation_check_callback(_callback, "ad_mediation_start");
    __ad_mediation_wake();
    var _s = __ad_mediation_state();
    if (_s.started) { __ad_mediation_later(_callback, _s.start_result); return; }
    var _o = __ad_mediation_start_options(_options);
    if (_o.error != "") { __ad_mediation_start_answer(_callback, AdMediationError.InvalidArgument, "ad_mediation_start: " + _o.error); return; }
    if (!ad_mediation_is_supported()) { __ad_mediation_start_answer(_callback, AdMediationError.NotSupported, "There are ads on Android and iOS only, and the fake ads are off"); return; }
    if (!is_undefined(_callback)) array_push(_s.start_waiting, _callback);
    if (_s.starting) return;
    if (__ad_mediation_native() && _o.config.key == "")
    {
        __ad_mediation_start_failed(AdMediationError.NoSdkKey, "Put your SDK key into the option 'SDK key' of the extension GMAdMediation");
        return;
    }
    if (!is_undefined(_o.consent)) ad_mediation_set_has_user_consent(_o.consent);
    if (!is_undefined(_o.do_not_sell)) ad_mediation_set_do_not_sell(_o.do_not_sell);
    _s.starting = true;
    _s.muted = _o.config.muted;
    // the SDK's consent form can stay open as long as the player likes
    _s.start_limit = current_time + (_o.config.consent_flow.enabled ? 1800 : __AD_MEDIATION_START_SECONDS) * 1000;
    if (__ad_mediation_native())
    {
        if (string_length(_o.config.key) != 86) __ad_mediation_log($"the SDK key has {string_length(_o.config.key)} characters, AppLovin's have 86");
        var _google = __ad_mediation_option_on("NetAdMob") || __ad_mediation_option_on("NetAdManager") || __ad_mediation_option_on("ConsentFlow");
        if (_google && !__ad_mediation_option_on("WriteAdMobAppId")) __ad_mediation_log("the option 'Write the AdMob app ID' is off: another extension must write it");
        if (_o.config.consent_flow.enabled && !__ad_mediation_option_on("ConsentFlow")) __ad_mediation_log("consent_flow needs the option 'Add Google's consent form (UMP)'");
        __ad_mediation_sdk_start(json_stringify(_o.config));
    }
    else __ad_mediation_fake_start(_o.config);
}

/// @ignore Checks the options of the start
function __ad_mediation_start_options(_options)
{
    var _key = __ad_mediation_option("SdkKey");
    var _r = {
        error: "", consent: undefined, do_not_sell: undefined,
        config: {
            key: is_string(_key) ? string_trim(_key) : "", user_id: "", muted: __ad_mediation_state().muted, verbose: false,
            plugin_version: "GMAdMediation-" + AD_MEDIATION_VERSION, test_devices: [], ad_units: [], extra: {},
            consent_flow: { enabled: false, privacy_url: "", terms_url: "", show_in_gdpr: false, pretend_europe: false }
        }
    };
    if (is_undefined(_options)) return _r;
    if (!is_struct(_options)) { _r.error = "options must be a struct"; return _r; }
    var _names = struct_get_names(_options);
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        var _n = _names[_i];
        var _v = _options[$ _n];
        switch (_n)
        {
            case "sdk_key":
                if (!is_string(_v)) { _r.error = "sdk_key must be a string"; return _r; }
                _r.config.key = string_trim(_v);
                break;
            case "user_id":
                if (!is_string(_v)) { _r.error = "user_id must be a string"; return _r; }
                _r.config.user_id = _v;
                break;
            case "muted":
            case "verbose":
            case "has_user_consent":
            case "do_not_sell":
                if (!is_bool(_v) && !is_numeric(_v)) { _r.error = _n + " must be true or false"; return _r; }
                if (_n == "muted") _r.config.muted = bool(_v);
                else if (_n == "verbose") _r.config.verbose = bool(_v);
                else if (_n == "do_not_sell") _r.do_not_sell = bool(_v);
                else _r.consent = bool(_v);
                break;
            case "test_devices":
            case "ad_units":
                if (is_string(_v)) _v = [_v];
                if (!is_array(_v)) { _r.error = _n + " must be an array of strings"; return _r; }
                for (var _k = 0; _k < array_length(_v); _k++) if (!is_string(_v[_k])) { _r.error = _n + " must hold strings"; return _r; }
                if (_n == "ad_units") _r.config.ad_units = _v;
                else _r.config.test_devices = _v;
                break;
            case "extra_parameters":
                var _x = __ad_mediation_extra(_v);
                if (is_undefined(_x)) { _r.error = "extra_parameters must be a struct of strings"; return _r; }
                _r.config.extra = _x;
                break;
            case "consent_flow":
                if (!is_struct(_v)) { _r.error = "consent_flow must be a struct"; return _r; }
                var _url = _v[$ "privacy_url"];
                if (!is_string(_url) || string_pos("http", _url) != 1) { _r.error = "consent_flow needs privacy_url, the web address of your privacy policy"; return _r; }
                var _terms = _v[$ "terms_url"] ?? "";
                if (!is_string(_terms)) { _r.error = "consent_flow: terms_url must be a string"; return _r; }
                _r.config.consent_flow = { enabled: true, privacy_url: _url, terms_url: _terms, show_in_gdpr: bool(_v[$ "show_in_gdpr"] ?? false), pretend_europe: bool(_v[$ "pretend_europe"] ?? false) };
                break;
            default:
                _r.error = $"unknown option '{_n}'";
                return _r;
        }
    }
    return _r;
}

/// @ignore The SDK's extra parameters: names and texts. undefined = wrong
function __ad_mediation_extra(_v)
{
    if (is_undefined(_v)) return {};
    if (!is_struct(_v)) return undefined;
    var _r = {};
    var _names = struct_get_names(_v);
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        if (is_struct(_v[$ _names[_i]]) || is_array(_v[$ _names[_i]])) return undefined;
        _r[$ _names[_i]] = string(_v[$ _names[_i]]);
    }
    return _r;
}

/// @ignore
function __ad_mediation_start_result(_code, _message, _d)
{
    var _place = real(_d[$ "geography"] ?? 0);
    return {
        success: _code == AdMediationError.None, code: _code, code_name: ad_mediation_error_name(_code), message: _message,
        country: _d[$ "country"] ?? "", european: (_place == 1) ? 1 : ((_place == 2) ? 0 : -1), tracking: real(_d[$ "tracking"] ?? -1),
        test_mode: bool(_d[$ "test_mode"] ?? false), sdk_version: ad_mediation_get_sdk_version(), fake: ad_mediation_is_fake()
    };
}

/// @ignore
function __ad_mediation_start_answer(_callback, _code, _message)
{
    __ad_mediation_log(_message);
    __ad_mediation_later(_callback, __ad_mediation_start_result(_code, _message, {}));
}

/// @ignore
function __ad_mediation_start_failed(_code, _message)
{
    var _s = __ad_mediation_state();
    _s.starting = false;
    var _list = _s.start_waiting;
    _s.start_waiting = [];
    __ad_mediation_log(_message);
    for (var _i = 0; _i < array_length(_list); _i++) __ad_mediation_later(_list[_i], __ad_mediation_start_result(_code, _message, {}));
}

/// @ignore
function __ad_mediation_start_done(_d)
{
    var _s = __ad_mediation_state();
    if (_s.started) return;
    _s.started = true;
    _s.starting = false;
    _s.start_result = __ad_mediation_start_result(AdMediationError.None, "", _d);
    var _list = _s.start_waiting;
    _s.start_waiting = [];
    for (var _i = 0; _i < array_length(_list); _i++) __ad_mediation_later(_list[_i], _s.start_result);
    __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Started));
    for (var _i = 0; _i < array_length(_s.order); _i++)
    {
        var _ad = __ad_mediation_ad(_s.order[_i]);
        if (!is_undefined(_ad) && _ad.wanted) __ad_mediation_load_now(_ad);
    }
}

/// @desc The one function that gets every event: listener(event). Events that came before it are kept (the last 64).
/// @param {Function,Undefined} _listener undefined: nobody listens any more
function ad_mediation_set_listener(_listener)
{
    __ad_mediation_check_callback(_listener, "ad_mediation_set_listener");
    __ad_mediation_wake();
    __ad_mediation_state().listener = _listener;
}

// ---------------------------------------------------------------------------------------------------- settings, privacy

/// @ignore
function __ad_mediation_set(_name, _value)
{
    if (__ad_mediation_native()) __ad_mediation_sdk_set(_name, _value);
    else if (__ad_mediation_fake_on()) __ad_mediation_fake_set_value(_name, _value);
}

/// @desc Ads without sound. Not every network follows it. Before or after the start.
/// @param {Bool} _muted
function ad_mediation_set_muted(_muted)
{
    __ad_mediation_state().muted = bool(_muted);
    __ad_mediation_set("muted", _muted ? "1" : "0");
}

/// @desc Your own name for this player, for rewards that your server checks. Never an e-mail or a real name.
/// @param {String} _user_id
function ad_mediation_set_user_id(_user_id) { __ad_mediation_set("user_id", string(_user_id)); }

/// @desc The SDK writes everything it does to the log. For tests.
/// @param {Bool} _verbose
function ad_mediation_set_verbose(_verbose) { __ad_mediation_set("verbose", _verbose ? "1" : "0"); }

/// @desc One of the SDK's extra parameters, as AppLovin's support or documentation gives them.
/// @param {String} _name
/// @param {String} _value
function ad_mediation_set_extra_parameter(_name, _value) { __ad_mediation_set("extra:" + string(_name), string(_value)); }

/// @desc Did the player agree to personal ads? Before the start. Not needed when a consent extension such as GMUMP asked
/// with Google's form: the SDK reads that answer by itself.
/// @param {Bool} _consent
function ad_mediation_set_has_user_consent(_consent) { __ad_mediation_set("consent", _consent ? "1" : "0"); }

/// @desc Did the player say "do not sell or share my data" (states of the USA)? Before the start.
/// @param {Bool} _do_not_sell
function ad_mediation_set_do_not_sell(_do_not_sell) { __ad_mediation_set("do_not_sell", _do_not_sell ? "1" : "0"); }

/// @desc Takes the answer of a consent extension: a struct with ready, has_user_consent and do_not_sell, as GMUMP's
/// ump_for_applovin() gives it.
/// @param {Struct} _consent
/// @returns {Bool} False: there is no answer yet, so don't start the SDK
function ad_mediation_set_consent(_consent)
{
    if (!is_struct(_consent) || !(_consent[$ "ready"] ?? false)) return false;
    if (!is_undefined(_consent[$ "has_user_consent"])) ad_mediation_set_has_user_consent(_consent[$ "has_user_consent"]);
    if (!is_undefined(_consent[$ "do_not_sell"])) ad_mediation_set_do_not_sell(_consent[$ "do_not_sell"]);
    return true;
}

/// @desc What the SDK knows about the player's answers.
/// @returns {Struct} { has_user_consent, do_not_sell, european_form } each 1 yes, 0 no, -1 not set. european_form: what the
/// answer saved by a consent form (IAB TCF) says about AppLovin. And has_form: can ad_mediation_show_consent_form work?
function ad_mediation_get_privacy()
{
    var _d = {};
    if (__ad_mediation_native()) _d = json_parse(__ad_mediation_sdk_privacy());
    else if (__ad_mediation_fake_on()) _d = __ad_mediation_fake_privacy();
    return {
        has_user_consent: (_d[$ "consent_set"] ?? false) ? real(bool(_d[$ "consent"] ?? false)) : -1,
        do_not_sell: (_d[$ "do_not_sell_set"] ?? false) ? real(bool(_d[$ "do_not_sell"] ?? false)) : -1,
        european_form: real(_d[$ "vendor"] ?? -1),
        has_form: bool(_d[$ "has_form"] ?? false)
    };
}

/// @desc Shows the consent form of the SDK's own consent flow again, from a button in your settings.
/// @param {Function,Undefined} _callback callback(result): { success, code, message, form_code, form_message }
function ad_mediation_show_consent_form(_callback = undefined)
{
    __ad_mediation_check_callback(_callback, "ad_mediation_show_consent_form");
    __ad_mediation_wake();
    var _s = __ad_mediation_state();
    var _why = "";
    if (!__ad_mediation_native()) _why = "The consent form is on Android and iOS only";
    else if (!_s.started) _why = "Start the SDK first";
    else if (!is_undefined(_s.consent_form)) _why = "The form is open";
    if (_why != "")
    {
        var _code = !__ad_mediation_native() ? AdMediationError.NotSupported : (_s.started ? AdMediationError.AlreadyShowing : AdMediationError.NotStarted);
        __ad_mediation_later(_callback, { success: false, code: _code, message: _why, form_code: 0, form_message: "" });
        return;
    }
    _s.consent_form = _callback ?? function(_r) { };
    __ad_mediation_sdk_show_consent_form();
}

/// @desc Opens the SDK's own test screen: which networks work, and test ads. For you, not for players. After the start.
/// @param {Bool} _creative true: the one about the ads shown last, to report a bad ad
/// @returns {Bool} False: not here, or not started
function ad_mediation_show_debugger(_creative = false)
{
    if (!__ad_mediation_native() || !__ad_mediation_state().started) return false;
    __ad_mediation_sdk_show_debugger(bool(_creative));
    return true;
}

/// @returns {String} The version of the SDK, "fake" or ""
function ad_mediation_get_sdk_version()
{
    if (__ad_mediation_native()) return __ad_mediation_sdk_version();
    return __ad_mediation_fake_on() ? "fake" : "";
}

/// @returns {String} The version of this extension
function ad_mediation_get_version() { return AD_MEDIATION_VERSION; }

// ------------------------------------------------------------------------------------------------------------- the ads

/// @desc Makes an ad and starts to load it. May be called before the SDK has started.
/// A full-screen ad exists once per ad unit: creating it again gives the same number.
/// @param {Real} _format AdMediationFormat
/// @param {String} _ad_unit The ad unit ID. "" or undefined: the one in the options of the extension
/// @param {Struct,Undefined} _options All: auto_load, auto_retry, extra_parameters. Banners and MRECs also: position, offset_x,
/// offset_y, safe_area, adaptive, width, max_height, background, placement, custom_data, show
/// @returns {Real} The ad, or -1 (the log says why)
function ad_mediation_create(_format, _ad_unit = "", _options = undefined)
{
    if (!is_numeric(_format) || _format < 1 || _format > 5 || _format != floor(_format)) { __ad_mediation_log("ad_mediation_create: format must be an AdMediationFormat"); return -1; }
    if (!is_string(_ad_unit)) { __ad_mediation_log("ad_mediation_create: the ad unit must be a string"); return -1; }
    if (!is_undefined(_options) && !is_struct(_options)) { __ad_mediation_log("ad_mediation_create: options must be a struct"); return -1; }
    __ad_mediation_wake();
    var _s = __ad_mediation_state();
    var _unit = string_trim(_ad_unit);
    if (_unit == "") _unit = ad_mediation_get_default_ad_unit(_format);
    if (_unit == "" && __ad_mediation_native())
    {
        __ad_mediation_log($"ad_mediation_create: the option for the ad unit ID '{ad_mediation_format_name(_format)}' is empty");
        return -1;
    }
    if (_unit == "") _unit = "fake-" + string_lower(string_replace_all(ad_mediation_format_name(_format), " ", "-"));
    var _is_view = __ad_mediation_is_view(_format);
    if (!_is_view)
        for (var _i = 0; _i < array_length(_s.order); _i++)
        {
            var _old = __ad_mediation_ad(_s.order[_i]);
            if (_old.format == _format && _old.unit == _unit) { _old.dying = false; return _old.handle; }
        }
    var _o = _options ?? {};
    var _extra = __ad_mediation_extra(_o[$ "extra_parameters"]);
    if (is_undefined(_extra)) { __ad_mediation_log("ad_mediation_create: extra_parameters must be a struct of strings"); return -1; }
    var _known = ["auto_load", "auto_retry", "extra_parameters", "position", "offset_x", "offset_y", "safe_area", "adaptive", "width", "max_height", "background", "placement", "custom_data", "show"];
    var _names = struct_get_names(_o);
    for (var _i = 0; _i < array_length(_names); _i++)
        if (!array_contains(_known, _names[_i])) { __ad_mediation_log($"ad_mediation_create: unknown option '{_names[_i]}'"); return -1; }

    var _ad = {
        handle: _s.next_handle, format: _format, unit: _unit, extra: _extra,
        made: false, wanted: false, loading: false, ready: false, dying: false,
        tries: 0, retry_at: 0, close_at: 0, lost: 0, info: undefined,
        auto_load: bool(_o[$ "auto_load"] ?? true), auto_retry: bool(_o[$ "auto_retry"] ?? true),
        placement: string(_o[$ "placement"] ?? ""), custom_data: string(_o[$ "custom_data"] ?? ""),
        on_closed: undefined, rewarded: false, reward_label: "", reward_amount: 0,
        // banners and MRECs
        shown: false, refresh: true, safe_area: bool(_o[$ "safe_area"] ?? true),
        position: clamp(floor(_o[$ "position"] ?? ((_format == AdMediationFormat.Banner) ? AdMediationPosition.Bottom : AdMediationPosition.Center)), 0, 8),
        offset_x: real(_o[$ "offset_x"] ?? 0), offset_y: real(_o[$ "offset_y"] ?? 0),
        adaptive: 0, wanted_width: real(_o[$ "width"] ?? 0), max_height: max(0, real(_o[$ "max_height"] ?? 0)),
        ad_width: 0, ad_height: 0, left: 0, top: 0, colour: _o[$ "background"] ?? -1
    };
    if (_is_view)
    {
        if (bool(_o[$ "adaptive"] ?? (_format == AdMediationFormat.Banner))) _ad.adaptive = (_ad.max_height > 0 || _format == AdMediationFormat.Mrec) ? 2 : 1;
        __ad_mediation_measure(_ad);
    }
    _s.next_handle = _s.next_handle + 1;
    _s.ads[$ string(_ad.handle)] = _ad;
    array_push(_s.order, _ad.handle);
    if (ad_mediation_is_supported()) __ad_mediation_make(_ad);
    if (_is_view && bool(_o[$ "show"] ?? false)) ad_mediation_show(_ad.handle);
    if (_ad.auto_load) ad_mediation_load(_ad.handle);
    return _ad.handle;
}

/// @ignore Makes the ad in the SDK, or makes it again with a new width
function __ad_mediation_make(_ad)
{
    _ad.made = true;
    if (__ad_mediation_native())
    {
        __ad_mediation_sdk_create(_ad.handle, _ad.format, _ad.unit, _ad.adaptive, round(_ad.ad_width), round(_ad.max_height), json_stringify(_ad.extra));
        if (__ad_mediation_is_view(_ad.format)) __ad_mediation_sdk_view_options(_ad.handle, _ad.placement, _ad.custom_data, _ad.colour);
    }
    else __ad_mediation_fake_create(_ad);
}

/// @ignore
function __ad_mediation_load_now(_ad)
{
    _ad.wanted = false;
    _ad.retry_at = 0;
    _ad.loading = true;
    if (__ad_mediation_native()) __ad_mediation_sdk_load(_ad.handle);
    else __ad_mediation_fake_load(_ad.handle);
}

/// @desc Loads the ad. Needed only with auto_load: false, or to try again now instead of after the wait.
/// Before the start it is remembered.
/// @param {Real} _ad
/// @returns {Real} AdMediationError.None, also when it is loading or loaded already
function ad_mediation_load(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return AdMediationError.Destroyed;
    var _s = __ad_mediation_state();
    if (!ad_mediation_is_supported()) return AdMediationError.NotSupported;
    if (!_s.started) { _a.wanted = true; return AdMediationError.None; }
    if (_a.loading || _s.fullscreen == _a.handle || (_a.ready && !__ad_mediation_is_view(_a.format))) return AdMediationError.None;
    __ad_mediation_load_now(_a);
    return AdMediationError.None;
}

/// @desc Can the ad be shown now? A banner: does it have an ad?
/// @param {Real} _ad
/// @returns {Bool}
function ad_mediation_is_ready(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying || !__ad_mediation_state().started) return false;
    if (!__ad_mediation_native() || __ad_mediation_is_view(_a.format)) return _a.ready;
    return (__ad_mediation_sdk_state(_a.handle) & 1) != 0;
}

/// @desc Shows the ad. A full-screen ad: when it is ready, else the answer says why not (on_closed is called all the same).
/// A banner or MREC: from now on; its ad appears as soon as there is one.
/// @param {Real} _ad
/// @param {String} _placement Where in the game: a name for your reports, such as "level_end"
/// @param {String} _custom_data For rewards that your server checks
/// @param {Function,Undefined} _on_closed Full-screen ads: on_closed(result), called once, when the ad is gone or could not
/// be shown: { success, rewarded, reward_label, reward_amount, ad, code, code_name, message }
/// @returns {Real} AdMediationError
function ad_mediation_show(_ad, _placement = undefined, _custom_data = undefined, _on_closed = undefined)
{
    __ad_mediation_check_callback(_on_closed, "ad_mediation_show");
    var _s = __ad_mediation_state();
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying)
    {
        __ad_mediation_later(_on_closed, { success: false, rewarded: false, reward_label: "", reward_amount: 0, ad: is_numeric(_ad) ? _ad : -1,
            code: AdMediationError.Destroyed, code_name: "Destroyed", message: "There is no such ad" });
        return AdMediationError.Destroyed;
    }
    if (__ad_mediation_is_view(_a.format))
    {
        var _new = (!is_undefined(_placement) && string(_placement) != _a.placement) || (!is_undefined(_custom_data) && string(_custom_data) != _a.custom_data);
        if (!is_undefined(_placement)) _a.placement = string(_placement);
        if (!is_undefined(_custom_data)) _a.custom_data = string(_custom_data);
        if (!ad_mediation_is_supported()) return AdMediationError.NotSupported;
        if (_new && __ad_mediation_native()) __ad_mediation_sdk_view_options(_a.handle, _a.placement, _a.custom_data, _a.colour);
        if (_a.shown) return AdMediationError.None;
        _a.shown = true;
        __ad_mediation_layout(_a);
        __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Shown, _a, _a.info));
        return AdMediationError.None;
    }
    var _code = AdMediationError.None;
    var _why = "";
    if (!ad_mediation_is_supported()) { _code = AdMediationError.NotSupported; _why = "There are no ads on this platform"; }
    else if (!_s.started) { _code = AdMediationError.NotStarted; _why = "The SDK has not started"; }
    else if (_s.fullscreen != 0 || _a.close_at > 0) { _code = AdMediationError.AlreadyShowing; _why = "Another full-screen ad is open"; }
    else if (!ad_mediation_is_ready(_ad)) { _code = AdMediationError.NotReady; _why = "The ad is not ready"; }
    if (_code != AdMediationError.None)
    {
        // the ad itself is not touched: it may be loading, or be the one on the screen
        var _e = __ad_mediation_event(AdMediationEvent.ShowFailed, _a, { code: _code, message: _why, placement: string(_placement ?? "") });
        __ad_mediation_send(_e);
        __ad_mediation_later(_on_closed, { success: false, rewarded: false, reward_label: "", reward_amount: 0, ad: _a.handle,
            code: _code, code_name: ad_mediation_error_name(_code), message: _why });
        if (_code == AdMediationError.NotReady && _a.auto_load && _a.retry_at == 0) ad_mediation_load(_ad);
        return _code;
    }
    _a.placement = string(_placement ?? "");
    _a.custom_data = string(_custom_data ?? "");
    _a.on_closed = _on_closed;
    _a.rewarded = false;
    _a.reward_label = "";
    _a.reward_amount = 0;
    _a.lost = 0;
    _s.fullscreen = _a.handle;
    if (__ad_mediation_native()) __ad_mediation_sdk_show(_a.handle, _a.placement, _a.custom_data);
    else __ad_mediation_fake_show(_a.handle);
    return AdMediationError.None;
}

/// @desc Hides a banner or MREC. It stays loaded and does not fetch new ads meanwhile.
/// Full-screen ads are closed by the player only.
/// @param {Real} _ad
/// @returns {Real} AdMediationError
function ad_mediation_hide(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return AdMediationError.Destroyed;
    if (!__ad_mediation_is_view(_a.format)) return AdMediationError.WrongFormat;
    if (!_a.shown) return AdMediationError.None;
    _a.shown = false;
    __ad_mediation_layout(_a);
    __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Hidden, _a, _a.info));
    return AdMediationError.None;
}

/// @desc Ends the ad and frees it. A full-screen ad that is on the screen ends when the player closes it.
/// @param {Real} _ad
/// @returns {Bool} False: there was no such ad
function ad_mediation_destroy(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return false;
    if (__ad_mediation_state().fullscreen == _a.handle || _a.close_at > 0) { _a.dying = true; return true; }
    if (_a.shown) __ad_mediation_send(__ad_mediation_event(AdMediationEvent.Hidden, _a, _a.info));
    __ad_mediation_remove(_a);
    return true;
}

/// @param {Real} _ad
/// @returns {Bool}
function ad_mediation_exists(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    return !is_undefined(_a) && !_a.dying;
}

/// @param {Real} _ad
/// @returns {Real} AdMediationState
function ad_mediation_get_state(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return AdMediationState.None;
    if (__ad_mediation_state().fullscreen == _a.handle || (_a.shown && _a.ready)) return AdMediationState.Showing;
    if (_a.ready) return AdMediationState.Ready;
    if (_a.loading) return AdMediationState.Loading;
    return (_a.wanted || _a.retry_at > 0) ? AdMediationState.Waiting : AdMediationState.Idle;
}

/// @desc The event Loaded (or Reloaded) of the ad that is in there now: network, revenue and so on.
/// @param {Real} _ad
/// @returns {Struct,Undefined} undefined: nothing loaded yet
function ad_mediation_get_info(_ad)
{
    var _a = __ad_mediation_ad(_ad);
    return is_undefined(_a) ? undefined : _a.info;
}

/// @desc Is a full-screen ad open? Stop the game and its sound then.
/// @returns {Bool}
function ad_mediation_is_showing() { return __ad_mediation_state().fullscreen != 0; }

/// @desc The ad unit ID in the options of the extension, for this phone's system.
/// @param {Real} _format AdMediationFormat
/// @returns {String} "" = empty
function ad_mediation_get_default_ad_unit(_format)
{
    static _names = ["", "Banner", "Mrec", "Interstitial", "Rewarded", "AppOpen"];
    if (!is_numeric(_format) || _format < 1 || _format > 5) return "";
    var _v = __ad_mediation_option(((os_type == os_ios) ? "iOS" : "Android") + _names[_format]);
    return is_string(_v) ? string_trim(_v) : "";
}

/// @desc Shows an app open ad by itself when the player comes back to the game after a while. Not after a full-screen ad.
/// @param {Real} _ad An ad of AdMediationFormat.AppOpen. 0: no more
/// @param {Real} _min_seconds Only after at least so many seconds away
/// @returns {Real} AdMediationError
function ad_mediation_set_app_open_on_return(_ad, _min_seconds = 30)
{
    var _o = __ad_mediation_state().app_open;
    if (is_numeric(_ad) && _ad == 0) { _o.ad = 0; return AdMediationError.None; }
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return AdMediationError.Destroyed;
    if (_a.format != AdMediationFormat.AppOpen) return AdMediationError.WrongFormat;
    _o.ad = _a.handle;
    _o.seconds = max(0, real(_min_seconds));
    return AdMediationError.None;
}

/// @ignore
function __ad_mediation_app_open_return(_away)
{
    var _s = __ad_mediation_state();
    var _o = _s.app_open;
    if (_o.ad != 0 && !_o.skip && _away >= _o.seconds && _s.fullscreen == 0 && ad_mediation_is_ready(_o.ad)) ad_mediation_show(_o.ad, "app_return");
}

// -------------------------------------------------------------------------------------------------------------- names

/// @param {Real} _event AdMediationEvent
/// @returns {String}
function ad_mediation_event_name(_event)
{
    static _names = ["", "started", "loaded", "load_failed", "shown", "show_failed", "clicked", "hidden", "reward", "revenue", "expanded", "collapsed", "reloaded", "background", "foreground"];
    return (is_numeric(_event) && _event >= 1 && _event < array_length(_names)) ? _names[_event] : "unknown";
}

/// @param {Real} _format AdMediationFormat
/// @returns {String}
function ad_mediation_format_name(_format)
{
    static _names = ["", "banner", "mrec", "interstitial", "rewarded", "app open"];
    return (is_numeric(_format) && _format >= 1 && _format <= 5) ? _names[_format] : "unknown";
}

/// @param {Real} _state AdMediationState
/// @returns {String}
function ad_mediation_state_name(_state)
{
    static _names = ["none", "idle", "waiting", "loading", "ready", "showing"];
    return (is_numeric(_state) && _state >= -1 && _state <= 4) ? _names[_state + 1] : "unknown";
}

/// @param {Real} _code AdMediationError
/// @returns {String}
function ad_mediation_error_name(_code)
{
    switch (_code)
    {
        case AdMediationError.None: return "None";
        case AdMediationError.Unspecified: return "Unspecified";
        case AdMediationError.NotSupported: return "NotSupported";
        case AdMediationError.InvalidArgument: return "InvalidArgument";
        case AdMediationError.NoActivity: return "NoActivity";
        case AdMediationError.NotStarted: return "NotStarted";
        case AdMediationError.NoSdkKey: return "NoSdkKey";
        case AdMediationError.StartTimeout: return "StartTimeout";
        case AdMediationError.NoAdUnit: return "NoAdUnit";
        case AdMediationError.Destroyed: return "Destroyed";
        case AdMediationError.WrongFormat: return "WrongFormat";
        case AdMediationError.AlreadyShowing: return "AlreadyShowing";
        case AdMediationError.NotReady: return "NotReady";
        case AdMediationError.SdkError: return "SdkError";
        case AdMediationError.NoFill: return "NoFill";
        case AdMediationError.Network: return "Network";
        case AdMediationError.NetworkTimeout: return "NetworkTimeout";
        case AdMediationError.NoNetwork: return "NoNetwork";
        case AdMediationError.AdLoadFailed: return "AdLoadFailed";
        case AdMediationError.InvalidAdUnit: return "InvalidAdUnit";
    }
    return "Other";
}
