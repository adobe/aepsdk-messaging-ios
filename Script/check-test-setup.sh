#!/bin/bash
# Copyright 2026 Adobe. All rights reserved.
# This file is licensed to you under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License. You may obtain a copy
# of the License at http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software distributed under
# the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
# OF ANY KIND, either express or implied. See the License for the specific language
# governing permissions and limitations under the License.
#
# Guards the test setup:
#   1. The shipped package (Package.swift) never depends on AEPTestUtils and declares no test targets.
#   2. SDK sources never import test-only modules.
#   3. Every test/mock source file is compiled by a target of the SPM test project (and every file reference exists).
#   4. The framework project compiles exactly the Sources SwiftPM compiles, with the same deployment targets.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PBXPROJ="TestApps/AEPMessagingSPMTests/AEPMessagingSPMTests.xcodeproj/project.pbxproj"
FAILED=0
fail() { echo "error: $*"; FAILED=1; }

echo "== 1. Package.swift must not reference test utilities"
DUMP="$(swift package dump-package)"
if echo "$DUMP" | grep -qiE 'testutils|"Mocks"|AEP[A-Za-z]*Mocks'; then
  fail "Package.swift references AEPTestUtils or mock targets"
fi
TEST_TARGETS="$(echo "$DUMP" | python3 -c 'import json,sys; print(" ".join(t["name"] for t in json.load(sys.stdin)["targets"] if t["type"] == "test"))')"
[ -n "$TEST_TARGETS" ] && fail "Package.swift declares test targets: $TEST_TARGETS (tests live in the SPM test project)"
PRODUCTS="$(echo "$DUMP" | python3 -c 'import json,sys; print(" ".join(sorted(p["name"] for p in json.load(sys.stdin)["products"])))')"
if [ "$PRODUCTS" != "AEPMessaging AEPMessagingLiveActivity AEPMessagingNotification" ]; then
  fail "unexpected products: $PRODUCTS"
fi
for leftover in Podfile AEPMessaging.podspec AEPMessagingLiveActivity.podspec AEPMessagingNotification.podspec AEPMessaging.xcworkspace; do
  [ -e "$leftover" ] && fail "$leftover must not exist (the SDK is distributed with Swift Package Manager only)"
done

echo "== 2. SDK sources must not import test-only modules"
if grep -rnE '^\s*(@testable\s+)?import\s+(XCTest|AEPTestUtils|AEP[A-Za-z]*Mocks)\b' AEP*/Sources; then
  fail "SDK sources import a test-only module"
fi

# Python helpers shared by sections 3 and 4: resolve what each target really compiles,
# from explicit build phase entries and from synchronized folders (minus membership exceptions).
PBXLIB='
import json, os, sys, glob
def load(pbxproj, base):
    global objs, parent, BASE
    objs = json.load(sys.stdin)["objects"]; BASE = base
    parent = {c: k for k, v in objs.items() for c in v.get("children", [])}
def full_path(k):
    parts = []
    while k in objs:
        v = objs[k]
        if v.get("path"):
            parts.append(v["path"])
        if v.get("sourceTree") not in (None, "<group>"):
            break
        k = parent.get(k)
    return os.path.normpath(os.path.join(BASE, *reversed(parts)))
def target_files(t, phases=("PBXSourcesBuildPhase", "PBXResourcesBuildPhase")):
    files = set()
    for ph in t.get("buildPhases", []):
        if objs[ph]["isa"] in phases:
            for bf in objs[ph].get("files", []):
                ref = objs[bf].get("fileRef")
                if ref:
                    files.add(full_path(ref))
    for g in t.get("fileSystemSynchronizedGroups", []):
        root = full_path(g)
        excluded = set()
        for e in objs[g].get("exceptions", []):
            ex = objs[e]
            if ex.get("isa") == "PBXFileSystemSynchronizedBuildFileExceptionSet" and objs.get(ex.get("target"), {}).get("name") == t["name"]:
                excluded |= {os.path.normpath(os.path.join(root, m)) for m in ex.get("membershipExceptions", [])}
        for f in glob.glob(root + "/**/*", recursive=True):
            if os.path.isfile(f) and f.endswith((".swift", ".xcprivacy", ".json", ".plist", ".png", ".jpg", ".html", ".js", ".txt")):
                if f not in excluded and not any(f.startswith(x + "/") for x in excluded):
                    files.add(os.path.normpath(f))
    return files
