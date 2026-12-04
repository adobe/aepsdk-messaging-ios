# Adobe Experience Platform - Messaging extension for iOS

[![SPM](https://img.shields.io/github/v/release/adobe/aepsdk-messaging-ios?label=SPM&logo=apple&logoColor=white&color=orange&sort=semver)](https://github.com/adobe/aepsdk-messaging-ios/releases)
[![CircleCI](https://img.shields.io/circleci/project/github/adobe/aepsdk-messaging-ios/main.svg?logo=circleci&label=Build)](https://circleci.com/gh/adobe/workflows/aepsdk-messaging-ios)
<!-- [![Code Coverage](https://img.shields.io/codecov/c/github/adobe/aepsdk-messaging-ios/main.svg?logo=codecov&label=Coverage)](https://codecov.io/gh/adobe/aepsdk-messaging-ios/branch/main) -->

## About this project

Adobe Experience Platform (AEP) Messaging Extension is an extension for the [Adobe Experience Platform Swift SDK](https://github.com/adobe/aepsdk-core-ios).

The AEPMessaging extension enables the following workflows:

- Sending push notification tokens and push notification click-through feedback to AEP
- Displaying in-app messages which were created and configured for this app in Adobe Journey Optimizer (AJO)

For further information about Adobe SDKs, visit the [developer documentation](https://developer.adobe.com/client-sdks/documentation/).

## Requirements
- Xcode 15.3 (or newer)
- Swift 5.10 (or newer)

## Installation

For installation instructions, visit the [Getting started](./Documentation/sources/getting-started.md) guide.

## Documentation

Additional documentation for SDK usage and configuration can be found in the [Documentation](./Documentation/README.md) directory.

## Tutorial

A comprehensive tutorial for getting started with In-app messaging can be found [here](https://opensource.adobe.com/aepsdk-messaging-ios/#/tutorials/README).

## Related Projects

| Project                                                      | Description                                                  |
| ------------------------------------------------------------ | ------------------------------------------------------------ |
| [AEPCore Extensions](https://github.com/adobe/aepsdk-core-ios) | The AEPCore and AEPServices represent the foundation of the Adobe Experience Platform SDK. |
| [AEPEdge Extension](https://github.com/adobe/aepsdk-edge-ios) | The AEPEdge extension allows you to send data to the Adobe Experience Platform (AEP) from a mobile application. |
| [AEPEdgeIdentity Extension](https://github.com/adobe/aepsdk-edgeidentity-ios) | The AEPEdgeIdentity enables handling of user identity data from a mobile app when using the AEPEdge extension. |
| [AEP SDK Sample App for iOS](https://github.com/adobe/aepsdk-sample-app-ios) | Contains iOS sample apps for the AEP SDK. Apps are provided for both Objective-C and Swift implementations. |

## Contributing
Looking to contribute to this project? Please review our [Contributing guidelines](./.github/CONTRIBUTING.md) prior to opening a pull request.

We look forward to working with you!

#### Development

The SDK is distributed with Swift Package Manager only; CocoaPods is no longer supported. The repository holds three Xcode projects:

| Project | Purpose |
| --- | --- |
| `TestApps/AEPMessagingSPMTests/AEPMessagingSPMTests.xcodeproj` | Unit, functional, integration and E2E test bundles. AEPMessaging is the local package; AEPCore, AEPEdge, AEPEdgeIdentity, AEPEdgeConsent and [AEPTestUtils](https://github.com/adobe/aepsdk-testutils-ios) are resolved by URL. |
| `TestApps/AEPMessagingTestApps.xcodeproj` | All sample apps (MessagingDemoApp, MessagingDemoAppObjC, MessagingDemoAppSwiftUI and their extensions). |
| `AEPMessaging.xcodeproj` | Framework targets only, used to build the release XCFrameworks against the released core XCFrameworks downloaded by `make setup-deps`. |

To try changes together with a local checkout of another AEP SDK, drag that folder into the open project in Xcode (local package override) and do not commit it.

##### Open the projects

~~~
make open-tests   # test project
make open-app     # sample apps
make open         # framework project (downloads the core XCFrameworks first)
~~~

##### Command line integration

~~~
make test                  # unit, functional and integration tests (iOS)
make check-test-setup      # Package.swift purity, test membership and framework project drift
make archive               # release XCFrameworks
make test-SPM-integration  # SPM consumer build
make build-sample-apps
make build-swift6 test-swift6-consumer
~~~

##### Kept until aepsdk-commons is fixed
- `Gemfile` (stub): the shared `ios-setup-dependencies-action` runs `bundle install`.
- `make ci-pod-install` and `make test-podspec` (no-op): still called by the shared aepsdk-commons workflows.

## Licensing
This project is licensed under the Apache V2 License. See [LICENSE](./LICENSE) for more information.
