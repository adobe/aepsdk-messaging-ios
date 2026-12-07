#!/bin/bash
# usage: run_case.sh <payload name> [timer seconds]
# Runs the UI test in the background, waits for it to be ready, injects the push and waits for the test.
set -e
NAME=$1; TIMER=${2:-0}
DEVICE=${DEVICE:-booted}
SHOTS=/tmp/ios-shots
mkdir -p $SHOTS; rm -f $SHOTS/ready.txt $SHOTS/${NAME}_*.png
echo "$NAME $TIMER" > $SHOTS/case.txt
cd "$(dirname "$0")"
xcodebuild -project PushPocDemo.xcodeproj -scheme PushPocDemo -destination "platform=iOS Simulator,id=${UDID:?set UDID}" \
  -derivedDataPath build -only-testing:PushPocDemoUITests/PushPocDemoUITests/testPushCapture test > $SHOTS/${NAME}_xcodebuild.log 2>&1 &
PID=$!
for i in $(seq 1 90); do [ -f $SHOTS/ready.txt ] && break; sleep 1; done
sleep 1
xcrun simctl push $DEVICE com.adobe.poc.pushdemo payloads/$NAME.apns
wait $PID && echo "case $NAME ok" || echo "case $NAME FAILED (see $SHOTS/${NAME}_xcodebuild.log)"
