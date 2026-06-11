import Foundation
import Testing
@testable import FinVault

@MainActor
@Suite("SmartSearchViewModel")
struct SmartSearchViewModelTests {

    private func makeVM(
        client: any SmartSearchAIClienting,
        rows: [Transaction] = SmartSearchFixtures.mixed
    ) -> SmartSearchViewModel {
        let account = Account(
            id: SmartSearchFixtures.account,
            kind: .checking,
            displayName: "Everyday",
            accountNumberSuffix: "1234",
            balance: Money(amount: 50000)
        )
        return SmartSearchViewModel(
            client: client,
            transactionsRepository: MockSmartSearchTransactionsRepo(rows: rows),
            accountsRepository: MockSmartSearchAccountsRepo(accounts: [account])
        )
    }

    @Test func successful_search_streams_answer_and_returns_filtered_results() async {
        var query = TransactionQuery(); query.category = .dining
        let client = StubSmartSearchClient(query: query, answerText: "You spent ₹540 on dining.")
        let vm = makeVM(client: client)

        vm.queryText = "How much on dining?"
        vm.submit()
        await waitUntilSettled(vm)

        #expect(vm.streamingAnswer == "You spent ₹540 on dining.")
        if case .answered(let chosen, let results) = vm.state {
            #expect(chosen?.category == .dining)
            #expect(results.count == 1)
            #expect(results.first?.merchant == "Swiggy")
        } else {
            Issue.record("expected .answered, got \(vm.state)")
        }
    }

    @Test func empty_input_does_not_start_a_search() {
        let vm = makeVM(client: StubSmartSearchClient())
        vm.queryText = "   "
        vm.submit()
        #expect(vm.state == .idle)
    }

    @Test func provider_error_sets_failed_state() async {
        let client = StubSmartSearchClient(error: .rateLimited)
        let vm = makeVM(client: client)
        vm.queryText = "anything"
        vm.submit()
        await waitUntilSettled(vm)

        #expect(vm.state == .failed(.rateLimited))
    }

    @Test func reset_returns_to_idle_and_clears_text() async {
        var query = TransactionQuery(); query.merchant = "Amazon"
        let vm = makeVM(client: StubSmartSearchClient(query: query, answerText: "ok"))
        vm.queryText = "Amazon payments"
        vm.submit()
        await waitUntilSettled(vm)

        vm.reset()
        #expect(vm.state == .idle)
        #expect(vm.queryText.isEmpty)
        #expect(vm.streamingAnswer.isEmpty)
    }

    @Test func runSuggestion_populates_text_and_searches() async {
        var query = TransactionQuery()
        let vm = makeVM(client: StubSmartSearchClient(query: query, answerText: "done"))
        vm.runSuggestion("Biggest transactions")
        await waitUntilSettled(vm)
        #expect(vm.queryText == "Biggest transactions")
        if case .answered = vm.state {} else { Issue.record("expected .answered") }
    }

    // Polls the main actor until the VM leaves the .searching state.
    private func waitUntilSettled(_ vm: SmartSearchViewModel, maxTicks: Int = 200) async {
        var ticks = 0
        while vm.isSearching, ticks < maxTicks {
            try? await Task.sleep(nanoseconds: 5_000_000)
            ticks += 1
        }
    }
}
