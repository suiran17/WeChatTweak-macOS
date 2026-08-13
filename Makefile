.PHONY: build clean test

SWIFT_SOURCES := $(wildcard Sources/WeChatTweak/*.swift)
MENU_SOURCES := $(wildcard Sources/WeChatTweakMenu/*.m)
MACOS_SDK ?= $(shell xcrun --sdk macosx --show-sdk-path)
SWIFTC ?= $(shell xcrun --sdk macosx --find swiftc)
CLANG ?= $(shell xcrun --sdk macosx --find clang)
MODULE_CACHE := .build/module-cache
BUILD_DIR := .build/mojave
DIST := dist
X86_TARGET := x86_64-apple-macosx10.14
TEST_APP ?= /Applications/WeChat.app

build::
	mkdir -p $(BUILD_DIR) $(MODULE_CACHE) $(DIST)
	$(SWIFTC) -O -sdk $(MACOS_SDK) -target $(X86_TARGET) $(SWIFT_SOURCES) \
		-o $(DIST)/wechattweak
	$(CLANG) -fobjc-arc -fmodules -fmodules-cache-path=$(MODULE_CACHE) \
		-isysroot $(MACOS_SDK) -mmacosx-version-min=10.14 -framework AppKit \
		-framework Foundation -dynamiclib -arch x86_64 $(MENU_SOURCES) \
		-I Sources/WeChatTweakMenu/include -I Sources/WeChatTweakMenu \
		-install_name @rpath/libWeChatTweakMenu.dylib \
		-o $(DIST)/libWeChatTweakMenu.dylib
	codesign --force --sign - $(DIST)/wechattweak
	codesign --force --sign - $(DIST)/libWeChatTweakMenu.dylib

test:: build
	mkdir -p $(BUILD_DIR) $(MODULE_CACHE)
	$(CLANG) -fobjc-arc -fmodules -fmodules-cache-path=$(MODULE_CACHE) -mmacosx-version-min=10.14 \
		-isysroot $(MACOS_SDK) -framework AppKit -framework Foundation \
		Tests/LegacyRecallMarkerHarness.m Sources/WeChatTweakMenu/LegacyRecallMarker.m \
		-I Sources/WeChatTweakMenu -o $(BUILD_DIR)/LegacyRecallMarkerHarness
	$(BUILD_DIR)/LegacyRecallMarkerHarness
	$(CLANG) -fobjc-arc -fmodules -fmodules-cache-path=$(MODULE_CACHE) -mmacosx-version-min=10.14 \
		-isysroot $(MACOS_SDK) -framework AppKit -framework Foundation \
		Tests/MultipleInstancesHarness.m Sources/WeChatTweakMenu/MultipleInstances.m \
		-I Sources/WeChatTweakMenu -o $(BUILD_DIR)/MultipleInstancesHarness
	$(BUILD_DIR)/MultipleInstancesHarness
	$(CLANG) -fobjc-arc -fmodules -fmodules-cache-path=$(MODULE_CACHE) \
		-Wall -Wextra -Werror -Wunguarded-availability-new \
		-isysroot $(MACOS_SDK) -mmacosx-version-min=10.14 -framework AppKit \
		-framework Foundation -dynamiclib -arch x86_64 $(MENU_SOURCES) \
		-I Sources/WeChatTweakMenu/include -I Sources/WeChatTweakMenu \
		-install_name @rpath/libWeChatTweakMenu.dylib \
		-o $(BUILD_DIR)/libWeChatTweakMenu-mojave-audit.dylib
	$(DIST)/wechattweak patch --dry-run --app "$(TEST_APP)" \
		--config ./config.json --menu-dylib $(DIST)/libWeChatTweakMenu.dylib

clean::
	rm -rf .build
	rm -rf $(DIST)
