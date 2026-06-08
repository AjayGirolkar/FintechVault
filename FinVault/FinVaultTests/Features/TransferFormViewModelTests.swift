import Foundation
import Testing
@testable import FinVault

@Suite("TransferFormViewModel")
@MainActor
struct TransferFormViewModelTests {

    private func makeVM(error: VaultError? = nil) -> TransferFormViewModel {
        TransferFormViewModel(loadDashboard: PreviewLoadDashboardUseCase(error: error))
    }

    @Test func reload_success_populatesAccounts_andAutoSelectsSourceAndDestination() async {
        let vm = makeVM()
        await vm.reload()
        #expect(vm.state == .ready)
        #expect(vm.accounts.count == 3)
        #expect(vm.sourceID == vm.accounts.first?.id)
        #expect(vm.destinationID == vm.accounts[1].id)
    }

    @Test func reload_failure_setsError() async {
        let vm = makeVM(error: .validation(.unknown))
        await vm.reload()
        #expect(vm.state == .error(.validation(.unknown)))
    }

    @Test func canContinue_falseWhenAmountEmpty() async {
        let vm = makeVM()
        await vm.reload()
        vm.amountString = ""
        #expect(!vm.canContinue)
    }

    @Test func builtRequest_validAmount_buildsRequest() async {
        let vm = makeVM()
        await vm.reload()
        vm.amountString = "100"
        let req = vm.builtRequest()
        #expect(req != nil)
        #expect(req?.amount.amount == 100)
    }

    @Test func builtRequest_nilWhenSourceEqualsDestination() async {
        let vm = makeVM()
        await vm.reload()
        vm.destinationID = vm.sourceID
        vm.amountString = "100"
        #expect(vm.builtRequest() == nil)
    }

    @Test func builtRequest_normalizesCommaDecimal() async {
        let vm = makeVM()
        await vm.reload()
        vm.amountString = "1,5"
        #expect(vm.builtRequest()?.amount.amount == Decimal(string: "1.5"))
    }

    @Test func builtRequest_nilWhenMemoExceeds80Chars() async {
        let vm = makeVM()
        await vm.reload()
        vm.amountString = "10"
        vm.memo = String(repeating: "x", count: 81)
        #expect(vm.builtRequest() == nil)
    }
}
