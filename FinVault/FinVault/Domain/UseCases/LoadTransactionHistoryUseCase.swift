import Foundation

protocol LoadTransactionHistoryUseCasing: Sendable {
    func execute(filter: PaymentsFilter?) async throws -> [PaymentReceipt]
}

struct LoadTransactionHistoryUseCase: LoadTransactionHistoryUseCasing {
    let paymentsRepository: any PaymentsRepositorying

    func execute(filter: PaymentsFilter?) async throws -> [PaymentReceipt] {
        try await paymentsRepository.history(filter: filter)
    }
}
