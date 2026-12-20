// ##### extgen :: Auto-generated file do not edit!! #####

#import <objc/runtime.h>
#import "core/GMExtUtils.h"
#import "GMAdMediationInternal_ios.h"


extern "C" const char* extOptGetString(char* _ext, char* _opt);

// Adapter: matches const signature expected by the C++ API
static const char* ExtOptGetString(const char* ext, const char* opt)
{
    return extOptGetString(const_cast<char*>(ext), const_cast<char*>(opt));
}

extern "C" const char* extGetVersion(char* _ext);

// Adapter: matches const signature expected by the C++ API
static const char* ExtGetVersion(const char* ext)
{
    return extGetVersion(const_cast<char*>(ext));
}

static BOOL GMIsSubclassOf(Class cls, Class base)
{
    for (Class c = cls; c != Nil; c = class_getSuperclass(c)) {
        if (c == base) return YES;
    }
    return NO;
}

static void GMInjectSelectorsIntoSubclass(Class subclass, Class base)
{
    // Build set of methods already defined on subclass
    unsigned subCount = 0;
    Method *subList = class_copyMethodList(subclass, &subCount);

    CFMutableSetRef owned = CFSetCreateMutable(kCFAllocatorDefault, 0, NULL);
    for (unsigned i = 0; i < subCount; ++i) {
        CFSetAddValue(owned, method_getName(subList[i]));
    }

    // Walk base class methods
    unsigned baseCount = 0;
    Method *baseList = class_copyMethodList(base, &baseCount);

    for (unsigned i = 0; i < baseCount; ++i) {
        SEL sel = method_getName(baseList[i]);
        const char *name = sel_getName(sel);

        // Only inject extension selectors (methods prefixed with __EXT_NATIVE__)
        if (!name || strncmp(name, "__EXT_NATIVE__", 13) != 0) continue;

        // Add only if subclass doesn't already have it
        if (!CFSetContainsValue(owned, sel)) {
            IMP imp = method_getImplementation(baseList[i]);
            const char *types = method_getTypeEncoding(baseList[i]);
            if (class_addMethod(subclass, sel, imp, types)) {
                CFSetAddValue(owned, sel);
            }
        }
    }

    if (subList) free(subList);
    if (baseList) free(baseList);
    if (owned) CFRelease(owned);
}

@interface GMAdMediationInternal ()
{
    gm::runtime::DispatchQueue __dispatch_queue;
    id<GMAdMediationInterface> __impl;
}@end


@implementation GMAdMediationInternal

+ (void)load
{
    // Find all loaded classes
    int num = objc_getClassList(NULL, 0);
    if (num <= 0) return;

    Class *classes = (Class *)malloc(sizeof(Class) * (unsigned)num);
    num = objc_getClassList(classes, num);

    Class base = [GMAdMediationInternal class];

    for (int i = 0; i < num; ++i) {
        Class cls = classes[i];
        if (cls == base) continue;

        // We only care about direct or indirect subclasses
        if (GMIsSubclassOf(cls, base)) {
            GMInjectSelectorsIntoSubclass(cls, base);
        }
    }

    free(classes);

    gm::details::GMRTRunnerInterface ri{};
    ri.ExtOptGetString = &ExtOptGetString;
    ri.ExtGetVersion = &ExtGetVersion;
    GMExtensionInitialise(&ri, sizeof(ri));
}

- (instancetype)init
{
    self = [super init];
    if (self)
    {
        __impl = (id<GMAdMediationInterface>)self;
    }
    return self;
}
- (double)__EXT_NATIVE____ad_mediation_sdk_set_listener:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    [__impl __ad_mediation_sdk_set_listener:callback];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_start:(char*)config
{
    [__impl __ad_mediation_sdk_start:config];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_is_started
{
    bool __result = [__impl __ad_mediation_sdk_is_started];

    return static_cast<double>(__result);
}

- (char*)__EXT_NATIVE____ad_mediation_sdk_version
{
    static std::string __result;
    __result = [__impl __ad_mediation_sdk_version];

    return (char*)__result.c_str();
}

- (double)__EXT_NATIVE____ad_mediation_sdk_set:(char*)name arg1:(char*)value
{
    [__impl __ad_mediation_sdk_set:name value:value];

    return 0;
}

- (char*)__EXT_NATIVE____ad_mediation_sdk_privacy
{
    static std::string __result;
    __result = [__impl __ad_mediation_sdk_privacy];

    return (char*)__result.c_str();
}

- (char*)__EXT_NATIVE____ad_mediation_sdk_screen
{
    static std::string __result;
    __result = [__impl __ad_mediation_sdk_screen];

    return (char*)__result.c_str();
}

- (double)__EXT_NATIVE____ad_mediation_sdk_adaptive_height:(double)width
{
    std::int32_t __result = [__impl __ad_mediation_sdk_adaptive_height:width];

    return static_cast<double>(__result);
}

- (double)__EXT_NATIVE____ad_mediation_sdk_create:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: ad, type: Int32
    std::int32_t ad = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: format, type: Int32
    std::int32_t format = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: ad_unit, type: String
    std::string_view ad_unit = gm::wire::codec::readValue<std::string_view>(__br);

    // field: adaptive, type: Int32
    std::int32_t adaptive = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: width, type: Int32
    std::int32_t width = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: max_height, type: Int32
    std::int32_t max_height = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: extra, type: String
    std::string_view extra = gm::wire::codec::readValue<std::string_view>(__br);

    [__impl __ad_mediation_sdk_create:ad format:format ad_unit:ad_unit adaptive:adaptive width:width max_height:max_height extra:extra];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_load:(double)ad
{
    [__impl __ad_mediation_sdk_load:ad];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_state:(double)ad
{
    std::int32_t __result = [__impl __ad_mediation_sdk_state:ad];

    return static_cast<double>(__result);
}

- (double)__EXT_NATIVE____ad_mediation_sdk_show:(double)ad arg1:(char*)placement arg2:(char*)custom_data
{
    [__impl __ad_mediation_sdk_show:ad placement:placement custom_data:custom_data];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_layout:(double)ad arg1:(double)left arg2:(double)top arg3:(double)width arg4:(double)height arg5:(double)shown arg6:(double)refresh
{
    [__impl __ad_mediation_sdk_layout:ad left:static_cast<std::int32_t>(left) top:static_cast<std::int32_t>(top) width:static_cast<std::int32_t>(width) height:static_cast<std::int32_t>(height) shown:static_cast<bool>(shown) refresh:static_cast<bool>(refresh)];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_view_options:(double)ad arg1:(char*)placement arg2:(char*)custom_data arg3:(double)color
{
    [__impl __ad_mediation_sdk_view_options:ad placement:placement custom_data:custom_data color:static_cast<std::int32_t>(color)];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_destroy:(double)ad
{
    [__impl __ad_mediation_sdk_destroy:ad];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_show_debugger:(double)creative
{
    [__impl __ad_mediation_sdk_show_debugger:creative];

    return 0;
}

- (double)__EXT_NATIVE____ad_mediation_sdk_show_consent_form
{
    [__impl __ad_mediation_sdk_show_consent_form];

    return 0;
}

// Internal function used for fetching dispatched function calls to GML
- (double)__EXT_NATIVE__GMAdMediation_invocation_handler:(char*)__ret_buffer arg1:(double)__ret_buffer_length
{
    gm::byteio::BufferWriter __bw{ __ret_buffer, static_cast<size_t>(__ret_buffer_length) };
    return __dispatch_queue.fetch(__bw);
}

@end

