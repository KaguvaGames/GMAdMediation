// GMAdMediation_layout: where banners and MRECs are. The unit is a pixel of the phone's screen. With the fake ads the
// screen is the GUI layer. The same maths runs everywhere; the native side only gets the finished rectangle.

/// @ignore { width, height, density, left, top, right, bottom, tablet }: the edges are what a camera or round corners cover
function __ad_mediation_screen()
{
    var _s = __ad_mediation_state();
    if (__ad_mediation_native())
    {
        if (is_undefined(_s.screen))
        {
            var _d = json_parse(__ad_mediation_sdk_screen());
            var _r = {
                width: real(_d[$ "width"] ?? 0), height: real(_d[$ "height"] ?? 0), density: max(0.5, real(_d[$ "density"] ?? 1)),
                left: real(_d[$ "left"] ?? 0), top: real(_d[$ "top"] ?? 0), right: real(_d[$ "right"] ?? 0), bottom: real(_d[$ "bottom"] ?? 0),
                tablet: bool(_d[$ "tablet"] ?? false)
            };
            if (_r.width <= 0 || _r.height <= 0) { _r.width = display_get_width(); _r.height = display_get_height(); return _r; } // too early: ask again
            _s.screen = _r;
        }
        return _s.screen;
    }
    return __ad_mediation_fake_screen();
}

/// @desc The screen that banners are placed on.
/// @returns {Struct} { width, height, density (pixels per dp or point), left, top, right, bottom (unsafe edges), tablet }
function ad_mediation_get_screen()
{
    return variable_clone(__ad_mediation_screen());
}

/// @desc How high an adaptive banner is, to keep room for it before it loads.
/// @param {Real} _width In pixels. 0: the whole safe width
/// @returns {Real} Pixels
function ad_mediation_get_banner_height(_width = 0)
{
    var _s = __ad_mediation_screen();
    var _w = (_width > 0) ? _width : _s.width - _s.left - _s.right;
    if (__ad_mediation_native()) return real(__ad_mediation_sdk_adaptive_height(round(_w)));
    return round(clamp(round(_w / _s.density * 0.15625), 50, 90) * _s.density);
}

/// @ignore Finds the size
function __ad_mediation_measure(_ad)
{
    var _s = __ad_mediation_screen();
    var _room = max(1, _ad.safe_area ? (_s.width - _s.left - _s.right) : _s.width);
    if (_ad.adaptive > 0)
    {
        _ad.ad_width = round((_ad.wanted_width > 0) ? min(_ad.wanted_width, _room) : ((_ad.format == AdMediationFormat.Mrec) ? min(_room, 300 * _s.density) : _room));
        if (_ad.adaptive == 1) _ad.ad_height = ad_mediation_get_banner_height(_ad.ad_width);
        else if (_ad.ad_height == 0) _ad.ad_height = (_ad.format == AdMediationFormat.Mrec) ? round(250 * _s.density) : min(_ad.max_height, ad_mediation_get_banner_height(_ad.ad_width));
        return;
    }
    if (_ad.format == AdMediationFormat.Mrec) { _ad.ad_width = round(300 * _s.density); _ad.ad_height = round(250 * _s.density); }
    else { _ad.ad_width = round((_s.tablet ? 728 : 320) * _s.density); _ad.ad_height = round((_s.tablet ? 90 : 50) * _s.density); }
}

/// @ignore Finds the place and tells the SDK
function __ad_mediation_layout(_ad)
{
    var _old = _ad.ad_width;
    __ad_mediation_measure(_ad);
    if (_ad.made && _ad.adaptive > 0 && _ad.ad_width != _old)
    {
        // the phone was turned: an adaptive banner is made for one width
        _ad.ad_height = 0;
        __ad_mediation_measure(_ad);
        var _had = _ad.ready || _ad.loading;
        _ad.ready = false;
        _ad.loading = false;
        __ad_mediation_make(_ad);
        if (_had) __ad_mediation_load_now(_ad);
    }
    if (_ad.position != AdMediationPosition.Custom)
    {
        var _s = __ad_mediation_screen();
        var _l = _ad.safe_area ? _s.left : 0;
        var _t = _ad.safe_area ? _s.top : 0;
        var _r = _s.width - (_ad.safe_area ? _s.right : 0);
        var _b = _s.height - (_ad.safe_area ? _s.bottom : 0);
        _ad.left = round(_l + (_r - _l - _ad.ad_width) * (_ad.position mod 3) / 2 + _ad.offset_x);
        _ad.top = round(_t + (_b - _t - _ad.ad_height) * (_ad.position div 3) / 2 + _ad.offset_y);
    }
    if (_ad.made && __ad_mediation_native())
        __ad_mediation_sdk_layout(_ad.handle, _ad.left, _ad.top, round(_ad.ad_width), round(_ad.ad_height), _ad.shown, _ad.shown && _ad.refresh);
}

