cmake_minimum_required(VERSION 3.18)

# third_party: AppLovin's SDK for iOS (AppLovinSDK.xcframework, 13.7.1). It is AppLovin's and is not in this repository:
# tools/mac/fetch_adm_ios.sh downloads it and checks the checksum of AppLovin's Swift package. Only its headers are used
# here; a game gets the SDK itself from the pod AppLovinSDK. Android: no native code (Java; the SDK comes from Gradle).

add_library(ext_third_party INTERFACE)
# no paths of the machine that compiled it inside the library
target_compile_options(ext_third_party INTERFACE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=GMAdMediation")

if(APPLE AND (CMAKE_OSX_SYSROOT MATCHES "iphone"))
  file(GLOB ADM_SLICE "${CMAKE_CURRENT_LIST_DIR}/adm_ios/AppLovinSDK.xcframework/ios-*simulator")
  if(NOT EXISTS "${ADM_SLICE}/AppLovinSDK.framework/Headers/AppLovinSDK.h")
    message(FATAL_ERROR "[third_party] AppLovin's SDK not found in '${ADM_SLICE}' (run tools/mac/fetch_adm_ios.sh)")
  endif()
  target_compile_options(ext_third_party INTERFACE "-F${ADM_SLICE}")
endif()

set(EXT_TP_RUNTIME_DLLS "" PARENT_SCOPE)
