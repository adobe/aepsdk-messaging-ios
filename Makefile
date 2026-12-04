export EXTENSION_NAME = AEPMessaging
export APP_NAME = MessagingDemoApp
CURRENT_DIRECTORY := ${CURDIR}
PROJECT_NAME = $(EXTENSION_NAME)
TARGET_NAME_XCFRAMEWORK = $(EXTENSION_NAME).xcframework
LIVE_ACTIVITY_NAME = AEPMessagingLiveActivity
TARGET_NAME_LIVE_ACTIVITY_XCFRAMEWORK = $(LIVE_ACTIVITY_NAME).xcframework
NOTIFICATION_NAME = AEPMessagingNotification
TARGET_NAME_NOTIFICATION_XCFRAMEWORK = $(NOTIFICATION_NAME).xcframework
SCHEME_NAME_XCFRAMEWORK = AEPMessagingAllXCF

# Tests run from the SPM test project. AEPMessaging is the local package (../..);
# AEPCore, AEPEdge, AEPEdgeIdentity, AEPEdgeConsent and AEPTestUtils are resolved by URL.
TEST_PROJECT = TestApps/AEPMessagingSPMTests/AEPMessagingSPMTests.xcodeproj
TEST_DERIVED_DATA ?= build/out

# All sample apps live in one SPM project (AEPMessaging local, other AEP packages by URL).
SAMPLE_APPS_PROJECT = TestApps/AEPMessagingTestApps.xcodeproj
SAMPLE_APP_SCHEMES = MessagingDemoApp MessagingDemoAppObjC MessagingDemoAppSwiftUI

# AEPMessaging.xcodeproj only builds the release XCFrameworks. It links the released core
# XCFrameworks that `make setup-deps` downloads into $(DEPS_DIR) (gitignored) with "Do Not Embed".
AEPCORE_VERSION ?= 5.13.0
DEPS_DIR = .deps
DEPS_XCFRAMEWORKS = AEPCore AEPServices AEPRulesEngine
DEPS_RELEASE_URL = https://github.com/adobe/aepsdk-core-ios/releases/download/$(AEPCORE_VERSION)

SIMULATOR_ARCHIVE_PATH = $(CURRENT_DIRECTORY)/build/ios_simulator.xcarchive/Products/Library/Frameworks/
SIMULATOR_ARCHIVE_DSYM_PATH = $(CURRENT_DIRECTORY)/build/ios_simulator.xcarchive/dSYMs/
IOS_ARCHIVE_PATH = $(CURRENT_DIRECTORY)/build/ios.xcarchive/Products/Library/Frameworks/
IOS_ARCHIVE_DSYM_PATH = $(CURRENT_DIRECTORY)/build/ios.xcarchive/dSYMs/

# Values with defaults
IOS_DEVICE_NAME ?= iPhone 18 Pro
# If OS version is not specified, uses the first device name match in the list of available simulators
IOS_VERSION ?= 27.0
ifeq ($(strip $(IOS_VERSION)),)
    IOS_DESTINATION = "platform=iOS Simulator,name=$(IOS_DEVICE_NAME)"
else
    IOS_DESTINATION = "platform=iOS Simulator,name=$(IOS_DEVICE_NAME),OS=$(IOS_VERSION)"
endif

E2E_PROJECT_PLIST_FILE = $(CURRENT_DIRECTORY)/AEPMessaging/Tests/E2EFunctionalTests/E2EFunctionalTestApp/Info.plist

setup: setup-deps

setup-tools: install-githook

# Downloads the pinned core release XCFrameworks into $(DEPS_DIR). Re-downloads when AEPCORE_VERSION changes.
setup-deps:
	@if [ "$$(cat "$(DEPS_DIR)/.version" 2>/dev/null)" = "$(AEPCORE_VERSION)" ]; then \
		echo "Core XCFrameworks $(AEPCORE_VERSION) already in $(DEPS_DIR)"; \
	else \
		set -e; \
		rm -rf "$(DEPS_DIR)" && mkdir -p "$(DEPS_DIR)"; \
		for f in $(DEPS_XCFRAMEWORKS); do \
			echo "Downloading $$f.xcframework $(AEPCORE_VERSION)"; \
			curl -sSfL -o "$(DEPS_DIR)/$$f.xcframework.zip" "$(DEPS_RELEASE_URL)/$$f.xcframework.zip"; \
			unzip -q -o "$(DEPS_DIR)/$$f.xcframework.zip" -d "$(DEPS_DIR)"; \
			rm "$(DEPS_DIR)/$$f.xcframework.zip"; \
		done; \
		echo "$(AEPCORE_VERSION)" > "$(DEPS_DIR)/.version"; \
	fi

