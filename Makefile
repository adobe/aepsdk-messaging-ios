export EXTENSION_NAME = AEPMessaging
CURRENT_DIRECTORY := ${CURDIR}
PROJECT_NAME = $(EXTENSION_NAME)
TARGET_NAME_XCFRAMEWORK = $(EXTENSION_NAME).xcframework
LIVE_ACTIVITY_NAME = AEPMessagingLiveActivity
TARGET_NAME_LIVE_ACTIVITY_XCFRAMEWORK = $(LIVE_ACTIVITY_NAME).xcframework
NOTIFICATION_NAME = AEPMessagingNotification
TARGET_NAME_NOTIFICATION_XCFRAMEWORK = $(NOTIFICATION_NAME).xcframework
SCHEME_NAME_XCFRAMEWORK = AEPMessagingAllXCF

# Projects: the framework project builds the release XCFrameworks only; tests and sample apps have their own projects.
FRAMEWORK_PROJECT = $(PROJECT_NAME).xcodeproj
TEST_PROJECT = TestApps/AEPMessagingSPMTests/AEPMessagingSPMTests.xcodeproj
APP_PROJECT = TestApps/AEPMessagingTestApps.xcodeproj
TEST_DERIVED_DATA = build/out

# XCFrameworks that `make setup-deps` downloads into $(DEPS_DIR) (gitignored) for the framework project.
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
IOS_VERSION ?= 27.0
IOS_DESTINATION = 'platform=iOS Simulator,name=$(IOS_DEVICE_NAME),OS=$(IOS_VERSION)'

E2E_PROJECT_PLIST_FILE = $(CURRENT_DIRECTORY)/AEPMessaging/Tests/E2EFunctionalTests/E2EFunctionalTestApp/Info.plist

setup: setup-deps

setup-tools: install-githook

# Downloads the released Core XCFrameworks into $(DEPS_DIR). Re-downloads when AEPCORE_VERSION changes.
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
	open $(FRAMEWORK_PROJECT)

open-tests:
	open $(TEST_PROJECT)

open-app:
	open $(APP_PROJECT)

archive: setup-deps _archive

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

build:
	xcodebuild archive -project $(FRAMEWORK_PROJECT) -scheme $(SCHEME_NAME_XCFRAMEWORK) -archivePath "./build/ios.xcarchive" -sdk iphoneos -destination="iOS" SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES
	xcodebuild archive -project $(FRAMEWORK_PROJECT) -scheme $(SCHEME_NAME_XCFRAMEWORK) -archivePath "./build/ios_simulator.xcarchive" -sdk iphonesimulator -destination="iOS Simulator" SKIP_INSTALL=NO BUILD_LIBRARY_FOR_DISTRIBUTION=YES

zip:
	cd build && zip -r -X $(PROJECT_NAME).xcframework.zip $(PROJECT_NAME).xcframework/
	swift package compute-checksum build/$(PROJECT_NAME).xcframework.zip
	cd build && zip -r -X $(LIVE_ACTIVITY_NAME).xcframework.zip $(LIVE_ACTIVITY_NAME).xcframework/
	swift package compute-checksum build/$(LIVE_ACTIVITY_NAME).xcframework.zip
	cd build && zip -r -X $(NOTIFICATION_NAME).xcframework.zip $(NOTIFICATION_NAME).xcframework/
	swift package compute-checksum build/$(NOTIFICATION_NAME).xcframework.zip

# Tests run from the SPM test project. Result bundles are removed first because xcodebuild will not overwrite them.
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

# AEPMessaging is iOS only. The aepsdk-commons SPM workflow calls the tvOS targets, so they succeed without running anything.
unit-test-tvos functional-test-tvos integration-test-tvos:
	@echo "AEPMessaging does not support tvOS; nothing to run for $@"

# Names used before the SPM migration.
unit-test: unit-test-ios
functional-test: functional-test-ios
integration-test: integration-test-ios

e2e-functional-test:
	@echo "######################################################################"
	@echo "### End-to-end Functional Testing"
	@echo "######################################################################"
	rm -rf build/reports/iosE2EFunctionalResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme "E2EFunctionalTests" -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosE2EFunctionalResults.xcresult -enableCodeCoverage YES

check-test-setup:
	./Script/check-test-setup.sh

install-githook:
	./tools/git-hooks/setup.sh

format: lint-autocorrect

# SwiftLint comes from PATH (brew install swiftlint).
lint-autocorrect:
	swiftlint --fix

lint:
	swiftlint lint $(PROJECT_NAME)/Sources

check-version:
	(sh ./Script/version.sh $(VERSION))

test-SPM-integration:
	(sh ./Script/test-SPM.sh)

# Kept until aepsdk-commons is fixed: its shared workflows still call these CocoaPods targets.
ci-pod-install:
	@echo "CocoaPods was removed; nothing to install"

test-podspec:
	@echo "CocoaPods was removed; no podspec to test"

# usage -
# make set-environment ENV=[environment]
set-environment:
	@echo "Setting E2E functional testing to run in environment '$(ENV)'"
	plutil -replace ADOBE_ENVIRONMENT -string $(ENV) $(E2E_PROJECT_PLIST_FILE)

# used to test update-versions.sh script locally
test-versions:
	(sh ./Script/update-versions.sh -n Messaging -v 5.0.0 -d "AEPCore 5.0.0, AEPServices 5.0.0, AEPEdge 5.0.0, AEPEdgeIdentity 5.0.0")

# Every sample app scheme, built for the simulator.
build-sample-apps:
	xcodebuild build -project "$(APP_PROJECT)" -scheme MessagingDemoApp -destination 'generic/platform=iOS Simulator' -derivedDataPath build/apps
	xcodebuild build -project "$(APP_PROJECT)" -scheme MessagingDemoAppObjC -destination 'generic/platform=iOS Simulator' -derivedDataPath build/apps
	xcodebuild build -project "$(APP_PROJECT)" -scheme MessagingDemoAppSwiftUI -destination 'generic/platform=iOS Simulator' -derivedDataPath build/apps

# Builds only the Messaging modules in Swift 6 language mode; the Core XCFrameworks keep their own mode.
build-swift6: setup-deps
	xcodebuild build -project $(FRAMEWORK_PROJECT) -scheme $(PROJECT_NAME) -destination 'generic/platform=iOS Simulator' AEPMESSAGING_SWIFT_VERSION=6.0
	xcodebuild build -project $(FRAMEWORK_PROJECT) -scheme $(LIVE_ACTIVITY_NAME) -destination 'generic/platform=iOS Simulator' AEPMESSAGING_SWIFT_VERSION=6.0
	xcodebuild build -project $(FRAMEWORK_PROJECT) -scheme $(NOTIFICATION_NAME) -destination 'generic/platform=iOS Simulator' AEPMESSAGING_SWIFT_VERSION=6.0

test-swift6-consumer:
	sh ./Script/test-swift6-consumer.sh

# Builds the package with `swift build`, which reads only Package.swift. `xcodebuild -scheme` would open the
# framework project next to Package.swift, and Xcode 15.4 cannot read newer project formats.
build-min-toolchain:
	swift build --scratch-path build/min-toolchain-ios --sdk "$$(xcrun --sdk iphonesimulator --show-sdk-path)" --triple arm64-apple-ios15.0-simulator
