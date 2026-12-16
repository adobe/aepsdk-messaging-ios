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

The SDK is distributed with Swift Package Manager only. The repository has three Xcode projects:

| Project | Use |
| --- | --- |
| `AEPMessaging.xcodeproj` | Builds the release XCFrameworks only. It links the released Core XCFrameworks that `make setup-deps` downloads into `.deps/`. |
| `TestApps/AEPMessagingSPMTests/AEPMessagingSPMTests.xcodeproj` | Unit, functional, integration and end-to-end tests. Dependencies, including [AEPTestUtils](https://github.com/adobe/aepsdk-testutils-ios), come from Swift Package Manager. |
| `TestApps/AEPMessagingTestApps.xcodeproj` | Sample apps (UIKit, Objective-C and SwiftUI with Live Activities). |

Before opening `AEPMessaging.xcodeproj` in Xcode, download the Core XCFrameworks it links:

~~~
make setup-deps
~~~

The test and sample app projects resolve their packages when Xcode opens them and need no setup.

##### Open the projects

~~~
make open        # framework project (runs setup-deps first)
make open-tests  # test project
make open-app    # sample apps
~~~

##### Command line integration

~~~
make unit-test-ios
make functional-test-ios
make integration-test-ios
make build-sample-apps
make archive              # release XCFrameworks in ./build
make check-test-setup     # Package.swift, test project and framework project consistency
~~~

##### Kept until aepsdk-commons is fixed

The aepsdk-commons shared workflows still run `bundle install` and call CocoaPods targets. Until they move to `gha-ios-5.4.0`, the repository keeps a stub `Gemfile` and the `make ci-pod-install` and `make test-podspec` targets, which do nothing.

## Licensing
This project is licensed under the Apache V2 License. See [LICENSE](./LICENSE) for more information.
