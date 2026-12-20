// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#import <Foundation/Foundation.h>

#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
}


namespace gm_structs
{

}

namespace gm::wire::codec
{
}

namespace gm::wire::details
{
}

@protocol GMAdMediationInterface <NSObject>
- (void)__ad_mediation_sdk_set_listener:(gm::wire::GMFunction)callback;
- (void)__ad_mediation_sdk_start:(std::string_view)config;
- (bool)__ad_mediation_sdk_is_started;
- (std::string)__ad_mediation_sdk_version;
- (void)__ad_mediation_sdk_set:(std::string_view)name value:(std::string_view)value;
- (std::string)__ad_mediation_sdk_privacy;
- (std::string)__ad_mediation_sdk_screen;
- (std::int32_t)__ad_mediation_sdk_adaptive_height:(std::int32_t)width;
- (void)__ad_mediation_sdk_create:(std::int32_t)ad format:(std::int32_t)format ad_unit:(std::string_view)ad_unit adaptive:(std::int32_t)adaptive width:(std::int32_t)width max_height:(std::int32_t)max_height extra:(std::string_view)extra;
- (void)__ad_mediation_sdk_load:(std::int32_t)ad;
- (std::int32_t)__ad_mediation_sdk_state:(std::int32_t)ad;
- (void)__ad_mediation_sdk_show:(std::int32_t)ad placement:(std::string_view)placement custom_data:(std::string_view)custom_data;
- (void)__ad_mediation_sdk_layout:(std::int32_t)ad left:(std::int32_t)left top:(std::int32_t)top width:(std::int32_t)width height:(std::int32_t)height shown:(bool)shown refresh:(bool)refresh;
- (void)__ad_mediation_sdk_view_options:(std::int32_t)ad placement:(std::string_view)placement custom_data:(std::string_view)custom_data color:(std::int32_t)color;
- (void)__ad_mediation_sdk_destroy:(std::int32_t)ad;
- (void)__ad_mediation_sdk_show_debugger:(bool)creative;
- (void)__ad_mediation_sdk_show_consent_form;
@end


@interface GMAdMediationInternal : NSObject
- (double)__EXT_NATIVE____ad_mediation_sdk_set_listener:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE____ad_mediation_sdk_start:(char*)config;
- (double)__EXT_NATIVE____ad_mediation_sdk_is_started;
- (char*)__EXT_NATIVE____ad_mediation_sdk_version;
- (double)__EXT_NATIVE____ad_mediation_sdk_set:(char*)name arg1:(char*)value;
- (char*)__EXT_NATIVE____ad_mediation_sdk_privacy;
- (char*)__EXT_NATIVE____ad_mediation_sdk_screen;
- (double)__EXT_NATIVE____ad_mediation_sdk_adaptive_height:(double)width;
- (double)__EXT_NATIVE____ad_mediation_sdk_create:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE____ad_mediation_sdk_load:(double)ad;
- (double)__EXT_NATIVE____ad_mediation_sdk_state:(double)ad;
- (double)__EXT_NATIVE____ad_mediation_sdk_show:(double)ad arg1:(char*)placement arg2:(char*)custom_data;
- (double)__EXT_NATIVE____ad_mediation_sdk_layout:(double)ad arg1:(double)left arg2:(double)top arg3:(double)width arg4:(double)height arg5:(double)shown arg6:(double)refresh;
- (double)__EXT_NATIVE____ad_mediation_sdk_view_options:(double)ad arg1:(char*)placement arg2:(char*)custom_data arg3:(double)color;
- (double)__EXT_NATIVE____ad_mediation_sdk_destroy:(double)ad;
- (double)__EXT_NATIVE____ad_mediation_sdk_show_debugger:(double)creative;
- (double)__EXT_NATIVE____ad_mediation_sdk_show_consent_form;
- (double)__EXT_NATIVE__GMAdMediation_invocation_handler:(char*)__ret_buffer arg1:(double)__ret_buffer_length;
@end


