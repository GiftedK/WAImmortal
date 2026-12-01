TARGET := iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = WhatsApp WhatsAppSMB
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WAImmortalLite

WAImmortalLite_FILES = Tweak.x ../WAImmortal/JailedHook.m
WAImmortalLite_CFLAGS = -fobjc-arc
WAImmortalLite_FRAMEWORKS = UIKit Foundation CoreFoundation

include $(THEOS_MAKE_PATH)/tweak.mk
