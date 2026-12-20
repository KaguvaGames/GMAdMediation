if (keyboard_check_pressed(vk_escape) && os_browser == browser_not_a_browser && os_type != os_ios) game_end();
game_step();
if (!autotest) exit;

// the self-test: log every check as it comes, then take pictures of the demo in its states
if (!is_undefined(tests))
{
    var _done = tests.step();
    for (; logged < array_length(tests.list); logged++)
    {
        var _c = tests.list[logged];
        log_line((_c.pass ? "PASS " : "FAIL ") + _c.name + ((_c.detail != "") ? $"  ({_c.detail})" : ""));
    }
    for (; info_logged < array_length(tests.info); info_logged++) log_line("INFO " + tests.info[info_logged]);
    if (!_done) exit;
    failed = tests.failed();
    total = array_length(tests.list);
    tests = undefined;
    shot = __ad_mediation_native() ? 10 : 1; // phones: the pictures are taken from outside
    shot_timer = 0;
    ad_mediation_fake_setup({ load_seconds: 0.1, refresh_seconds: 15, show_seconds: 5, reward_label: "coins", reward_amount: 10, revenue: 0.01, left: 0, top: 0, right: 0, bottom: 0, network: true });
    begin_ads();
    exit;
}
if (current_time < hold_until) exit; // a browser: the test script takes the picture now
shot_timer++;
var _save = function(_name) { if (os_browser == browser_not_a_browser) shot_name = _name; else { show_debug_message($"GMADM SHOT {_name}"); hold_until = current_time + 3000; } };
switch (shot)
{
    case 1:
        if (shot_timer == 2) ads.banner = ad_mediation_create(AdMediationFormat.Banner, "", { show: true });
        if (shot_timer == 60) _save("1_banner");
        if (shot_timer == 90) { page = 1; ads.mrec = ad_mediation_create(AdMediationFormat.Mrec, "", { show: true, position: AdMediationPosition.Right, offset_x: -40 }); }
        if (shot_timer == 130) _save("2_mrec");
        if (shot_timer == 160) { ad_mediation_hide(ads.mrec); ad_mediation_hide(ads.banner); page = 3; ad_mediation_show(ads.reward, "demo_page", "", function(_r) { last = $"Closed, with the reward: {_r.reward_amount} {_r.reward_label}"; coins += 10; }); }
        if (shot_timer == 200) _save("3_rewarded");
        if (shot_timer == 230) ad_mediation_fake_press(AdMediationFakePress.Finish);
        if (shot_timer == 240) _save("4_reward_ready");
        if (shot_timer == 270) ad_mediation_fake_press(AdMediationFakePress.Close);
        if (shot_timer == 290) _save("5_after");
        if (shot_timer == 320) { page = 5; game_new(); }
        if (shot_timer == 420) _save("6_game");
        if (shot_timer == 450) { game.on = false; game.over = true; }
        if (shot_timer == 480) { _save("7_game_over"); shot = 10; shot_timer = 0; page = 0; }
        break;
    case 10:
        if (shot_timer < 20) break;
        log_line($"checks: {total - failed} passed, {failed} failed, {total} total");
        log_line((failed == 0) ? "done RESULT=PASS" : "done RESULT=FAIL");
        shot = 11;
        shot_timer = 0;
        break;
    case 11:
        if (shot_timer == 10 && !__ad_mediation_native() && os_browser == browser_not_a_browser) game_end();
        if (shot_timer > 10) autotest = false;
        break;
}
