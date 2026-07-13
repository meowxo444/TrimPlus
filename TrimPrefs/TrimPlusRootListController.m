#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <spawn.h>
#import <unistd.h>

static NSString * const kTrimPrefsDomain = @"cc.igerman.trimprefs";
static CFStringRef const kTrimDarwinNotification = CFSTR("cc.igerman.trimprefs.preferenceschanged");

@interface TrimPlusRootListController : PSListController
- (void)applyNow;
- (void)resetPreferences;
- (void)respring;
- (void)showBundleListHelp;
@end

@implementation TrimPlusRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [[self loadSpecifiersFromPlistName:@"Root" target:self] retain];
    }
    return _specifiers;
}

- (void)_postPrefsChanged {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         kTrimDarwinNotification,
                                         NULL,
                                         NULL,
                                         YES);
}

- (void)_showAlertWithTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Nice" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)applyNow {
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self _postPrefsChanged];
    [self _showAlertWithTitle:@"Trim+ reloaded" message:@"Live preferences were broadcast. Some UIKit caches may still need a respring."];
}

- (void)resetPreferences {
    [[NSUserDefaults standardUserDefaults] removePersistentDomainForName:kTrimPrefsDomain];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self reloadSpecifiers];
    [self _postPrefsChanged];
    [self _showAlertWithTitle:@"Trim+ reset" message:@"Defaults restored. Respring if any old views are still cached."];
}

- (void)showBundleListHelp {
    [self _showAlertWithTitle:@"Per-app rules"
                      message:@"Use bundle identifiers separated by commas or spaces. Prefix wildcards work too, e.g. com.apple.*. Enable whitelist mode to apply Trim+ only to the included list."];
}

- (void)respring {
    pid_t pid = 0;
    const char *rootless = "/var/jb/usr/bin/sbreload";
    const char *rootful = "/usr/bin/sbreload";
    const char *path = access(rootless, X_OK) == 0 ? rootless : rootful;
    const char *argv[] = { "sbreload", NULL };
    posix_spawn(&pid, path, NULL, NULL, (char * const *)argv, NULL);
}

@end
