// ##### extgen :: Auto-generated file do not edit!! #####

package ${YYAndroidPackageName};
import ${YYAndroidPackageName}.GMExtWire.GMFunction;
import ${YYAndroidPackageName}.GMExtWire.GMValue;

public interface GMAdMediationInterface {
    public void __ad_mediation_sdk_set_listener(GMFunction callback);
    public void __ad_mediation_sdk_start(String config);
    public boolean __ad_mediation_sdk_is_started();
    public String __ad_mediation_sdk_version();
    public void __ad_mediation_sdk_set(String name, String value);
    public String __ad_mediation_sdk_privacy();
    public String __ad_mediation_sdk_screen();
    public int __ad_mediation_sdk_adaptive_height(int width);
    public void __ad_mediation_sdk_create(int ad, int format, String ad_unit, int adaptive, int width, int max_height, String extra);
    public void __ad_mediation_sdk_load(int ad);
    public int __ad_mediation_sdk_state(int ad);
    public void __ad_mediation_sdk_show(int ad, String placement, String custom_data);
    public void __ad_mediation_sdk_layout(int ad, int left, int top, int width, int height, boolean shown, boolean refresh);
    public void __ad_mediation_sdk_view_options(int ad, String placement, String custom_data, int color);
    public void __ad_mediation_sdk_destroy(int ad);
    public void __ad_mediation_sdk_show_debugger(boolean creative);
    public void __ad_mediation_sdk_show_consent_form();
}