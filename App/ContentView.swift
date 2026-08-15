import SwiftUI
import ReplayKit
import UserNotifications

// MARK: - System-Broadcast-Button (öffnet den iOS-Broadcast-Picker)

struct BroadcastPickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
        picker.preferredExtension = AppConstants.broadcastExtensionBundleId
        picker.showsMicrophoneButton = false
        // Den nativen Button einfärben, damit er sichtbar ist
        if let button = picker.subviews.compactMap({ $0 as? UIButton }).first {
            button.imageView?.tintColor = .white
        }
        return picker
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}

// MARK: - Haupt-View

struct ContentView: View {
    @State private var notificationsGranted = false
    @State private var results: [ScanResult] = []

    private let refresh = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle().fill(Color.accentColor).frame(width: 76, height: 76)
                            BroadcastPickerButton().frame(width: 60, height: 60)
                        }
                        Text("Broadcast starten")
                            .font(.headline)
                        Text("Tippen → »IV-Scanner« wählen → Übertragung starten.\nDann Pokémon GO öffnen und nach dem Fang kurz den Pokémon-Screen anzeigen.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }

                if !notificationsGranted {
                    Section {
                        Label("Mitteilungen erlauben, sonst siehst du keine Ergebnisse",
                              systemImage: "bell.badge")
                        .foregroundStyle(.orange)
                        Button("Mitteilungen erlauben") { requestNotifications() }
                    }
                }

                Section("Letzte Scans") {
                    if results.isEmpty {
                        Text("Noch keine Scans – starte den Broadcast und fang was!")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(results) { r in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(r.name).font(.headline)
                                Spacer()
                                Text(r.percentText)
                                    .font(.headline)
                                    .foregroundStyle(r.percentMax >= 96 ? .green : .primary)
                            }
                            Text("WP \(r.cp)\(r.hp.map { " · KP \($0)" } ?? "")\(r.bestCombo.map { " · \($0)" } ?? "")")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("IV-Scanner")
            .toolbar {
                Button("Leeren") {
                    ScanStore.clear()
                    results = []
                }
                .disabled(results.isEmpty)
            }
            .onAppear {
                checkNotificationStatus()
                results = ScanStore.load()
            }
            .onReceive(refresh) { _ in
                results = ScanStore.load()
            }
        }
    }

    // MARK: Notifications

    private func requestNotifications() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { granted, _ in
                DispatchQueue.main.async { notificationsGranted = granted }
            }
    }

    private func checkNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notificationsGranted = settings.authorizationStatus == .authorized
                if settings.authorizationStatus == .notDetermined {
                    requestNotifications()
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
