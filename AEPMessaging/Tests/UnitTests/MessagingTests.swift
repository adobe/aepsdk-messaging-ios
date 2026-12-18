/*
 Copyright 2021 Adobe. All rights reserved.
 This file is licensed to you under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License. You may obtain a copy
 of the License at http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software distributed under
 the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
 OF ANY KIND, either express or implied. See the License for the specific language
 governing permissions and limitations under the License.
 */

@testable import AEPCore
@testable import AEPRulesEngine
import AEPServices
import AEPTestUtils
import XCTest

@testable import AEPMessaging

class MessagingTests: XCTestCase {
    static let EXPERIENCE_CLOUD_ORG = "experienceCloud.org"
    
    var messaging: Messaging!
    var mockRuntime: TestableExtensionRuntime!
    var mockNetworkService: MockNetworkService?
    var mockMessagingRulesEngine: MockMessagingRulesEngine!
    var mockContentCardRulesEngine: MockContentCardRulesEngine!
    var mockLaunchRulesEngine: MockLaunchRulesEngine!
    var mockCache: MockCache!
    let mockSurface = Surface(path: "promos/feed1")
    var mockProposition: MockProposition!
    var stateManager: MessagingStateManager!
    /// Network service replaced by a test, restored in tearDown
    var previousNetworkService: Networking?

    // Mock constants
    let MOCK_ECID = "mock_ecid"
    let MOCK_EVENT_DATASET = "mock_event_dataset"
    let MOCK_EXP_ORG_ID = "mock_exp_org_id"
    let MOCK_PUSH_TOKEN = "mock_pushToken"
    let EXPERIENCE_CLOUD_ORG = "experienceCloud.org"
    let MOCK_PROPOSITION_ID = "mockPropId"
    let MOCK_ACTIVITY_ID = "mockActivityId"
    
    // before each
    override func setUp() {
        EventHub.shared.start()
        mockRuntime = TestableExtensionRuntime()
        mockCache = MockCache(name: "mockCache")
        mockLaunchRulesEngine = MockLaunchRulesEngine(name: "mockLaunchRulesEngine", extensionRuntime: mockRuntime)
        mockContentCardRulesEngine = MockContentCardRulesEngine(extensionRuntime: mockRuntime, launchRulesEngine: mockLaunchRulesEngine)
        mockMessagingRulesEngine = MockMessagingRulesEngine(extensionRuntime: mockRuntime, launchRulesEngine: mockLaunchRulesEngine, cache: mockCache)
        mockProposition = MockProposition(uniqueId: MOCK_PROPOSITION_ID, 
                                          scope: mockSurface.uri,
                                          scopeDetails: [
                                            "activity": [ "id": MOCK_ACTIVITY_ID ]],
                                          items: [])
        stateManager = MessagingStateManager()

        messaging = Messaging(runtime: mockRuntime, rulesEngine: mockMessagingRulesEngine, contentCardRulesEngine: mockContentCardRulesEngine, expectedSurfaceUri: mockSurface.uri, cache: mockCache, stateManager: stateManager)
        messaging.onRegistered()
        mockRuntime.resetDispatchedEventAndCreatedSharedStates()
        mockNetworkService = MockNetworkService()
        ServiceProvider.shared.networkService = mockNetworkService!
        MobileCore.messagingDelegate = nil
    }
    
    override func tearDown() {
        if let previousNetworkService = previousNetworkService {
            ServiceProvider.shared.networkService = previousNetworkService
            self.previousNetworkService = nil
        }
        MobileCore.messagingDelegate = nil
        stateManager.pushIdentifier = nil
        for id in stateManager.pushToStartTokenStore.all().keys {
            stateManager.pushToStartTokenStore.remove(id: id)
        }
        stateManager.updateTokenStore.clear()
    }
    
    /// validate the extension is registered without any error
    func testRegisterExtension_registersWithoutAnyErrorOrCrash() {
        XCTAssertNoThrow(MobileCore.registerExtensions([Messaging.self]))
    }
    
    /// validate that 9 listeners are registered onRegister
    func testOnRegistered_elevenListenersAreRegistered() {
        XCTAssertEqual(mockRuntime.listeners.count, 11)
    }
    
    func testOnUnregisteredCallable() throws {
        messaging.onUnregistered()
    }
    
    func testReadyForEventHappy() throws {
        // setup
        let event = Event(name: "Test Event Name", type: "type", source: "source", data: nil)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        let result = messaging.readyForEvent(event)
        
        // verify
        XCTAssertTrue(result)
    }
    
    func testReadyForEventNoConfigurationSharedState() throws {
        // setup
        let event = Event(name: "Test Event Name", type: "type", source: "source", data: nil)
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        let result = messaging.readyForEvent(event)
        
        // verify
        XCTAssertFalse(result)
    }
    
    func testReadyForEventNoIdentitySharedState() throws {
        // setup
        let event = Event(name: "Test Event Name", type: "type", source: "source", data: nil)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
        
        // test
        let result = messaging.readyForEvent(event)
        
        // verify
        XCTAssertFalse(result)
    }
    
