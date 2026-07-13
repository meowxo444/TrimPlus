// Trim+ — enhanced reconstruction of cc.igerman.trim
// Rootless-ready Theos tweak.  Built from static decompilation plus new features.

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <substrate.h>

static NSString * const kTrimPrefsDomain = @"cc.igerman.trimprefs";
static CFStringRef const kTrimDarwinNotification = CFSTR("cc.igerman.trimprefs.preferenceschanged");

typedef NS_ENUM(NSInteger, TrimPreset) {
    TrimPresetCustom = 0,
    TrimPresetBalanced = 1,
    TrimPresetEdgeToEdge = 2,
    TrimPresetKeyboardZen = 3,
    TrimPresetGhostBar = 4,
};

typedef NS_ENUM(NSInteger, TrimInsetMode) {
    TrimInsetModeReplace = 0,       // Original behavior: bottom = configured value.
    TrimInsetModeOnlyReduce = 1,    // Never increase the system inset: bottom = min(system, configured).
    TrimInsetModeSubtract = 2,      // bottom = max(0, system - configured).
    TrimInsetModeOff = 3,           // Keep original inset.
};

typedef struct {
    BOOL enabled;
    BOOL applyGlobalPadding;
    BOOL applyKeyboardPadding;
    BOOL removeHomebar;
    BOOL hideGlobeKey;
    BOOL animateHomebar;
    BOOL whitelistMode;
    NSInteger preset;
    NSInteger uiInsetMode;
    NSInteger keyboardInsetMode;
    CGFloat bottomInsetUIPortrait;
    CGFloat bottomInsetUILandscape;
    CGFloat bottomInsetKeyboardPortrait;
    CGFloat bottomInsetKeyboardLandscape;
    CGFloat homebarAlpha;
    CGFloat homebarScale;
    CGFloat homebarAnimationDuration;
} TrimSettings;

static TrimSettings gTrim;
static NSArray *gTrimIncludedBundles = nil;
static NSArray *gTrimExcludedBundles = nil;
static NSString *gTrimBundleIdentifier = nil;

#pragma mark - Small utilities

static CGFloat TrimClamp(CGFloat value, CGFloat minValue, CGFloat maxValue) {
    return value < minValue ? minValue : (value > maxValue ? maxValue : value);
}

static id TrimValue(NSDictionary *prefs, NSString *key, id fallback) {
    id value = [prefs objectForKey:key];
    return value ?: fallback;
}

static BOOL TrimBool(NSDictionary *prefs, NSString *key, BOOL fallback) {
    id value = [prefs objectForKey:key];
    return value ? [value boolValue] : fallback;
}

static NSInteger TrimInteger(NSDictionary *prefs, NSString *key, NSInteger fallback) {
    id value = [prefs objectForKey:key];
    return value ? [value integerValue] : fallback;
}

static CGFloat TrimFloat(NSDictionary *prefs, NSString *key, CGFloat fallback) {
    id value = [prefs objectForKey:key];
    return value ? (CGFloat)[value doubleValue] : fallback;
}

