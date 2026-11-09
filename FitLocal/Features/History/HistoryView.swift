import SwiftUI
import SwiftData

@MainActor
struct HistoryView: View {
    @Query(sort: \WorkoutRecord.startDate, order: .reverse) private var records: [WorkoutRecord]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            Group {
                if records.isEmpty {
                    ContentUnavailableView("No workouts yet",
                                           systemImage: "clock",
                                           description: Text("Finished sessions are saved here, on this iPhone."))
                } else {
                    List {
                        ForEach(records) { record in
                            NavigationLink {
                                SessionSummaryView(record: record)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: record.kind == .strength ? "dumbbell" : "timer")
                                        .frame(width: 28)
                                        .foregroundStyle(record.kind == .strength ? Color.blue : Color.orange)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.title)
                                        Text("\(record.startDate.formatted(date: .abbreviated, time: .shortened)) · \(Format.duration(record.activeSeconds))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(Format.kcalEstimate(record.estimatedKcal))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("History")
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(records[index])
        }
        try? modelContext.save()
    }
}
