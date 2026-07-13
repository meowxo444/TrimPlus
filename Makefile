export TARGET := iphone:clang:latest:15.0
export ARCHS := arm64 arm64e
export THEOS_PACKAGE_SCHEME := rootless

INSTALL_TARGET_PROCESSES = SpringBoard Preferences

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = TrimPlus
TrimPlus_FILES = Tweak.xm
TrimPlus_CFLAGS = -fblocks
TrimPlus_FRAMEWORKS = UIKit Foundation CoreFoundation
TrimPlus_LIBRARIES = substrate

SUBPROJECTS += TrimPrefs

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