static NSArray *TrimTokenizeList(id raw) {
    if (!raw) return [NSArray array];
    if ([raw isKindOfClass:[NSArray class]]) return raw;
    if (![raw isKindOfClass:[NSString class]]) return [NSArray array];

    NSMutableArray *tokens = [NSMutableArray array];
    NSCharacterSet *separators = [NSCharacterSet characterSetWithCharactersInString:@",\n\t "];
    for (NSString *piece in [(NSString *)raw componentsSeparatedByCharactersInSet:separators]) {
        NSString *trimmed = [piece stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([trimmed length] > 0) [tokens addObject:trimmed];
    }
    return tokens;
}

static BOOL TrimBundleListMatches(NSArray *list, NSString *bundleID) {
    if (!bundleID || [bundleID length] == 0) return NO;
    for (NSString *token in list) {
        if (![token isKindOfClass:[NSString class]] || [token length] == 0) continue;

        // Exact match: com.apple.MobileSMS
        if ([bundleID isEqualToString:token]) return YES;

        // Prefix wildcard: com.apple.*
        if ([token hasSuffix:@"*"] && [bundleID hasPrefix:[token substringToIndex:[token length] - 1]]) return YES;

        // Process-name convenience: SpringBoard, Preferences, etc.
        if ([[[NSProcessInfo processInfo] processName] isEqualToString:token]) return YES;
    }
    return NO;
}

static NSString *TrimCurrentBundleIdentifier(void) {
    if (!gTrimBundleIdentifier) {
        NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
        if (!bundleID) bundleID = [[NSProcessInfo processInfo] processName];
        gTrimBundleIdentifier = [bundleID copy];
    }
    return gTrimBundleIdentifier;
}

static BOOL TrimRuntimeAllowed(void) {
    if (!gTrim.enabled) return NO;

    NSString *bundleID = TrimCurrentBundleIdentifier();
    if (gTrim.whitelistMode && !TrimBundleListMatches(gTrimIncludedBundles, bundleID)) return NO;
    if (TrimBundleListMatches(gTrimExcludedBundles, bundleID)) return NO;
    return YES;
}

static BOOL TrimWindowIsLandscape(UIWindow *window) {
    if ([window respondsToSelector:@selector(windowScene)]) {
        UIWindowScene *scene = window.windowScene;
        if ([scene respondsToSelector:@selector(interfaceOrientation)]) {
            UIInterfaceOrientation orientation = scene.interfaceOrientation;
            return UIInterfaceOrientationIsLandscape(orientation);
        }
    }

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIInterfaceOrientation orientation = [UIApplication sharedApplication].statusBarOrientation;
#pragma clang diagnostic pop
    return UIInterfaceOrientationIsLandscape(orientation);
}

static CGFloat TrimResolveInset(CGFloat original, CGFloat configured, NSInteger mode) {
    configured = TrimClamp(configured, 0.0, 100.0);
    switch (mode) {
        case TrimInsetModeOnlyReduce:
            return MIN(original, configured);
        case TrimInsetModeSubtract:
            return MAX((CGFloat)0.0, original - configured);
        case TrimInsetModeOff:
            return original;
        case TrimInsetModeReplace:
        default:
            return configured;
    }
}

#pragma mark - Preferences

static void TrimApplyPresetIfNeeded(void) {
    switch (gTrim.preset) {
        case TrimPresetBalanced:
            gTrim.applyGlobalPadding = YES;
            gTrim.applyKeyboardPadding = YES;
            gTrim.removeHomebar = YES;
            gTrim.hideGlobeKey = NO;
            gTrim.uiInsetMode = TrimInsetModeReplace;
            gTrim.keyboardInsetMode = TrimInsetModeReplace;
            gTrim.bottomInsetUIPortrait = 5.0;
            gTrim.bottomInsetUILandscape = 0.0;
            gTrim.bottomInsetKeyboardPortrait = 25.0;
            gTrim.bottomInsetKeyboardLandscape = 12.0;
            gTrim.homebarAlpha = 0.0;
            gTrim.homebarScale = 0.01;
            break;

        case TrimPresetEdgeToEdge:
            gTrim.applyGlobalPadding = YES;
            gTrim.applyKeyboardPadding = YES;
            gTrim.removeHomebar = YES;
            gTrim.hideGlobeKey = YES;
            gTrim.uiInsetMode = TrimInsetModeReplace;
            gTrim.keyboardInsetMode = TrimInsetModeReplace;
            gTrim.bottomInsetUIPortrait = 0.0;
            gTrim.bottomInsetUILandscape = 0.0;
            gTrim.bottomInsetKeyboardPortrait = 0.0;
            gTrim.bottomInsetKeyboardLandscape = 0.0;
            gTrim.homebarAlpha = 0.0;
            gTrim.homebarScale = 0.01;
            break;

        case TrimPresetKeyboardZen:
            gTrim.applyGlobalPadding = YES;
            gTrim.applyKeyboardPadding = YES;
            gTrim.removeHomebar = YES;
            gTrim.hideGlobeKey = YES;
            gTrim.uiInsetMode = TrimInsetModeOnlyReduce;
            gTrim.keyboardInsetMode = TrimInsetModeReplace;
            gTrim.bottomInsetUIPortrait = 5.0;
            gTrim.bottomInsetUILandscape = 0.0;
            gTrim.bottomInsetKeyboardPortrait = 10.0;
            gTrim.bottomInsetKeyboardLandscape = 0.0;
            gTrim.homebarAlpha = 0.0;
            gTrim.homebarScale = 0.01;
            break;

        case TrimPresetGhostBar:
            gTrim.applyGlobalPadding = YES;
            gTrim.applyKeyboardPadding = YES;
            gTrim.removeHomebar = YES;
            gTrim.hideGlobeKey = NO;
            gTrim.uiInsetMode = TrimInsetModeOnlyReduce;
            gTrim.keyboardInsetMode = TrimInsetModeOnlyReduce;
            gTrim.bottomInsetUIPortrait = 8.0;
            gTrim.bottomInsetUILandscape = 2.0;
            gTrim.bottomInsetKeyboardPortrait = 20.0;
            gTrim.bottomInsetKeyboardLandscape = 8.0;
            gTrim.homebarAlpha = 0.18;
            gTrim.homebarScale = 0.72;
            break;

        case TrimPresetCustom:
        default:
            break;
    }
}

static void TrimLoadPreferences(void) {
    NSDictionary *prefs = [[NSUserDefaults standardUserDefaults] persistentDomainForName:kTrimPrefsDomain];
    if (!prefs) prefs = [NSDictionary dictionary];

    // Backwards compatible defaults from original Trim.
    gTrim.enabled = TrimBool(prefs, @"enabled", YES);
    gTrim.preset = TrimInteger(prefs, @"preset", TrimPresetCustom);
    gTrim.applyGlobalPadding = TrimBool(prefs, @"applyGlobalPadding", YES);
    gTrim.applyKeyboardPadding = TrimBool(prefs, @"applyKeyboardPadding", YES);
    gTrim.removeHomebar = TrimBool(prefs, @"removeHomebar", YES);
    gTrim.hideGlobeKey = TrimBool(prefs, @"hideGlobeKey", TrimBool(prefs, @"removeGlobe", NO));
    gTrim.animateHomebar = TrimBool(prefs, @"animateHomebar", YES);
    gTrim.whitelistMode = TrimBool(prefs, @"whitelistMode", NO);

    gTrim.uiInsetMode = TrimInteger(prefs, @"uiInsetMode", TrimInsetModeReplace);
    gTrim.keyboardInsetMode = TrimInteger(prefs, @"keyboardInsetMode", TrimInsetModeReplace);

    gTrim.bottomInsetUIPortrait = TrimFloat(prefs, @"bottomInsetUIPortrait", TrimFloat(prefs, @"bottomInsetUI", 5.0));
    gTrim.bottomInsetUILandscape = TrimFloat(prefs, @"bottomInsetUILandscape", 0.0);
    gTrim.bottomInsetKeyboardPortrait = TrimFloat(prefs, @"bottomInsetKeyboardPortrait", TrimFloat(prefs, @"bottomInsetKeyboard", 25.0));
    gTrim.bottomInsetKeyboardLandscape = TrimFloat(prefs, @"bottomInsetKeyboardLandscape", 12.0);

    gTrim.homebarAlpha = TrimClamp(TrimFloat(prefs, @"homebarAlpha", 0.0), 0.0, 1.0);
    gTrim.homebarScale = TrimClamp(TrimFloat(prefs, @"homebarScale", 0.01), 0.01, 1.0);
    gTrim.homebarAnimationDuration = TrimClamp(TrimFloat(prefs, @"homebarAnimationDuration", 0.18), 0.0, 1.0);

    TrimApplyPresetIfNeeded();

    [gTrimIncludedBundles release];
    gTrimIncludedBundles = [TrimTokenizeList(TrimValue(prefs, @"includedBundles", nil)) copy];

    [gTrimExcludedBundles release];
    gTrimExcludedBundles = [TrimTokenizeList(TrimValue(prefs, @"excludedBundles", @"")) copy];
}

static void TrimPreferencesChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    TrimLoadPreferences();
}

