import Foundation
import Observation
import OSLog

@Observable
@MainActor
final class SmartSearchViewModel {
    enum State: Equatable {
        case idle
        case searching
        case answered(query: TransactionQuery?, results: [Transaction])
        case failed(AIError)
    }

    private(set) var state: State = .idle
    private(set) var streamingAnswer: String = ""
    var queryText: String = ""

    /// Suggestions shown before the first search.
    let suggestions: [String] = [
        "How much did I spend on dining last month?",
        "Show my Amazon payments",
        "Biggest transactions in the last 30 days",
        "How much money came in this month?"
    ]

    var isSearching: Bool { if case .searching = state { return true } else { return false } }
    var showSuggestions: Bool { if case .idle = state { return true } else { return false } }

    private let client: any SmartSearchAIClienting
    private let transactionsRepository: any TransactionsRepositorying
    private let accountsRepository: any AccountsRepositorying
    private let logger = Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "SmartSearchVM")

    private var searchTask: Task<Void, Never>?
    private var resolvedAccountID: UUID?

    init(
        client: any SmartSearchAIClienting,
        transactionsRepository: any TransactionsRepositorying,
        accountsRepository: any AccountsRepositorying
    ) {
        self.client = client
        self.transactionsRepository = transactionsRepository
        self.accountsRepository = accountsRepository
    }

    func submit() {
        let trimmed = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSearching else { return }
        run(query: trimmed)
    }

    func runSuggestion(_ suggestion: String) {
        guard !isSearching else { return }
        queryText = suggestion
        run(query: suggestion)
    }

    func cancel() {
        searchTask?.cancel()
        searchTask = nil
        if isSearching { state = .idle }
        streamingAnswer = ""
    }

    func reset() {
        cancel()
        queryText = ""
        streamingAnswer = ""
        state = .idle
    }

    // MARK: - Private

    private func run(query: String) {
        searchTask?.cancel()
        streamingAnswer = ""
        state = .searching

        searchTask = Task {
            do {
                let accountID = try await primaryAccountID()
                let repository = transactionsRepository

                // Captured so the client's tool callback can run the repo query and
                // we can keep the matched rows for the result list.
                let resultsBox = ResultsBox()

                let chosenQuery = try await client.answer(
                    query: query,
                    runTool: { [logger] decoded in
                        let rows = try await SmartSearchTool.execute(
                            query: decoded,
                            accountID: accountID,
                            repository: repository
                        )
                        await resultsBox.set(rows)
                        logger.debug("SmartSearch tool returned \(rows.count, privacy: .public) rows")
                        return SmartSearchTool.encodeResult(rows)
                    },
                    onText: { [weak self] chunk in
                        Task { @MainActor in
                            guard let self, !Task.isCancelled else { return }
                            self.streamingAnswer += chunk
                        }
                    }
                )

                guard !Task.isCancelled else { return }
                let rows = await resultsBox.get()
                state = .answered(query: chosenQuery, results: rows)
            } catch is CancellationError {
                // user-cancelled — leave state as-is
            } catch let aiError as AIError {
                logger.error("SmartSearch failed: \(aiError.technicalReason, privacy: .public)")
                state = .failed(aiError)
            } catch {
                logger.error("SmartSearch unexpected: \(error.localizedDescription, privacy: .public)")
                state = .failed(.streamInterrupted)
            }
        }
    }

    private func primaryAccountID() async throws -> UUID {
        if let resolvedAccountID { return resolvedAccountID }
        let accounts = try await accountsRepository.fetchAccounts()
        guard let id = (accounts.first { $0.kind == .checking } ?? accounts.first)?.id else {
            throw AIError.providerError(statusCode: 0, message: "No account to search.")
        }
        resolvedAccountID = id
        return id
    }
}

/// Actor box so the @Sendable tool callback can stash matched rows for the VM to read
/// after the round-trip completes, without data races.
private actor ResultsBox {
    private var rows: [Transaction] = []
    func set(_ rows: [Transaction]) { self.rows = rows }
    func get() -> [Transaction] { rows }
}