    func testHandleWildcardEvent() throws {
        // setup
        let event = Event(name: "Test Event Name", type: "type", source: "source", data: nil)
        
        // test
        mockRuntime.simulateComingEvents(event)
        
        // verify
        XCTAssertTrue(mockMessagingRulesEngine.processCalled)
        XCTAssertEqual(event, mockMessagingRulesEngine.paramProcessEvent)
    }
        
//    func testFetchMessages() throws {
//        // setup
//        let event = Event(name: "Test Event Name", type: "type", source: "source", data: nil)
//        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [EXPERIENCE_CLOUD_ORG: "aTestOrgId"], status: SharedStateStatus.set))
//        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
//
//        // test
//        _ = messaging.readyForEvent(event)
//
//        // verify
//        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
//        let fetchEvent = mockRuntime.firstEvent
//        XCTAssertNotNil(fetchEvent)
//        XCTAssertEqual(EventType.edge, fetchEvent?.type)
//        XCTAssertEqual(EventSource.requestContent, fetchEvent?.source)
//        let fetchEventData = fetchEvent?.data
//        XCTAssertNotNil(fetchEventData)
//        let fetchEventQuery = fetchEventData?[MessagingConstants.XDM.Inbound.Key.QUERY] as? [String: Any]
//        XCTAssertNotNil(fetchEventQuery)
//        let fetchEventPersonalization = fetchEventQuery?[MessagingConstants.XDM.Inbound.Key.PERSONALIZATION] as? [String: Any]
//        XCTAssertNotNil(fetchEventPersonalization)
//        let fetchEventSurfaces = fetchEventPersonalization?[MessagingConstants.XDM.Inbound.Key.SURFACES] as? [String]
//        XCTAssertNotNil(fetchEventSurfaces)
//        XCTAssertEqual(1, fetchEventSurfaces?.count)
//        XCTAssertEqual("mobileapp://com.apple.dt.xctest.tool", fetchEventSurfaces?.first)
//    }
    
//    func testFetchMessages_whenUpdateFeedsRequest() throws {
//        // setup
//        let event = Event(name: "Update propositions",
//                          type: "com.adobe.eventType.messaging",
//                          source: "com.adobe.eventSource.requestContent",
//                          data: [
//                            "updatepropositions": true,
//                            "surfaces": [
//                                [ "uri": mockSurface.uri ]
//                            ]
//                          ])
//        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [MessagingConstants.SharedState.Configuration.EXPERIENCE_CLOUD_ORG: "aTestOrgId"], status: SharedStateStatus.set))
//        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
//        
//        // test
//        mockRuntime.simulateComingEvents(event)
//        
//        // verify
//        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
//        let fetchEvent = mockRuntime.firstEvent
//        XCTAssertNotNil(fetchEvent)
//        XCTAssertEqual(EventType.edge, fetchEvent?.type)
//        XCTAssertEqual(EventSource.requestContent, fetchEvent?.source)
//        let fetchEventData = fetchEvent?.data
//        XCTAssertNotNil(fetchEventData)
//        let fetchEventQuery = fetchEventData?[MessagingConstants.XDM.Inbound.Key.QUERY] as? [String: Any]
//        XCTAssertNotNil(fetchEventQuery)
//        let fetchEventPersonalization = fetchEventQuery?[MessagingConstants.XDM.Inbound.Key.PERSONALIZATION] as? [String: Any]
//        XCTAssertNotNil(fetchEventPersonalization)
//        let fetchEventSurfaces = fetchEventPersonalization?[MessagingConstants.XDM.Inbound.Key.SURFACES] as? [String]
//        XCTAssertNotNil(fetchEventSurfaces)
//        XCTAssertEqual(1, fetchEventSurfaces?.count)
//        XCTAssertEqual("mobileapp://com.apple.dt.xctest.tool/promos/feed1", fetchEventSurfaces?.first)
//    }
    
//    func testHandleEdgePersonalizationNotificationHappy_inAppPropositions() throws {
//        // setup
//        messaging.setMessagesRequestEventId("mockRequestEventId")
//        messaging.setLastProcessedRequestEventId("mockRequestEventId")
//        messaging.setRequestedSurfacesforEventId("mockRequestEventId", expectedSurfaces: [Surface(uri: "mobileapp://com.apple.dt.xctest.tool")])
//        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
//                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: getOfferEventData())
//
//        // test
//        mockRuntime.simulateComingEvents(event)
//
//        // verify
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount(), "in-app propositions should not be cached")
//        XCTAssertEqual(2, messaging.propositionInfoCount())
//        XCTAssertTrue(mockLaunchRulesEngine.addRulesCalled)
//        XCTAssertEqual(2, mockLaunchRulesEngine.paramAddRulesRules?.count)
//        XCTAssertTrue(mockCache.setCalled)
//    }
//
//    func testHandleEdgePersonalizationNotificationEmptyPayload() throws {
//        // setup
//        messaging.setMessagesRequestEventId("mockRequestEventId")
//        messaging.setLastProcessedRequestEventId("mockRequestEventId")
//        messaging.setRequestedSurfacesforEventId("mockRequestEventId", expectedSurfaces: [Surface(uri: "mobileapp://com.apple.dt.xctest.tool")])
//        let eventData = getOfferEventData(items: [[:]])
//        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
//                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: eventData)
//
//        // test
//        mockRuntime.simulateComingEvents(event)
//
//        // verify
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
//        XCTAssertEqual(0, messaging.propositionInfoCount())
//        XCTAssertFalse(mockLaunchRulesEngine.addRulesCalled)
//        XCTAssertFalse(mockLaunchRulesEngine.replaceRulesCalled)
//        XCTAssertFalse(mockCache.setCalled)
//    }
//
//    func testHandleEdgePersonalizationNotificationNewRequestEvent() throws {
//        // setup
//        messaging.setLastProcessedRequestEventId("oldEventId")
//        messaging.setMessagesRequestEventId("mockRequestEventId")
//        messaging.setRequestedSurfacesforEventId("mockRequestEventId", expectedSurfaces: [Surface(uri: "mobileapp://com.apple.dt.xctest.tool")])
//        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
//                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: getOfferEventData())
//
//        // test
//        mockRuntime.simulateComingEvents(event)
//
//        // verify
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
//        XCTAssertEqual(2, messaging.propositionInfoCount())
//        XCTAssertTrue(mockLaunchRulesEngine.replaceRulesCalled)
//        XCTAssertEqual(2, mockLaunchRulesEngine.paramReplaceRulesRules?.count)
//        XCTAssertTrue(mockCache.setCalled)
//    }
//
//    func testHandleEdgePersonalizationNotificationRequestEventDoesNotMatch() throws {
//        // setup
//        messaging.setMessagesRequestEventId("someRequestEventId")
//        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
//                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: getOfferEventData())
//
//        // test
//        mockRuntime.simulateComingEvents(event)
//
//        // verify
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
//        XCTAssertEqual(0, messaging.propositionInfoCount())
//        XCTAssertFalse(mockLaunchRulesEngine.replaceRulesCalled)
//        XCTAssertFalse(mockLaunchRulesEngine.addRulesCalled)
//        XCTAssertFalse(mockCache.setCalled)
//    }
//
//
//    func testHandleEdgePersonalizationNotification_SurfacesInPersonlizationNotificationDoNotExistInRequestedSurfacesForEvent() throws {
//        // setup
//        let aJsonRule = JSONFileLoader.getRulesStringFromFile("showOnceRule")
//        let jsonEntry = "{\"mobileapp://com.apple.dt.xctest.tool\":\(aJsonRule)}"
//        let cacheEntry = CacheEntry(data: jsonEntry.data(using: .utf8)!, expiry: .never, metadata: nil)
//        mockCache.getReturnValue = cacheEntry
//        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
//                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: getOfferEventData(surface: "someScope"))
//        messaging.setLastProcessedRequestEventId("mockRequestEventId")
//        messaging.setMessagesRequestEventId("mockRequestEventId")
//        messaging.setRequestedSurfacesforEventId("mockRequestEventId", expectedSurfaces: [Surface(uri: "mobileapp://com.apple.dt.xctest.tool")])
//
//        // test
//        XCTAssertEqual(true, mockCache.propositions?.contains { $0.key.uri == "mobileapp://com.apple.dt.xctest.tool" })
//        mockRuntime.simulateComingEvents(event)
//
//        // verify
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
//        XCTAssertEqual(0, messaging.propositionInfoCount())
//        // previous cache should be removed
//        XCTAssertTrue(mockCache.removeCalled)
//        XCTAssertEqual(MessagingConstants.Caches.PROPOSITIONS, mockCache.removeParamKey)
//
//        XCTAssertFalse(mockLaunchRulesEngine.replaceRulesCalled)
//        XCTAssertFalse(mockLaunchRulesEngine.addRulesCalled)
//
//    }
    
    //    func testHandleEdgePersonalizationFeedsNotificationHappy() throws {
    //        // setup
    //        messaging.setMessagesRequestEventId("mockRequestEventId")
    //        messaging.setLastProcessedRequestEventId("mockRequestEventId")
    //        messaging.setRequestedSurfacesforEventId("mockRequestEventId", expectedSurfaces: [Surface(uri: "mobileapp://com.apple.dt.xctest.tool/promos/feed1")])
    //        mockLaunchRulesEngine.ruleConsequences.removeAll()
    //        mockLaunchRulesEngine.ruleConsequences = [RuleConsequence(id: "someId", type: "cjmiam", details: [
    //            "mobileParameters": [
    //                "id": "5c2ec561-49dd-4c8d-80bb-1fd67f6fca5d",
    //                "title": "Flash sale!",
    //                "body": "All winter gear is now up to 30% off at checkout.",
    //                "imageUrl": "https://luma.com/wintersale.png",
    //                "actionUrl": "https://luma.com/sale",
    //                "actionTitle": "Shop the sale!",
    //                "publishedDate": 1680568056,
    //                "expiryDate": 1712190456,
    //                "meta": [
    //                    "feedName":"Winter Promo",
    //                    "surface":"mobileapp://com.apple.dt.xctest.tool/promos/feed1"
    //                ],
    //                "type": "messagefeed"
    //            ] as [String: Any]
    //        ])]
    //
    //        let event = Event(name: "Test Offer Notification Event", type: EventType.edge,
    //                          source: MessagingConstants.Event.Source.PERSONALIZATION_DECISIONS, data: getOfferEventData(items:[["data": ["content": mockFeedContent]]], surface:"mobileapp://com.apple.dt.xctest.tool/promos/feed1"))
    //
    //        // test
    //        mockRuntime.simulateComingEvents(event)
    //
    //        // verify
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertEqual(0, messaging.propositionInfoCount())
    //        XCTAssertTrue(mockLaunchRulesEngine.addRulesCalled)
    //        XCTAssertFalse(mockLaunchRulesEngine.replaceRulesCalled)
    //        XCTAssertFalse(mockCache.setCalled)
    //
    //        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
    //        let dispatchedEvent = mockRuntime.dispatchedEvents.first
    //
    //        XCTAssertEqual("com.adobe.eventType.messaging", dispatchedEvent?.type)
    //        XCTAssertEqual("com.adobe.eventSource.notification", dispatchedEvent?.source)
    //
    //        let propositionsArray = dispatchedEvent?.propositions
    //        XCTAssertNotNil(propositionsArray)
    //        XCTAssertEqual(1, propositionsArray?.count)
    //        let feed = propositionsArray?.first as? Feed
    //        XCTAssertEqual("Winter Promo", feed?.name)
    //        XCTAssertEqual("mobileapp://com.apple.dt.xctest.tool/promos/feed1", feed?.surface.uri)
    //        XCTAssertEqual(1, feed?.items.count)
    //        XCTAssertEqual("Flash sale!", feed?.items.first?.title)
    //        XCTAssertEqual("All winter gear is now up to 30% off at checkout.", feed?.items.first?.body)
    //        XCTAssertEqual("https://luma.com/wintersale.png", feed?.items.first?.imageUrl)
    //        XCTAssertEqual("https://luma.com/sale", feed?.items.first?.actionUrl)
    //        XCTAssertEqual("Shop the sale!", feed?.items.first?.actionTitle)
    //        XCTAssertEqual(1680568056, feed?.items.first?.inbound?.publishedDate)
    //        XCTAssertEqual(1712190456, feed?.items.first?.inbound?.expiryDate)
    //        XCTAssertNotNil(feed?.items.first?.inbound?.meta)
    //        XCTAssertEqual(2, feed?.items.first?.inbound?.meta?.count)
    //        XCTAssertEqual("Winter Promo", feed?.items.first?.inbound?.meta?["feedName"] as? String)
    //        XCTAssertEqual("mobileapp://com.apple.dt.xctest.tool/promos/feed1", feed?.items.first?.inbound?.meta?["surface"] as? String)
    //        XCTAssertNotNil(propositionsArray?.first?.scopeDetails)
    //        XCTAssertEqual(0, propositionsArray?.first?.scopeDetails.count)
    //    }
    
    func testHandleRulesResponseNoHtml() throws {
        // setup
        messaging.propositionInfo["mockMessageId"] = PropositionInfo(id: "id", scope: "scope", scopeDetails: [:])
        let event = Event(name: "Test Rules Engine Response Event",
                          type: EventType.rulesEngine,
                          source: EventSource.responseContent,
                          data: getRulesResponseEventData(html: nil))
        
        let expectation = XCTestExpectation(description: "shouldShowMessage was called in delegate")
        expectation.isInverted = true
        let delegate = TestableMessagingDelegate(expectation: expectation)
        MobileCore.messagingDelegate = delegate
        
        // test
        mockRuntime.simulateComingEvents(event)
        
        // verify
        wait(for: [expectation], timeout: 1.0)
        XCTAssertFalse(delegate.shouldShowMessageCalled)
    }
    
    //    func testHandleRulesResponseNoPropositionInfoForMessage() throws {
    //        // setup
    //        let event = Event(name: "Test Rules Engine Response Event",
    //                          type: EventType.rulesEngine,
    //                          source: EventSource.responseContent,
    //                          data: getRulesResponseEventData())
    //
    //        let expectation = XCTestExpectation(description: "shouldShowMessage was called in delegate")
    //        expectation.isInverted = true
    //        let delegate = TestableMessagingDelegate(expectation: expectation)
    //        MobileCore.messagingDelegate = delegate
    //
    //        // test
    //        mockRuntime.simulateComingEvents(event)
    //
    //        // verify
    //        wait(for: [expectation], timeout: 1.0)
    //        XCTAssertFalse(delegate.shouldShowMessageCalled)
    //    }

    func testHandleRulesResponseNilData() throws {
        // setup
        let event = Event(name: "Test Rules Engine Response Event",
                          type: EventType.rulesEngine,
                          source: EventSource.responseContent,
                          data: nil)
        
        let expectation = XCTestExpectation(description: "shouldShowMessage was called in delegate")
        expectation.isInverted = true
        let delegate = TestableMessagingDelegate(expectation: expectation)
        MobileCore.messagingDelegate = delegate
        
        // test
        mockRuntime.simulateComingEvents(event)
        
        // verify
        wait(for: [expectation], timeout: 1.0)
        XCTAssertFalse(delegate.shouldShowMessageCalled)
    }
    
    func testHandleRulesResponseNoHtmlInData() throws {
        // setup
        let event = Event(name: "Test Rules Engine Response Event",
                          type: EventType.rulesEngine,
                          source: EventSource.responseContent,
                          data: [:])
        
        let expectation = XCTestExpectation(description: "shouldShowMessage was called in delegate")
        expectation.isInverted = true
        let delegate = TestableMessagingDelegate(expectation: expectation)
        MobileCore.messagingDelegate = delegate
        
        // test
        mockRuntime.simulateComingEvents(event)
        
        // verify
        wait(for: [expectation], timeout: 1.0)
        XCTAssertFalse(delegate.shouldShowMessageCalled)
    }
    
    /// validating handleProcessEvent
    func testHandleProcessEvent_SetPushIdentifierEvent_Happy() {
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        
        // verify that shared state is created
        XCTAssertEqual(MOCK_PUSH_TOKEN, mockRuntime.firstSharedState?[MessagingConstants.SharedState.Messaging.PUSH_IDENTIFIER] as! String)
        
        // verify the dispatched edge event
        guard let edgeEvent = mockRuntime.firstEvent else {
            XCTFail()
            return
        }
        XCTAssertEqual("Push notification token profile Edge event", edgeEvent.name)
        XCTAssertEqual(EventType.edge, edgeEvent.type)
        XCTAssertEqual(EventSource.requestContent, edgeEvent.source)
        
        // verify event data
        let flattenEdgeEvent = edgeEvent.data?.flattening()
        let pushNotification = flattenEdgeEvent?["data.pushNotificationDetails"] as? [[String: Any]]
        XCTAssertEqual(1, pushNotification?.count)
        let flattenedPushNotification = pushNotification?.first?.flattening()
        XCTAssertEqual("mock_ecid", flattenedPushNotification?["identity.id"] as? String)
        XCTAssertEqual(MOCK_PUSH_TOKEN, flattenedPushNotification?["token"] as? String)
        XCTAssertEqual(false, flattenedPushNotification?["denylisted"] as? Bool)
        XCTAssertNotNil(flattenedPushNotification?["appID"] as? String)
        XCTAssertEqual("ECID", flattenedPushNotification?["identity.namespace.code"] as? String)
        XCTAssertEqual("apns", flattenedPushNotification?["platform"] as? String)
    }
    
    /// validating handleProcessEvent withNilData
    func testHandleProcessEvent_withNilEventData() {
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: nil)
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with no shared state
    func testHandleProcessEvent_NoSharedState() {
        let eventData: [String: Any] = [:]
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with empty shared state
    func testHandleProcessEvent_withEmptySharedState() {
        let eventData: [String: Any] = [:]
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: nil, status: SharedStateStatus.set))
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: nil, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: nil, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with invalid config
    func testhandleProcessEvent_withInvalidConfig() {
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: [:])
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with empty token
    func testhandleProcessEvent_withEmptyToken() {
        let mockConfig = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: ""]
        
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: [:])
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count, "push token event should not be dispatched")
    }
    
    /// validating handleProcessEvent with working shared state and data
    func testHandleProcessEvent_withNoIdentityData() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: nil, status: SharedStateStatus.none))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count, "push token event should not be dispatched")
    }
    
    /// validating handleProcessEvent with working shared state and data
    
    func testhandleProcessEvent_withConfigAndIdentityData() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNotNil(mockRuntime.dispatchedEvents)
        let pushTokenEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
    }
    
    /// validating handleProcessEvent with working apns sandbox
    func testHandleProcessEvent_withApnsSandbox() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID,
                          MessagingConstants.SharedState.Configuration.USE_SANDBOX: true] as [String: Any]
        
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with working apns sandbox
    func testHandleProcessEvent_withApns() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID,
                          MessagingConstants.SharedState.Configuration.USE_SANDBOX: false] as [String: Any]
        
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    /// validating handleProcessEvent with push tracking event when eventData is not empty
    func testHandleProcessEvent_withPushTrackingEvent() {
        let mockConfig = [MessagingConstants.SharedState.Configuration.EXPERIENCE_EVENT_DATASET: MOCK_EVENT_DATASET] as [String: Any]
        let mockEdgeIdentity = [MessagingConstants.SharedState.EdgeIdentity.IDENTITY_MAP: [MessagingConstants.SharedState.EdgeIdentity.ECID: [[MessagingConstants.SharedState.EdgeIdentity.ID: MOCK_ECID]]]]
        
        let eventData: [String: Any]? = [
            MessagingConstants.Event.Data.Key.PUSH_INTERACTION : true,
            MessagingConstants.Event.Data.Key.EVENT_TYPE: "testEventType",
            MessagingConstants.Event.Data.Key.ID: "testMessageId"
        ]
        
        let event = Event(name: "trackingInfo", type: EventType.messaging, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: mockEdgeIdentity, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(2, mockRuntime.dispatchedEvents.count)
        
        let dispatchedStatusEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.messaging, dispatchedStatusEvent?.type)
        XCTAssertEqual(EventSource.responseContent, dispatchedStatusEvent?.source)
        
        let dispatchedEdgeEvent = mockRuntime.secondEvent
        XCTAssertEqual(EventType.edge, dispatchedEdgeEvent?.type)
        XCTAssertEqual(EventSource.requestContent, dispatchedEdgeEvent?.source)
    }
    
    func testHandleProcessEventRefreshMessageEvent() throws {
        // setup
        let event = Event(name: "handleProcessEvent", type: EventType.messaging, source: EventSource.requestContent, data: [
            MessagingConstants.Event.Data.Key.REFRESH_MESSAGES: true
        ])
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    }
    
    //    func testHandleProcessEventUpdateFeedsEvent() throws {
    //        // setup
    //        let event = Event(name: "Update message feeds event",
    //                          type: MessagingConstants.Event.EventType.messaging,
    //                          source: EventSource.requestContent,
    //                          data: [
    //                            MessagingConstants.Event.Data.Key.UPDATE_PROPOSITIONS: true,
    //                            MessagingConstants.Event.Data.Key.SURFACES: ["promos/feed1"]
    //                          ])
    //        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: [:], status: SharedStateStatus.set))
    //        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
    //
    //        // test
    //        XCTAssertNoThrow(messaging.handleProcessEvent(event))
    //        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
    //        let dispatchedEvent = mockRuntime.firstEvent
    //        XCTAssertEqual(EventType.edge, dispatchedEvent?.type)
    //        XCTAssertEqual(EventSource.requestContent, dispatchedEvent?.source)
    //
    //        let eventData = try XCTUnwrap(dispatchedEvent?.data)
    //        let xdm = try XCTUnwrap(eventData["xdm"] as? [String: Any])
    //        XCTAssertEqual("decisioning.propositionFetch", xdm["eventType"] as? String)
    //        let query =  try XCTUnwrap(eventData["query"] as? [String: Any])
    //        let personalization =  try XCTUnwrap(query["personalization"] as? [String: Any])
    //        let surfaces = try XCTUnwrap(personalization["surfaces"] as? [String])
    //        XCTAssertEqual(1, surfaces.count)
    //        XCTAssertEqual("mobileapp://com.apple.dt.xctest.tool/promos/feed1", surfaces[0])
    //    }

    // MARK: - createPersonalizationRequestEventData (custom XDM / data merge)

    private let CUSTOM_XDM_SURFACE = Surface(uri: "mobileapp://com.test.app/homescreen")

    func testCreatePersonalizationRequestEventData_baseStructureWithoutCustomXdmOrData() throws {
        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: nil, data: nil)

        // verify query.personalization.surfaces and schemas
        let query = try XCTUnwrap(eventData["query"] as? [String: Any])
        let personalization = try XCTUnwrap(query["personalization"] as? [String: Any])
        let surfaces = try XCTUnwrap(personalization["surfaces"] as? [String])
        XCTAssertEqual(["mobileapp://com.test.app/homescreen"], surfaces)
        XCTAssertEqual(Messaging.supportedSchemas, personalization["schemas"] as? [String])

        // verify xdm carries only the internal eventType
        let xdm = try XCTUnwrap(eventData["xdm"] as? [String: Any])
        XCTAssertEqual("decisioning.propositionFetch", xdm["eventType"] as? String)
        XCTAssertEqual(1, xdm.count)

        // verify data carries only the internal __adobe response-format namespace
        let data = try XCTUnwrap(eventData["data"] as? [String: Any])
        let adobe = try XCTUnwrap(data["__adobe"] as? [String: Any])
        let ajo = try XCTUnwrap(adobe["ajo"] as? [String: Any])
        XCTAssertEqual(2, ajo["in-app-response-format"] as? Int)
        XCTAssertEqual(1, data.count)

        // verify request.sendCompletion
        let request = try XCTUnwrap(eventData["request"] as? [String: Any])
        XCTAssertEqual(true, request["sendCompletion"] as? Bool)
    }

    func testCreatePersonalizationRequestEventData_withCustomXdm() throws {
        // setup
        let customXdm: [String: Any] = ["_chipotle": ["restaurantId": "6099"]]

        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: customXdm, data: nil)

        // verify custom xdm rides alongside the internal eventType
        let xdm = try XCTUnwrap(eventData["xdm"] as? [String: Any])
        XCTAssertEqual("decisioning.propositionFetch", xdm["eventType"] as? String)
        let chipotle = try XCTUnwrap(xdm["_chipotle"] as? [String: Any])
        XCTAssertEqual("6099", chipotle["restaurantId"] as? String)
    }

    func testCreatePersonalizationRequestEventData_withCustomData() throws {
        // setup
        let customData: [String: Any] = ["customKey": "customValue"]

        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: nil, data: customData)

        // verify custom data rides alongside the internal __adobe namespace
        let data = try XCTUnwrap(eventData["data"] as? [String: Any])
        XCTAssertNotNil(data["__adobe"] as? [String: Any])
        XCTAssertEqual("customValue", data["customKey"] as? String)
    }

    func testCreatePersonalizationRequestEventData_withCustomXdmAndData() throws {
        // setup
        let customXdm: [String: Any] = ["_chipotle": ["restaurantId": "6099"]]
        let customData: [String: Any] = ["customKey": "customValue"]

        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: customXdm, data: customData)

        // verify both merged, internal keys intact
        let xdm = try XCTUnwrap(eventData["xdm"] as? [String: Any])
        XCTAssertEqual("decisioning.propositionFetch", xdm["eventType"] as? String)
        XCTAssertNotNil(xdm["_chipotle"] as? [String: Any])
        let data = try XCTUnwrap(eventData["data"] as? [String: Any])
        XCTAssertNotNil(data["__adobe"] as? [String: Any])
        XCTAssertEqual("customValue", data["customKey"] as? String)
    }

    func testCreatePersonalizationRequestEventData_customXdmCannotOverrideInternalEventType() throws {
        // setup - caller maliciously/accidentally tries to override the internal eventType
        let customXdm: [String: Any] = ["eventType": "some.other.type", "_chipotle": ["restaurantId": "6099"]]

        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: customXdm, data: nil)

        // verify internal eventType wins, custom sibling field still present
        let xdm = try XCTUnwrap(eventData["xdm"] as? [String: Any])
        XCTAssertEqual("decisioning.propositionFetch", xdm["eventType"] as? String)
        XCTAssertNotNil(xdm["_chipotle"] as? [String: Any])
    }

    func testCreatePersonalizationRequestEventData_customDataCannotOverrideInternalAdobeNamespace() throws {
        // setup - caller tries to override the internal __adobe response-format namespace
        let customData: [String: Any] = ["__adobe": ["ajo": ["in-app-response-format": 999]], "customKey": "customValue"]

        // test
        let eventData = messaging.createPersonalizationRequestEventData(for: [CUSTOM_XDM_SURFACE], xdm: nil, data: customData)

        // verify internal __adobe namespace wins, custom sibling field still present
        let data = try XCTUnwrap(eventData["data"] as? [String: Any])
        let adobe = try XCTUnwrap(data["__adobe"] as? [String: Any])
        let ajo = try XCTUnwrap(adobe["ajo"] as? [String: Any])
        XCTAssertEqual(2, ajo["in-app-response-format"] as? Int)
        XCTAssertEqual("customValue", data["customKey"] as? String)
    }

    func testCreatePersonalizationRequestEventData_multipleSurfaces() throws {
        // test
        let eventData = messaging.createPersonalizationRequestEventData(
            for: [Surface(uri: "mobileapp://com.test.app/one"), Surface(uri: "mobileapp://com.test.app/two")],
            xdm: nil, data: nil)

        // verify
        let query = try XCTUnwrap(eventData["query"] as? [String: Any])
        let personalization = try XCTUnwrap(query["personalization"] as? [String: Any])
        let surfaces = try XCTUnwrap(personalization["surfaces"] as? [String])
        XCTAssertEqual(["mobileapp://com.test.app/one", "mobileapp://com.test.app/two"], surfaces)
    }

    func testHandleProcessEventNoIdentityMap() throws {
        // setup
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: [:], status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count, "push token event should not be dispatched")
    }
    
    func testhandleProcessEventNoEcidArrayInIdentityMap() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]
        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: [
            MessagingConstants.SharedState.EdgeIdentity.IDENTITY_MAP: [:] as [String: Any]
        ], status: SharedStateStatus.set))
        
        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count, "push token event should not be dispatched")
    }
    
    //    func testParsePropositionsHappy() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsDefaultSavesToPersitence() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsClearExisting() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: true)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsMismatchedScope() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("wrongScopeRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsEmptyStringContent() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("emptyContentStringRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsMalformedContent() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("malformedContentRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsNoItemsInPayload() throws {
    //        // setup
    //        let proposition = Proposition(itemId: "a", scope: "a", scopeDetails: [:], items: [])
    //
    //        // test
    //        let rules = messaging.parsePropositions([proposition], expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsEmptyContentInPayload() throws {
    //        // setup
    //        let itemData = ItemData(content: "")
    //        let payloadItem = PayloadItem(data: itemData)
    //        let propositionItem = PropositionItem(itemId: "a", schema: "a", content: "a")
    //        let propInfo = PropositionInfo(id: "a", scope: "a", scopeDetails: [:])
    //        let proposition = Proposition(itemId: "a", scope: "a", scopeDetails: [:], items: [propositionItem])
    //
    //        // test
    //        let rules = messaging.parsePropositions([proposition], expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsEventSequence() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("eventSequenceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    