def setting(t, conf, key):
    bs = objs[conf]["buildSettings"]
    if key in bs:
        return bs[key]
    proj = next(v for v in objs.values() if v.get("isa") == "PBXProject")
    for c in objs[proj["buildConfigurationList"]]["buildConfigurations"]:
        if objs[c]["name"] == objs[conf]["name"]:
            return objs[c]["buildSettings"].get(key)
    return None
targets = lambda: [v for v in objs.values() if v.get("isa") == "PBXNativeTarget"]
'

echo "== 3. Test project membership"
plutil -convert json -o - "$PBXPROJ" | python3 -c "$PBXLIB"'
load(None, "TestApps/AEPMessagingSPMTests")
# Membership = files a test/mock target actually compiles (build phases + synchronized folders).
members = set().union(*(target_files(t, ("PBXSourcesBuildPhase",)) for t in targets()))
explicit_refs = {full_path(k) for k, v in objs.items() if v.get("isa") == "PBXFileReference" and v.get("lastKnownFileType") != "wrapper.cfbundle" and "explicitFileType" not in v}
# Files intentionally not compiled (no target compiled them on ios-27 either).
allow = {
    "AEPMessaging/Tests/FunctionalTests/InAppMessagingEventTests.swift",
    "AEPMessaging/Tests/UnitTests/UITests/UnreadStateTests.swift",
}
expected = set(glob.glob("AEPMessaging/Tests/**/*.swift", recursive=True)) - allow
bad = 0
for f in sorted(expected - members):
    print("error: not in test project:", f); bad = 1
for f in sorted(m for m in explicit_refs if not os.path.exists(m)):
    print("error: test project references missing file:", f); bad = 1
print("checked %d test/mock sources, %d compiled by test targets" % (len(expected), len(members)))
sys.exit(bad)
' || FAILED=1

echo "== 4. Framework project (release XCFrameworks) matches Package.swift"
# AEPMessaging.xcodeproj is only used to build the release XCFrameworks. This check keeps its targets
# (explicit file lists or synchronized folders) in sync with the Sources folders SwiftPM compiles.
plutil -convert json -o - AEPMessaging.xcodeproj/project.pbxproj | python3 -c "$PBXLIB"'
load(None, "")
bad = 0
for t in targets():
    name = t["name"]
    compiled = target_files(t)
    expected = set(glob.glob(name + "/Sources/**/*.swift", recursive=True) + glob.glob(name + "/Sources/**/*.xcprivacy", recursive=True))
    for f in sorted(expected - compiled):
        print("error: %s target is missing %s" % (name, f)); bad = 1
    for f in sorted(compiled - expected):
        print("error: %s target builds %s, which SwiftPM does not" % (name, f)); bad = 1
    for c in objs[t["buildConfigurationList"]]["buildConfigurations"]:
        # AEPMessaging is iOS only (Package.swift declares no tvOS platform).
        for key, want in (("IPHONEOS_DEPLOYMENT_TARGET", "15.0"),):
            have = setting(t, c, key)  # target value, else inherited from the project
            if have != want:
                print("error: %s %s %s is %s, Package.swift requires %s" % (name, objs[c]["name"], key, have, want)); bad = 1
    print("%s: %d files in sync" % (name, len(expected)))
sys.exit(bad)
' || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "check-test-setup: FAILED"
  exit 1
fi
echo "check-test-setup: OK"