#pragma mark - Safe area hook

static UIEdgeInsets (*orig_UIWindow_safeAreaInsets)(UIWindow *self, SEL _cmd);
static UIEdgeInsets hook_UIWindow_safeAreaInsets(UIWindow *self, SEL _cmd) {
    UIEdgeInsets insets = orig_UIWindow_safeAreaInsets ? orig_UIWindow_safeAreaInsets(self, _cmd) : UIEdgeInsetsZero;
    if (!TrimRuntimeAllowed() || !gTrim.applyGlobalPadding) return insets;

    BOOL landscape = TrimWindowIsLandscape(self);
    CGFloat configured = landscape ? gTrim.bottomInsetUILandscape : gTrim.bottomInsetUIPortrait;
    insets.bottom = TrimResolveInset(insets.bottom, configured, gTrim.uiInsetMode);
    return insets;
}

#pragma mark - Home indicator pill hooks

static void TrimSetPillViewState(UIView *view) {
    CGFloat alpha = TrimClamp(gTrim.homebarAlpha, 0.0, 1.0);
    BOOL essentiallyGone = alpha <= 0.01;

    view.alpha = alpha;
    view.hidden = essentiallyGone;
    view.userInteractionEnabled = !essentiallyGone;
    view.clipsToBounds = YES;
    view.transform = CGAffineTransformMakeScale(gTrim.homebarScale, gTrim.homebarScale);
    view.accessibilityElementsHidden = YES;
    view.isAccessibilityElement = NO;
}