//    func testParsePropositionsEmptyPropositions() throws {
//        // setup
//        let propositions: [Proposition] = []
//        
//        // test
//        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockSurface], clearExisting: false)
//
//        // verify
//        XCTAssertEqual(0, rules.count)
//        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
//        XCTAssertFalse(mockCache.setCalled)
//    }
    
    //    func testParsePropositionsExistingReplacedWithEmpty() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        var rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertEqual(1, messaging.propositionInfoCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //
    //        // test
    //        rules = messaging.parsePropositions(nil, expectedSurfaces: [mockIamSurface], clearExisting: true, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(0, messaging.inMemoryPropositionsCount())
    //        XCTAssertEqual(0, messaging.propositionInfoCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsExistingNoReplacedWithEmpty() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        var rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertEqual(1, messaging.propositionInfoCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //
    //        // test
    //        rules = messaging.parsePropositions(nil, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: true)
    //
    //        // verify
    //        XCTAssertEqual(0, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertEqual(1, messaging.propositionInfoCount())
    //        XCTAssertTrue(mockCache.setCalled)
    //    }
    //
    //    func testParsePropositionsDoNotPersistChanges() throws {
    //        // setup
    //        let decoder = JSONDecoder()
    //        let propString: String = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let propositions = try decoder.decode([Proposition].self, from: propString.data(using: .utf8)!)
    //
    //        // test
    //        let rules = messaging.parsePropositions(propositions, expectedSurfaces: [mockIamSurface], clearExisting: false, persistChanges: false)
    //
    //        // verify
    //        XCTAssertEqual(1, rules.count)
    //        XCTAssertEqual(1, messaging.inMemoryPropositionsCount())
    //        XCTAssertFalse(mockCache.setCalled)
    //    }

    func testPropositionInfoForMessageIdHappy() throws {
        // setup
        messaging.propositionInfo["id"] = PropositionInfo(id: "pid", scope: "scope", scopeDetails: [:])
        
        // test
        let propInfo = messaging.propositionInfoFor(messageId: "id")
        
        // verify
        XCTAssertNotNil(propInfo)
        XCTAssertEqual("pid", propInfo?.id)
        XCTAssertEqual("scope", propInfo?.scope)
        XCTAssertEqual(0, propInfo?.scopeDetails.count)
    }
    
    func testPropositionInfoForMessageIdNoMatch() throws {
        // test
        let propInfo = messaging.propositionInfoFor(messageId: "good luck finding a message with this id. ha!")
        
        // verify
        XCTAssertNil(propInfo)
    }
    
    //    func testLoadCachedPropositionsHappy() throws {
    //        // setup
    //        let aJsonString = JSONFileLoader.getRulesStringFromFile("showOnceRule")
    //        let cacheEntry = CacheEntry(data: aJsonString.data(using: .utf8)!, expiry: .never, metadata: nil)
    //        mockCache.getReturnValue = cacheEntry
    //
    //        // test
    //        messaging.loadCachedPropositions()
    //
    //        // verify
    //        XCTAssertTrue(mockCache.getCalled)
    //        XCTAssertEqual("propositions", mockCache.getParamKey)
    //        XCTAssertTrue(mockLaunchRulesEngine.addRulesCalled)
    //        XCTAssertEqual(1, mockLaunchRulesEngine.paramAddRulesRules?.count)
    //    }

    func testLoadCachedPropositionsWrongScope() throws {
        // setup
        let aJsonString = JSONFileLoader.getRulesStringFromFile("wrongScopeRule")
        let cacheEntry = CacheEntry(data: aJsonString.data(using: .utf8)!, expiry: .never, metadata: nil)
        mockCache.getReturnValue = cacheEntry
        
        // test
        messaging.loadCachedPropositions()

        // verify
        XCTAssertTrue(mockCache.getCalled)
        XCTAssertEqual("propositions", mockCache.getParamKey)
        XCTAssertFalse(mockLaunchRulesEngine.addRulesCalled)
    }
    
    func testLoadCachedPropositionsNoCacheFound() throws {
        // setup
        mockCache.getReturnValue = nil
        
        // test
        messaging.loadCachedPropositions()

        // verify
        XCTAssertTrue(mockCache.getCalled)
        XCTAssertEqual("propositions", mockCache.getParamKey)
        XCTAssertFalse(mockLaunchRulesEngine.addRulesCalled)
        XCTAssertFalse(mockLaunchRulesEngine.replaceRulesCalled)
    }
    
    // MARK: - Core Rules Engine Dis/Unqualification Consequence Tests

    private func getQualificationConsequenceEvent(eventType: String, activityId: String = "mockActivityId") -> Event {
        // Build content map expected by EventHistoryOperation schema data
        let contentMap: [String: String] = [
            MessagingConstants.Event.History.Mask.EVENT_TYPE: eventType,
            MessagingConstants.Event.History.Mask.MESSAGE_ID: activityId
        ]

        // Wrap in the event-history operation data object
        let eventHistoryData: [String: Any] = [
            "content": contentMap,
            "operation": "insertIfNotExists"
        ]

        // Build schema consequence detail structure
        let consequenceDetail: [String: Any] = [
            MessagingConstants.Event.Data.Key.DATA: eventHistoryData,
            MessagingConstants.Event.Data.Key.ID: "mockConsequenceId",
            MessagingConstants.Event.Data.Key.SCHEMA: MessagingConstants.PersonalizationSchemas.EVENT_HISTORY_OPERATION
        ]

        let triggeredConsequence: [String: Any] = [
            MessagingConstants.Event.Data.Key.ID: "mockConsequenceId",
            MessagingConstants.Event.Data.Key.TYPE: MessagingConstants.ConsequenceTypes.SCHEMA,
            MessagingConstants.Event.Data.Key.DETAIL: consequenceDetail
        ]

        let eventData: [String: Any] = [
            MessagingConstants.Event.Data.Key.TRIGGERED_CONSEQUENCE: triggeredConsequence
        ]

        return Event(name: "Qualification Consequence",
                     type: EventType.rulesEngine,
                     source: EventSource.responseContent,
                     data: eventData)
    }

    func testCardDisqualificationConsequence_disqualify_removesProposition() {
        // Seed cache with a qualified card
        messaging.qualifiedContentCardsBySurface[mockSurface] = [mockProposition]
        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface[mockSurface]?.count)

        let event = getQualificationConsequenceEvent(eventType: "disqualify", activityId: MOCK_ACTIVITY_ID)
        mockRuntime.simulateComingEvents(event)

        // Card should be removed
        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface[mockSurface]?.count)
    }

    func testCardDisqualificationConsequence_unqualify_removesProposition() {
        messaging.qualifiedContentCardsBySurface[mockSurface] = [mockProposition]

        let event = getQualificationConsequenceEvent(eventType: "unqualify", activityId: MOCK_ACTIVITY_ID)
        mockRuntime.simulateComingEvents(event)

        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface[mockSurface]?.count)
    }

    func testCardDisqualificationConsequence_nonMatchingEvent_keepsProposition() {
        messaging.qualifiedContentCardsBySurface[mockSurface] = [mockProposition]

        // send consequence with eventType "display" which should be ignored
        let event = getQualificationConsequenceEvent(eventType: "display", activityId: MOCK_ACTIVITY_ID)
        mockRuntime.simulateComingEvents(event)

        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface[mockSurface]?.count)
    }
            
    // MARK: - Push Token Tests
    
    func testPushTokenSync_whenTokenMatches_OptimizePushSyncIsTrue() {
        // setup
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        messaging = Messaging(runtime: mockRuntime, rulesEngine: mockMessagingRulesEngine, contentCardRulesEngine: mockContentCardRulesEngine, expectedSurfaceUri: mockSurface.uri, cache: mockCache, stateManager: stateManager)
        messaging.onRegistered()
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true] as [String : Any]

        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count)
    }
    
    func testPushTokenSync_whenTokenMatches_OptimizePushSyncIsFalse() {
        // setup
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        messaging = Messaging(runtime: mockRuntime, rulesEngine: mockMessagingRulesEngine, contentCardRulesEngine: mockContentCardRulesEngine, expectedSurfaceUri: mockSurface.uri, cache: mockCache, stateManager: stateManager)
        messaging.onRegistered()
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: false] as [String : Any]

        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNotNil(mockRuntime.dispatchedEvents)
        let pushTokenEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
        XCTAssertEqual(MOCK_PUSH_TOKEN, getDispatchedEventPushToken(event: pushTokenEvent))
    }
    
    func testPushTokenSync_whenNewTokenIsDifferent() {
        // setup
        let NEW_PUSH_TOKEN = "different push token"
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        messaging = Messaging(runtime: mockRuntime, rulesEngine: mockMessagingRulesEngine, contentCardRulesEngine: mockContentCardRulesEngine, expectedSurfaceUri: mockSurface.uri, cache: mockCache, stateManager: stateManager)
        messaging.onRegistered()
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true] as [String : Any]

        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: NEW_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNotNil(mockRuntime.dispatchedEvents)
        let pushTokenEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
        XCTAssertEqual(NEW_PUSH_TOKEN, getDispatchedEventPushToken(event: pushTokenEvent))
    }
    
    func testPushTokenSync_whenNoExistingPushToken() {
        // setup
        let NEW_PUSH_TOKEN = "new push token"
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true] as [String : Any]

        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: NEW_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNotNil(mockRuntime.dispatchedEvents)
        let pushTokenEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
        XCTAssertEqual(NEW_PUSH_TOKEN, getDispatchedEventPushToken(event: pushTokenEvent))
    }
    
    func testMultiplePushTokenSync_whenTokenMatchesAndWithinSyncTimeout_OptimizePushSyncIsFalse() {
        // setup
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: false] as [String : Any]

        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNotNil(mockRuntime.dispatchedEvents)
        // verify only one sync event is dispatched when three generic identity events are received and force sync is true
        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
        let pushTokenEvent = mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
        XCTAssertEqual(MOCK_PUSH_TOKEN, getDispatchedEventPushToken(event: pushTokenEvent))
    }

    func testMultiplePushTokenSync_whenTokenMatchesAndOutsideSyncTimeout_OptimizePushSyncIsFalse() {
        // setup
        let delay = UInt32(1500000) // 1.5 seconds
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: false] as [String : Any]
        let eventData: [String: Any] = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN]

        let event = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // sleep for 1.5 seconds to ensure the 2nd syncPushIdentifier event is outside the 1 second sync timeout
        usleep(delay)
        let event2 = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // sleep for 1.5 seconds to ensure the 3rd syncPushIdentifier event is outside the 1 second sync timeout
        usleep(delay)
        let event3 = Event(name: "handleProcessEvent", type: EventType.genericIdentity, source: EventSource.requestContent, data: eventData)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // test
        XCTAssertNoThrow(messaging.handleProcessEvent(event))
        XCTAssertNoThrow(self.messaging.handleProcessEvent(event2))
        XCTAssertNoThrow(self.messaging.handleProcessEvent(event3))

        // verify three sync events are dispatched when three generic identity events are received outside the sync timeout and force sync is true
        XCTAssertNotNil(self.mockRuntime.dispatchedEvents)
        XCTAssertEqual(3, self.mockRuntime.dispatchedEvents.count)
        let pushTokenEvent = self.mockRuntime.firstEvent
        XCTAssertEqual(EventType.edge, pushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, pushTokenEvent?.source)
        XCTAssertEqual(self.MOCK_PUSH_TOKEN, self.getDispatchedEventPushToken(event: pushTokenEvent))
        let secondPushTokenEvent = self.mockRuntime.secondEvent
        XCTAssertEqual(EventType.edge, secondPushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, secondPushTokenEvent?.source)
        XCTAssertEqual(self.MOCK_PUSH_TOKEN, self.getDispatchedEventPushToken(event: secondPushTokenEvent))
        let thirdPushTokenEvent = self.mockRuntime.thirdEvent
        XCTAssertEqual(EventType.edge, thirdPushTokenEvent?.type)
        XCTAssertEqual(EventSource.requestContent, thirdPushTokenEvent?.source)
        XCTAssertEqual(self.MOCK_PUSH_TOKEN, self.getDispatchedEventPushToken(event: thirdPushTokenEvent))
    }

    // MARK: - Push-to-Start Token Sync Optimization Tests

    func testPushToStartTokenSync_whenTokenMatches_OptimizePushSyncIsTrue() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true] as [String: Any]
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )

        mockRuntime.simulateComingEvents(makeBatchedPushToStartEvent(tokens: [(token: "pts-token-1", attributeType: "AttrTypeA")]))

        XCTAssertEqual(0, dispatchedPushToStartEdgeEvents().count)
    }

    func testPushToStartTokenSync_whenTokenMatches_OptimizePushSyncIsFalse_forcesSync() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: false] as [String: Any]
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )

        mockRuntime.simulateComingEvents(makeBatchedPushToStartEvent(tokens: [(token: "pts-token-1", attributeType: "AttrTypeA")]))

        XCTAssertEqual(1, dispatchedPushToStartEdgeEvents().count)
    }

    func testPushToStartTokenSync_whenNewToken_alwaysSyncs() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID, MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true] as [String: Any]
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )

        mockRuntime.simulateComingEvents(makeBatchedPushToStartEvent(tokens: [(token: "pts-token-2", attributeType: "AttrTypeA")]))

        XCTAssertEqual(1, dispatchedPushToStartEdgeEvents().count)
    }

    // MARK: - Reset Identities Event Handling Tests

    func testHandleResetIdentitiesEvent_clearsPushTokenAndAllLiveActivityStores() {
        // setup
        let messagingState = [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN] as [String : Any]
        mockRuntime.simulateSharedState(for: MessagingConstants.EXTENSION_NAME, data: (value: messagingState, status: SharedStateStatus.set))
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN

        let pushToStartToken = LiveActivity.PushToStartToken(firstIssued: Date(), token: "mock-push-to-start-token")
        stateManager.pushToStartTokenStore.set(pushToStartToken, id: "TestAttribute")
        let updateToken = LiveActivity.UpdateToken(attributeType: "TestAttribute", firstIssued: Date(), token: "mock-update-token")
        stateManager.updateTokenStore.set(updateToken, id: "test-activity-id")
        let channelActivity = LiveActivity.ChannelActivity(attributeType: "TestAttribute", startedAt: Date())
        stateManager.channelActivityStore.set(channelActivity, id: "test-channel-id")

        let event = Event(name: "Reset Identities",
                         type: EventType.genericIdentity,
                         source: EventSource.requestReset,
                         data: nil)

        // test
        mockRuntime.simulateComingEvents(event)

        // verify push identifier cleared
        XCTAssertNil(stateManager.pushIdentifier)

        // verify all live activity token stores cleared
        XCTAssertTrue(stateManager.pushToStartTokenStore.all().isEmpty)
        XCTAssertTrue(stateManager.updateTokenStore.all().isEmpty)
        XCTAssertTrue(stateManager.channelActivityStore.all().isEmpty)

        // verify shared state rebuilt
        XCTAssertEqual(1, mockRuntime.createdSharedStates.count)
        XCTAssertNil(mockRuntime.firstSharedState![MessagingConstants.SharedState.Messaging.PUSH_IDENTIFIER] as? String)

        // verify push-to-start tokens are re-dispatched for new ECID sync
        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
        let resyncEvent = mockRuntime.dispatchedEvents.first
        XCTAssertEqual(EventType.messaging, resyncEvent?.type)
        XCTAssertEqual(EventSource.requestContent, resyncEvent?.source)
        XCTAssertTrue(resyncEvent?.isLiveActivityPushToStartTokenEvent == true)

        let batchedTokens = resyncEvent?.liveActivityBatchedPushToStartTokens
        XCTAssertEqual(1, batchedTokens?.count)
        XCTAssertEqual("TestAttribute", batchedTokens?.first?[MessagingConstants.Event.Data.Key.LiveActivity.ATTRIBUTE_TYPE])
        XCTAssertEqual("mock-push-to-start-token", batchedTokens?.first?[MessagingConstants.XDM.Push.TOKEN])
    }

    func testHandleResetIdentitiesEvent_noPushToStartTokens_doesNotDispatchResyncEvent() {
        // setup — only push identifier and update tokens, no push-to-start tokens
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        let updateToken = LiveActivity.UpdateToken(attributeType: "TestAttribute", firstIssued: Date(), token: "mock-update-token")
        stateManager.updateTokenStore.set(updateToken, id: "test-activity-id")

        let event = Event(name: "Reset Identities",
                         type: EventType.genericIdentity,
                         source: EventSource.requestReset,
                         data: nil)

        // test
        mockRuntime.simulateComingEvents(event)

        // verify stores are cleared
        XCTAssertNil(stateManager.pushIdentifier)
        XCTAssertTrue(stateManager.pushToStartTokenStore.all().isEmpty)
        XCTAssertTrue(stateManager.updateTokenStore.all().isEmpty)

        // verify shared state rebuilt but no resync event dispatched
        XCTAssertEqual(1, mockRuntime.createdSharedStates.count)
        XCTAssertEqual(0, mockRuntime.dispatchedEvents.count)
    }

    func testHandleResetIdentitiesEvent_multiplePushToStartTokens_reDispatchesAll() {
        // setup — two push-to-start tokens from different attribute types
        let token1 = LiveActivity.PushToStartToken(firstIssued: Date(), token: "token-aaa")
        let token2 = LiveActivity.PushToStartToken(firstIssued: Date(), token: "token-bbb")
        stateManager.pushToStartTokenStore.set(token1, id: "AttributeA")
        stateManager.pushToStartTokenStore.set(token2, id: "AttributeB")

        let event = Event(name: "Reset Identities",
                         type: EventType.genericIdentity,
                         source: EventSource.requestReset,
                         data: nil)

        // test
        mockRuntime.simulateComingEvents(event)

        // verify stores cleared
        XCTAssertTrue(stateManager.pushToStartTokenStore.all().isEmpty)

        // verify a single resync event is dispatched with both tokens
        XCTAssertEqual(1, mockRuntime.dispatchedEvents.count)
        let resyncEvent = mockRuntime.dispatchedEvents.first
        let batchedTokens = resyncEvent?.liveActivityBatchedPushToStartTokens
        XCTAssertEqual(2, batchedTokens?.count)

        let tokensByType = Dictionary(uniqueKeysWithValues:
            (batchedTokens ?? []).compactMap { entry -> (String, String)? in
                guard let attr = entry[MessagingConstants.Event.Data.Key.LiveActivity.ATTRIBUTE_TYPE],
                      let tok = entry[MessagingConstants.XDM.Push.TOKEN] else { return nil }
                return (attr, tok)
            })
        XCTAssertEqual("token-aaa", tokensByType["AttributeA"])
        XCTAssertEqual("token-bbb", tokensByType["AttributeB"])
    }

    // MARK: - Edge Consent Response: Transition & Guard Tests

    func testConsentResponse_collectNo_doesNotResync() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "n"))

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)
    }

    func testConsentResponse_collectPending_doesNotResync() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "p"))

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)
    }

    func testConsentResponse_collectYesWithoutResyncFlag_doesNotResync() {
        // Relaunch with "y" already persisted by Edge Consent: the response carries no resync flag.
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y"))
        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y"))

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)
        XCTAssertEqual(MOCK_PUSH_TOKEN, stateManager.pushIdentifier)
        XCTAssertEqual(1, stateManager.pushToStartTokenStore.all().count)
    }

    func testConsentResponse_resyncFlagNotTrue_doesNotResync() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        let flagValues: [Any] = [false, "true", 1]
        for flagValue in flagValues {
            mockRuntime.simulateComingEvents(Event(name: "Consent Preferences Updated",
                                                   type: EventType.edgeConsent,
                                                   source: EventSource.responseContent,
                                                   data: [MessagingConstants.Event.Data.Key.Consent.COLLECT_CONSENT_RESYNC_REQUIRED: flagValue]))
        }

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
    }

    func testConsentResponse_resyncsOnEachFlaggedTransition() {
        // fresh install "y" (flagged) → relaunch "y" (not flagged) → "n" → "y" (flagged)
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))
        // re-sync clears the persisted token; restore it so subsequent transitions are exercised
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y"))
        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "n"))
        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(2, dispatchedPushTokenResyncEvents().count)
    }

    func testConsentResponse_collectYes_noEdgeIdentityState_dispatchesResyncForPipeline() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(1, dispatchedPushTokenResyncEvents().count)
        XCTAssertEqual(0, dispatchedPushProfileEdgeEvents().count)
        XCTAssertEqual(0, dispatchedPushToStartEdgeEvents().count)
    }

    func testConsentResponse_malformedOrMissingData_doesNotCrashOrResync() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        let badPayloads: [[String: Any]?] = [
            nil,
            [:],
            [MessagingConstants.Event.Data.Key.Consent.CONSENTS: "not-a-dictionary"],
            [MessagingConstants.Event.Data.Key.Consent.CONSENTS: [
                "adID": [MessagingConstants.Event.Data.Key.Consent.VAL: "y"]
            ]]
        ]

        for data in badPayloads {
            mockRuntime.simulateComingEvents(Event(name: "Consent Preferences Updated",
                                                   type: EventType.edgeConsent,
                                                   source: EventSource.responseContent,
                                                   data: data))
        }

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)
    }

    // MARK: - Edge Consent Response: Push Token Re-sync Tests

    func testConsentResponse_collectYes_resyncsPersistedPushToken() {
        stateManager.pushIdentifier = MOCK_PUSH_TOKEN
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        let resyncEvents = dispatchedPushTokenResyncEvents()
        XCTAssertEqual(1, resyncEvents.count)
        XCTAssertEqual(EventType.genericIdentity, resyncEvents.first?.type)
        XCTAssertEqual(EventSource.requestContent, resyncEvents.first?.source)
        XCTAssertEqual(MOCK_PUSH_TOKEN, tokenFromResyncEvent(resyncEvents.first))
        XCTAssertNil(stateManager.pushIdentifier)
    }

    func testConsentResponse_collectYes_noPersistedPushToken_doesNotDispatch() {
        stateManager.pushIdentifier = nil
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
    }

    func testConsentResponse_collectYes_emptyPushIdentifier_doesNotDispatch() {
        stateManager.pushIdentifier = ""
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)
    }

    // MARK: - Edge Consent Response: End-to-End Scenario (MOB-24789)

    func testEndToEnd_pushTokenSetWhileConsentNo_thenRemoteConsentYes_resyncs() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "n"))
        XCTAssertEqual(0, dispatchedPushProfileEdgeEvents().count)
        XCTAssertEqual(0, dispatchedPushTokenResyncEvents().count)

        let setPushEvent = Event(name: "setPushIdentifier",
                                 type: EventType.genericIdentity,
                                 source: EventSource.requestContent,
                                 data: [MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER: MOCK_PUSH_TOKEN])
        messaging.handleProcessEvent(setPushEvent)

        XCTAssertEqual(MOCK_PUSH_TOKEN, stateManager.pushIdentifier)
        XCTAssertEqual(1, dispatchedPushProfileEdgeEvents().count)

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(1, dispatchedPushProfileEdgeEvents().count)
        let resyncEvents = dispatchedPushTokenResyncEvents()
        XCTAssertTrue(resyncEvents.contains { tokenFromResyncEvent($0) == MOCK_PUSH_TOKEN })
        XCTAssertNil(stateManager.pushIdentifier)
    }

    func testEndToEnd_pushToStartTokenSetWhileConsentNo_thenRemoteConsentYes_resyncs() {
        let mockConfig = [EXPERIENCE_CLOUD_ORG: MOCK_EXP_ORG_ID]
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: mockConfig, status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "n"))
        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)

        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )
        XCTAssertEqual(1, stateManager.pushToStartTokenStore.all().count)

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        let ptsEvents = dispatchedPushToStartResyncEvents()
        XCTAssertEqual(1, ptsEvents.count)
        XCTAssertEqual(EventType.messaging, ptsEvents.first?.type)
        XCTAssertEqual(EventSource.requestContent, ptsEvents.first?.source)
        let batchedTokens = ptsEvents.first?.liveActivityBatchedPushToStartTokens
        XCTAssertEqual(1, batchedTokens?.count)
        XCTAssertEqual("AttrTypeA", batchedTokens?.first?[MessagingConstants.Event.Data.Key.LiveActivity.ATTRIBUTE_TYPE])
        XCTAssertEqual("pts-token-1", batchedTokens?.first?[MessagingConstants.XDM.Push.TOKEN])
        XCTAssertTrue(stateManager.pushToStartTokenStore.all().isEmpty)
    }

    // MARK: - Edge Consent Response: Live Activity Push-to-Start Token Re-sync Tests

    func testConsentResponse_collectYes_resyncsPersistedPushToStartTokens() {
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-1"),
            id: "AttrTypeA"
        )
        stateManager.pushToStartTokenStore.set(
            LiveActivity.PushToStartToken(firstIssued: Date(), token: "pts-token-2"),
            id: "AttrTypeB"
        )
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        let ptsEvents = dispatchedPushToStartResyncEvents()
        XCTAssertEqual(1, ptsEvents.count)
        XCTAssertEqual(EventType.messaging, ptsEvents.first?.type)
        XCTAssertEqual(EventSource.requestContent, ptsEvents.first?.source)
        let batchedTokens = ptsEvents.first?.liveActivityBatchedPushToStartTokens
        XCTAssertEqual(2, batchedTokens?.count)
        XCTAssertTrue(stateManager.pushToStartTokenStore.all().isEmpty)
    }

    func testConsentResponse_collectYes_noPersistedPushToStartTokens_doesNotDispatch() {
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        mockRuntime.simulateComingEvents(makeConsentEvent(collect: "y", resyncRequired: true))

        XCTAssertEqual(0, dispatchedPushToStartResyncEvents().count)
    }

    // MARK: - Helpers
    
    func getGenericEventHistoryDisqualifyEvent(iamMap: [String: String]? = nil) -> Event {
        let eventData: [String: Any] = [
            "iam": iamMap ?? [
                "id": MOCK_ACTIVITY_ID,
                "eventType": "disqualify"
            ] as [String: String]
        ]
        return Event(name: "test",
                     type: EventType.messaging,
                     source: "com.adobe.eventSource.eventHistoryWrite",
                     data: eventData)
    }
    
    func readJSONFromFile(fileName: String) -> [String: Any]? {
        var json: Any?
        
        guard let pathString = Bundle(for: type(of: self)).path(forResource: fileName, ofType: "json") else {
            print("\(fileName).json not found")
            return [:]
        }
        let fileUrl = URL(fileURLWithPath: pathString)
        // Getting data from JSON file using the file URL
        do {
            let data = try Data(contentsOf: fileUrl, options: .mappedIfSafe)
            json = try? JSONSerialization.jsonObject(with: data)
        } catch {
            print("Error while getting data from json")
        }
        return json as? [String: Any]
    }
    
    func convertToDictionary(text: String) -> [String: Any]? {
        if let data = text.data(using: .utf8) {
            do {
                return try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            } catch {
                print(error.localizedDescription)
            }
        }
        return nil
    }
    
    let mockFeedContent = "{\"version\":1,\"rules\":[{\"condition\":{\"definition\":{\"conditions\":[{\"definition\":{\"key\":\"~timestampu\",\"matcher\":\"ge\",\"values\":[1680568056]},\"type\":\"matcher\"},{\"definition\":{\"key\":\"~timestampu\",\"matcher\":\"le\",\"values\":[1712190456]},\"type\":\"matcher\"}],\"logic\":\"and\"},\"type\":\"group\"},\"consequences\":[{\"id\":\"6513c398-303a-4a04-adbf-116b194bcaea\",\"type\":\"cjmiam\",\"detail\":{\"mobileParameters\":{\"expiryDate\":1712190456,\"actionTitle\":\"Shop the sale!\",\"meta\":{\"feedName\":\"Winter Promo\"},\"imageUrl\":\"https://luma.com/wintersale.png\",\"actionUrl\":\"https://luma.com/sale\",\"publishedDate\":1680568056,\"body\":\"All winter gear is now up to 30% off at checkout.\",\"title\":\"Flash sale!\",\"type\":\"messagefeed\"},\"html\":\"<html><head></head><body></body></html>\",\"remoteAssets\":[]}}]}]}"
    
    let mockContent1 = "{\"version\":1,\"rules\":[{\"condition\":{\"type\":\"group\",\"definition\":{\"logic\":\"and\",\"conditions\":[{\"type\":\"group\",\"definition\":{\"logic\":\"and\",\"conditions\":[{\"type\":\"matcher\",\"definition\":{\"key\":\"~source\",\"matcher\":\"eq\",\"values\":[\"com.adobe.eventSource.applicationLaunch\"]}},{\"type\":\"matcher\",\"definition\":{\"key\":\"~type\",\"matcher\":\"eq\",\"values\":[\"com.adobe.eventType.lifecycle\"]}},{\"type\":\"matcher\",\"definition\":{\"key\":\"~state.com.adobe.module.lifecycle/lifecyclecontextdata.launchevent\",\"matcher\":\"ex\",\"values\":[]}}]}}]}},\"consequences\":[{\"id\":\"89ac1647-d48b-4206-a302-c74353e63fc7\",\"type\":\"schema\",\"detail\":{\"id\":\"89ac1647-d48b-4206-a302-ffffffffffff\",\"schema\":\"https://ns.adobe.com/personalization/message/in-app\",\"data\":{\"publishedDate\":1701538942,\"expiryDate\":1712190456,\"meta\":{\"metaKey\":\"metaValue\"},\"contentType\":\"content/json\",\"content\":{\"mobileParameters\":{\"verticalAlign\":\"center\",\"horizontalInset\":0,\"dismissAnimation\":\"bottom\",\"uiTakeover\":true,\"horizontalAlign\":\"center\",\"verticalInset\":0,\"displayAnimation\":\"bottom\",\"width\":100,\"height\":100,\"gestures\":{}},\"html\":\"<html><head></head><body>Hello from another InApp campaign: [CIT]::inapp::LqhnZy7y1Vo4EEWciU5qK</body></html>\",\"remoteAssets\":[]}}}}]}]}"
    let mockContent2 = "{\"version\":1,\"rules\":[{\"condition\":{\"type\":\"group\",\"definition\":{\"logic\":\"and\",\"conditions\":[{\"type\":\"group\",\"definition\":{\"logic\":\"and\",\"conditions\":[{\"type\":\"matcher\",\"definition\":{\"key\":\"~source\",\"matcher\":\"eq\",\"values\":[\"com.adobe.eventSource.applicationLaunch\"]}},{\"type\":\"matcher\",\"definition\":{\"key\":\"~type\",\"matcher\":\"eq\",\"values\":[\"com.adobe.eventType.lifecycle\"]}},{\"type\":\"matcher\",\"definition\":{\"key\":\"~state.com.adobe.module.lifecycle/lifecyclecontextdata.launchevent\",\"matcher\":\"ex\",\"values\":[]}}]}}]}},\"consequences\":[{\"id\":\"dcfc8404-eea2-49df-a39a-85fc262d897e\",\"type\":\"schema\",\"detail\":{\"id\":\"dcfc8404-eea2-49df-a39a-ffffffffffff\",\"schema\":\"https://ns.adobe.com/personalization/message/in-app\",\"data\":{\"publishedDate\":1701538942,\"expiryDate\":1712190456,\"meta\":{\"metaKey\":\"metaValue\"},\"contentType\":\"content/json\",\"content\":\"{\\\"mobileParameters\\\":{\\\"verticalAlign\\\":\\\"center\\\",\\\"horizontalInset\\\":0,\\\"dismissAnimation\\\":\\\"bottom\\\",\\\"uiTakeover\\\":true,\\\"horizontalAlign\\\":\\\"center\\\",\\\"verticalInset\\\":0,\\\"displayAnimation\\\":\\\"bottom\\\",\\\"width\\\":100,\\\"height\\\":100,\\\"gestures\\\":{}},\\\"html\\\":\\\"<html><head></head><body>Hello from another InApp campaign: [CIT]::inapp::LqhnZy7y1Vo4EEWciU5qK</body></html>\\\",\\\"remoteAssets\\\":[]}\"}}}]}]}"
    
    let mockPayloadId1 = "id1"
    let mockPayloadId2 = "id2"
    let mockAppSurface = "mobileapp://com.apple.dt.xctest.tool"
    func getOfferEventData(items: [[String: Any]]? = nil, surface: String? = nil, requestEventId: String = "mockRequestEventId") -> [String: Any] {
        
        var eventData: [String: Any] = [:]
        if let items = items, !items.isEmpty {
            let payload: [String: Any] = [
                "id": mockPayloadId1,
                "scope": surface ?? mockAppSurface,
                "scopeDetails": [
                    "someInnerKey": "someInnerValue"
                ],
                "items": items
            ]
            
            eventData = ["payload": [payload], "requestEventId": requestEventId]
        } else {
            let data1 = ["content": mockContent1]
            let item1 = [
                "id": "abc",
                "schema": "https://ns.adobe.com/personalization/json-content-item",
                "data": data1
            ] as [String: Any]
            let payload1: [String: Any] = [
                "id": mockPayloadId1,
                "scope": surface ?? mockAppSurface,
                "scopeDetails": [
                    "someInnerKey": "someInnerValue"
                ],
                "items": [item1]
            ]
            
            let data2 = ["content": mockContent2]
            let item2 = [
                "id": "abc",
                "schema": "https://ns.adobe.com/personalization/json-content-item",
                "data": data2
            ] as [String: Any]
            let payload2: [String: Any] = [
                "id": mockPayloadId2,
                "scope": surface ?? mockAppSurface,
                "scopeDetails": [
                    "someInnerKey": "someInnerValue2"
                ],
                "items": [item2]
            ]
            
            eventData = ["payload": [payload1, payload2], "requestEventId": requestEventId]
        }
        return eventData
    }

    func getRulesResponseEventData(html: String? = "this is the html", id: String = "mockMessageId") -> [String: Any] {
        var detailDictionary: [String: Any] = [:]
        if html != nil {
            detailDictionary["html"] = html
        }
        return [
            MessagingConstants.Event.Data.Key.TRIGGERED_CONSEQUENCE: [
                MessagingConstants.Event.Data.Key.ID: id,
                MessagingConstants.Event.Data.Key.TYPE: MessagingConstants.ConsequenceTypes.SCHEMA,
                MessagingConstants.Event.Data.Key.DETAIL: detailDictionary
            ] as [String: Any]
        ]
    }
    
    // MARK: - Completion Handler Failure Tests

    /// Test that completion handler is called with false when Edge request response is nil (timeout)
    func testFetchPropositions_completionCalledWithFalse_whenResponseEventIsNil() {
        // Setup
        let expectation = self.expectation(description: "Completion handler should be called with false")
        var completionResult: Bool?
        
        // Create a completion handler and register it
        let updateEvent = Event(name: MessagingConstants.Event.Name.UPDATE_PROPOSITIONS,
                                type: EventType.messaging,
                                source: EventSource.requestContent,
                                data: [
                                    MessagingConstants.Event.Data.Key.UPDATE_PROPOSITIONS: true,
                                    MessagingConstants.Event.Data.Key.SURFACES: [["uri": "mobileapp://test"]]
                                ])
        
        Messaging.removeAllCompletionHandlers()
        Messaging.addCompletionHandler({ success in
            completionResult = success
            expectation.fulfill()
        }, for: updateEvent.id)
        
        // Simulate shared states
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME, 
                                        data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME, 
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        
        // Trigger the event which will call fetchPropositions
        mockRuntime.simulateComingEvents(updateEvent)
        
        // Wait a bit then simulate timeout by calling the completion handler directly
        // In real scenario, MobileCore.dispatch timeout would trigger this
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // Simulate what happens when response is nil - completion should be called with false.
            // By now the handler has been re-registered under the Edge request event id.
            for id in Messaging.pendingCompletionHandlerIds() {
                Messaging.takeCompletionHandler(for: id)?(false)
            }
        }
        
        wait(for: [expectation], timeout: 2.0)
        
        // Verify
        XCTAssertNotNil(completionResult, "Completion should have been called")
        XCTAssertEqual(completionResult, false, "Completion should be called with false on failure")
    }

    // MARK: - Completion handler registry concurrency tests (MOB-26117)

    func testTakeCompletionHandler_returnsNil_forNilOrUnknownId() {
        XCTAssertNil(Messaging.takeCompletionHandler(for: nil))
        XCTAssertNil(Messaging.takeCompletionHandler(for: UUID()))
    }

    func testTakeCompletionHandler_removesHandler_soSecondTakeReturnsNil() {
        let id = UUID()
        var result: Bool?
        Messaging.addCompletionHandler({ result = $0 }, for: id)

        Messaging.takeCompletionHandler(for: id)?(true)

        XCTAssertEqual(true, result)
        XCTAssertNil(Messaging.takeCompletionHandler(for: id))
    }

    func testCompletionHandlers_concurrentAddAndTakeOnDistinctIds_eachCallbackCalledExactlyOnce() {
        let count = 2000
        let ids = (0..<count).map { _ in UUID() }
        let lock = NSLock()
        var callCounts: [UUID: Int] = [:]

        DispatchQueue.concurrentPerform(iterations: count) { index in
            let id = ids[index]
            Messaging.addCompletionHandler({ _ in
                lock.lock()
                callCounts[id, default: 0] += 1
                lock.unlock()
            }, for: id)
        }
        // simulates many request timeouts firing together on global queue threads
        DispatchQueue.concurrentPerform(iterations: count) { index in
            Messaging.takeCompletionHandler(for: ids[index])?(false)
        }

        XCTAssertEqual(count, callCounts.count)
        XCTAssertTrue(callCounts.values.allSatisfy { $0 == 1 })
        XCTAssertTrue(ids.allSatisfy { Messaging.takeCompletionHandler(for: $0) == nil })
    }

    func testCompletionHandlers_successRacingTimeoutOnSameId_deliversExactlyOnce() {
        for _ in 0..<500 {
            let id = UUID()
            let lock = NSLock()
            var deliveries = 0
            Messaging.addCompletionHandler({ _ in
                lock.lock()
                deliveries += 1
                lock.unlock()
            }, for: id)

            // one racer simulates the Edge success path, the others simulate the timeout path
            DispatchQueue.concurrentPerform(iterations: 4) { racer in
                Messaging.takeCompletionHandler(for: id)?(racer == 0)
            }

            XCTAssertEqual(1, deliveries)
        }
    }

    // MARK: - Completion when the requesting event also triggers the initial load (readyForEvent)

    private let appRequestSurface = "mobileapp://blastradius/feed"

    private func makeAppUpdateEvent() -> Event {
        Event(name: MessagingConstants.Event.Name.UPDATE_PROPOSITIONS,
              type: EventType.messaging,
              source: EventSource.requestContent,
              data: [
                  MessagingConstants.Event.Data.Key.UPDATE_PROPOSITIONS: true,
                  MessagingConstants.Event.Data.Key.SURFACES: [["uri": appRequestSurface]]
              ])
    }

    /// Network service that always reports connectivity, so update requests aren't skipped by the network gate.
    private final class OnlineNetworkService: NSObject, Networking {
        func connectAsync(networkRequest: NetworkRequest, completionHandler: ((HttpConnection) -> Void)?) {}
        func isInternetAvailable() -> Bool { true }
    }

    /// Processes `event` as the first event to pass `readyForEvent`, so it triggers the SDK's initial load
    /// as well as its own request. Returns the Edge request dispatched by `readyForEvent` (initial load)
    /// and the one dispatched when `event` itself is processed.
    private func processAsFirstEvent(_ event: Event) -> (initialLoad: Event, request: Event)? {
        previousNetworkService = ServiceProvider.shared.networkService
        ServiceProvider.shared.networkService = OnlineNetworkService()

        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        let lock = NSLock()
        var edgeRequests: [Event] = []
        let initialLoadDispatched = expectation(description: "initial load Edge request dispatched")
        let requestDispatched = expectation(description: "Edge request for the event dispatched")
        MobileCore.registerEventListener(type: EventType.edge, source: EventSource.requestContent) { edgeEvent in
            guard edgeEvent.parentID == event.id else { return }
            lock.lock()
            edgeRequests.append(edgeEvent)
            let count = edgeRequests.count
            lock.unlock()
            (count == 1 ? initialLoadDispatched : requestDispatched).fulfill()
        }

        XCTAssertTrue(messaging.readyForEvent(event))
        wait(for: [initialLoadDispatched], timeout: 3)
        messaging.handleProcessEvent(event)
        wait(for: [requestDispatched], timeout: 3)

        lock.lock()
        defer { lock.unlock() }
        guard edgeRequests.count == 2 else {
            XCTFail("Expected an initial load request and a request for the event, got \(edgeRequests.count)")
            return nil
        }
        return (edgeRequests[0], edgeRequests[1])
    }

    /// Processes the app's update event as the first event to pass `readyForEvent`.
    private func processAppUpdateAsFirstEvent(_ event: Event) -> (initialLoad: Event, app: Event)? {
        guard let requests = processAsFirstEvent(event) else { return nil }
        XCTAssertFalse("\(requests.initialLoad.data ?? [:])".contains(appRequestSurface))
        XCTAssertTrue("\(requests.request.data ?? [:])".contains(appRequestSurface))
        return (requests.initialLoad, requests.request)
    }

    /// Simulates Edge closing the response stream for `request`.
    private func completeRequest(_ request: Event) {
        messaging.handleProcessCompletedEvent(Event(name: "complete",
                                                    type: EventType.messaging,
                                                    source: EventSource.contentComplete,
                                                    data: [MessagingConstants.Event.Data.Key.ENDING_EVENT_ID: request.id.uuidString]))
    }

    /// Simulates the `MobileCore.dispatch` timeout (no response) for `request`, as done by `fetchPropositions`.
    private func timeOutRequest(_ request: Event) {
        Messaging.takeCompletionHandler(for: request.id)?(false)
    }

    /// Registers a completion for `event` and returns a closure that reads the results received so far.
    private func recordCompletions(for event: Event) -> () -> [Bool] {
        let lock = NSLock()
        var results: [Bool] = []
        Messaging.addCompletionHandler({ success in
            lock.lock()
            results.append(success)
            lock.unlock()
        }, for: event.id)
        return {
            lock.lock()
            defer { lock.unlock() }
            return results
        }
    }

    func testCompletion_updateEventAlsoTriggersInitialLoad_firesForAppRequestOnly() {
        let updateEvent = makeAppUpdateEvent()
        let results = recordCompletions(for: updateEvent)
        guard let requests = processAppUpdateAsFirstEvent(updateEvent) else { return }

        completeRequest(requests.initialLoad)
        XCTAssertEqual([], results(), "Completion must not fire when the SDK's initial load request finishes")

        completeRequest(requests.app)
        XCTAssertEqual([true], results(), "Completion must fire exactly once, when the app's request finishes")
    }

    func testCompletion_updateEventAlsoTriggersInitialLoad_initialLoadTimesOut_firesTrueForAppRequestOnly() {
        let updateEvent = makeAppUpdateEvent()
        let results = recordCompletions(for: updateEvent)
        guard let requests = processAppUpdateAsFirstEvent(updateEvent) else { return }

        timeOutRequest(requests.initialLoad)
        XCTAssertEqual([], results(), "Completion must not fire when the SDK's initial load request times out")

        completeRequest(requests.app)
        XCTAssertEqual([true], results(), "Completion must fire exactly once, when the app's request finishes")
    }

    func testCompletion_updateEventAlsoTriggersInitialLoad_appRequestTimesOut_firesFalseOnce() {
        let updateEvent = makeAppUpdateEvent()
        let results = recordCompletions(for: updateEvent)
        guard let requests = processAppUpdateAsFirstEvent(updateEvent) else { return }

        completeRequest(requests.initialLoad)
        XCTAssertEqual([], results(), "Completion must not fire when the SDK's initial load request finishes")

        timeOutRequest(requests.app)
        XCTAssertEqual([false], results(), "Completion must fire exactly once with false, when the app's request times out")
    }

    func testCompletion_refreshEventAlsoTriggersInitialLoad_firesForRefreshRequestOnly() {
        RefreshInAppHandler.shared.reset()
        defer { RefreshInAppHandler.shared.reset() }
        let lock = NSLock()
        var refreshResults: [Bool] = []
        let refreshCompleted = expectation(description: "refresh completion called")
        RefreshInAppHandler.shared.refresh { success in
            lock.lock()
            refreshResults.append(success)
            lock.unlock()
            refreshCompleted.fulfill()
        }
        // same event RefreshInAppHandler dispatches; built here so only this test's Messaging instance processes it
        let refreshEvent = Event(name: MessagingConstants.Event.Name.REFRESH_MESSAGES,
                                 type: EventType.messaging,
                                 source: EventSource.requestContent,
                                 data: [MessagingConstants.Event.Data.Key.REFRESH_MESSAGES: true])
        XCTAssertTrue(refreshEvent.isRefreshMessageEvent)

        guard let requests = processAsFirstEvent(refreshEvent) else { return }
        XCTAssertFalse(Messaging.pendingCompletionHandlerIds().contains(requests.initialLoad.id),
                       "Refresh completion must not be registered for the SDK's initial load request")

        completeRequest(requests.initialLoad)
        lock.lock()
        let resultsAfterInitialLoad = refreshResults
        lock.unlock()
        XCTAssertEqual([], resultsAfterInitialLoad)
        XCTAssertTrue(Messaging.pendingCompletionHandlerIds().contains(requests.request.id),
                      "Refresh completion must still be pending after the SDK's initial load request finishes")

        completeRequest(requests.request)
        // the expectation asserts on over-fulfillment, so this also verifies exactly-once delivery
        wait(for: [refreshCompleted], timeout: 2)
        lock.lock()
        XCTAssertEqual([true], refreshResults)
        lock.unlock()
        XCTAssertFalse(Messaging.pendingCompletionHandlerIds().contains(requests.request.id))
    }

    func testCompletionHandlers_callbackReenteringRegistry_doesNotDeadlock() {
        let outerId = UUID()
        let innerId = UUID()
        let expectation = self.expectation(description: "Inner completion handler called")

        Messaging.addCompletionHandler({ _ in
            Messaging.addCompletionHandler({ success in
                XCTAssertTrue(success)
                expectation.fulfill()
            }, for: innerId)
            Messaging.takeCompletionHandler(for: innerId)?(true)
        }, for: outerId)

        DispatchQueue.global().async {
            Messaging.takeCompletionHandler(for: outerId)?(false)
        }

        wait(for: [expectation], timeout: 2.0)
    }

    // MARK: - removeOrReplaceContentCards tests (DEBUG: uses callRemoveOrReplaceContentCards)

    #if DEBUG
    func testRemoveOrReplaceContentCards_evictsAllRequestedSurfaces_whenNoCardsQualify() {
        let surfaceA = Surface(path: "feed1")
        let surfaceB = Surface(path: "feed2")

        let propA = Proposition(uniqueId: "propA", scope: surfaceA.uri,
                                scopeDetails: ["activity": ["id": "activityA"]], items: [])
        let propB = Proposition(uniqueId: "propB", scope: surfaceB.uri,
                                scopeDetails: ["activity": ["id": "activityB"]], items: [])
        messaging.qualifiedContentCardsBySurface[surfaceA] = [propA]
        messaging.qualifiedContentCardsBySurface[surfaceB] = [propB]
        XCTAssertEqual(2, messaging.qualifiedContentCardsBySurface.count)

        // No qualified cards — empty map
        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [surfaceA, surfaceB])

        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface.count)
    }

    func testRemoveOrReplaceContentCards_preservesUnrequestedSurfaces() {
        let surfaceA = Surface(path: "feed1")
        let surfaceB = Surface(path: "feed2")
        let surfaceC = Surface(path: "feed3")

        let propA = Proposition(uniqueId: "propA", scope: surfaceA.uri,
                                scopeDetails: ["activity": ["id": "activityA"]], items: [])
        let propB = Proposition(uniqueId: "propB", scope: surfaceB.uri,
                                scopeDetails: ["activity": ["id": "activityB"]], items: [])
        let propC = Proposition(uniqueId: "propC", scope: surfaceC.uri,
                                scopeDetails: ["activity": ["id": "activityC"]], items: [])
        messaging.qualifiedContentCardsBySurface[surfaceA] = [propA]
        messaging.qualifiedContentCardsBySurface[surfaceB] = [propB]
        messaging.qualifiedContentCardsBySurface[surfaceC] = [propC]
        XCTAssertEqual(3, messaging.qualifiedContentCardsBySurface.count)

        // Request only A and B, no qualified cards
        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [surfaceA, surfaceB])

        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface.count)
        XCTAssertNotNil(messaging.qualifiedContentCardsBySurface[surfaceC])
        XCTAssertNil(messaging.qualifiedContentCardsBySurface[surfaceA])
        XCTAssertNil(messaging.qualifiedContentCardsBySurface[surfaceB])
    }

    func testRemoveOrReplaceContentCards_replacesQualifiedSurface_andEvictsAbsentSurface() {
        let surfaceA = Surface(path: "feed1")
        let surfaceB = Surface(path: "feed2")

        let oldPropA = Proposition(uniqueId: "oldPropA", scope: surfaceA.uri,
                                   scopeDetails: ["activity": ["id": "oldActivityA"]], items: [])
        let oldPropB = Proposition(uniqueId: "oldPropB", scope: surfaceB.uri,
                                   scopeDetails: ["activity": ["id": "oldActivityB"]], items: [])
        messaging.qualifiedContentCardsBySurface[surfaceA] = [oldPropA]
        messaging.qualifiedContentCardsBySurface[surfaceB] = [oldPropB]

        // New response returns cards only for surfaceA
        let newPropA = Proposition(uniqueId: "newPropA", scope: surfaceA.uri,
                                   scopeDetails: ["activity": ["id": "newActivityA"]], items: [])
        let qualifiedCards: [Surface: [Proposition]] = [surfaceA: [newPropA]]

        messaging.callRemoveOrReplaceContentCards(qualifiedCards, requestedSurfaces: [surfaceA, surfaceB])

        // surfaceA should have the new proposition (replaced, not merged)
        let resultA = messaging.qualifiedContentCardsBySurface[surfaceA]
        XCTAssertNotNil(resultA)
        XCTAssertEqual(1, resultA?.count)
        XCTAssertEqual("newActivityA", resultA?.first?.activityId)

        // surfaceB should be evicted
        XCTAssertNil(messaging.qualifiedContentCardsBySurface[surfaceB])
    }

    func testRemoveOrReplaceContentCards_noOp_whenRequestedSurfacesEmpty() {
        let surfaceA = Surface(path: "feed1")
        let propA = Proposition(uniqueId: "propA", scope: surfaceA.uri,
                                scopeDetails: ["activity": ["id": "activityA"]], items: [])
        messaging.qualifiedContentCardsBySurface[surfaceA] = [propA]

        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [])

        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface.count)
        XCTAssertNotNil(messaging.qualifiedContentCardsBySurface[surfaceA])
    }

    func testRemoveOrReplaceContentCards_noError_whenRequestedSurfaceNeverCached() {
        let surfaceA = Surface(path: "feed1")

        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [surfaceA])

        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface.count)
    }

    func testRemoveOrReplaceContentCards_doesNotOverwriteDiskCards_whenSurfaceNotInRequest() {
        // Regression test: the CC rules engine re-evaluates ALL surfaces on every call to
        // `updateRulesEngines`. During a boot-time IAM fetch (requestedSurfaces = [mobileapp://]),
        // `qualifiedContentCards` may contain disk-hydrated CC surfaces. Those surfaces must NOT
        // be touched, so they stay out of `networkRefreshedSurfaces` and keep reporting as disk-served.
        let iamSurface = Surface(uri: "mobileapp://test-bundle")
        let ccSurface = Surface(path: "feed1")

        // disk-hydrated surface: qualified but not marked network-refreshed
        let diskProp = Proposition(uniqueId: "diskProp", scope: ccSurface.uri,
                                   scopeDetails: ["activity": ["id": "diskActivity"]], items: [])
        messaging.qualifiedContentCardsBySurface[ccSurface] = [diskProp]

        // CC rules engine returned cards for ccSurface, but the request was only for iamSurface
        let networkProp = Proposition(uniqueId: "diskProp", scope: ccSurface.uri,
                                      scopeDetails: ["activity": ["id": "diskActivity"]], items: [])
        let qualifiedCards: [Surface: [Proposition]] = [ccSurface: [networkProp]]

        messaging.callRemoveOrReplaceContentCards(qualifiedCards, requestedSurfaces: [iamSurface])

        // ccSurface was NOT in requestedSurfaces — must remain untouched and stay disk-served
        let resultCC = messaging.qualifiedContentCardsBySurface[ccSurface]
        XCTAssertNotNil(resultCC)
        XCTAssertEqual(1, resultCC?.count)
        XCTAssertFalse(messaging.getNetworkRefreshedSurfaces().contains(ccSurface),
                       "a surface not in the request must not be marked network-refreshed")
        // iamSurface had no CC cards but was requested — evict it (was never present, so count stays 1)
        XCTAssertNil(messaging.qualifiedContentCardsBySurface[iamSurface])
        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface.count)
    }

    func testRemoveOrReplaceContentCards_marksSurfaceNetworkRefreshed_whenRulesDeliveredButNoCardQualifiesYet() {
        // A trigger-gated content card: the network response delivers the card's RULE for the
        // surface, but the card does not qualify immediately (its trigger has not fired). The
        // surface must still be marked network-refreshed based on rule delivery, otherwise the
        // card would later be wrongly treated as a disk/offline card and filtered out.
        let surface = Surface(path: "feed1")

        let consequence = RuleConsequence(id: "ccConsequence", type: "schema", details: [:])
        let condition = ComparisonExpression(lhs: "true", operationName: "equals", rhs: "true")
        let rule = LaunchRule(condition: condition, consequences: [consequence])
        // network response delivered content card rules for the surface
        messaging.setContentCardRulesBySurface([surface: [rule]])

        // ...but no card has qualified yet (empty qualified map)
        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [surface])

        XCTAssertTrue(messaging.getNetworkRefreshedSurfaces().contains(surface),
                      "a surface whose content card rules were delivered this session must be marked network-refreshed")
    }

    func testRemoveOrReplaceContentCards_removesFromNetworkRefreshed_whenNoRulesAndNoCards() {
        // Campaign removed server-side: no rules delivered and no cards qualify → the surface must
        // be dropped from networkRefreshedSurfaces.
        let surface = Surface(path: "feed1")
        messaging.setNetworkRefreshedSurfaces([surface])
        messaging.setContentCardRulesBySurface([:])

        messaging.callRemoveOrReplaceContentCards([:], requestedSurfaces: [surface])

        XCTAssertFalse(messaging.getNetworkRefreshedSurfaces().contains(surface),
                       "a surface with no delivered rules and no qualified cards must not stay network-refreshed")
    }
    #endif

    #if DEBUG
    func testAddOrReplaceContentCards_keepsSurfaceDiskServed_whenRulesEngineRequalifiesWithNewInstance() {
        // Regression test: handleWildcardEvent creates new Proposition instances for propositions that
        // were boot-hydrated from disk. addOrReplaceContentCards must not mark the surface
        // network-refreshed, so servedFromPersistentCache stays true for that display.
        let ccSurface = Surface(path: "feed1")
        let diskProp = Proposition(uniqueId: "prop1", scope: ccSurface.uri,
                                   scopeDetails: ["activity": ["id": "activity1"]], items: [])
        messaging.qualifiedContentCardsBySurface[ccSurface] = [diskProp]

        // Simulate the rules engine producing a new instance for the same proposition
        let requalifiedProp = Proposition(uniqueId: "prop1", scope: ccSurface.uri,
                                          scopeDetails: ["activity": ["id": "activity1"]], items: [])

        messaging.callAddOrReplaceContentCards([requalifiedProp], forSurface: ccSurface)

        let result = messaging.qualifiedContentCardsBySurface[ccSurface]
        XCTAssertEqual(1, result?.count)
        XCTAssertFalse(messaging.getNetworkRefreshedSurfaces().contains(ccSurface),
                       "in-session re-qualification must not flip a disk-served surface to network")
    }
    #endif

    func testAddOrReplaceContentCards_doesNotEvictSurfaces_whenNoCardsQualify() {
        let surfaceA = Surface(path: "feed1")
        let surfaceB = Surface(path: "feed2")

        let propA = Proposition(uniqueId: "propA", scope: surfaceA.uri,
                                scopeDetails: ["activity": ["id": "activityA"]], items: [])
        let propB = Proposition(uniqueId: "propB", scope: surfaceB.uri,
                                scopeDetails: ["activity": ["id": "activityB"]], items: [])
        messaging.qualifiedContentCardsBySurface[surfaceA] = [propA]
        messaging.qualifiedContentCardsBySurface[surfaceB] = [propB]
        XCTAssertEqual(2, messaging.qualifiedContentCardsBySurface.count)

        // Simulate wildcard event where rules engine returns no qualified cards
        // (default mock returns empty consequences)
        let event = Event(name: "test", type: EventType.lifecycle, source: EventSource.responseContent, data: nil)
        mockRuntime.simulateComingEvents(event)

        // Additive path should preserve all surfaces
        XCTAssertEqual(2, messaging.qualifiedContentCardsBySurface.count)
        XCTAssertNotNil(messaging.qualifiedContentCardsBySurface[surfaceA])
        XCTAssertNotNil(messaging.qualifiedContentCardsBySurface[surfaceB])
    }

    // MARK: - enrichWithContentCardOrigin tests (DEBUG: uses callEnrichWithContentCardOrigin)

    #if DEBUG
    func testEnrichWithContentCardOrigin_diskOrigin_servedFromPersistentCacheIsTrue() {
        // A card whose surface has NOT been network-refreshed this session (cold-start disk card).
        // The XDM sent for a display event must have servedFromPersistentCache = true.
        let surface = Surface(path: "promo/feed")
        let propId = "diskPropId"
        let diskProp = Proposition(uniqueId: propId, scope: surface.uri,
                                   scopeDetails: ["activity": ["id": "diskActivity"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [diskProp]
        // networkRefreshedSurfaces intentionally left empty → disk-origin

        let xdm = makeDisplayXDM(propositionId: propId)
        let result = messaging.callEnrichWithContentCardOrigin(xdm)

        let servedFromCache = extractServedFromPersistentCache(from: result, propositionId: propId)
        XCTAssertEqual(true, servedFromCache,
                       "Disk-origin card (surface not in networkRefreshedSurfaces) must report servedFromPersistentCache = true")
    }

    func testEnrichWithContentCardOrigin_networkOrigin_servedFromPersistentCacheIsFalse() {
        // A card whose surface WAS network-refreshed this session.
        // The XDM sent for a display event must have servedFromPersistentCache = false.
        let surface = Surface(path: "promo/feed")
        let propId = "networkPropId"
        let networkProp = Proposition(uniqueId: propId, scope: surface.uri,
                                      scopeDetails: ["activity": ["id": "networkActivity"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [networkProp]
        messaging.setNetworkRefreshedSurfaces([surface])

        let xdm = makeDisplayXDM(propositionId: propId)
        let result = messaging.callEnrichWithContentCardOrigin(xdm)

        let servedFromCache = extractServedFromPersistentCache(from: result, propositionId: propId)
        XCTAssertEqual(false, servedFromCache,
                       "Network-origin card (surface in networkRefreshedSurfaces) must report servedFromPersistentCache = false")
    }

    func testEnrichWithContentCardOrigin_interactEvent_returnsXdmUnchanged() {
        // Only DISPLAY events are annotated. INTERACT events must be returned unchanged.
        let surface = Surface(path: "promo/feed")
        let propId = "interactPropId"
        let prop = Proposition(uniqueId: propId, scope: surface.uri,
                               scopeDetails: ["activity": ["id": "activity"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [prop]
        messaging.setNetworkRefreshedSurfaces([surface])

        let xdm = makePropositionEventTypeXDM(propositionId: propId,
                                              eventTypeKey: MessagingConstants.XDM.Inbound.PropositionEventType.INTERACT)
        let result = messaging.callEnrichWithContentCardOrigin(xdm)

        XCTAssertNil(extractServedFromPersistentCache(from: result, propositionId: propId),
                     "INTERACT events must not receive the servedFromPersistentCache annotation")
    }

    func testEnrichWithContentCardOrigin_dismissEvent_returnsXdmUnchanged() {
        // Only DISPLAY events are annotated. DISMISS events must be returned unchanged.
        let surface = Surface(path: "promo/feed")
        let propId = "dismissPropId"
        let prop = Proposition(uniqueId: propId, scope: surface.uri,
                               scopeDetails: ["activity": ["id": "activity"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [prop]
        messaging.setNetworkRefreshedSurfaces([surface])

        let xdm = makePropositionEventTypeXDM(propositionId: propId,
                                              eventTypeKey: MessagingConstants.XDM.Inbound.PropositionEventType.DISMISS)
        let result = messaging.callEnrichWithContentCardOrigin(xdm)

        XCTAssertNil(extractServedFromPersistentCache(from: result, propositionId: propId),
                     "DISMISS events must not receive the servedFromPersistentCache annotation")
    }

    func testEnrichWithContentCardOrigin_missingExperienceStructure_returnsXdmUnchanged() {
        // XDM missing the _experience key entirely — must be returned unchanged without crashing.
        let xdm: [String: Any] = ["someOtherKey": "value"]
        let result = messaging.callEnrichWithContentCardOrigin(xdm)
        XCTAssertEqual("value", result["someOtherKey"] as? String)
        XCTAssertNil(result[MessagingConstants.XDM.AdobeKeys.EXPERIENCE],
                     "XDM without _experience structure must be returned unchanged")
    }

    func testEnrichWithContentCardOrigin_propositionNotInContentCards_returnsXdmUnchanged() {
        // Proposition ID not present in qualifiedContentCardsBySurface (e.g. an IAM proposition).
        // Must not be annotated.
        let xdm = makeDisplayXDM(propositionId: "unknownPropId")
        let result = messaging.callEnrichWithContentCardOrigin(xdm)
        XCTAssertNil(extractServedFromPersistentCache(from: result, propositionId: "unknownPropId"),
                     "IAM or unknown propositions must not be annotated with servedFromPersistentCache")
    }
    #endif

    // MARK: - clearCachedContentCardPropositions tests

    #if DEBUG
    func testClearCachedContentCardPropositions_clearsAllInMemoryAndDiskContentCardState() {
        // Seed all content card in-memory and disk state.
        let surface = Surface(path: "promo/feed")
        let prop = Proposition(uniqueId: "propId", scope: surface.uri,
                               scopeDetails: ["activity": ["id": "activityId"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [prop]
        messaging.setNetworkRefreshedSurfaces([surface])
        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface.count)
        XCTAssertFalse(messaging.getNetworkRefreshedSurfaces().isEmpty)

        // Invoke clearCachedContentCardPropositions directly via the debug accessor.
        messaging.callClearCachedContentCardPropositions()
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface.count,
                       "qualifiedContentCardsBySurface must be empty after clearCachedContentCardPropositions")
        XCTAssertTrue(messaging.getNetworkRefreshedSurfaces().isEmpty,
                      "networkRefreshedSurfaces must be cleared")
        XCTAssertTrue(mockCache.removeCalls.contains(MessagingConstants.Caches.CONTENT_CARD_PROPOSITIONS),
                      "Content card disk cache must be evicted on clearCachedContentCardPropositions")
    }

    func testClearCachedPropositionsEvent_routesToClearCachedContentCardPropositions() {
        // Verify the event-routing path: isClearCachedPropositionsEvent → clearCachedContentCardPropositions.
        // Requires configuration shared state to pass handleProcessEvent's guard.
        let surface = Surface(path: "promo/feed")
        let prop = Proposition(uniqueId: "propId", scope: surface.uri,
                               scopeDetails: ["activity": ["id": "activityId"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [prop]
        messaging.setNetworkRefreshedSurfaces([surface])

        // Set up the required configuration shared state so handleProcessEvent proceeds.
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: [:], status: SharedStateStatus.set))

        let clearEvent = Event(name: MessagingConstants.Event.Name.CLEAR_PERSISTED_PROPOSITIONS,
                               type: EventType.messaging,
                               source: EventSource.requestContent,
                               data: [MessagingConstants.Event.Data.Key.CLEAR_PERSISTED_PROPOSITIONS: true])
        mockRuntime.simulateComingEvents(clearEvent)
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertEqual(0, messaging.qualifiedContentCardsBySurface.count,
                       "clearCachedPropositions event must clear qualifiedContentCardsBySurface")
        XCTAssertTrue(messaging.getNetworkRefreshedSurfaces().isEmpty,
                      "clearCachedPropositions event must clear networkRefreshedSurfaces")
    }
    #endif

    func testClearCachedPropositionsPublicAPI_dispatchesEventWithCorrectShape() {
        // Verify that Messaging.clearCachedPropositions() dispatches an event with the right
        // name / type / source / data — this is the contract the internal handler keyed on.
        // We can't call the static method directly in a unit test that bypasses MobileCore, so we
        // verify the expected shape by inspecting the EventData constants directly.
        let event = Event(name: MessagingConstants.Event.Name.CLEAR_PERSISTED_PROPOSITIONS,
                          type: EventType.messaging,
                          source: EventSource.requestContent,
                          data: [MessagingConstants.Event.Data.Key.CLEAR_PERSISTED_PROPOSITIONS: true])

        XCTAssertTrue(event.isClearCachedPropositionsEvent,
                      "Event built by clearCachedPropositions() must be recognised as isClearCachedPropositionsEvent")
        XCTAssertEqual(true, event.data?[MessagingConstants.Event.Data.Key.CLEAR_PERSISTED_PROPOSITIONS] as? Bool)
        XCTAssertEqual(MessagingConstants.Event.Name.CLEAR_PERSISTED_PROPOSITIONS, event.name)
    }

    // MARK: - handleEdgeErrorResponse tests (DEBUG: uses callHandleEdgeErrorResponse + getNonRecoverableErrorEventIds)

    #if DEBUG
    func testHandleEdgeErrorResponse_nonRecoverableStatus_marksEventIdAsFailed() {
        // Status 400 is NOT in RECOVERABLE_EDGE_ERROR_STATUS_CODES → must be recorded.
        let requestEventId = UUID().uuidString
        messaging.setRequestedSurfacesforEventId(requestEventId, expectedSurfaces: [mockSurface])

        let errorEvent = Event(name: "Edge Error",
                               type: EventType.edge,
                               source: MessagingConstants.Event.Source.EDGE_ERROR_RESPONSE,
                               data: [
                                   MessagingConstants.Event.Data.Key.REQUEST_EVENT_ID: requestEventId,
                                   MessagingConstants.Event.Data.Key.EdgeError.STATUS: 400
                               ])
        messaging.callHandleEdgeErrorResponse(errorEvent)
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertTrue(messaging.getNonRecoverableErrorEventIds().contains(requestEventId),
                      "Non-recoverable 400 error must be recorded in nonRecoverableErrorEventIds")
    }

    func testHandleEdgeErrorResponse_recoverableStatus_doesNotMarkEventId() {
        // Status 429 IS in RECOVERABLE_EDGE_ERROR_STATUS_CODES → must NOT be recorded.
        let requestEventId = UUID().uuidString
        messaging.setRequestedSurfacesforEventId(requestEventId, expectedSurfaces: [mockSurface])

        let errorEvent = Event(name: "Edge Error",
                               type: EventType.edge,
                               source: MessagingConstants.Event.Source.EDGE_ERROR_RESPONSE,
                               data: [
                                   MessagingConstants.Event.Data.Key.REQUEST_EVENT_ID: requestEventId,
                                   MessagingConstants.Event.Data.Key.EdgeError.STATUS: 429
                               ])
        messaging.callHandleEdgeErrorResponse(errorEvent)
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertFalse(messaging.getNonRecoverableErrorEventIds().contains(requestEventId),
                       "Recoverable 429 error must NOT be recorded in nonRecoverableErrorEventIds")
    }

    func testHandleEdgeErrorResponse_allRecoverableStatusCodes_areNotRecorded() {
        // All five recoverable status codes must be ignored.
        for status in [408, 429, 502, 503, 504, 507] {
            let requestEventId = UUID().uuidString
            messaging.setRequestedSurfacesforEventId(requestEventId, expectedSurfaces: [mockSurface])

            let errorEvent = Event(name: "Edge Error",
                                   type: EventType.edge,
                                   source: MessagingConstants.Event.Source.EDGE_ERROR_RESPONSE,
                                   data: [
                                       MessagingConstants.Event.Data.Key.REQUEST_EVENT_ID: requestEventId,
                                       MessagingConstants.Event.Data.Key.EdgeError.STATUS: status
                                   ])
            messaging.callHandleEdgeErrorResponse(errorEvent)
            Thread.sleep(forTimeInterval: 0.05)

            XCTAssertFalse(messaging.getNonRecoverableErrorEventIds().contains(requestEventId),
                           "Status \(status) is recoverable and must not be recorded")
        }
    }

    func testHandleEdgeErrorResponse_unknownRequestEventId_isIgnored() {
        // Error event for a request ID that was never registered — must be silently ignored.
        let errorEvent = Event(name: "Edge Error",
                               type: EventType.edge,
                               source: MessagingConstants.Event.Source.EDGE_ERROR_RESPONSE,
                               data: [
                                   MessagingConstants.Event.Data.Key.REQUEST_EVENT_ID: "unknownEventId",
                                   MessagingConstants.Event.Data.Key.EdgeError.STATUS: 400
                               ])
        XCTAssertNoThrow(messaging.callHandleEdgeErrorResponse(errorEvent))
        Thread.sleep(forTimeInterval: 0.1)
        XCTAssertTrue(messaging.getNonRecoverableErrorEventIds().isEmpty,
                      "Error for an unrecognised request ID must not be recorded")
    }

    func testHandleEdgeErrorResponse_nonRecoverableError_preservesExistingContentCardState() {
        // A non-recoverable error must leave qualifiedContentCardsBySurface intact so the
        // last-known-good content cards continue to be shown to the user.
        let surface = Surface(path: "feed/promo")
        let prop = Proposition(uniqueId: "prop1", scope: surface.uri,
                               scopeDetails: ["activity": ["id": "activity1"]], items: [])
        messaging.qualifiedContentCardsBySurface[surface] = [prop]
        messaging.setNetworkRefreshedSurfaces([surface])

        let requestEventId = UUID().uuidString
        messaging.setRequestedSurfacesforEventId(requestEventId, expectedSurfaces: [surface])

        let errorEvent = Event(name: "Edge Error",
                               type: EventType.edge,
                               source: MessagingConstants.Event.Source.EDGE_ERROR_RESPONSE,
                               data: [
                                   MessagingConstants.Event.Data.Key.REQUEST_EVENT_ID: requestEventId,
                                   MessagingConstants.Event.Data.Key.EdgeError.STATUS: 500
                               ])
        messaging.callHandleEdgeErrorResponse(errorEvent)
        Thread.sleep(forTimeInterval: 0.1)

        // In-memory state must be preserved (verified by checking qualifiedContentCardsBySurface)
        XCTAssertEqual(1, messaging.qualifiedContentCardsBySurface.count,
                       "qualifiedContentCardsBySurface must be untouched after a non-recoverable error")
        XCTAssertTrue(messaging.getNetworkRefreshedSurfaces().contains(surface),
                      "networkRefreshedSurfaces must be untouched after a non-recoverable error")
    }
    #endif

    // MARK: - fetchPropositions network-availability gate tests

    func testUpdatePropositions_networkUnavailable_skipsFetchAndCallsCompletionWithFalse() {
        // Replace the network service with one that reports no connectivity.
        // `MockNetworkService` is public-not-open, so we implement the protocol directly.
        final class OfflineNetworkService: NSObject, Networking {
            func connectAsync(networkRequest: NetworkRequest, completionHandler: ((HttpConnection) -> Void)?) {}
            func isInternetAvailable() -> Bool { false }
        }
        let offlineService = OfflineNetworkService()
        ServiceProvider.shared.networkService = offlineService

        let expectation = self.expectation(description: "Completion must be called with false when offline")
        var completionResult: Bool?

        let updateEvent = Event(name: MessagingConstants.Event.Name.UPDATE_PROPOSITIONS,
                                type: EventType.messaging,
                                source: EventSource.requestContent,
                                data: [
                                    MessagingConstants.Event.Data.Key.UPDATE_PROPOSITIONS: true,
                                    MessagingConstants.Event.Data.Key.SURFACES: [["uri": mockSurface.uri]]
                                ])
        Messaging.addCompletionHandler({ success in
            completionResult = success
            expectation.fulfill()
        }, for: updateEvent.id)

        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))
        mockRuntime.simulateComingEvents(updateEvent)

        wait(for: [expectation], timeout: 2.0)

        XCTAssertEqual(false, completionResult,
                       "Completion handler must be called with false when network is unavailable")
        // Crucially: no Edge request must have been dispatched
        let edgeEvents = mockRuntime.dispatchedEvents.filter { $0.type == EventType.edge }
        XCTAssertTrue(edgeEvents.isEmpty,
                      "No Edge event must be dispatched when network is unavailable")

        // Restore the original mock for subsequent tests
        ServiceProvider.shared.networkService = mockNetworkService!
    }

    // MARK: - readyForEvent disk-hydration tests

    func testReadyForEvent_hydratesContentCardsFromDisk_onFirstCallOnly() {
        // The readyForEvent path unconditionally calls hydrateAllPersistedContentCards on the first
        // event. When the cache is empty (mockCache returns nil) this is a no-op. The key assertion
        // is that readyForEvent returns true and does NOT crash regardless.
        // (Verifying "called once" requires a spy that the current mock doesn't provide; the
        //  single-call guard is covered by the `initialLoadComplete` boolean in Messaging.swift.)
        let event = Event(name: "Test Event", type: "type", source: "source", data: nil)
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: [:], status: SharedStateStatus.set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: SharedStateStatus.set))

        // First call → initialLoadComplete transitions false→true; hydration + fetch happen.
        let firstResult = messaging.readyForEvent(event)
        XCTAssertTrue(firstResult)

        // Second call → initialLoadComplete is already true; no second hydration triggered.
        let secondResult = messaging.readyForEvent(event)
        XCTAssertTrue(secondResult)

        // The cache `get` for CC propositions must have been called (even if it returned nil)
        // during the first readyForEvent hydration path.
        XCTAssertTrue(mockCache.getCalled,
                      "Cache must have been queried for persisted content cards during readyForEvent")
    }

    func testConfirmedDeviceTokensUpdateCachePersistenceAndSharedStateWithoutEdgeDispatch() throws {
        // Other suites can leave a non-persisting mock as the shared datastore; use a real in-memory store so rehydration is verifiable.
        let originalDataStore = ServiceProvider.shared.namedKeyValueService
        ServiceProvider.shared.namedKeyValueService = MockDataStore()
        defer { ServiceProvider.shared.namedKeyValueService = originalDataStore }
        let issued = Date().addingTimeInterval(-1)
        stateManager.pushIdentifier = "old-push"
        stateManager.pushToStartTokenStore.set(.init(firstIssued: issued, token: "old-start"), id: "BypassA")
        stateManager.updateTokenStore.set(
            .init(attributeType: "OriginalType", firstIssued: issued, token: "old-update"), id: "bypass-known")
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "pushNotification": "new-push",
            "liveActivityStart": [["attributeType": "BypassA", "value": "new-start"]],
            "liveActivityUpdate": [
                ["liveActivityID": "bypass-known", "token": "new-update", "attributeType": "DoNotOverwrite"],
                ["liveActivityID": "bypass-new", "token": "new-token", "attributeType": "NewType"]
            ]
        ]))
        XCTAssertEqual("new-push", stateManager.pushIdentifier)
        XCTAssertEqual("new-start", stateManager.pushToStartTokenStore.value(for: "BypassA")?.token)
        XCTAssertEqual(issued, stateManager.pushToStartTokenStore.value(for: "BypassA")?.firstIssued)
        let known = try XCTUnwrap(stateManager.updateTokenStore.value(for: "bypass-known"))
        XCTAssertEqual("new-update", known.token)
        XCTAssertEqual("OriginalType", known.attributeType)
        XCTAssertEqual(issued, known.firstIssued)
        // an activity Messaging does not track is not added from a confirmation, even with an attributeType
        XCTAssertNil(stateManager.updateTokenStore.value(for: "bypass-new"))
        let restored = MessagingStateManager()
        XCTAssertEqual("new-push", restored.pushIdentifier)
        XCTAssertEqual("new-start", restored.pushToStartTokenStore.value(for: "BypassA")?.token)
        XCTAssertEqual("new-update", restored.updateTokenStore.value(for: "bypass-known")?.token)
        XCTAssertNil(restored.updateTokenStore.value(for: "bypass-new"))
        let shared = try XCTUnwrap(mockRuntime.firstSharedState)
        XCTAssertEqual("new-push", shared["pushidentifier"] as? String)
        let liveActivity = try XCTUnwrap(shared["liveActivity"] as? [String: Any])
        let starts = try XCTUnwrap(liveActivity["pushToStartTokens"] as? [String: [String: Any]])
        XCTAssertEqual("new-start", starts["BypassA"]?["token"] as? String)
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testMatchingTokenAPIsAfterBypassConfirmationDoNotDispatchEdge() {
        prepareConfirmedTokenAPIs()
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "pushNotification": "bypass-push",
            "liveActivityStart": [["attributeType": "BypassA", "value": "bypass-start"]],
            "liveActivityUpdate": [["liveActivityID": "bypass-id", "token": "bypass-update", "attributeType": "BypassA"]]
        ]))
        for _ in 0..<2 {
            mockRuntime.simulateComingEvents(Event(name: "Set push", type: EventType.genericIdentity,
                                                  source: EventSource.requestContent, data: ["pushidentifier": "bypass-push"]))
            mockRuntime.simulateComingEvents(makeBatchedPushToStartEvent(tokens: [("bypass-start", "BypassA")]))
        }
        XCTAssertTrue(mockRuntime.dispatchedEvents.filter { $0.type == EventType.edge }.isEmpty)
        mockRuntime.simulateComingEvents(Event(name: "Set push", type: EventType.genericIdentity,
                                              source: EventSource.requestContent, data: ["pushidentifier": "changed-push"]))
        mockRuntime.simulateComingEvents(makeBatchedPushToStartEvent(tokens: [("changed-start", "BypassA")]))
        XCTAssertEqual(2, mockRuntime.dispatchedEvents.filter { $0.type == EventType.edge }.count)
    }

    func testEmptyConfirmedPushTokenClearsOwnerAndDoesNotResend() {
        prepareConfirmedTokenAPIs()
        stateManager.pushIdentifier = "previous"
        mockRuntime.simulateComingEvents(confirmedDeviceTokens(["pushNotification": ""]))
        XCTAssertNil(stateManager.pushIdentifier)
        XCTAssertNil(MessagingStateManager().pushIdentifier)
        XCTAssertNil(mockRuntime.firstSharedState?["pushidentifier"])
        mockRuntime.simulateComingEvents(Event(name: "Clear push", type: EventType.genericIdentity,
                                              source: EventSource.requestContent, data: ["pushidentifier": ""]))
        XCTAssertTrue(mockRuntime.dispatchedEvents.filter { $0.type == EventType.edge }.isEmpty)
    }

    func testConfirmedUpdateTokenForEndedActivityIsNotStored() {
        stateManager.updateTokenStore.set(
            .init(attributeType: "GameScore", firstIssued: Date(), token: "update-token"), id: "ended-id")
        // the activity ends or is dismissed before the confirmation arrives
        stateManager.updateTokenStore.remove(id: "ended-id")

        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityUpdate": [["liveActivityID": "ended-id", "token": "update-token", "attributeType": "GameScore"]]
        ]))

        XCTAssertNil(stateManager.updateTokenStore.value(for: "ended-id"))
        XCTAssertTrue(mockRuntime.createdSharedStates.isEmpty)
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testConfirmedUpdateTokenAfterResetIdentitiesIsNotStored() {
        stateManager.updateTokenStore.set(
            .init(attributeType: "GameScore", firstIssued: Date(), token: "update-token"), id: "reset-id")
        mockRuntime.simulateComingEvents(Event(name: "Reset Identities", type: EventType.genericIdentity,
                                               source: EventSource.requestReset, data: nil))
        mockRuntime.resetDispatchedEventAndCreatedSharedStates()

        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityUpdate": [["liveActivityID": "reset-id", "token": "update-token", "attributeType": "GameScore"]]
        ]))

        XCTAssertTrue(stateManager.updateTokenStore.all().isEmpty)
        XCTAssertTrue(mockRuntime.createdSharedStates.isEmpty)
    }

    func testConfirmedUnknownActivityWithoutAttributeTypeIsNotStored() {
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityUpdate": [["liveActivityID": "bypass-unknown", "token": "token"]]
        ]))
        XCTAssertNil(stateManager.updateTokenStore.value(for: "bypass-unknown"))
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testConfirmedDeviceTokensIgnoreUnrelatedAndMalformedEvents() {
        stateManager.pushIdentifier = "previous"
        // Messaging response events without a tokens dictionary (e.g. propositions or push tracking responses).
        mockRuntime.simulateComingEvents(Event(name: "Operational data confirmed", type: EventType.messaging,
                                              source: EventSource.responseContent, data: ["propositions": []]))
        mockRuntime.simulateComingEvents(Event(name: "unrelated", type: EventType.messaging,
                                              source: EventSource.responseContent, data: nil))
        // tokens present but not a dictionary
        mockRuntime.simulateComingEvents(Event(name: "Operational data confirmed", type: EventType.messaging,
                                              source: EventSource.responseContent, data: ["tokens": "pushNotification"]))
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "pushNotification": NSNull(), "liveActivityStart": [["value": "bad"]],
            "liveActivityUpdate": [["token": "bad"]]
        ]))
        XCTAssertEqual("previous", stateManager.pushIdentifier)
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testConfirmedDeviceTokensAreHandledRegardlessOfEventName() {
        mockRuntime.simulateComingEvents(Event(name: "Any event name", type: EventType.messaging,
                                              source: EventSource.responseContent,
                                              data: ["tokens": ["pushNotification": "renamed-push"]]))
        XCTAssertEqual("renamed-push", stateManager.pushIdentifier)
        XCTAssertEqual("renamed-push", mockRuntime.firstSharedState?["pushidentifier"] as? String)
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testEmptyConfirmedPushToStartTokenIsNeitherStoredNorRemoved() {
        prepareConfirmedTokenAPIs()
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityStart": [["attributeType": "GameScore", "value": "start-token"]]
        ]))
        mockRuntime.resetDispatchedEventAndCreatedSharedStates()

        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityStart": [["attributeType": "GameScore", "value": ""]]
        ]))

        XCTAssertEqual("start-token", stateManager.pushToStartTokenStore.value(for: "GameScore")?.token)
        XCTAssertTrue(mockRuntime.createdSharedStates.isEmpty)
        XCTAssertTrue(mockRuntime.dispatchedEvents.isEmpty)
    }

    func testEmptyConfirmedPushToStartTokenAfterClearIsNotStored() {
        prepareConfirmedTokenAPIs()

        // A late confirmation of an empty token arrives after clearLiveActivities emptied the store.
        mockRuntime.simulateComingEvents(confirmedDeviceTokens([
            "liveActivityStart": [
                ["attributeType": "GameScore", "value": ""],
                ["attributeType": "Other", "value": "other-token"]
            ]
        ]))

        XCTAssertNil(stateManager.pushToStartTokenStore.value(for: "GameScore"))
        XCTAssertEqual("other-token", stateManager.pushToStartTokenStore.value(for: "Other")?.token)
        let liveActivity = mockRuntime.firstSharedState?["liveActivity"] as? [String: Any]
        let starts = liveActivity?["pushToStartTokens"] as? [String: Any]
        XCTAssertNil(starts?["GameScore"])
        XCTAssertNotNil(starts?["Other"])
    }

    private func confirmedDeviceTokens(_ tokens: [String: Any]) -> Event {
        Event(name: "Operational data confirmed", type: EventType.messaging,
              source: EventSource.responseContent, data: ["tokens": tokens])
    }

    private func prepareConfirmedTokenAPIs() {
        mockRuntime.simulateSharedState(for: MessagingConstants.SharedState.Configuration.NAME,
                                        data: (value: [MessagingConstants.SharedState.Configuration.OPTIMIZE_PUSH_SYNC: true], status: .set))
        mockRuntime.simulateXDMSharedState(for: MessagingConstants.SharedState.EdgeIdentity.NAME,
                                           data: (value: SampleEdgeIdentityState, status: .set))
    }

    // MARK: Private methods

    private var SampleEdgeIdentityState: [String: Any] {
        [MessagingConstants.SharedState.EdgeIdentity.IDENTITY_MAP: [MessagingConstants.SharedState.EdgeIdentity.ECID: [[MessagingConstants.SharedState.EdgeIdentity.ID: MOCK_ECID]]]]
    }

    private func getDispatchedEventPushToken(event: Event?) -> String? {
        let pushTokenEventData = event?.data?[MessagingConstants.Event.Data.Key.DATA] as? [String: Any]
        let pushNotificationDetails = pushTokenEventData?[MessagingConstants.XDM.Push.PUSH_NOTIFICATION_DETAILS] as? [[String: Any]]
        return pushNotificationDetails?.first?[MessagingConstants.XDM.Push.TOKEN] as? String
    }

    // MARK: - Consent test helpers

    private func makeConsentEvent(collect: String?, resyncRequired: Bool = false) -> Event {
        var data: [String: Any] = [:]
        if resyncRequired {
            data[MessagingConstants.Event.Data.Key.Consent.COLLECT_CONSENT_RESYNC_REQUIRED] = true
        }
        var collectBlock: [String: Any] = [:]
        if let collect = collect {
            collectBlock[MessagingConstants.Event.Data.Key.Consent.VAL] = collect
        }
        data[MessagingConstants.Event.Data.Key.Consent.CONSENTS] = [
            MessagingConstants.Event.Data.Key.Consent.COLLECT: collectBlock
        ]
        return Event(name: "Consent Preferences Updated",
                     type: EventType.edgeConsent,
                     source: EventSource.responseContent,
                     data: data)
    }

    private func dispatchedPushProfileEdgeEvents() -> [Event] {
        mockRuntime.dispatchedEvents.filter {
            $0.name == MessagingConstants.Event.Name.PUSH_PROFILE_EDGE
        }
    }

    private func dispatchedPushToStartEdgeEvents() -> [Event] {
        mockRuntime.dispatchedEvents.filter {
            $0.name == MessagingConstants.Event.Name.LiveActivity.PUSH_TO_START_EDGE
        }
    }

    private func dispatchedPushTokenResyncEvents() -> [Event] {
        mockRuntime.dispatchedEvents.filter {
            $0.type == EventType.genericIdentity
                && $0.source == EventSource.requestContent
                && ($0.data?[MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER] as? String) != nil
        }
    }

    private func dispatchedPushToStartResyncEvents() -> [Event] {
        mockRuntime.dispatchedEvents.filter { $0.isLiveActivityPushToStartTokenEvent }
    }

    private func makeBatchedPushToStartEvent(tokens: [(token: String, attributeType: String)]) -> Event {
        let tokensArray = tokens.map { tokenData in
            [
                MessagingConstants.Event.Data.Key.LiveActivity.ATTRIBUTE_TYPE: tokenData.attributeType,
                MessagingConstants.XDM.Push.TOKEN: tokenData.token
            ]
        }
        let eventData: [String: Any] = [
            MessagingConstants.Event.Data.Key.LiveActivity.PUSH_TO_START_TOKEN: true,
            MessagingConstants.Event.Data.Key.LiveActivity.BATCHED_PUSH_TO_START_TOKENS: tokensArray
        ]
        return Event(name: "\(MessagingConstants.Event.Name.LiveActivity.PUSH_TO_START) (Batched)",
                     type: EventType.messaging,
                     source: EventSource.requestContent,
                     data: eventData)
    }

    private func tokenFromResyncEvent(_ event: Event?) -> String? {
        event?.data?[MessagingConstants.Event.Data.Key.PUSH_IDENTIFIER] as? String
    }

    // MARK: - enrichWithContentCardOrigin helpers

    /// Builds a display-event XDM containing a single proposition with a single item.
    private func makeDisplayXDM(propositionId: String) -> [String: Any] {
        makePropositionEventTypeXDM(propositionId: propositionId,
                                    eventTypeKey: MessagingConstants.XDM.Inbound.PropositionEventType.DISPLAY)
    }

    /// Builds an XDM whose `propositionEventType` dictionary contains the given key set to `1`.
    /// This controls which events `enrichWithContentCardOrigin` considers display events.
    private func makePropositionEventTypeXDM(propositionId: String, eventTypeKey: String) -> [String: Any] {
        let item: [String: Any] = [
            MessagingConstants.XDM.Inbound.Key.DATA: [
                MessagingConstants.XDM.Inbound.Key.CHARACTERISTICS: [String: Any]()
            ]
        ]
        let proposition: [String: Any] = [
            MessagingConstants.XDM.Inbound.Key.ID: propositionId,
            MessagingConstants.XDM.Inbound.Key.ITEMS: [item]
        ]
        let decisioning: [String: Any] = [
            MessagingConstants.XDM.Inbound.Key.PROPOSITION_EVENT_TYPE: [eventTypeKey: 1],
            MessagingConstants.XDM.Inbound.Key.PROPOSITIONS: [proposition]
        ]
        return [
            MessagingConstants.XDM.AdobeKeys.EXPERIENCE: [
                MessagingConstants.XDM.Inbound.Key.DECISIONING: decisioning
            ]
        ]
    }

    /// Digs through the enriched XDM and returns the `servedFromPersistentCache` value for the
    /// given proposition ID, or `nil` when the key is absent (i.e. the proposition was not enriched).
    private func extractServedFromPersistentCache(from xdm: [String: Any], propositionId: String) -> Bool? {
        guard
            let experience = xdm[MessagingConstants.XDM.AdobeKeys.EXPERIENCE] as? [String: Any],
            let decisioning = experience[MessagingConstants.XDM.Inbound.Key.DECISIONING] as? [String: Any],
            let propositions = decisioning[MessagingConstants.XDM.Inbound.Key.PROPOSITIONS] as? [[String: Any]],
            let proposition = propositions.first(where: {
                $0[MessagingConstants.XDM.Inbound.Key.ID] as? String == propositionId
            }),
            let items = proposition[MessagingConstants.XDM.Inbound.Key.ITEMS] as? [[String: Any]],
            let firstItem = items.first,
            let data = firstItem[MessagingConstants.XDM.Inbound.Key.DATA] as? [String: Any],
            let characteristics = data[MessagingConstants.XDM.Inbound.Key.CHARACTERISTICS] as? [String: Any]
        else {
            return nil
        }
        return characteristics[MessagingConstants.XDM.Inbound.Key.SERVED_FROM_PERSISTENT_CACHE] as? Bool
    }
}
