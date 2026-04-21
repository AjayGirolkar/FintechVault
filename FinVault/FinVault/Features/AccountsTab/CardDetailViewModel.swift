import Observation
import Foundation

@Observable
@MainActor
final class CardDetailViewModel {
    enum State {
        case loading
        case loaded(CardDetail)
        case error(VaultError)
    }
    
    enum PANRevealState: Equatable {
        case masked
        case revealing
        case revealed(pan: String)
        case lockout(remaining: TimeInterval)
    }
    
    private(set) var state: State = .loading
    private(set) var panState: PANRevealState = .masked
    private(set) var maskCountdown: Int = 0
    
    var onPayNow: ((UUID) -> Void)?
    var onViewStatements: ((UUID, String) -> Void)?
    var onViewTransaction: ((UUID) -> Void)?
    
    private let cardID: UUID
    private let loadDetail: any LoadCardDetailUseCasing
    private let revealPAN: any RevealCardPANUseCasing
    
    @ObservationIgnored private var maskTask: Task<Void, Never>?
    
    init(
        cardID: UUID,
        loadDetail: any LoadCardDetailUseCasing,
        revealPAN: any RevealCardPANUseCasing
    ) {
        self.cardID = cardID
        self.loadDetail = loadDetail
        self.revealPAN = revealPAN
    }
    
    deinit {
        maskTask?.cancel()
    }
    
    func onAppear() async {
        if case .loaded = state { return }
        await reload()
    }
    
    func reload() async {
        state = .loading
        do {
            let detail = try await loadDetail.execute(cardID: cardID)
            state = .loaded(detail)
        } catch let error as VaultError {
            state = .error(error)
        } catch {
            state = .error(.validation(.unknown))
        }
    }
    
    func tapRevealPAN() async {
        guard case .masked = panState else { return }
        panState = .revealing
        do {
            let pan = try await revealPAN.execute(cardID: cardID)
            panState = .revealed(pan: pan)
            scheduleMask()
        } catch VaultError.biometric(.lockedOut) {
            panState = .masked
        } catch VaultError.biometric(.userCancelled) {
            panState = .masked
        } catch let error as VaultError {
            panState = .masked
            if case .loaded(let detail) = state {
                state = .error(error)
                _ = detail
            }
        } catch {
            panState = .masked
        }
    }
    
    func tapPayNow() {
        onPayNow?(cardID)
    }
    
    func tapViewStatements() {
        if case .loaded(let detail) = state {
            onViewStatements?(cardID, "\(detail.card.issuer) \(detail.card.productName)")
        }
    }
    
    func tapTransaction(_ id: UUID) {
        onViewTransaction?(id)
    }
    
    private func scheduleMask() {
        maskTask?.cancel()
        maskCountdown = 15
        maskTask = Task { [weak self] in
            for remaining in stride(from: 14, through: 0, by: -1) {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                await MainActor.run { self?.maskCountdown = remaining }
            }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await MainActor.run { self?.panState = .masked }
        }
    }
}
