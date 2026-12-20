// GMAdMediation_fake: simple fake ads for Windows, macOS, Linux and HTML5, to test a game without a phone and an account.
// They say FAKE AD, earn nothing, and send the same events as the real ones.
// THEY CAN'T RUN ON ANDROID AND IOS: every function here asks __ad_mediation_native() first.
// An exported game has none either, unless the option "Fake test ads" is "Always" or the game calls ad_mediation_fake_enable(true).

enum AdMediationFakePress { Click = 1, Close = 2, Finish = 3 }

/// @ignore
function __ad_mediation_fake_on()
{
    if (__ad_mediation_native() || os_type == os_android && os_browser == browser_not_a_browser || os_type == os_ios && os_browser == browser_not_a_browser) return false;
    var _s = __ad_mediation_state();
    if (is_undefined(_s.fake_wanted))
    {
        var _v = __ad_mediation_option("FakeAds");
        _s.fake_wanted = (_v == "Always") || (_v != "Never" && GM_build_type == "run");
    }
    return _s.fake_wanted;
}

/// @ignore
function __ad_mediation_fake()
{
    var _s = __ad_mediation_state();
    if (is_undefined(_s.fake))
        _s.fake = {
            ads: {}, open: 0, open_at: 0, rewarded: false, start_at: 0, privacy: {}, size: "", away_at: 0, away: 0, options: {},
            setup: { start_seconds: 0.5, load_seconds: 0.8, show_seconds: 5, refresh_seconds: 15, network: true, fail_loads: 0, fail_shows: 0,
                revenue: 0.01, reward_label: "coins", reward_amount: 10, country: "US", left: 0, top: 0, right: 0, bottom: 0 }
        };
    return _s.fake;
}

/// @desc Turns the fake ads on or off by hand, instead of by the option of the extension. Before ad_mediation_start.
/// @param {Bool} _on
/// @returns {Bool} Are they on now? Always false on Android and iOS
function ad_mediation_fake_enable(_on)
{
    __ad_mediation_state().fake_wanted = bool(_on);
    return __ad_mediation_fake_on();
}

/// @desc How the fake behaves, to test what your game does then.
/// @param {Struct} _setup Any of: start_seconds, load_seconds, show_seconds (the countdown), refresh_seconds (banners),
/// network (false: as without network), fail_loads and fail_shows (how many of the next ones fail), revenue (dollars, -1 =
/// not known), reward_label, reward_amount, country, left, top, right, bottom (unsafe edges of the screen)
/// @returns {Bool} False: no fake here, or an unknown name
function ad_mediation_fake_setup(_setup)
{
    if (!__ad_mediation_fake_on() || !is_struct(_setup)) return false;
    var _f = __ad_mediation_fake();
    var _names = struct_get_names(_setup);
    for (var _i = 0; _i < array_length(_names); _i++)
        if (!struct_exists(_f.setup, _names[_i])) { __ad_mediation_log($"ad_mediation_fake_setup: unknown name '{_names[_i]}'"); return false; }
    for (var _i = 0; _i < array_length(_names); _i++) _f.setup[$ _names[_i]] = _setup[$ _names[_i]];
    return true;
}

/// @desc Presses a button of the fake full-screen ad, or clicks a banner, for automatic tests.
/// @param {Real} _what AdMediationFakePress. Finish: the countdown ends now
/// @param {Real} _ad For Click: a banner or MREC. 0: the full-screen ad
/// @returns {Bool} False: nothing to press
function ad_mediation_fake_press(_what, _ad = 0)
{
    if (!__ad_mediation_fake_on()) return false;
    var _f = __ad_mediation_fake();
    if (_ad != 0)
    {
        var _a = __ad_mediation_ad(_ad);
        if (is_undefined(_a) || !_a.shown || !_a.ready || _what != AdMediationFakePress.Click) return false;
        __ad_mediation_fake_emit("clicked", _f.ads[$ string(_ad)]);
        return true;
    }
    if (_f.open == 0) return false;
    var _x = _f.ads[$ string(_f.open)];
    switch (_what)
    {
        case AdMediationFakePress.Click: __ad_mediation_fake_emit("clicked", _x); return true;
        case AdMediationFakePress.Finish: _f.open_at = current_time - _f.setup.show_seconds * 1000 - 1; return true;
        case AdMediationFakePress.Close:
            _f.open = 0;
            __ad_mediation_fake_emit("hidden", _x);
            return true;
    }
    return false;
}

