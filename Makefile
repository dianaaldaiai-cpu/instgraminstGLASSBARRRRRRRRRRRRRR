TARGET := iphone:clang:latest:15.0
ARCHS := arm64
FINALPACKAGE := 1

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := InstaGlassBar
InstaGlassBar_FILES := Tweak.x
InstaGlassBar_CFLAGS := -fobjc-arc -Wunguarded-availability
InstaGlassBar_FRAMEWORKS := UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
