//
//  ContentView.swift
//  DoAvoid
//
//  Created by Jim Harvey on 1/30/26.
//

import SwiftUI
#if os(iOS)
import UIKit
#endif

enum AppMode {
    case field          // normal portrait
    case create
}

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var store: DoAvoidStore

    @State private var appMode: AppMode = .field
    @State private var fieldFilter: FieldFilter = .all
    @State private var newItemKind: DoAvoidKind = .doItem
    @State private var fieldTipIndex = 0
    @State private var historyZoom = 1.0
    @State private var historyPosition: CGPoint?
    @State private var historyKind: DoAvoidKind = .doItem
    @State private var historyDrafts: [HistoryDate: HistoryDraft] = [:]
    @State private var showsFieldSettings = false
    @State private var showsArchive = false
    @State private var details: DoAvoidItem?
    private var indicators = FieldIndicatorSettings()
    #if DOAVOID_LAB
    @State private var showsLab = ProcessInfo.processInfo.arguments.contains("--progression-lab")
    #endif

    init(store: DoAvoidStore) {
        self.store = store
    }

    var isLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        Group {
            if let loadError = store.loadError {
                VStack(spacing: 16) {
                    Text("Saved History Unavailable")
                        .font(.headline)
                    Text(loadError)
                        .multilineTextAlignment(.center)
                    Button("Retry Loading History") { store.reload() }
                }
                .padding()
            } else {
                mainContent
            }
        }
        #if DOAVOID_LAB
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Text("Dev")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Progression Lab") { showsLab = true }
                    .padding(.vertical, 8)
            }
            .padding(.horizontal)
            .background(.regularMaterial)
        }
        .sheet(isPresented: $showsLab) { ProgressionLab() }
        #endif
        .sheet(isPresented: $showsFieldSettings) {
            NavigationStack {
                Form {
                    Section {
                        Picker("Field appearance", selection: Binding(
                            get: { indicators.appearance }, set: { indicators.appearance = $0 }
                        )) {
                            ForEach(FieldAppearance.allCases, id: \.self) { appearance in
                                Text(appearance.rawValue).tag(appearance)
                            }
                        }
                        .accessibilityIdentifier("field.appearance")
                        Toggle("DO / AVOID labels", isOn: Binding(
                            get: { indicators.showsTypeLabels }, set: { indicators.showsTypeLabels = $0 }
                        ))
                        Toggle("Progression clocks", isOn: Binding(
                            get: { indicators.showsClocks }, set: { indicators.showsClocks = $0 }
                        ))
                        Toggle("Provisional avoidance", isOn: Binding(
                            get: { indicators.showsProvisional }, set: { indicators.showsProvisional = $0 }
                        ))
                        Toggle("Show help in Field with one item", isOn: Binding(
                            get: { indicators.showsHelp }, set: { indicators.showsHelp = $0 }
                        ))
                    } footer: {
                        Text("Clocks estimate successful days to the next level. A dotted ring includes provisional avoidance. A dash means completion is waiting for confirmation.")
                    }
                    AppInformationSection()
                }
                .navigationTitle("Field display")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showsFieldSettings = false }
                    }
                }
            }
        }
        .sheet(item: $details) { item in
            NavigationStack {
                ItemDetailsView(store: store, itemID: item.id)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { details = nil }.tint(ItemPresentationTheme(kind: item.kind, colorScheme: colorScheme).ink) }
                    }
            }
        }
        .sheet(isPresented: $showsArchive) {
            NavigationStack {
                ItemArchiveView(store: store)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showsArchive = false } }
                    }
            }
        }
        .alert(item: $store.notice) { notice in
            switch notice {
            case .recovered:
                return Alert(
                    title: Text("History Restored"),
                    message: Text(notice.message),
                    dismissButton: .default(Text("OK"))
                )
            case .saveFailed:
                return Alert(
                    title: Text("Couldn’t Save"),
                    message: Text(notice.message),
                    primaryButton: .default(Text("OK")),
                    secondaryButton: .default(Text("Reload History"), action: store.reload)
                )
            }
        }
        .onAppear { if scenePhase == .active { store.foreground() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { store.foreground() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            if scenePhase == .active { store.civilDayChanged() } else { store.refreshToday() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            if scenePhase == .active { store.civilDayChanged() } else { store.refreshToday() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            if scenePhase == .active { store.civilDayChanged() } else { store.refreshToday() }
        }
    }

    @ViewBuilder private var mainContent: some View {
        if isLandscape {
            TimelineView(store: store, appearance: indicators.appearance, kind: $historyKind, drafts: $historyDrafts, zoom: $historyZoom, savedPosition: $historyPosition)
        } else {
            switch appMode {
            case .field:
                FieldView(items: store.items, day: store.today, filter: $fieldFilter, tipIndex: $fieldTipIndex,
                          display: indicators.display, onAdd: openCreate,
                          onDisplaySettings: { showsFieldSettings = true },
                          onArchive: { showsArchive = true },
                          onDetails: { id in details = store.items.first { $0.id == id } }) { id in
                    if store.toggleToday(for: id), indicators.appearance == .glass || store.items.first(where: { $0.id == id })?.supportsDailyCompletions == true {
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                }
            case .create:
                CreateItemView(store: store, onDone: closeCreate, kind: $newItemKind)
            }
        }
    }

    func openCreate() {
        withAnimation(.spring()) {
            newItemKind = fieldFilter == .avoids ? .avoidItem : .doItem
            appMode = .create
        }
        triggerDismissHaptic()
    }

    func closeCreate() {
        withAnimation(.spring()) {
            appMode = .field
        }
        triggerDismissHaptic()
    }

    func dismissKeyboard() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    func triggerDismissHaptic() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        #endif
    }
}

#Preview {
    ContentView(store: DoAvoidStore())
}


struct AppBuildInformation {
    let name: String
    let version: String
    let build: String
    let designation: String
    let source: String

    init(bundleIdentifier: String?, version: String?, build: String?, sourceFile: String?) {
        let isDev = bundleIdentifier == "com.jimharvey.DoAvoid.dev"
        name = isDev ? "Do/Avoid Dev" : "Do/Avoid"
        designation = isDev ? "Development" : "Production"
        self.version = version ?? "Unavailable"
        self.build = build ?? "Unavailable"
        let fields = sourceFile?.components(separatedBy: "\n") ?? []
        let commit = fields.first ?? ""
        let valid = commit.count == 40 && commit.allSatisfy(\.isHexDigit)
        switch fields.dropFirst().first {
        case "clean" where valid: source = String(commit.prefix(8))
        case "dirty" where valid: source = "\(commit.prefix(8)) · modified working tree"
        case "changed": source = "Source changed during build"
        default: source = "Unavailable"
        }
    }

    init(bundle: Bundle) {
        let source = bundle.url(forResource: "SourceBuild", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        self.init(bundleIdentifier: bundle.bundleIdentifier,
                  version: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                  build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, sourceFile: source)
    }

    var report: String {
        "\(name) · \(designation)\nVersion \(version)\nCommit \(source)\nBuild \(build)"
    }
}

private struct AppInformationSection: View {
    private let info = AppBuildInformation(bundle: .main)
    @State private var copied = false

    var body: some View {
        Section("About") {
            Text(info.name).font(.headline)
            LabeledContent("Edition", value: info.designation)
            LabeledContent("Version", value: info.version)
            LabeledContent("Commit", value: info.source)
            LabeledContent("Build", value: info.build)
            Button(copied ? "Version details copied" : "Copy version details") {
                UIPasteboard.general.string = info.report
                copied = true
            }
        }
    }
}
