#!/bin/bash
#
# Copyright 2021 Adobe. All rights reserved.
# This file is licensed to you under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License. You may obtain a copy
# of the License at http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software distributed under
# the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
# OF ANY KIND, either express or implied. See the License for the specific language
# governing permissions and limitations under the License.

set -e # Any subsequent(*) commands which fail will cause the shell script to exit immediately

PROJECT_NAME=TestProject

# Clean up.
rm -rf $PROJECT_NAME

mkdir -p $PROJECT_NAME && cd $PROJECT_NAME

# Create the package.
swift package init

# Create the Package.swift. Every AEP dependency uses its iOS 27 branch so no released iOS 12 version is resolved.
echo "// swift-tools-version:5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.
import PackageDescription
let package = Package(
    name: \"TestProject\",
    defaultLocalization: \"en-US\",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: \"TestProject\",
            targets: [\"TestProject\"]
        )
    ],
    dependencies: [
        .package(url: \"https://github.com/adobe/aepsdk-core-ios.git\", branch: \"ios27-spm\"),
        .package(url: \"https://github.com/adobe/aepsdk-rulesengine-ios.git\", branch: \"swift6-readiness\"),
        .package(url: \"https://github.com/adobe/aepsdk-edge-ios.git\", branch: \"ios27-spm\"),
        .package(url: \"https://github.com/adobe/aepsdk-edgeidentity-ios.git\", branch: \"ios27-spm\"),
        .package(name: \"AEPMessaging\", path: \"../\")
    ],
    targets: [
        .target(
            name: \"TestProject\",
            dependencies: [
                .product(name: \"AEPCore\", package: \"aepsdk-core-ios\"),
                .product(name: \"AEPIdentity\", package: \"aepsdk-core-ios\"),
                .product(name: \"AEPLifecycle\", package: \"aepsdk-core-ios\"),
                .product(name: \"AEPServices\", package: \"aepsdk-core-ios\"),
                .product(name: \"AEPSignal\", package: \"aepsdk-core-ios\"),
                .product(name: \"AEPEdge\", package: \"aepsdk-edge-ios\"),
                .product(name: \"AEPEdgeIdentity\", package: \"aepsdk-edgeidentity-ios\"),
                .product(name: \"AEPMessaging\", package: \"AEPMessaging\"),
                .product(name: \"AEPMessagingLiveActivity\", package: \"AEPMessaging\"),
                .product(name: \"AEPMessagingNotification\", package: \"AEPMessaging\")
            ])
    ]
)
" >Package.swift

swift package update
swift package resolve

# This is necessary to avoid internal PIF error
swift package dump-pif > /dev/null
(xcodebuild clean -scheme TestProject -destination 'generic/platform=iOS' > /dev/null) || :

# Archive for generic iOS device
echo '############# Archive for generic iOS device ###############'
xcodebuild archive -scheme TestProject -destination 'generic/platform=iOS'

# Build for generic iOS device
echo '############# Build for generic iOS device ###############'
xcodebuild build -scheme TestProject -destination 'generic/platform=iOS'

# Build for x86_64 simulator
echo '############# Build for x86_64 simulator ###############'
xcodebuild build -scheme TestProject -destination 'generic/platform=iOS Simulator' ARCHS=x86_64

# Clean up.
cd ../
rm -rf $PROJECT_NAME
