import Foundation

enum ProfileRoute: Hashable {
    case personalDetails
    case addressesList
    case addressEditor(addressID: UUID?)
    case beneficiariesList
    case beneficiaryEditor(beneficiaryID: UUID?)
    case settingsHub
    case settingsApp
    case settingsSecurity
    case settingsPayments
    case settingsPrivacy
    case auditLog
    case supportHub
    case supportTicket
    case legalHub
    case legalTerms
    case legalPrivacyPolicy
    case legalLicences
}

enum ProfileSheet: Identifiable, Hashable {
    case confirmLogout
    case confirmDeleteAccount
    case revealPAN
    case revealAadhaar

    var id: Self { self }
}