/// @desc Acts as if the player left the game and came back after so many seconds.
/// @param {Real} _seconds
/// @returns {Bool}
function ad_mediation_fake_leave(_seconds)
{
    if (!__ad_mediation_fake_on()) return false;
    __ad_mediation_wake();
    __ad_mediation_receive("background", 0, "{}");
    __ad_mediation_receive("foreground", 0, json_stringify({ away: real(_seconds) }));
    return true;
}

// ----------------------------------------------------------------------------------------- what the native side does

/// @ignore 320 x 50 on a screen 400 wide or high
function __ad_mediation_fake_screen()
{
    var _w = max(1, display_get_gui_width());
    var _h = max(1, display_get_gui_height());
    var _e = is_undefined(__ad_mediation_state().fake) ? { left: 0, top: 0, right: 0, bottom: 0 } : __ad_mediation_fake().setup;
    return { width: _w, height: _h, density: max(0.1, min(_w, _h) / 400), left: _e.left, top: _e.top, right: _e.right, bottom: _e.bottom, tablet: false };
}

/// @ignore
function __ad_mediation_fake_start(_config)
{
    var _f = __ad_mediation_fake();
    _f.start_at = max(1, current_time + _f.setup.start_seconds * 1000);
}

/// @ignore
function __ad_mediation_fake_set_value(_name, _value)
{
    var _f = __ad_mediation_fake();
    _f.options[$ _name] = _value;
    if (_name == "consent") { _f.privacy.consent_set = true; _f.privacy.consent = _value == "1"; }
    if (_name == "do_not_sell") { _f.privacy.do_not_sell_set = true; _f.privacy.do_not_sell = _value == "1"; }
}

/// @ignore
function __ad_mediation_fake_privacy() { return __ad_mediation_fake().privacy; }

/// @ignore
function __ad_mediation_fake_create(_ad)
{
    __ad_mediation_fake().ads[$ string(_ad.handle)] = { handle: _ad.handle, view: __ad_mediation_is_view(_ad.format), load_at: 0, refresh_at: 0, paid: true, number: 0 };
}

/// @ignore
function __ad_mediation_fake_load(_handle)
{
    var _f = __ad_mediation_fake();
    var _x = _f.ads[$ string(_handle)];
    if (!is_undefined(_x)) _x.load_at = max(1, current_time + _f.setup.load_seconds * 1000);
}

/// @ignore
function __ad_mediation_fake_show(_handle)
{
    var _f = __ad_mediation_fake();
    var _x = _f.ads[$ string(_handle)];
    if (_f.setup.fail_shows > 0)
    {
        _f.setup.fail_shows = _f.setup.fail_shows - 1;
        __ad_mediation_fake_emit("show_failed", _x, { code: -1, message: "The fake was told to fail" });
        return;
    }
    _f.open = _handle;
    _f.open_at = current_time;
    _f.rewarded = false;
    __ad_mediation_fake_emit("shown", _x);
    __ad_mediation_fake_emit("revenue", _x);
}

/// @ignore
function __ad_mediation_fake_destroy(_handle)
{
    var _f = __ad_mediation_fake();
    struct_remove(_f.ads, string(_handle));
}

/// @ignore
function __ad_mediation_fake_emit(_kind, _x, _more = undefined)
{
    var _ad = __ad_mediation_ad(_x.handle);
    if (is_undefined(_ad)) return;
    var _f = __ad_mediation_fake();
    var _d = { unit: _ad.unit, network: "FAKE", network_placement: "fake", placement: _ad.placement, creative: $"fake-{_x.number}",
        revenue: _f.setup.revenue, precision: "exact", latency: _f.setup.load_seconds * 1000,
        width: _x.view ? _ad.ad_width / __ad_mediation_screen().density : 0, height: _x.view ? ((_ad.format == AdMediationFormat.Mrec) ? 250 : 50) : 0 };
    if (!is_undefined(_more))
    {
        var _names = struct_get_names(_more);
        for (var _i = 0; _i < array_length(_names); _i++) _d[$ _names[_i]] = _more[$ _names[_i]];
    }
    __ad_mediation_receive(_kind, _x.handle, json_stringify(_d));
}

