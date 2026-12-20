// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

// #####################################################################
// # Constructors
// #####################################################################

// #####################################################################
// # Codecs
// #####################################################################

// #####################################################################
// # Functions
// #####################################################################

/**
 * @param {Function} _callback
 */
function __ad_mediation_sdk_set_listener(_callback)
{
    var __available__ = __GMAdMediation_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMAdMediation_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = ____ad_mediation_sdk_set_listener(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function __ad_mediation_sdk_start (no wrapper is required)


// Skipping function __ad_mediation_sdk_is_started (no wrapper is required)


// Skipping function __ad_mediation_sdk_version (no wrapper is required)


// Skipping function __ad_mediation_sdk_set (no wrapper is required)


// Skipping function __ad_mediation_sdk_privacy (no wrapper is required)


// Skipping function __ad_mediation_sdk_screen (no wrapper is required)


// Skipping function __ad_mediation_sdk_adaptive_height (no wrapper is required)


/**
 * @param {Real} _ad
 * @param {Real} _format
 * @param {String} _ad_unit
 * @param {Real} _adaptive
 * @param {Real} _width
 * @param {Real} _max_height
 * @param {String} _extra
 */
function __ad_mediation_sdk_create(_ad, _format, _ad_unit, _adaptive, _width, _max_height, _extra)
{
    var __available__ = __GMAdMediation_is_available();
    if (!__available__) return;

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _ad, type: Int32
    if (!is_numeric(_ad)) show_error($"{_GMFUNCTION_} :: _ad expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _ad);

    // param: _format, type: Int32
    if (!is_numeric(_format)) show_error($"{_GMFUNCTION_} :: _format expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _format);

    // param: _ad_unit, type: String
    if (!is_string(_ad_unit)) show_error($"{_GMFUNCTION_} :: _ad_unit expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_ad_unit));
    buffer_write(__args_buffer__, buffer_string, _ad_unit);

    // param: _adaptive, type: Int32
    if (!is_numeric(_adaptive)) show_error($"{_GMFUNCTION_} :: _adaptive expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _adaptive);

    // param: _width, type: Int32
    if (!is_numeric(_width)) show_error($"{_GMFUNCTION_} :: _width expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _width);

    // param: _max_height, type: Int32
    if (!is_numeric(_max_height)) show_error($"{_GMFUNCTION_} :: _max_height expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _max_height);

    // param: _extra, type: String
    if (!is_string(_extra)) show_error($"{_GMFUNCTION_} :: _extra expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_extra));
    buffer_write(__args_buffer__, buffer_string, _extra);

    var __return_value__ = ____ad_mediation_sdk_create(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function __ad_mediation_sdk_load (no wrapper is required)


// Skipping function __ad_mediation_sdk_state (no wrapper is required)


// Skipping function __ad_mediation_sdk_show (no wrapper is required)


// Skipping function __ad_mediation_sdk_layout (no wrapper is required)


// Skipping function __ad_mediation_sdk_view_options (no wrapper is required)


// Skipping function __ad_mediation_sdk_destroy (no wrapper is required)


// Skipping function __ad_mediation_sdk_show_debugger (no wrapper is required)


// Skipping function __ad_mediation_sdk_show_consent_form (no wrapper is required)


/// @ignore
function __GMAdMediation_get_decoders()
{
    static __decoders__ = [];
    return __decoders__;
}
/// @ignore
function __GMAdMediation_get_dispatcher()
{
    static __dispatcher__ = new __GMNativeFunctionDispatcher(__GMAdMediation_invocation_handler, __GMAdMediation_get_decoders());
    return __dispatcher__;
}
/// @ignore
function __GMAdMediation_is_available()
{
    static __available__ = extension_exists("GMAdMediation");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export __ad_mediation_sdk_set_listener, __ad_mediation_sdk_create
