# Overlook - iPadOS tweak. Needs Theos, YouTubeHeader and PSHeader in $THEOS/include.
TARGET := iphone:clang:latest:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = YouTube

ifeq ($(ROOTLESS),1)
THEOS_PACKAGE_SCHEME = rootless
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Overlook
Overlook_FILES = $(wildcard Core/*.m) $(wildcard Core/*.c) $(wildcard Modules/*.x) $(wildcard Modules/*.m)
Overlook_CFLAGS = -fobjc-arc -ICore -IModules -Wno-deprecated-declarations -Wno-unused-function
Overlook_FRAMEWORKS = UIKit Foundation AVFoundation MediaPlayer SafariServices CoreGraphics QuartzCore
# Sideloaded builds have no substrate, so use the Objective-C runtime for hooks.
Overlook_LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS_MAKE_PATH)/tweak.mk
