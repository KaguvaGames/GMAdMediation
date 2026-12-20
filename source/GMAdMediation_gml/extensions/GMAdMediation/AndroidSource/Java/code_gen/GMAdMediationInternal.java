// ##### extgen :: Auto-generated file do not edit!! #####

package ${YYAndroidPackageName};

import java.nio.ByteBuffer;
import java.util.*;
import ${YYAndroidPackageName}.GMExtWire;
import ${YYAndroidPackageName}.GMExtWire.GMFunction;
import ${YYAndroidPackageName}.GMExtWire.GMValue;

public abstract class GMAdMediationInternal extends RunnerSocial implements GMAdMediationInterface {

    private final GMExtWire.DispatchQueue __dispatch_queue = new GMExtWire.DispatchQueue();
    public double __EXT_NATIVE__GMAdMediation_invocation_handler(ByteBuffer __ret_buffer, double __ret_buffer_length)
    {
        return __dispatch_queue.fetch(__ret_buffer);
    }

    public double __EXT_NATIVE____ad_mediation_sdk_set_listener(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        GMExtWire.order(__arg_buffer);

        // field: callback, type: Function
        GMFunction callback = GMExtWire.readGMFunction(__arg_buffer, __dispatch_queue);

        __ad_mediation_sdk_set_listener(callback);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_start(String config)
    {
        __ad_mediation_sdk_start(config);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_is_started()
    {
        boolean __result = __ad_mediation_sdk_is_started();
        return __result ? 1.0 : 0.0;
    }

    public String __EXT_NATIVE____ad_mediation_sdk_version()
    {
        String __result = __ad_mediation_sdk_version();
        return __result;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_set(String name, String value)
    {
        __ad_mediation_sdk_set(name, value);
        return 0;
    }

    public String __EXT_NATIVE____ad_mediation_sdk_privacy()
    {
        String __result = __ad_mediation_sdk_privacy();
        return __result;
    }

    public String __EXT_NATIVE____ad_mediation_sdk_screen()
    {
        String __result = __ad_mediation_sdk_screen();
        return __result;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_adaptive_height(double width)
    {
        int __result = __ad_mediation_sdk_adaptive_height((int)width);
        return (double)__result;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_create(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        GMExtWire.order(__arg_buffer);

        // field: ad, type: Int32
        int ad = GMExtWire.readI32(__arg_buffer);

        // field: format, type: Int32
        int format = GMExtWire.readI32(__arg_buffer);

        // field: ad_unit, type: String
        String ad_unit = GMExtWire.readString(__arg_buffer);

        // field: adaptive, type: Int32
        int adaptive = GMExtWire.readI32(__arg_buffer);

        // field: width, type: Int32
        int width = GMExtWire.readI32(__arg_buffer);

        // field: max_height, type: Int32
        int max_height = GMExtWire.readI32(__arg_buffer);

        // field: extra, type: String
        String extra = GMExtWire.readString(__arg_buffer);

        __ad_mediation_sdk_create(ad, format, ad_unit, adaptive, width, max_height, extra);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_load(double ad)
    {
        __ad_mediation_sdk_load((int)ad);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_state(double ad)
    {
        int __result = __ad_mediation_sdk_state((int)ad);
        return (double)__result;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_show(double ad, String placement, String custom_data)
    {
        __ad_mediation_sdk_show((int)ad, placement, custom_data);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_layout(double ad, double left, double top, double width, double height, double shown, double refresh)
    {
        __ad_mediation_sdk_layout((int)ad, (int)left, (int)top, (int)width, (int)height, shown != 0, refresh != 0);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_view_options(double ad, String placement, String custom_data, double color)
    {
        __ad_mediation_sdk_view_options((int)ad, placement, custom_data, (int)color);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_destroy(double ad)
    {
        __ad_mediation_sdk_destroy((int)ad);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_show_debugger(double creative)
    {
        __ad_mediation_sdk_show_debugger(creative != 0);
        return 0;
    }

    public double __EXT_NATIVE____ad_mediation_sdk_show_consent_form()
    {
        __ad_mediation_sdk_show_consent_form();
        return 0;
    }

}