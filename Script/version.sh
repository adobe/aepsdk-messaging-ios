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

set -e

NC='\033[0m'
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'

# CocoaPods was removed, so the versions live in the source constants and the framework project.
echo "Target version - ${BLUE}$1${NC}"
echo "------------------AEPMessaging-------------------"
SOURCE_CODE_VERSION=$(grep -E '^\s*static let EXTENSION_VERSION' ./AEPMessaging/Sources/MessagingConstants.swift | sed -E 's/.*"(.*)".*/\1/')
echo "Source code version - ${BLUE}${SOURCE_CODE_VERSION}${NC}"
if [[ "$1" != "$SOURCE_CODE_VERSION" ]]; then
    echo "${RED}[Error]${NC} Version do not match!"
    exit 1
fi

echo "----AEPMessaging, AEPMessagingLiveActivity, AEPMessagingNotification (framework project)----"
PROJECT_VERSIONS=$(grep -oE 'MARKETING_VERSION = [^;]+' ./AEPMessaging.xcodeproj/project.pbxproj | sed -E 's/MARKETING_VERSION = //' | sort -u)
echo "Framework project versions - ${BLUE}${PROJECT_VERSIONS}${NC}"
if [[ "$PROJECT_VERSIONS" != "$1" ]]; then
    echo "${RED}[Error]${NC} Version do not match!"
    exit 1
fi
echo "${GREEN}Pass!${NC}"