/// @ignore
function __ad_mediation_fake_tick()
{
    var _s = __ad_mediation_state();
    var _f = _s.fake;
    if (_f.start_at > 0 && current_time >= _f.start_at)
    {
        _f.start_at = 0;
        __ad_mediation_receive("started", 0, json_stringify({ country: _f.setup.country, geography: 2, tracking: -1, test_mode: true }));
    }
    var _screen = __ad_mediation_fake_screen();
    var _size = $"{_screen.width} {_screen.height} {_screen.left} {_screen.top} {_screen.right} {_screen.bottom}";
    if (_f.size != "" && _f.size != _size) __ad_mediation_receive("screen", 0, "{}");
    _f.size = _size;

    var _names = struct_get_names(_f.ads);
    var _drawn = _f.open != 0;
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        var _x = _f.ads[$ _names[_i]];
        if (is_undefined(_x)) continue;
        var _ad = __ad_mediation_ad(_x.handle);
        if (is_undefined(_ad)) continue;
        if (_x.load_at > 0 && current_time >= _x.load_at)
        {
            _x.load_at = 0;
            if (!_f.setup.network) __ad_mediation_fake_emit("load_failed", _x, { code: AdMediationError.NoNetwork, message: "The fake has no network" });
            else if (_f.setup.fail_loads > 0)
            {
                _f.setup.fail_loads = _f.setup.fail_loads - 1;
                __ad_mediation_fake_emit("load_failed", _x, { code: AdMediationError.NoFill, message: "The fake was told to fail" });
            }
            else { _x.number = _x.number + 1; _x.paid = false; __ad_mediation_fake_emit("loaded", _x); }
            _x.refresh_at = current_time + _f.setup.refresh_seconds * 1000; // a banner goes on by itself, also after a failed load
        }
        if (!_x.view || !_ad.shown) continue;
        _drawn = true;
        if (_ad.ready && !_x.paid) { _x.paid = true; __ad_mediation_fake_emit("revenue", _x); }
        if (_ad.refresh && _x.refresh_at > 0 && _x.load_at == 0 && current_time >= _x.refresh_at) { _x.refresh_at = 0; _x.load_at = current_time + 1; }
    }
    if (_f.open != 0 && !_f.rewarded && current_time - _f.open_at > _f.setup.show_seconds * 1000)
    {
        _f.rewarded = true;
        var _ad = __ad_mediation_ad(_f.open);
        if (!is_undefined(_ad) && _ad.format == AdMediationFormat.Rewarded)
            __ad_mediation_fake_emit("reward", _f.ads[$ string(_f.open)], { label: _f.setup.reward_label, amount: _f.setup.reward_amount });
    }
    // the object that draws them, also after the game destroyed or switched off all its objects
    if (_drawn && !instance_exists(obj_ad_mediation_fake))
    {
        instance_activate_object(obj_ad_mediation_fake);
        // not -16000: that is the edge of what can be seen, and Windows draws nothing there
        if (!instance_exists(obj_ad_mediation_fake)) instance_create_depth(0, 0, -15000, obj_ad_mediation_fake);
    }
}

// --------------------------------------------------------------------------------------- the picture and the mouse

/// @ignore The two buttons of a full-screen ad: [x, y, width, height]
function __ad_mediation_fake_buttons()
{
    var _s = __ad_mediation_fake_screen();
    var _u = _s.density;
    var _w = min(_s.width * 0.42, 190 * _u);
    var _y = _s.height - _s.bottom - 64 * _u;
    return [[_s.width / 2 - _w - 6 * _u, _y, _w, 44 * _u], [_s.width / 2 + 6 * _u, _y, _w, 44 * _u]];
}

/// @ignore From the object, before the game's own Step events. Takes the click away from the game, as a real ad does.
function __ad_mediation_fake_mouse()
{
    if (!__ad_mediation_fake_on() || is_undefined(__ad_mediation_state().fake) || !mouse_check_button_pressed(mb_left)) return;
    var _f = __ad_mediation_fake();
    var _x = device_mouse_x_to_gui(0);
    var _y = device_mouse_y_to_gui(0);
    if (_f.open != 0)
    {
        var _b = __ad_mediation_fake_buttons();
        for (var _i = 0; _i < 2; _i++)
            if (point_in_rectangle(_x, _y, _b[_i][0], _b[_i][1], _b[_i][0] + _b[_i][2], _b[_i][1] + _b[_i][3]))
                ad_mediation_fake_press((_i == 0) ? AdMediationFakePress.Click : AdMediationFakePress.Close);
        mouse_clear(mb_left);
        return;
    }
    var _order = __ad_mediation_state().order;
    for (var _i = 0; _i < array_length(_order); _i++)
    {
        var _ad = __ad_mediation_ad(_order[_i]);
        if (is_undefined(_ad) || !_ad.shown || !_ad.ready) continue;
        if (!point_in_rectangle(_x, _y, _ad.left, _ad.top, _ad.left + _ad.ad_width, _ad.top + _ad.ad_height)) continue;
        ad_mediation_fake_press(AdMediationFakePress.Click, _ad.handle);
        mouse_clear(mb_left);
        return;
    }
}

