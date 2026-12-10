// TikTokNoBuy 0.1.0 — free, independent re-implementation of the "no buy / clean TikTok" feature set.
// Plain Objective-C dynamic library: no Theos, no Logos, no Substrate.
// Injected into a signed TikTok IPA (dylib injection + your own signing).

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <stdarg.h>

#define TNB_VERSION "0.1.0"
#define TNB_PREF_PREFIX "tnb_"

#pragma mark - Logging

static NSString *TNBDocumentsPath(void) {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
}

static void TNBLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);

    NSLog(@"[TikTokNoBuy] %@", msg);

    NSString *path = [TNBDocumentsPath() stringByAppendingPathComponent:@"tiktoknobuy.log"];
    static NSDateFormatter *df;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        df = [NSDateFormatter new];
        df.dateFormat = @"HH:mm:ss.SSS";
    });

    NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [df stringFromDate:[NSDate date]], msg];
    NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
    @try {
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) {
            [[NSFileManager defaultManager] createFileAtPath:path contents:data attributes:nil];
        } else {
            [fh seekToEndOfFile];
            [fh writeData:data];
            [fh closeFile];
        }
    } @catch (NSException *e) {
        NSLog(@"[TikTokNoBuy] log write failed: %@", e);
    }
}

#pragma mark - Preferences

static BOOL TNBPrefBool(NSString *key, BOOL defaultValue) {
    NSString *fullKey = [@TNB_PREF_PREFIX stringByAppendingString:key];
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:fullKey];
    return value ? [value boolValue] : defaultValue;
}

#pragma mark - Shop tab hiding

static BOOL TNBStringLooksLikeShop(NSString *text) {
    if (text.length == 0) return NO;
    static NSArray<NSString *> *needles;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        needles = @[ @"shop", @"магазин", @"маркет", @"store", @"покупк" ];
    });
    NSString *lower = [text lowercaseString];
    for (NSString *needle in needles) {
        if ([lower containsString:needle]) return YES;
    }
    return NO;
}

static BOOL TNBIsShopController(UIViewController *controller) {
    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    if (controller) {
        [candidates addObject:NSStringFromClass([controller class])];
        UITabBarItem *item = controller.tabBarItem;
        if (item.title.length) [candidates addObject:item.title];
        if (item.accessibilityLabel.length) [candidates addObject:item.accessibilityLabel];
        if (item.label.length) [candidates addObject:item.label];
    }
    for (NSString *text in candidates) {
        if (TNBStringLooksLikeShop(text)) {
            TNBLog(@"hide shop tab candidate: class=%@ title=%@", NSStringFromClass([controller class]),
                  controller.tabBarItem.title ?: @"");
            return YES;
        }
    }
    return NO;
}

static NSArray *TNBFilterViewControllers(NSArray *controllers) {
    if (![controllers isKindOfClass:[NSArray class]] || controllers.count == 0) return controllers;
    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:controllers.count];
    for (UIViewController *controller in controllers) {
        if (TNBIsShopController(controller)) continue;
        [filtered addObject:controller];
    }
    if (filtered.count != controllers.count) {
        TNBLog(@"tab bar: %lu -> %lu controllers", (unsigned long)controllers.count,
              (unsigned long)filtered.count);
    }
    return filtered.count > 0 ? filtered : controllers;
}

static void (*TNBOrigSetViewControllers)(id, SEL, NSArray *);
static void (*TNBOrigSetViewControllersAnimated)(id, SEL, NSArray *, BOOL);

static void TNBSetViewControllers(id self, SEL _cmd, NSArray *controllers) {
    NSArray *value = TNBPrefBool(@"hide_shop_tab", YES) ? TNBFilterViewControllers(controllers) : controllers;
    if (TNBOrigSetViewControllers) TNBOrigSetViewControllers(self, _cmd, value);
}

static void TNBSetViewControllersAnimated(id self, SEL _cmd, NSArray *controllers, BOOL animated) {
    NSArray *value = TNBPrefBool(@"hide_shop_tab", YES) ? TNBFilterViewControllers(controllers) : controllers;
    if (TNBOrigSetViewControllersAnimated) TNBOrigSetViewControllersAnimated(self, _cmd, value, animated);
}

#pragma mark - Injection check

static UIWindow *TNBKeyWindow(void) {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            if (scene.activationState != UISceneActivationStateForegroundActive) continue;
            for (UIWindow *window in ((UIWindowScene *)scene).windows) {
                if (window.isKeyWindow) return window;
            }
        }
    }
    return UIApplication.sharedApplication.windows.firstObject;
}

static void TNBShowOnceAlert(void) {
    NSString *build = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"?";
    NSString *seenKey = @"tnb_seen_build";
    NSString *seen = [[NSUserDefaults standardUserDefaults] stringForKey:seenKey];
    if ([seen isEqualToString:build]) return;
    [[NSUserDefaults standardUserDefaults] setObject:build forKey:seenKey];
    [[NSUserDefaults standardUserDefaults] synchronize];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *window = TNBKeyWindow();
        UIViewController *root = window.rootViewController;
        if (!root) return;
        UIAlertController *alert = [UIAlertController
            alertControllerWithTitle:@"TikTokNoBuy"
                             message:[NSString stringWithFormat:@"Загружен (v%s). Цель: без Shop/покупок/рекламы.",
                                                                TNB_VERSION]
                      preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [root presentViewController:alert animated:YES completion:nil];
    });
}

#pragma mark - Install

__attribute__((constructor)) static void TNBInit(void) {
    @autoreleasepool {
        NSBundle *bundle = [NSBundle mainBundle];
        TNBLog(@"loaded v%s into %@ %@ (build %@), iOS %@", TNB_VERSION,
              [bundle objectForInfoDictionaryKey:@"CFBundleIdentifier"] ?: @"?",
              [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?",
              [bundle objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"?",
              [[UIDevice currentDevice] systemVersion]);

        Class tabBarClass = NSClassFromString(@"UITabBarController");
        if (tabBarClass) {
            Method setVCs = class_getInstanceMethod(tabBarClass, @selector(setViewControllers:));
            if (setVCs) {
                TNBOrigSetViewControllers = (void *)method_getImplementation(setVCs);
                method_setImplementation(setVCs, (IMP)TNBSetViewControllers);
            }
            Method setVCsAnimated = class_getInstanceMethod(tabBarClass, @selector(setViewControllers:animated:));
            if (setVCsAnimated) {
                TNBOrigSetViewControllersAnimated = (void *)method_getImplementation(setVCsAnimated);
                method_setImplementation(setVCsAnimated, (IMP)TNBSetViewControllersAnimated);
            }
            TNBLog(@"hooks installed: UITabBarController setViewControllers");
        } else {
            TNBLog(@"UITabBarController not found");
        }

        TNBShowOnceAlert();
    }
}
