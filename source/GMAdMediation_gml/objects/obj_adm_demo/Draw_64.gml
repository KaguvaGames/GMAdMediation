// the space to draw in: as the window, or as the phone is held now
var _phone = __ad_mediation_native();
var _screen = ad_mediation_get_screen();
var _ww = _phone ? _screen.width : max(1, (os_browser != browser_not_a_browser) ? browser_width : window_get_width());
var _wh = _phone ? _screen.height : max(1, (os_browser != browser_not_a_browser) ? browser_height : window_get_height());
if (os_browser != browser_not_a_browser && (window_get_width() != _ww || window_get_height() != _wh)) window_set_size(_ww, _wh);
var _k = min(_ww, _wh) / 720; // pixels per unit
var _w = _ww / _k;
var _h = _wh / _k;
if (_phone) display_set_gui_maximise(_k, _k, 0, 0);
else if (display_get_gui_width() != round(_w) || display_get_gui_height() != round(_h)) display_set_gui_size(round(_w), round(_h));
draw_clear(DEMO_BACK);
if (!is_undefined(tests))
{
    demo_text(_w / 2, _h / 2 - 30, $"self-test running: {array_length(tests.list)} checks", 28, DEMO_SOFT, fa_center, _w - 40);
    demo_text(_w / 2, _h / 2 + 10, tests.now_name(), 22, DEMO_SOFT, fa_center, _w - 40);
    exit;
}
var _wide = _w > _h;
var _l = 16 + (_phone ? _screen.left / _k : 0);
var _t = 12 + (_phone ? _screen.top / _k : 0);
var _r = _w - 16 - (_phone ? _screen.right / _k : 0);
var _b = _h - 12 - (_phone ? _screen.bottom / _k : 0);

// ------------------------------------------------------------------------------------------------------ title and pages
demo_text(_l, _t, "GMAdMediation", 30);
demo_text(_r, _t + 4, ad_mediation_is_fake() ? "FAKE ADS" : $"SDK {ad_mediation_get_sdk_version()}, {ad_mediation_is_started() ? "started" : "not started"}", 22, ad_mediation_is_fake() ? DEMO_BAD : DEMO_SOFT, fa_right);
var _y = _t + 42;
var _bw = (_r - _l - 40) / 6;
for (var _i = 0; _i < 6; _i++) if (demo_button(_l + _i * (_bw + 8), _y, _bw, 48, pages[_i], true, page == _i)) page = _i;
_y += 60;

// -------------------------------------------------------------------------------------------- the places of the two parts
var _px = _l;
var _py = _y;
var _pw = _wide ? (_r - _l) * 0.5 - 8 : _r - _l;
var _ph = _wide ? _b - _y : (_b - _y) * 0.56;
var _lx = _wide ? _l + _pw + 16 : _l;
var _ly = _wide ? _y : _y + _ph + 12;
var _lw = _wide ? _r - _lx : _pw;
var _lh = _b - _ly;

// ------------------------------------------------------------------------------------------------------------- the log
demo_card(_lx, _ly, _lw, _lh);
demo_text(_lx + 14, _ly + 8, $"Events. Earned: {string_format(earned, 1, 4)} USD" + (ad_mediation_is_fake() ? " (not real)" : ""), 20, DEMO_SOFT, fa_left, _lw - 28);
for (var _i = 0; _i < min(array_length(lines), floor((_lh - 44) / 27)); _i++)
    demo_text(_lx + 14, _ly + 38 + _i * 27, lines[_i][0], 20, lines[_i][1], fa_left, _lw - 28);

