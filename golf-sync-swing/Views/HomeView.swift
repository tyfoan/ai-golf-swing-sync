import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \SwingVideo.createdAt, order: .reverse) private var videos: [SwingVideo]
    @State private var selections: [SwingSelection] = []
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    startHere
                    library
                }
                .padding(.vertical, 12)
            }
            .background(Color.sandLight)
            .preferredColorScheme(.light)
            .navigationTitle("Compare Swings")
            .safeAreaInset(edge: .bottom) { selectionBar }
            .navigationDestination(for: ComparisonRequest.self) { ComparisonJourney(request: $0) }
            .task { ProSwingSeeder.seedIfNeeded(container: context.container) }
            .onAppear { selections.removeAll() }
        }
    }

    private var startHere: some View {
        VStack(alignment: .leading, spacing: 14) {
            startTitle.font(.title2.bold())
            startHint.font(.subheadline)
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .padding(20)
        .background(Color.pineGreen, in: .rect(cornerRadius: 24))
        .padding(.horizontal)
    }

    private var addingPersonalSwing: Bool {
        selected.count == 1 && selected.first?.video.isPro == false
    }

    private var startTitle: Text {
        if addingPersonalSwing { return Text("Compare 2 Swings") }
        return Text("Your Swing vs a Pro's")
    }

    @ViewBuilder private var startHint: some View {
        if addingPersonalSwing {
            Text("Select one more swing to compare")
        } else if !FeatureAccess.isPremiumUser {
            if FirstComparisonAccess().hasUsedFirstVideo {
                Text("Your first video stays free. Unlock pro comparisons for every new swing.")
            } else {
                Text("Compare your first video with a pro for free. Upgrade for additional videos.")
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            ChooseVideoButton(alongside: selected.count == 1 ? selected.first : nil, onPick: open)
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .tint(.onboardingGoldLight)
                .foregroundStyle(Color.pineGreen)
            Button { router.selectedTab = .camera } label: {
                Label("Camera", systemImage: "camera.fill")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .controlSize(.large)
    }

    @ViewBuilder private var library: some View {
        if !groups.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("MY SWINGS").font(.headline.bold()).padding(.horizontal)
                Text("Before and after: select two swings in order.")
                    .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal)
                SwingSelectionListContent(groups: groups, selectedSwings: selections,
                    onSwingTap: toggle, onMark: mark)
            }
        }
        if !pros.isEmpty {
            ProSwingsCarouselView(videos: pros, selectedSwings: selections, onTap: toggle)
        }
    }

    @ViewBuilder private var selectionBar: some View {
        if !selected.isEmpty {
            HStack {
                Button("Clear") { selections.removeAll() }
                Spacer()
                nextAction
            }
            .padding()
            .background(.regularMaterial)
        }
    }

    @ViewBuilder private var nextAction: some View {
        if selected.count == 2 {
            Button("Compare 2 Swings") {
                let swings = selected
                guard swings.count == 2 else { return }
                open(.pair(ComparisonPair(first: swings[0], second: swings[1])))
            }
            .buttonStyle(.borderedProminent)
        } else if let own = selected.first, !own.video.isPro {
            Button("Compare with a pro") { open(.automatic(own)) }
                .buttonStyle(.borderedProminent)
        } else {
            Text("Select one more swing to compare").font(.subheadline)
        }
    }
}

private extension HomeView {
    var pros: [SwingVideo] {
        // Seed order is catalog order; the first card is also the default opponent.
        videos.reversed().filter { $0.isPro && !$0.swings.isEmpty }
    }

    var groups: [VideoDateGroup] {
        let own = videos.filter { !$0.isPro }
        let grouped = Dictionary(grouping: own) { Calendar.current.startOfDay(for: $0.createdAt) }
        return grouped.map { VideoDateGroup(sortDate: $0.key, videos: $0.value) }
            .sorted { $0.sortDate > $1.sortDate }
    }

    // Resolve live models when the action is taken, not the marker times from
    // before an edit (or a deleted recording from another tab).
    var selected: [ComparisonSwing] { selections.compactMap { $0.resolve(in: videos) } }

    func toggle(_ swing: SwingMarker, in video: SwingVideo) {
        let selection = SwingSelection(videoId: video.id, swingId: swing.id)
        withAnimation(.snappy) {
            selections.removeAll { $0.resolve(in: videos) == nil }
            if selections.contains(selection) {
                selections.removeAll { $0 == selection }
            } else if selections.count < 2 {
                selections.append(selection)
            }
        }
    }

    func mark(_ video: SwingVideo) {
        open(.saved(video, alongside: selected.count == 1 ? selected.first : nil))
    }

    func open(_ request: ComparisonRequest) {
        path.append(request)
        selections.removeAll()
    }
}

struct SwingSelection: Hashable {
    let videoId: UUID
    let swingId: UUID

    func resolve(in videos: [SwingVideo]) -> ComparisonSwing? {
        guard let video = videos.first(where: { $0.id == videoId }),
              let marker = video.swings.first(where: { $0.id == swingId }) else { return nil }
        return ComparisonSwing(video: video, marker: marker)
    }
}

struct VideoDateGroup: Identifiable {
    let sortDate: Date
    let videos: [SwingVideo]

    var date: String { sortDate.formatted(date: .long, time: .omitted) }
    var id: Date { sortDate }
}

#Preview {
    HomeView()
        .environment(AppRouter())
        .modelContainer(for: [SwingVideo.self, ComparisonSession.self], inMemory: true)
}
