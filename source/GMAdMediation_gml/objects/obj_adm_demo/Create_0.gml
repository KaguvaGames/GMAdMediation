/// The demo of GMAdMediation, and its self-test (-autotest, GMADM_AUTOTEST=1, or ?autotest=1 in the browser)
pages = ["Banner", "MREC", "Interstitial", "Rewarded", "App open", "Game"];
page = 0;
lines = [];        // the log: [text, colour]
ads = { banner: -1, mrec: -1, inter: -1, reward: -1, open: -1 };
coins = 0;         // what the rewarded page gave
muted = false;
earned = 0;
last = "Nothing shown yet";

log = function(_text, _colour = DEMO_TEXT)
{
    array_insert(lines, 0, [_text, _colour]);
    if (array_length(lines) > 40) array_resize(lines, 40);
    show_debug_message("[GMAdMediation demo] " + _text);
};

/// Every event of every ad comes here
on_event = function(_e)
{
    var _bad = _e.type == AdMediationEvent.LoadFailed || _e.type == AdMediationEvent.ShowFailed;
    var _good = _e.type == AdMediationEvent.Reward || _e.type == AdMediationEvent.Revenue;
    log(demo_event_text(_e), _bad ? DEMO_BAD : (_good ? DEMO_GOOD : DEMO_TEXT));
    if (_e.type == AdMediationEvent.Revenue && _e.revenue > 0) earned += _e.revenue;
};

/// Everything a game needs: start, one listener, one ad of each kind
begin_ads = function()
{
    ad_mediation_set_listener(on_event);
    ad_mediation_start(function(_r)
    {
        log(_r.success ? $"The SDK started: {_r.sdk_version}, country {_r.country}" : $"The SDK did not start: {_r.code_name}. {_r.message}", _r.success ? DEMO_GOOD : DEMO_BAD);
    });
    ads.inter = ad_mediation_create(AdMediationFormat.Interstitial);
    ads.reward = ad_mediation_create(AdMediationFormat.Rewarded);
    ads.open = ad_mediation_create(AdMediationFormat.AppOpen);
    ad_mediation_set_app_open_on_return(ads.open, 30);
};

// ------------------------------------------------------------------------------- the tiny game: catch the falling coins
game = { on: false, over: false, score_now: 0, lives: 3, x: 0.5, drops: [], wait: 0, rounds: 0, continued: false, time: 0 };
game_new = function()
{
    var _rounds = game.rounds + 1;
    game = { on: true, over: false, score_now: 0, lives: 3, x: 0.5, drops: [], wait: 0.5, rounds: _rounds, continued: false, time: 0 };
};
/// "Again": every second round ends with an interstitial, never the first one, and never in the middle of play
game_again = function()
{
    if (game.rounds mod 2 == 0) ad_mediation_show(ads.inter, "between_rounds", "", function(_r) { game_new(); }); // also called when there is no ad
    else game_new();
};
/// A rewarded ad the player asks for: go on with 3 lives, once per round
game_continue = function()
{
    ad_mediation_show(ads.reward, "continue", "", function(_r)
    {
        if (!_r.rewarded) return;
        game.lives = 3;
        game.drops = [];
        game.over = false;
        game.on = true;
        game.continued = true;
    });
};
game_step = function()
{
    if (!game.on || ad_mediation_is_showing() || page != 5) return;
    var _dt = min(0.05, delta_time / 1000000);
    game.time += _dt;
    game.wait -= _dt;
    if (game.wait <= 0)
    {
        game.wait = max(0.35, 1 - game.time * 0.01);
        array_push(game.drops, { x: random_range(0.06, 0.94), y: 0 });
    }
    for (var _i = array_length(game.drops) - 1; _i >= 0; _i--)
    {
        var _d = game.drops[_i];
        _d.y += _dt * (0.35 + game.time * 0.004);
        if (_d.y < 0.93) continue;
        if (abs(_d.x - game.x) < 0.1) game.score_now += 1;
        else game.lives -= 1;
        array_delete(game.drops, _i, 1);
    }
    if (game.lives <= 0) { game.on = false; game.over = true; }
};

// ------------------------------------------------------------------------------------------------------------ self-test
autotest = DEMO_AUTOTEST || environment_get_variable("GMADM_AUTOTEST") != "";
for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("autotest", string(parameter_string(_i))) > 0) autotest = true;
tests = undefined;
log_name = "gmadmediation_autotest_log.txt";
hold_until = 0;
shot_name = "";     // saved in Draw GUI End
depth = -15500;     // after the fake ads, for the pictures
shot = 0;
shot_timer = 0;
log_line = function(_line)
{
    show_debug_message("[GMAdMediation autotest] " + _line);
    var _f = file_text_open_append(log_name);
    file_text_write_string(_f, _line);
    file_text_writeln(_f);
    file_text_close(_f);
};
window_set_caption("GMAdMediation demo");
if (autotest)
{
    if (file_exists(log_name)) file_delete(log_name);
    log_line($"start GMAdMediation {ad_mediation_get_version()}, os {os_type}, browser {os_browser}, SDK '{ad_mediation_get_sdk_version()}', fake at first {ad_mediation_is_fake()}");
    // an error ends the run with a FAIL instead of a window that waits for a click
    global.adm_log_line = log_line;
    exception_unhandled_handler(function(_e)
    {
        with (obj_adm_demo) if (!is_undefined(tests)) // the checks of the step that stopped
        {
            for (; logged < array_length(tests.list); logged++) log_line((tests.list[logged].pass ? "PASS " : "FAIL ") + tests.list[logged].name + "  " + tests.list[logged].detail);
            log_line("INFO events: " + tests.seen());
        }
        global.adm_log_line("FAIL the game stopped: " + string(_e.longMessage));
        global.adm_log_line("done RESULT=FAIL");
        return 1;
    });
    tests = new AdmTests();
    logged = 0;
    info_logged = 0;
}
else
{
    ad_mediation_fake_enable(true); // this demo shows the fake also when it is exported. Does nothing on Android and iOS
    begin_ads();
}