// ------------------------------------------------------------------------------------------------------------ the page
demo_card(_px, _py, _pw, _ph);
var _x = _px + 16;
var _in = _pw - 32;
_y = _py + 14;
if (page < 2)
{
    var _name = (page == 0) ? "banner" : "mrec";
    var _ad = ads[$ _name];
    var _is = ad_mediation_exists(_ad);
    demo_text(_x, _y, (page == 0) ? "A strip at an edge of the screen" : "A box of 300 x 250, for pauses and results", 22, DEMO_SOFT, fa_left, _in);
    demo_text(_x, _y + 30, "State: " + ad_mediation_state_name(ad_mediation_get_state(_ad)), 24, DEMO_TEXT, fa_left, _in);
    _y += 68;
    var _half = (_in - 10) / 2;
    if (demo_button(_x, _y, _half, 54, _is ? "Destroy" : "Create and show", true, !_is))
    {
        if (_is) { ad_mediation_destroy(_ad); ads[$ _name] = -1; }
        else ads[$ _name] = ad_mediation_create((page == 0) ? AdMediationFormat.Banner : AdMediationFormat.Mrec, "", { show: true, position: (page == 0) ? AdMediationPosition.Bottom : AdMediationPosition.Center });
    }
    var _seen = _is && (__ad_mediation_ad(_ad).shown);
    if (demo_button(_x + _half + 10, _y, _half, 54, _seen ? "Hide" : "Show", _is, false)) { if (_seen) ad_mediation_hide(_ad); else ad_mediation_show(_ad, "demo_page"); }
    _y += 66;
    demo_text(_x, _y, "Place", 20, DEMO_SOFT);
    _y += 26;
    var _third = (_in - 20) / 3;
    var _places = ["Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom", "Bottom right"];
    for (var _i = 0; _i < 9; _i++)
        if (demo_button(_x + (_i mod 3) * (_third + 10), _y + (_i div 3) * 50, _third, 42, _places[_i], _is, false)) ad_mediation_set_position(_ad, _i);
    _y += 152;
    var _rect = _is ? ad_mediation_get_rect(_ad) : undefined;
    if (!is_undefined(_rect)) demo_text(_x, _y, $"At {_rect.x}, {_rect.y}, size {_rect.width} x {_rect.height} pixels", 20, DEMO_SOFT, fa_left, _in);
}
else if (page < 5)
{
    var _ad = (page == 2) ? ads.inter : ((page == 3) ? ads.reward : ads.open);
    var _what = ["A full-screen ad for natural breaks: after a level, never in the middle of play",
        "The player chooses to watch it and gets something for it",
        "For the start of the game and for coming back. It also opens by itself after 30 seconds away"];
    demo_text(_x, _y, _what[page - 2], 22, DEMO_SOFT, fa_left, _in);
    demo_text(_x, _y + 30, "State: " + ad_mediation_state_name(ad_mediation_get_state(_ad)), 24, DEMO_TEXT, fa_left, _in);
    _y += 68;
    if (demo_button(_x, _y, _in, 62, (page == 3) ? "Watch an ad for 10 coins" : "Show", ad_mediation_is_ready(_ad)))
        ad_mediation_show(_ad, "demo_page", "", function(_r)
        {
            last = _r.success ? ((_r.rewarded) ? $"Closed, with the reward: {_r.reward_amount} {_r.reward_label}" : "Closed") : $"Not shown: {_r.code_name}";
            if (_r.rewarded) coins += 10;
        });
    _y += 74;
    if (demo_button(_x, _y, _in, 50, "Show even when it is not ready", true, false)) ad_mediation_show(_ad, "demo_page", "", function(_r) { last = _r.success ? "Closed" : $"Not shown: {_r.code_name}"; });
    _y += 62;
    demo_text(_x, _y, last, 24, DEMO_TEXT, fa_left, _in);
    if (page == 3) demo_text(_x, _y + 32, $"Coins: {coins}", 28, DEMO_GOOD, fa_left, _in);
    _y += 74;
    var _info = ad_mediation_get_info(_ad);
    if (!is_undefined(_info)) demo_text(_x, _y, $"Loaded from {_info.network}, creative {_info.creative}", 20, DEMO_SOFT, fa_left, _in);
}
else
{
    // the tiny game
    game.x = clamp((device_mouse_x_to_gui(0) - _px) / _pw, 0.1, 0.9);
    demo_text(_x, _y, $"Coins caught: {game.score_now}", 24);
    demo_text(_px + _pw - 16, _y, $"Lives: {max(0, game.lives)}", 24, DEMO_BAD, fa_right);
    var _gy = _y + 34;
    var _gh = _ph - 60;
    draw_set_colour(#e8ba2c);
    for (var _i = 0; _i < array_length(game.drops); _i++) draw_circle(_px + game.drops[_i].x * _pw, _gy + game.drops[_i].y * _gh, 14, false);
    draw_set_colour(c_white);
    demo_card(_px + (game.x - 0.1) * _pw, _gy + 0.94 * _gh, _pw * 0.2, 18, DEMO_BLUE);
    var _bx = _px + _pw * 0.15;
    if (!game.on && !game.over)
    {
        demo_text(_px + _pw / 2, _gy + _gh * 0.22, "Catch the coins with the bar", 26, DEMO_TEXT, fa_center, _pw - 40);
        if (demo_button(_bx, _gy + _gh * 0.4, _pw * 0.7, 62, "Play")) game_new();
    }
    if (game.over)
    {
        demo_text(_px + _pw / 2, _gy + _gh * 0.14, $"You caught {game.score_now}", 34, DEMO_TEXT, fa_center, _pw - 40);
        var _can = !game.continued && ad_mediation_is_ready(ads.reward);
        if (demo_button(_bx, _gy + _gh * 0.32, _pw * 0.7, 62, _can ? "Watch an ad: 3 more lives" : "No second chance now", _can)) game_continue();
        if (demo_button(_bx, _gy + _gh * 0.32 + 76, _pw * 0.7, 54, "Play again", true, false)) game_again();
    }
}
if (page < 5)
{
    _y = _py + _ph - 56;
    if (demo_button(_x, _y, (_in - 10) / 2, 44, muted ? "Sound of ads: off" : "Sound of ads: on", true, false)) { muted = !muted; ad_mediation_set_muted(muted); }
    if (demo_button(_x + (_in + 10) / 2, _y, (_in - 10) / 2, 44, "The SDK's test screen", !ad_mediation_is_fake() && ad_mediation_is_started(), false)) ad_mediation_show_debugger();
}