clean:
	rm -rf build

clean-deps:
	rm -rf "$(DEPS_DIR)"

open: setup-deps
	open $(PROJECT_NAME).xcodeproj

open-tests:
	open "$(TEST_PROJECT)"

open-app:
	open "$(SAMPLE_APPS_PROJECT)"

archive: _archive

ci-archive: archive

_archive: clean build
	xcodebuild -create-xcframework \
		-framework "$(SIMULATOR_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(SIMULATOR_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" \
		-framework "$(IOS_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(IOS_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" \
		-output ./build/$(TARGET_NAME_XCFRAMEWORK)
	xcodebuild -create-xcframework \
		-framework "$(SIMULATOR_ARCHIVE_PATH)$(LIVE_ACTIVITY_NAME).framework" -debug-symbols "$(SIMULATOR_ARCHIVE_DSYM_PATH)$(LIVE_ACTIVITY_NAME).framework.dSYM" \
		-framework "$(IOS_ARCHIVE_PATH)$(LIVE_ACTIVITY_NAME).framework" -debug-symbols "$(IOS_ARCHIVE_DSYM_PATH)$(LIVE_ACTIVITY_NAME).framework.dSYM" \
		-output ./build/$(TARGET_NAME_LIVE_ACTIVITY_XCFRAMEWORK)
	xcodebuild -create-xcframework \
		-framework "$(SIMULATOR_ARCHIVE_PATH)$(NOTIFICATION_NAME).framework" -debug-symbols "$(SIMULATOR_ARCHIVE_DSYM_PATH)$(NOTIFICATION_NAME).framework.dSYM" \
		-framework "$(IOS_ARCHIVE_PATH)$(NOTIFICATION_NAME).framework" -debug-symbols "$(IOS_ARCHIVE_DSYM_PATH)$(NOTIFICATION_NAME).framework.dSYM" \
		-output ./build/$(TARGET_NAME_NOTIFICATION_XCFRAMEWORK)

build: setup-deps
	xcodebuild archive -project $(PROJECT_NAME).xcodeproj -scheme $(SCHEME_NAME_XCFRAMEWORK) -archivePath "./build/ios.xcarchive" -sdk iphoneos -destination="iOS" SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES
	xcodebuild archive -project $(PROJECT_NAME).xcodeproj -scheme $(SCHEME_NAME_XCFRAMEWORK) -archivePath "./build/ios_simulator.xcarchive" -sdk iphonesimulator -destination="iOS Simulator" SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES

zip:
	cd build && zip -r -X $(PROJECT_NAME).xcframework.zip $(PROJECT_NAME).xcframework/
	swift package compute-checksum build/$(PROJECT_NAME).xcframework.zip
	cd build && zip -r -X $(LIVE_ACTIVITY_NAME).xcframework.zip $(LIVE_ACTIVITY_NAME).xcframework/
	swift package compute-checksum build/$(LIVE_ACTIVITY_NAME).xcframework.zip
	cd build && zip -r -X $(NOTIFICATION_NAME).xcframework.zip $(NOTIFICATION_NAME).xcframework/
	swift package compute-checksum build/$(NOTIFICATION_NAME).xcframework.zip

# Builds every sample app of the sample app project (extensions are built and embedded by their host apps).
build-app: build-sample-apps

build-sample-apps:
	@echo "######################################################################"
	@echo "### Building sample apps (SPM)"
	@echo "######################################################################"
	for scheme in $(SAMPLE_APP_SCHEMES); do \
		xcodebuild build -project "$(SAMPLE_APPS_PROJECT)" -scheme $$scheme -destination "generic/platform=iOS Simulator" -derivedDataPath "$(TEST_DERIVED_DATA)" CODE_SIGNING_ALLOWED=NO || exit 1; \
	done

