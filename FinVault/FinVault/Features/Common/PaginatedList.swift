import SwiftUI

/// Cursor-driven pagination driver for an infinitely scrolling list.
///
/// Generic over the item and an opaque `Cursor` (keyset token, page index, or date —
/// the loader owns its meaning). The model is `@MainActor @Observable`, so all mutation
/// is serialized on the main actor — no locks, no double-fire races. The expensive
/// `loader` runs off the main actor (it's `async`); only the append happens on `@MainActor`.
///
/// Pattern: see `Documentation/11-Features/06-infinite-scroll.md`. Data-side keyset
/// pagination rationale: `Documentation/INTERVIEW-networking-deep.md §3`.
@MainActor
@Observable
final class PaginationModel<Item: Identifiable & Sendable, Cursor: Sendable> {

    enum Phase: Equatable { case idle, loading, failed(VaultError) }

    private(set) var items: [Item] = []
    private(set) var phase: Phase = .idle
    private(set) var hasMore = true

    private var cursor: Cursor?
    private let pageSize: Int
    private let prefetchDistance: Int
    private let loader: @Sendable (_ cursor: Cursor?, _ limit: Int) async throws -> (items: [Item], next: Cursor?)

    /// - Parameters:
    ///   - prefetchDistance: load the next page when the row this many from the end appears,
    ///     so new rows are ready *before* the user reaches them (no spinner mid-scroll).
    ///   - loader: returns a page plus the cursor for the page after it (`nil` = end reached).
    init(
        pageSize: Int = 20,
        prefetchDistance: Int = 5,
        loader: @escaping @Sendable (_ cursor: Cursor?, _ limit: Int) async throws -> (items: [Item], next: Cursor?)
    ) {
        self.pageSize = pageSize
        self.prefetchDistance = prefetchDistance
        self.loader = loader
    }

    func loadFirstPageIfNeeded() async {
        guard items.isEmpty, phase == .idle else { return }
        await loadNext()
    }

    /// Call from each row's `onAppear`. Fires the next page only when the user is within
    /// `prefetchDistance` of the end.
    func itemAppeared(_ item: Item) {
        guard hasMore, phase != .loading,
              let index = items.firstIndex(where: { $0.id == item.id }),
              index >= items.count - prefetchDistance
        else { return }
        Task { await loadNext() }
    }

    func retry() async {
        guard case .failed = phase else { return }
        await loadNext()
    }

    private func loadNext() async {
        guard hasMore, phase != .loading else { return }
        phase = .loading
        do {
            let page = try await loader(cursor, pageSize)
            items.append(contentsOf: page.items)
            cursor = page.next
            hasMore = page.next != nil
            phase = .idle
        } catch let error as VaultError {
            phase = .failed(error)
        } catch {
            phase = .failed(.validation(.unknown))
        }
    }
}

/// Infinite-scroll `List` wired to a `PaginationModel`. The caller owns the model
/// (as `@State`) and supplies the row builder. Footer shows load/end/error state.
struct PaginatedList<Item: Identifiable & Sendable, Cursor: Sendable, Row: View>: View {

    let model: PaginationModel<Item, Cursor>
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        List {
            ForEach(model.items) { item in
                row(item)
                    .onAppear { model.itemAppeared(item) }
            }
            footer
                .listRowSeparator(.hidden)
        }
        .task { await model.loadFirstPageIfNeeded() }
    }

    @ViewBuilder
    private var footer: some View {
        switch model.phase {
        case .loading:
            HStack { Spacer(); ProgressView(); Spacer() }
                .accessibilityLabel("Loading more")
        case .failed:
            HStack {
                Spacer()
                Button("Retry") { Task { await model.retry() } }
                Spacer()
            }
        case .idle:
            if !model.hasMore && !model.items.isEmpty {
                HStack { Spacer(); Text("You're all caught up").font(.footnote).foregroundStyle(.secondary); Spacer() }
            }
        }
    }
}
