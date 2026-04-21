import Foundation

enum AccountsRoute: Hashable {
    case accountDetail(id: UUID)
    case cardDetail(id: UUID)
    case cardStatement(cardID: UUID)
    case billsManagement
    case savedBillDetail(id: UUID)
    case mandatesList
    case mandateDetail(id: UUID)
    case statementsList(ownerID: UUID, ownerName: String)
    case statementDetail(
        id: UUID,
        ownerID: UUID,
        ownerName: String,
        periodStart: Date,
        periodEnd: Date,
        closingBalance: Money,
        isPDFAvailable: Bool
    )
}

enum AccountsSheet: Identifiable, Hashable {
    case autopayCreate(billID: UUID, billerName: String, billerIcon: String)
    var id: Self { self }
}