test: unit-test-ios functional-test-ios integration-test-ios

unit-test-ios:
	@echo "######################################################################"
	@echo "### Unit Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosUnitResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme "UnitTests" -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosUnitResults.xcresult -enableCodeCoverage YES

functional-test-ios:
	@echo "######################################################################"
	@echo "### Functional Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosFunctionalResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme "FunctionalTests" -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosFunctionalResults.xcresult -enableCodeCoverage YES

integration-test-ios:
	@echo "######################################################################"
	@echo "### Integration Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosIntegrationResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme "IntegrationTests" -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosIntegrationResults.xcresult -enableCodeCoverage YES

# AEPMessaging is iOS only (Package.swift); the tvOS targets exist for the shared aepsdk-commons workflow.
unit-test-tvos functional-test-tvos integration-test-tvos:
	@echo "AEPMessaging does not support tvOS; skipping $@."

# Previous target names, kept as aliases.
unit-test: unit-test-ios
functional-test: functional-test-ios
integration-test: integration-test-ios

e2e-functional-test:
	@echo "######################################################################"
	@echo "### End-to-end Functional Testing"
	@echo "######################################################################"
	rm -rf build/reports/iosE2EFunctionalResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme "E2EFunctionalTests" -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosE2EFunctionalResults.xcresult -enableCodeCoverage YES

# Verifies Package.swift ships no test code, every test file is in the SPM test project
# and the framework project builds exactly the files SwiftPM compiles.
check-test-setup:
	(sh ./Script/check-test-setup.sh)

install-githook:
	./tools/git-hooks/setup.sh

format: lint-autocorrect

lint-autocorrect:
	swiftlint --fix

lint:
	swiftlint lint $(PROJECT_NAME)/Sources

check-version:
	(sh ./Script/version.sh $(VERSION))

test-SPM-integration:
	(sh ./Script/test-SPM.sh)

# CocoaPods is no longer supported. These no-op targets are kept until aepsdk-commons is fixed:
# the shared workflows (ios-setup-dependencies-action, ios-release.yml) still call them.
ci-pod-install:
	@echo "CocoaPods is no longer supported; skipping pod install."

test-podspec:
	@echo "CocoaPods is no longer supported; skipping podspec verification."

# usage -
# make set-environment ENV=[environment]
set-environment:
	@echo "Setting E2E functional testing to run in environment '$(ENV)'"
	plutil -replace ADOBE_ENVIRONMENT -string $(ENV) "$(E2E_PROJECT_PLIST_FILE)"

# used to test update-versions.sh script locally
test-versions:
	(sh ./Script/update-versions.sh -n Messaging -v 5.0.0 -d "AEPCore 5.0.0, AEPServices 5.0.0, AEPEdge 5.0.0, AEPEdgeIdentity 5.0.0")

# Builds the Messaging targets in Swift 6 language mode. AEPMESSAGING_SWIFT_VERSION is only read by
# those targets, so the prebuilt core XCFrameworks keep their own language mode.
build-swift6: setup-deps
	xcodebuild build -project $(PROJECT_NAME).xcodeproj -scheme $(SCHEME_NAME_XCFRAMEWORK) -destination 'generic/platform=iOS Simulator' -derivedDataPath "$(TEST_DERIVED_DATA)-swift6" AEPMESSAGING_SWIFT_VERSION=6.0

# Compiles a Swift 6 consumer that calls the public completion handler APIs from @MainActor code.
test-swift6-consumer:
	sh ./Script/test-swift6-consumer.sh

# Verifies the package still builds with the minimum supported toolchain (run on Xcode 15.4 in CI).
# Uses `swift build` because `xcodebuild -scheme` opens AEPMessaging.xcodeproj when it sits next to
# Package.swift, which can use a project format older Xcode versions cannot read.
build-min-toolchain:
	swift build --scratch-path build/min-toolchain-ios --sdk "$$(xcrun --sdk iphonesimulator --show-sdk-path)" --triple arm64-apple-ios15.0-simulator
