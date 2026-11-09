import SwiftUI

enum HealthDisclaimer {
    static let title = "Before you start"
    static let paragraphs: [String] = [
        "This app is a personal training log and timer. It is not medical advice and does not diagnose or treat any condition.",
        "High-intensity interval training (HIIT) is not suitable for everyone. Talk to a doctor or other qualified clinician before starting if you have heart disease, uncontrolled high blood pressure, chest pain, dizziness or fainting on exertion, diabetes, a recent injury or surgery, or if you are pregnant or recently gave birth.",
        "Stop exercising and seek medical help if you feel chest pain, severe breathlessness, dizziness, or an irregular heartbeat.",
        "Calorie numbers are estimates from published formulas (MET values or heart-rate equations). Real energy use varies a lot between people, so treat them as rough guides.",
        "All data stays on this iPhone. Nothing is sent to a server.",
    ]
}

@MainActor
struct DisclaimerView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "heart.text.square")
                        .font(.system(size: 56))
                        .foregroundStyle(.red)
                    ForEach(HealthDisclaimer.paragraphs, id: \.self) { paragraph in
                        Text(paragraph)
                    }
                }
                .padding()
            }
            .navigationTitle(HealthDisclaimer.title)
            .safeAreaInset(edge: .bottom) {
                Button {
                    settings.settings.acceptedDisclaimer = true
                } label: {
                    Text("I understand")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .padding()
                .background(.bar)
            }
        }
    }
}
