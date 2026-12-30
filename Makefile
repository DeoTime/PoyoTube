# PoyoTube - iPadOS tweak. Needs Theos, YouTubeHeader and PSHeader in $THEOS/include.
TARGET := iphone:clang:latest:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = YouTube

ifeq ($(ROOTLESS),1)
THEOS_PACKAGE_SCHEME = rootless
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PoyoTube
PoyoTube_FILES = $(wildcard Core/*.m) $(wildcard Core/*.c) $(wildcard Modules/*.x) $(wildcard Modules/*.m)
PoyoTube_CFLAGS = -fobjc-arc -ICore -IModules -Wno-deprecated-declarations -Wno-unused-function
# A release says which one it is. Without quotes, because Theos passes these flags through a shell more than once.
ifneq ($(PACKAGE_VERSION),)
PoyoTube_CFLAGS += -DPOYO_VERSION=$(PACKAGE_VERSION)
endif
PoyoTube_FRAMEWORKS = UIKit Foundation AVFoundation MediaPlayer SafariServices CoreGraphics QuartzCore Security WebKit
# Sideloaded builds have no substrate, so use the Objective-C runtime for hooks.
PoyoTube_LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS_MAKE_PATH)/tweak.mk
