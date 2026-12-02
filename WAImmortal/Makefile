TARGET := iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = WhatsApp WhatsAppSMB
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WAImmortal

WAImmortal_FILES = Tweak.x Settings.m JailedHook.m
WAImmortal_CFLAGS = -fobjc-arc
WAImmortal_FRAMEWORKS = UIKit Foundation CoreFoundation CoreData Photos AudioToolbox LocalAuthentication

include $(THEOS_MAKE_PATH)/tweak.mk
