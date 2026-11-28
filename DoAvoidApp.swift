//
//  DoAvoidApp.swift
//  DoAvoid
//
//  Created by Jim Harvey on 1/30/26.
//

import Foundation
import SwiftUI

@main
struct DoAvoidApp: App {
    @StateObject private var store: DoAvoidStore

    init() {
        #if DEBUG && targetEnvironment(simulator)
        if let fixture = ProcessInfo.processInfo.environment["DOAVOID_UI_TEST_HISTORY"] {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try Data(fixture.utf8).write(to: directory.appendingPathComponent("doavoid.json"), options: .atomic)
            } catch {
                fatalError("Unable to prepare isolated UI test history: \(error)")
            }
            _store = StateObject(wrappedValue: DoAvoidStore(persistence: PersistenceStore(baseDirectory: directory)))
            return
        }
        #endif
        _store = StateObject(wrappedValue: DoAvoidStore())
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
        }
    }
}
