# From Trim 0.0.2 to Trim+

The original binary had only eight meaningful tweak functions:

```text
_preferencesChanged
constructor: load preferences + Darwin notification
constructor: install hooks
hook_UIWindow_safeAreaInsets
hook_MTLumaDodgePillView_didMoveToWindow
hook_MTStaticColorPillView_didMoveToWindow
hook_UIKeyboardImpl_deviceSpecificPaddingForInterfaceOrientation:inputMode:
hook_UIKeyboardImpl_showsGlobeAndDictationKeysExternally
```

Trim+ preserves those same core hooks but adds a preference model and safer runtime policy layer:

```text
TrimRuntimeAllowed()
TrimResolveInset()
TrimApplyPresetIfNeeded()
TrimTokenizeList()
TrimBundleListMatches()
TrimApplyHomebarTreatment()
```

The old defaults remain compatible:

```text
removeHomebar = YES
removeGlobe = NO
bottomInsetUI = 5
bottomInsetKeyboard = 25
```

New keys are stored in the same `cc.igerman.trimprefs` domain so users migrating from the original keep their basic settings.
