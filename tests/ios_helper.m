// Test only, iOS simulator only: tools/mac/adm_ios_sim.sh puts it into the app.
// ADM_OFFLINE=1: every web request of the app fails at once, as without network.
// ADM_TURN=1: when the self-test says "READY FOR THE SCREEN", the phone is turned sideways and back (simctl can't do that).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface AdmNoNetwork : NSURLProtocol @end
@implementation AdmNoNetwork
+ (BOOL)canInitWithRequest:(NSURLRequest*)r { return YES; }
+ (NSURLRequest*)canonicalRequestForRequest:(NSURLRequest*)r { return r; }
- (void)startLoading
{
    printf("ADMHELPER no network for %s\n", self.request.URL.host.UTF8String ?: ""); fflush(stdout);
    [self.client URLProtocol:self didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNotConnectedToInternet userInfo:nil]];
}
- (void)stopLoading {}
@end

static void noNetwork(SEL name)
{
    Method m = class_getClassMethod(NSURLSessionConfiguration.class, name);
    NSURLSessionConfiguration* (*old)(id, SEL) = (void*)method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^(id me) { NSURLSessionConfiguration* c = old(me, name); c.protocolClasses = @[AdmNoNetwork.class]; return c; }));
}

static void turn(UIInterfaceOrientationMask mask)
{
    for (UIScene* s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class])
        {
            [((UIWindowScene*)s) requestGeometryUpdateWithPreferences:[[UIWindowSceneGeometryPreferencesIOS alloc] initWithInterfaceOrientations:mask]
                                                        errorHandler:^(NSError* e) { printf("ADMHELPER turn: %s\n", e.localizedDescription.UTF8String); fflush(stdout); }];
            printf("ADMHELPER turned\n"); fflush(stdout);
        }
}

__attribute__((constructor)) static void start(void)
{
    if (getenv("ADM_OFFLINE"))
    {
        [NSURLProtocol registerClass:AdmNoNetwork.class];
        noNetwork(@selector(defaultSessionConfiguration));
        noNetwork(@selector(ephemeralSessionConfiguration));
    }
    if (!getenv("ADM_TURN")) return;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil
                                                usingBlock:^(NSNotification* n) { printf("ADMHELPER left\n"); fflush(stdout); }];
    __block int state = 0;
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer* t) {
            if (state == 0)
            {
                for (NSNumber* d in @[@(NSDocumentDirectory), @(NSLibraryDirectory), @(NSApplicationSupportDirectory)])
                {
                    NSString* f = [NSSearchPathForDirectoriesInDomains(d.unsignedIntegerValue, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"gmadmediation_autotest_log.txt"];
                    if ([[NSString stringWithContentsOfFile:f encoding:NSUTF8StringEncoding error:nil] containsString:@"READY FOR THE SCREEN"]) state = 1;
                }
                return;
            }
            state++;
            if (state == 4) turn(UIInterfaceOrientationMaskLandscapeRight);
            if (state == 12) { turn(UIInterfaceOrientationMaskPortrait); printf("ADMHELPER upright again\n"); fflush(stdout); [t invalidate]; }
        }];
    });
}