static void TrimRestorePillViewState(UIView *view) {
    view.alpha = 1.0;
    view.hidden = NO;
    view.userInteractionEnabled = YES;
    view.transform = CGAffineTransformIdentity;
    view.accessibilityElementsHidden = NO;
}

static void TrimApplyHomebarTreatment(id maybeView) {
    if (![maybeView isKindOfClass:[UIView class]]) return;
    UIView *view = (UIView *)maybeView;

    if (!TrimRuntimeAllowed() || !gTrim.removeHomebar) {
        TrimRestorePillViewState(view);
        return;
    }

    if (gTrim.animateHomebar && gTrim.homebarAnimationDuration > 0.0 && view.window) {
        [UIView animateWithDuration:gTrim.homebarAnimationDuration
                              delay:0.0
                            options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ TrimSetPillViewState(view); }
                         completion:nil];
    } else {
        TrimSetPillViewState(view);
    }
}

static void (*orig_Luma_didMoveToWindow)(id self, SEL _cmd);
static void hook_Luma_didMoveToWindow(id self, SEL _cmd) {
    if (orig_Luma_didMoveToWindow) orig_Luma_didMoveToWindow(self, _cmd);
    TrimApplyHomebarTreatment(self);
}

static void (*orig_Luma_layoutSubviews)(id self, SEL _cmd);
static void hook_Luma_layoutSubviews(id self, SEL _cmd) {
    if (orig_Luma_layoutSubviews) orig_Luma_layoutSubviews(self, _cmd);
    TrimApplyHomebarTreatment(self);
}

static void (*orig_Static_didMoveToWindow)(id self, SEL _cmd);
static void hook_Static_didMoveToWindow(id self, SEL _cmd) {
    if (orig_Static_didMoveToWindow) orig_Static_didMoveToWindow(self, _cmd);
    TrimApplyHomebarTreatment(self);
}

static void (*orig_Static_layoutSubviews)(id self, SEL _cmd);
static void hook_Static_layoutSubviews(id self, SEL _cmd) {
    if (orig_Static_layoutSubviews) orig_Static_layoutSubviews(self, _cmd);
    TrimApplyHomebarTreatment(self);
}

#pragma mark - Keyboard hooks

static BOOL TrimOrientationArgIsLandscape(NSInteger orientation) {
    // UIInterfaceOrientation: landscape left/right are 3 and 4.  Some private callers pass 0/1/2;
    // unknown values fall back to portrait to avoid over-trimming.
    return orientation == UIInterfaceOrientationLandscapeLeft || orientation == UIInterfaceOrientationLandscapeRight;
}

