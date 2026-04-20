import Foundation

enum AccountsRoute: Hashable {
    case accountDetail(id: UUID)
    case savedBill(id: UUID)
}

