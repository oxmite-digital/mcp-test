import StorageFixCore
import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @Query(sort: \ActionRecord.date, order: .reverse) private var actions: [ActionRecord]
    @State private var showsPlan = false
    @State private var confirmsReplace = false

    private var hasOpenPlan: Bool { plans.first?.plan.map { !$0.isFinished } ?? false }

    var body: some View {
        ActionScreen {
            StorageHero(snapshot: model.snapshot)

            NavigationLink { QuickCleanView() } label: {
                Card(tint: Theme.blue.opacity(0.1)) {
                    Label("Quick Clean", systemImage: "sparkles.rectangle.stack.fill")
                        .font(.title2.bold()).foregroundStyle(Theme.blue)
                    Text("Choose screenshots and videos to delete.").foregroundStyle(Theme.muted)
                }
            }
            .buttonStyle(.plain)

            NavigationLink { WhatsAppView() } label: {
                ChoiceRow(title: "WhatsApp", symbol: "message.fill", color: Theme.green)
            }
            NavigationLink { BackupView() } label: {
                ChoiceRow(title: "iCloud & Backup", symbol: "icloud.fill", color: Theme.blue)
            }

            if hasOpenPlan {
                Button("Start a new diagnosis") { confirmsReplace = true }.frame(minHeight: 44)
            }
            if let last = actions.first {
                Text("\(actions.count) actions completed · last: \(last.title)")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        } footer: {
            if hasOpenPlan {
                Button("Continue my plan") { showsPlan = true }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Diagnose storage") { model.showsDiagnosis = true }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationTitle("Storage Fix")
        .toolbar {
            NavigationLink { SettingsView() } label: { Image(systemName: "gearshape.fill") }
                .accessibilityLabel("Settings")
        }
        .navigationDestination(isPresented: $showsPlan) { PlanView() }
        .confirmationDialog("Replace your current plan?", isPresented: $confirmsReplace, titleVisibility: .visible) {
            Button("Start new diagnosis") { model.showsDiagnosis = true }
        } message: {
            Text("Your current plan is replaced only after you finish the new diagnosis.")
        }
    }
}

struct StorageHero: View {
    let snapshot: StorageSnapshot?
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 48

    var body: some View {
        VStack(spacing: 14) {
            if let snapshot {
                ZStack {
                    Circle().stroke(Color.gray.opacity(0.15), lineWidth: 22)
                    Circle()
                        .trim(from: 0, to: snapshot.usedFraction)
                        .stroke(snapshot.isLowSpace ? AnyShapeStyle(Color.orange) : AnyShapeStyle(Theme.gradient),
                                style: StrokeStyle(lineWidth: 22, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack {
                        Text(formatBytes(snapshot.availableBytes))
                            .font(.system(size: numberSize, weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.4)
                            .lineLimit(1)
                        Text("available of \(formatBytes(snapshot.totalBytes))")
                            .font(.subheadline).foregroundStyle(Theme.muted)
                            .minimumScaleFactor(0.6)
                    }
                    .padding(30)
                }
                .frame(width: 240, height: 240)
                .accessibilityElement(children: .combine)
                if snapshot.isLowSpace {
                    Label("Space is getting low. A few calm steps can help.", systemImage: "info.circle.fill")
                        .font(.subheadline).foregroundStyle(Theme.amber)
                }
                Text("Used \(formatBytes(snapshot.usedBytes)) · \(snapshot.source.label), \(snapshot.timestamp.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                Text("iOS estimate of space available for important use. Settings may show a different figure.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            } else {
                HeroIllustration(symbol: "questionmark.circle.fill", color: .gray)
                Headline(title: "Reading unavailable",
                         message: "You can still enter your storage details manually.")
            }
        }
        .frame(maxWidth: .infinity)
    }
}