/// @ignore
function __ad_mediation_fake_text(_x, _y, _text, _size, _colour, _max)
{
    var _k = _size / string_height("A");
    _k = min(_k, _max / max(1, string_width(_text)));
    draw_text_transformed_colour(_x, _y, _text, _k, _k, 0, _colour, _colour, _colour, _colour, 1);
}

/// @ignore
function __ad_mediation_fake_draw()
{
    if (!__ad_mediation_fake_on() || is_undefined(__ad_mediation_state().fake)) return;
    var _f = __ad_mediation_fake();
    var _s = __ad_mediation_fake_screen();
    var _u = _s.density;
    var _old = [draw_get_font(), draw_get_halign(), draw_get_valign(), draw_get_colour(), draw_get_alpha()];
    gpu_push_state(); // whatever the game left on, the fake must be seen
    gpu_set_ztestenable(false);
    gpu_set_blendmode(bm_normal);
    draw_set_font(-1);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_alpha(1);
    var _order = __ad_mediation_state().order;
    for (var _i = 0; _i < array_length(_order); _i++)
    {
        var _ad = __ad_mediation_ad(_order[_i]);
        if (is_undefined(_ad) || !_ad.shown || !_ad.ready) continue;
        var _x2 = _ad.left + _ad.ad_width;
        var _y2 = _ad.top + _ad.ad_height;
        draw_rectangle_colour(_ad.left, _ad.top, _x2 - 1, _y2 - 1, #22384f, #22384f, #22384f, #22384f, false);
        draw_rectangle_colour(_ad.left, _ad.top, _x2 - 1, _y2 - 1, #f2b632, #f2b632, #f2b632, #f2b632, true);
        var _cx = (_ad.left + _x2) / 2;
        var _cy = (_ad.top + _y2) / 2;
        __ad_mediation_fake_text(_cx, _cy - 9 * _u, "FAKE AD", 18 * _u, #f2b632, _ad.ad_width - 8 * _u);
        __ad_mediation_fake_text(_cx, _cy + 10 * _u, $"{ad_mediation_format_name(_ad.format)}, {_ad.unit}, number {_f.ads[$ string(_ad.handle)].number}", 12 * _u, c_white, _ad.ad_width - 8 * _u);
    }
    if (_f.open != 0)
    {
        var _ad = __ad_mediation_ad(_f.open);
        var _left = _f.setup.show_seconds - (current_time - _f.open_at) / 1000;
        var _is_reward = _ad.format == AdMediationFormat.Rewarded;
        draw_rectangle_colour(0, 0, _s.width, _s.height, #16283a, #16283a, #2d4d6b, #2d4d6b, false);
        var _cx = _s.width / 2;
        var _m = _s.width * 0.9;
        __ad_mediation_fake_text(_cx, _s.height * 0.24, "FAKE AD", 56 * _u, #f2b632, _m);
        __ad_mediation_fake_text(_cx, _s.height * 0.40, $"This is where the real {ad_mediation_format_name(_ad.format)} ad will be", 20 * _u, c_white, _m);
        __ad_mediation_fake_text(_cx, _s.height * 0.48, $"{_ad.unit}   {(_ad.placement == "") ? "no placement" : "placement " + _ad.placement}", 16 * _u, #b9c8d6, _m);
        var _text = _is_reward ? ((_left > 0) ? $"Reward in {ceil(_left)}" : $"Reward: {_f.setup.reward_amount} {_f.setup.reward_label}") : "";
        __ad_mediation_fake_text(_cx, _s.height * 0.60, _text, 28 * _u, c_white, _m);
        var _b = __ad_mediation_fake_buttons();
        var _names = ["Click the ad", (_is_reward && _left > 0) ? "Close, no reward" : "Close"];
        for (var _i = 0; _i < 2; _i++)
        {
            var _c = (_i == 0) ? #3f6385 : #f2b632;
            draw_rectangle_colour(_b[_i][0], _b[_i][1], _b[_i][0] + _b[_i][2], _b[_i][1] + _b[_i][3], _c, _c, _c, _c, false);
            __ad_mediation_fake_text(_b[_i][0] + _b[_i][2] / 2, _b[_i][1] + _b[_i][3] / 2, _names[_i], 18 * _u, (_i == 0) ? c_white : #16283a, _b[_i][2] - 12 * _u);
        }
    }
    gpu_pop_state();
    draw_set_font(_old[0]);
    draw_set_halign(_old[1]);
    draw_set_valign(_old[2]);
    draw_set_colour(_old[3]);
    draw_set_alpha(_old[4]);
}
