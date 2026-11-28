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
    #if DOAVOID_LAB && targetEnvironment(simulator)
    private let timelapseDays: Int?
    #endif
    @StateObject private var store: DoAvoidStore

    init() {
        #if DOAVOID_LAB && targetEnvironment(simulator)
        timelapseDays = ProcessInfo.processInfo.environment["DOAVOID_TIMELAPSE_DAYS"].flatMap(Int.init)
        if timelapseDays != nil {
            let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            _store = StateObject(wrappedValue: DoAvoidStore(persistence: PersistenceStore(baseDirectory: scratch)))
            return
        }
        #endif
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
            #if DOAVOID_LAB && targetEnvironment(simulator)
            if let days = timelapseDays {
                Text("Exporting progression time-lapse…").task {
                    let root = URL.documentsDirectory.appendingPathComponent("ProgressionTimelapse")
                    do {
                        try ProgressionTimelapse.run(days: days, output: root)
                    } catch {
                        try? String(describing: error).write(to: root.appendingPathComponent("error"),
                                                            atomically: true, encoding: .utf8)
                    }
                }
            } else {
                ContentView(store: store)
            }
            #else
            ContentView(store: store)
            #endif
        }
    }
}