/// @ignore The screen changed
function __ad_mediation_layout_all()
{
    var _s = __ad_mediation_state();
    for (var _i = 0; _i < array_length(_s.order); _i++)
    {
        var _ad = __ad_mediation_ad(_s.order[_i]);
        if (!is_undefined(_ad) && __ad_mediation_is_view(_ad.format)) __ad_mediation_layout(_ad);
    }
}

/// @ignore
function __ad_mediation_view(_ad, _name)
{
    var _a = __ad_mediation_ad(_ad);
    if (is_undefined(_a) || _a.dying) return undefined;
    if (__ad_mediation_is_view(_a.format)) return _a;
    __ad_mediation_log(_name + " is for banners and MRECs");
    return undefined;
}

/// @desc Puts a banner or MREC at an edge, a corner or the middle. It stays there when the phone is turned.
/// @param {Real} _ad
/// @param {Real} _position AdMediationPosition
/// @param {Real} _offset_x Pixels to the right
/// @param {Real} _offset_y Pixels down
/// @returns {Bool}
function ad_mediation_set_position(_ad, _position, _offset_x = 0, _offset_y = 0)
{
    var _a = __ad_mediation_view(_ad, "ad_mediation_set_position");
    if (is_undefined(_a) || !is_numeric(_position) || _position < 0 || _position > 8) return false;
    _a.position = floor(_position);
    _a.offset_x = _offset_x;
    _a.offset_y = _offset_y;
    __ad_mediation_layout(_a);
    return true;
}

/// @desc Puts the top left corner of a banner or MREC anywhere, also outside the safe area.
/// @param {Real} _ad
/// @param {Real} _x Pixels of the screen, see ad_mediation_get_screen
/// @param {Real} _y
/// @returns {Bool}
function ad_mediation_set_position_xy(_ad, _x, _y)
{
    var _a = __ad_mediation_view(_ad, "ad_mediation_set_position_xy");
    if (is_undefined(_a) || !is_numeric(_x) || !is_numeric(_y)) return false;
    _a.position = AdMediationPosition.Custom;
    _a.left = round(_x);
    _a.top = round(_y);
    __ad_mediation_layout(_a);
    return true;
}

/// @desc Does a banner or MREC fetch new ads by itself while it is on the screen? It does, unless you turn it off.
/// @param {Real} _ad
/// @param {Bool} _refresh
/// @returns {Bool}
function ad_mediation_set_auto_refresh(_ad, _refresh)
{
    var _a = __ad_mediation_view(_ad, "ad_mediation_set_auto_refresh");
    if (is_undefined(_a)) return false;
    _a.refresh = bool(_refresh);
    __ad_mediation_layout(_a);
    return true;
}

/// @desc Where a banner or MREC is.
/// @param {Real} _ad
/// @returns {Struct,Undefined} { x, y, width, height } in pixels, and { x1, y1, x2, y2 } from 0 to 1 of the screen: multiply
/// those by the size of your GUI layer or camera
function ad_mediation_get_rect(_ad)
{
    var _a = __ad_mediation_view(_ad, "ad_mediation_get_rect");
    if (is_undefined(_a)) return undefined;
    var _s = __ad_mediation_screen();
    return {
        x: _a.left, y: _a.top, width: _a.ad_width, height: _a.ad_height,
        x1: _a.left / _s.width, y1: _a.top / _s.height, x2: (_a.left + _a.ad_width) / _s.width, y2: (_a.top + _a.ad_height) / _s.height
    };
}
