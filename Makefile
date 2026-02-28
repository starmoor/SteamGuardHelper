TARGET := iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = Steam Mobile
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SteamGuardHelper

SteamGuardHelper_FILES = \
	src/Core/SGDiagnostics.m \
	src/Core/SGTOTPGenerator.m \
	src/Core/SGTokenModel.m \
	src/Core/SGTokenParser.m \
	src/Core/SGKeychainStore.m \
	src/Core/SGAuthContextReader.m \
	src/UI/SGTheme.m \
	src/UI/SGAccountCell.m \
	src/UI/SGImportViewController.m \
	src/UI/SGManagerViewController.m \
	src/Hook/SGEntryInjector.m

SteamGuardHelper_CFLAGS = -fobjc-arc -Isrc -Wall -Wextra -Wno-unused-parameter
SteamGuardHelper_FRAMEWORKS = UIKit Foundation Security QuartzCore UniformTypeIdentifiers

include $(THEOS_MAKE_PATH)/tweak.mk
