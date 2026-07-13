# Trim+

A bigger, safer, and more tunable version of the decompiled `cc.igerman.trim` iOS jailbreak tweak.

Trim+ keeps the spirit of the original — minimize bottom margins, hide the home indicator, and squash keyboard dead space — but turns it into a configurable tweak with presets, per-orientation values, safer inset modes, a ghost home-bar mode, live reload, and per-app rules.

## What is new compared to the original Trim 0.0.2?

| Area | Original Trim | Trim+ |
|---|---|---|
| Safe-area padding | One global bottom slider | Portrait + landscape sliders, mode selector: Replace / Only Reduce / Subtract / Off |
| Keyboard padding | One keyboard slider, tied to `removeGlobe` behavior | Independent keyboard enable, portrait + landscape sliders, independent inset mode |
| Home indicator | Hidden by setting alpha/hidden/interaction flags | Hide or “Ghost Bar” with opacity, scale, animation, and layoutSubviews re-application |
| Presets | None | Custom, Balanced, Edge-to-edge, Keyboard Zen, Ghost Bar |
| Per-app behavior | None | Include/exclude bundle lists with prefix wildcard support, plus whitelist mode |
| Preferences | Basic plist + respring | Live Apply, Reset, help dialog, rootless/rootful sbreload fallback |
| Compatibility with old prefs | Native | Keeps original keys: `removeHomebar`, `removeGlobe`, `bottomInsetUI`, `bottomInsetKeyboard` as fallback |

## Feature details

### Smart safe-area trimming

Trim+ hooks `-[UIWindow safeAreaInsets]`, just like the original, but it can now handle the returned bottom inset in four ways:

- **Replace**: `bottom = configured`; this matches original Trim behavior.
- **Only Reduce**: `bottom = min(system, configured)`; safer for apps that already have smaller insets.
- **Subtract**: `bottom = max(0, system - configured)`; trims by an amount rather than forcing a final value.
- **Off**: leaves the system inset unchanged.

### Keyboard Zen

Trim+ still hooks `+[UIKeyboardImpl deviceSpecificPaddingForInterfaceOrientation:inputMode:]` and `+[UIKeyboardImpl showsGlobeAndDictationKeysExternally]`, but globe/dictation hiding is now independent from keyboard padding.

### Ghost Bar

Instead of only destroying the home indicator, Trim+ can make it a tiny translucent “ghost”:

- opacity slider
- scale slider
- animated changes
- re-application during `layoutSubviews`, so UIKit relayouts are less likely to revive it

### Per-app rules

Bundle lists support exact IDs and prefix wildcards:

```text
com.apple.MobileSMS
com.apple.mobilesafari
com.apple.*
```

- **Excluded Bundles**: Trim+ skips these processes.
- **Whitelist Mode**: Trim+ applies only to `Included Bundles`.

## Build

This is a rootless Theos project skeleton.

```sh
cd TrimPlus
make package THEOS_PACKAGE_SCHEME=rootless
```

Expected dependencies on device:

```text
firmware >= 15.0
mobilesubstrate >= 0.9.5000
preferenceloader >= 2.2.3
```

## Files

```text
Tweak.xm                                         main tweak source
TrimPrefs/TrimPlusRootListController.m           preference controller
TrimPrefs/Resources/Root.plist                   preference UI
TrimPrefs/Resources/Info.plist                   preference bundle info
layout/Library/MobileSubstrate/DynamicLibraries/TrimPlus.plist
layout/Library/PreferenceLoader/Preferences/TrimPlusPrefs.plist
control
Makefile
```

## Important notes

This still hooks private UIKit / system classes (`MTLumaDodgePillView`, `MTStaticColorPillView`, `UIKeyboardImpl`). That is normal for this type of jailbreak tweak, but it means behavior can change across iOS versions. The original package declared compatibility with iOS 15.0–15.4.1; Trim+ is written with the same target in mind.

This project is source-level output. It has not been compiled in this sandbox because the iOS SDK/Theos toolchain is not available here.
