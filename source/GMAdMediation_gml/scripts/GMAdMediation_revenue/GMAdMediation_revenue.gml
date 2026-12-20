// GMAdMediation_revenue: what one shown ad earned (the event Revenue), in the form that other extensions want.
// None of those extensions is needed: these functions only make structs. Call them in your listener and give the result on.
// Each gives undefined when there is nothing to send: another event, revenue not known (-1), or a fake ad.

/// @ignore
function __ad_mediation_revenue_ok(_event, _with_fake)
{
    return is_struct(_event) && _event[$ "type"] == AdMediationEvent.Revenue && _event.revenue >= 0 && (!_event.fake || _with_fake);
}

/// @desc For Adjust (GMAdjust): fills its struct. adjust_track_ad_revenue(ad_mediation_revenue_for_adjust(event, new AdjustAdRevenue()))
/// @param {Struct} _event The event Revenue
/// @param {Struct,Undefined} _into The struct to fill; undefined: a new one
/// @param {Bool} _with_fake true: fake ads too, for tests
/// @returns {Struct,Undefined} With source, revenue, currency, ad_impressions_count, network, unit, placement
function ad_mediation_revenue_for_adjust(_event, _into = undefined, _with_fake = false)
{
    if (!__ad_mediation_revenue_ok(_event, _with_fake)) return undefined;
    var _r = _into ?? {};
    _r.source = "applovin_max_sdk";
    _r.revenue = _event.revenue;
    _r.currency = _event.currency;
    _r.ad_impressions_count = 1;
    _r.network = _event.network;
    _r.unit = _event.ad_unit;
    _r.placement = _event.placement;
    return _r;
}

/// @desc For AppsFlyer (GMAppsFlyer): the arguments of appsflyer_log_ad_revenue, in this order.
/// @param {Struct} _event The event Revenue
/// @param {Bool} _with_fake true: fake ads too, for tests
/// @returns {Struct,Undefined} { monetization_network, mediation_network (3 = AppsFlyerMediationNetwork.ApplovinMax), currency, revenue, extra_json }
function ad_mediation_revenue_for_appsflyer(_event, _with_fake = false)
{
    if (!__ad_mediation_revenue_ok(_event, _with_fake)) return undefined;
    return { monetization_network: _event.network, mediation_network: 3, currency: _event.currency, revenue: _event.revenue,
        extra_json: json_stringify({ ad_unit: _event.ad_unit, ad_type: _event.format_name, placement: _event.placement }) };
}

/// @desc For GameAnalytics (GMGameAnalytics): the arguments of gameanalytics_add_impression_event, in this order.
/// @param {Struct} _event The event Revenue
/// @param {Bool} _with_fake true: fake ads too, for tests
/// @returns {Struct,Undefined} { ad_network_name, ad_network_version, impression_json }
function ad_mediation_revenue_for_gameanalytics(_event, _with_fake = false)
{
    if (!__ad_mediation_revenue_ok(_event, _with_fake)) return undefined;
    var _start = __ad_mediation_state().start_result;
    var _format = ""; // GameAnalytics has its own short names
    switch (_event.format)
    {
        case AdMediationFormat.Banner: _format = "BANNER"; break;
        case AdMediationFormat.Mrec: _format = "MREC"; break;
        case AdMediationFormat.Interstitial: _format = "INTER"; break;
        case AdMediationFormat.Rewarded: _format = "REWARDED"; break;
        case AdMediationFormat.AppOpen: _format = "APPOPEN"; break;
    }
    return { ad_network_name: "max", ad_network_version: ad_mediation_get_sdk_version(),
        impression_json: json_stringify({ country: is_undefined(_start) ? "" : _start.country, network_name: _event.network, adunit_id: _event.ad_unit,
            adunit_format: _format, placement: _event.placement, creative_id: _event.creative, revenue: _event.revenue }) };
}
