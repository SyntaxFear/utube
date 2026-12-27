import SwiftUI

/// Chips on top and a list for each of them, as on Home and Following. Lists opened so far stay as they are, so going
/// back to one is instant and at the same place.
struct ChipPages<ID: Hashable, Page: View, Extra: View>: View {
    struct Chip { var id: ID, title: String }
    let chips: [Chip]
    @Binding var chosen: ID
    var showsChips = true
    /// A list, whether it is the one in front, and whether the chips are there. Scrolling slides them.
    @ViewBuilder let page: (ID, Bool, Binding<Bool>) -> Page
    /// After the last chip.
    @ViewBuilder var extra: Extra
    @State private var opened: [ID] = []
    @State private var isShown = true

    var body: some View {
        ZStack {
            ForEach(chips.map(\.id).filter { $0 == chosen || opened.contains($0) }, id: \.self) { id in
                let isInFront = id == chosen
                page(id, isInFront, $isShown).opacity(isInFront ? 1 : 0).allowsHitTesting(isInFront).accessibilityHidden(!isInFront)
            }
        }
        .floatingTop(isShown: isShown) { if showsChips { row } else { Color.clear.frame(height: 0) } }
        .onChange(of: chosen, initial: true) { if !opened.contains(chosen) { opened.append(chosen) } }
        // The one in front was deleted.
        .onChange(of: chips.map(\.id)) { _, ids in if !ids.contains(chosen), let first = ids.first { chosen = first } }
    }

    private var row: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 0) {
                    HStack(spacing: 8) {
                        ForEach(chips, id: \.id) { chip in
                            let isChosen = chip.id == chosen
                            Button { chosen = chip.id } label: { ChipLabel(title: chip.title, isChosen: isChosen) }
                                .buttonStyle(.plain).accessibilityAddTraits(isChosen ? .isSelected : []).id(chip.id)
                        }
                        extra
                    }
                    .padding(.horizontal)
                }
            }
            .scrollIndicators(.hidden)
            .onAppear { reader.scrollTo(chosen) }
            .onChange(of: chosen) { withAnimation(.snappy) { reader.scrollTo(chosen) } }
        }
        .sensoryFeedback(.selection, trigger: chosen)
    }
}

extension ChipPages where Extra == EmptyView {
    init(chips: [Chip], chosen: Binding<ID>, @ViewBuilder page: @escaping (ID, Bool, Binding<Bool>) -> Page) {
        self.init(chips: chips, chosen: chosen, page: page) { EmptyView() }
    }
}

struct ChipLabel: View {
    let title: String
    var icon: String?
    var isChosen = false
    var body: some View {
        // A picture as text is as high as the words beside it.
        HStack(spacing: 5) { if let icon { Text(Image(systemName: icon)) }; if !title.isEmpty { Text(title).lineLimit(1) } }
            .font(.subheadline.weight(.medium)).frame(minWidth: 18)
            .foregroundStyle(isChosen ? Color(.systemBackground) : .primary)
            .padding(.horizontal, 13).padding(.vertical, 7)
            .glassEffect(isChosen ? .regular.tint(.primary).interactive() : .regular.interactive(), in: .capsule)
            .padding(.vertical, 5).contentShape(.rect) // Easy to hit, though it looks small.
    }
}