static UIEdgeInsets (*orig_UIKeyboardImpl_deviceSpecificPadding)(id self, SEL _cmd, NSInteger orientation, id inputMode);
static UIEdgeInsets hook_UIKeyboardImpl_deviceSpecificPadding(id self, SEL _cmd, NSInteger orientation, id inputMode) {
    UIEdgeInsets insets = orig_UIKeyboardImpl_deviceSpecificPadding ? orig_UIKeyboardImpl_deviceSpecificPadding(self, _cmd, orientation, inputMode) : UIEdgeInsetsZero;
    if (!TrimRuntimeAllowed() || !gTrim.applyKeyboardPadding) return insets;

    BOOL landscape = TrimOrientationArgIsLandscape(orientation);
    CGFloat configured = landscape ? gTrim.bottomInsetKeyboardLandscape : gTrim.bottomInsetKeyboardPortrait;
    insets.bottom = TrimResolveInset(insets.bottom, configured, gTrim.keyboardInsetMode);
    return insets;
}

static BOOL (*orig_UIKeyboardImpl_showsGlobeAndDictationKeysExternally)(id self, SEL _cmd);
static BOOL hook_UIKeyboardImpl_showsGlobeAndDictationKeysExternally(id self, SEL _cmd) {
    if (TrimRuntimeAllowed() && gTrim.hideGlobeKey) return NO;
    return orig_UIKeyboardImpl_showsGlobeAndDictationKeysExternally ? orig_UIKeyboardImpl_showsGlobeAndDictationKeysExternally(self, _cmd) : YES;
}

#pragma mark - Hook installation

static void TrimHookInstanceMethod(Class cls, SEL sel, IMP replacement, IMP *original) {
    if (!cls || !sel) return;
    if (![cls instancesRespondToSelector:sel]) return;
    MSHookMessageEx(cls, sel, replacement, original);
}

static void TrimHookClassMethod(Class cls, SEL sel, IMP replacement, IMP *original) {
    if (!cls || !sel) return;
    Class meta = object_getClass(cls);
    if (!meta || ![meta instancesRespondToSelector:sel]) return;
    MSHookMessageEx(meta, sel, replacement, original);
}

__attribute__((constructor))
static void TrimPlusInit(void) {
    @autoreleasepool {
        TrimLoadPreferences();

        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        NULL,
                                        TrimPreferencesChanged,
                                        kTrimDarwinNotification,
                                        NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);

        TrimHookInstanceMethod(objc_getClass("UIWindow"),
                               @selector(safeAreaInsets),
                               (IMP)hook_UIWindow_safeAreaInsets,
                               (IMP *)&orig_UIWindow_safeAreaInsets);

        Class luma = objc_getClass("MTLumaDodgePillView");
        TrimHookInstanceMethod(luma,
                               @selector(didMoveToWindow),
                               (IMP)hook_Luma_didMoveToWindow,
                               (IMP *)&orig_Luma_didMoveToWindow);
        TrimHookInstanceMethod(luma,
                               @selector(layoutSubviews),
                               (IMP)hook_Luma_layoutSubviews,
                               (IMP *)&orig_Luma_layoutSubviews);

        Class staticPill = objc_getClass("MTStaticColorPillView");
        TrimHookInstanceMethod(staticPill,
                               @selector(didMoveToWindow),
                               (IMP)hook_Static_didMoveToWindow,
                               (IMP *)&orig_Static_didMoveToWindow);
        TrimHookInstanceMethod(staticPill,
                               @selector(layoutSubviews),
                               (IMP)hook_Static_layoutSubviews,
                               (IMP *)&orig_Static_layoutSubviews);

        Class keyboardImpl = objc_getClass("UIKeyboardImpl");
        TrimHookClassMethod(keyboardImpl,
                            @selector(deviceSpecificPaddingForInterfaceOrientation:inputMode:),
                            (IMP)hook_UIKeyboardImpl_deviceSpecificPadding,
                            (IMP *)&orig_UIKeyboardImpl_deviceSpecificPadding);
        TrimHookClassMethod(keyboardImpl,
                            @selector(showsGlobeAndDictationKeysExternally),
                            (IMP)hook_UIKeyboardImpl_showsGlobeAndDictationKeysExternally,
                            (IMP *)&orig_UIKeyboardImpl_showsGlobeAndDictationKeysExternally);
    }
}
