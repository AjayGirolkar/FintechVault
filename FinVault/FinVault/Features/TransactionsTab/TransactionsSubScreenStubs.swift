// This file contains placeholder ViewModels and Views for all Transactions sub-screens.
// Each screen will be replaced with a full implementation in subsequent sessions.
import SwiftUI
import AVFoundation

// MARK: - Send Money UPI

@Observable @MainActor
final class SendMoneyUPIViewModel {
    enum State { case loading, idle, success(PaymentReceipt), error(VaultError) }
    private(set) var state: State = .idle
    var vpa: String
    var resolvedName: String?
    var amount: String = ""
    var note: String = ""
    var selectedAccountID: UUID?
    var accounts: [Account] = []
    var isResolvingVPA = false

    private let useCase: any PayViaUPIUseCasing
    private let accountsRepository: any AccountsRepositorying
    private let onSuccess: (PaymentReceipt) -> Void
    private let onCancel: () -> Void

    init(prefill: UPIPrefill?, useCase: any PayViaUPIUseCasing, accountsRepository: any AccountsRepositorying, onSuccess: @escaping (PaymentReceipt) -> Void, onCancel: @escaping () -> Void) {
        self.vpa = prefill?.vpa ?? ""
        self.resolvedName = prefill?.payeeName
        if let a = prefill?.amount { self.amount = "\(a.amount)" }
        self.note = prefill?.note ?? ""
        self.useCase = useCase
        self.accountsRepository = accountsRepository
        self.onSuccess = onSuccess
        self.onCancel = onCancel
    }

    var canPay: Bool {
        !vpa.isEmpty && vpa.contains("@") && !amount.isEmpty
    }

    func onAppear() async {
        do {
            accounts = try await accountsRepository.fetchAccounts()
            selectedAccountID = accounts.first?.id
            if resolvedName == nil && !vpa.isEmpty { await resolveVPA() }
        } catch {}
    }

    func resolveVPA() async {
        guard vpa.contains("@") else { resolvedName = nil; return }
        isResolvingVPA = true
        resolvedName = try? await useCase.resolveVPA(vpa)
        isResolvingVPA = false
    }

    func pay() async {
        guard let id = selectedAccountID, let decimal = Decimal(string: amount) else { return }
        let money = Money(amount: decimal)
        let prefill = UPIPrefill(vpa: vpa, payeeName: resolvedName, amount: money, note: note.isEmpty ? nil : note, transactionRef: nil, issuedAt: nil)
        state = .loading
        do {
            let receipt = try await useCase.execute(prefill: prefill, amount: money, note: note.isEmpty ? nil : note, sourceAccountID: id)
            state = .success(receipt)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func doneTapped() {
        if case .success(let r) = state { onSuccess(r) }
    }

    func cancel() { onCancel() }
}

struct SendMoneyUPIView: View {
    @Bindable var viewModel: SendMoneyUPIViewModel
    
    var body: some View {
        if case .success(let receipt) = viewModel.state {
            PaymentSuccessView(receipt: receipt, onDone: viewModel.doneTapped)
        } else {
            upiForm
        }
    }

    private var upiForm: some View {
        Form {
            Section("Pay to") {
                TextField("UPI ID (e.g. name@bank)", text: $viewModel.vpa)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: viewModel.vpa) { _, _ in Task { await viewModel.resolveVPA() } }
                    .onSubmit { Task { await viewModel.resolveVPA() } }
                if viewModel.isResolvingVPA {
                    HStack { Spacer(); ProgressView(); Spacer() }
                } else if let name = viewModel.resolvedName {
                    HStack {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(FinColors.gain)
                        Text(name).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Amount") {
                TextField("₹0", text: $viewModel.amount).keyboardType(.decimalPad)
            }
            Section("Note (optional)") {
                TextField("What's this for?", text: $viewModel.note)
            }
            if !viewModel.accounts.isEmpty {
                Section("From") {
                    Picker("Account", selection: $viewModel.selectedAccountID) {
                        ForEach(viewModel.accounts) { account in
                            Text("•••\(account.accountNumberSuffix) · \(account.balance.formatted())")
                                .tag(Optional(account.id))
                        }
                    }
                }
            }
            if case .loading = viewModel.state { ProgressView() }
            if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
        }
        .navigationTitle("Pay to UPI ID")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: viewModel.cancel) }
            ToolbarItem(placement: .confirmationAction) {
                Button("Pay") { Task { await viewModel.pay() } }
                    .disabled(!viewModel.canPay)
            }
        }
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Send Money Contact

@Observable @MainActor
final class SendMoneyContactViewModel {
    private(set) var payees: [Beneficiary] = []
    private(set) var isLoading = true
    private let beneficiariesRepository: any BeneficiariesRepositorying
    private let onSelectPayee: (Beneficiary) -> Void

    init(beneficiariesRepository: any BeneficiariesRepositorying, onSelectPayee: @escaping (Beneficiary) -> Void) {
        self.beneficiariesRepository = beneficiariesRepository
        self.onSelectPayee = onSelectPayee
    }

    func onAppear() async {
        isLoading = true
        payees = (try? await beneficiariesRepository.recentPayees(limit: 20)) ?? []
        isLoading = false
    }

    func select(_ payee: Beneficiary) { onSelectPayee(payee) }
}

struct SendMoneyContactView: View {
    @Bindable var viewModel: SendMoneyContactViewModel
    var body: some View {
        Group {
            if viewModel.isLoading { LoadingView() }
            else {
                List(viewModel.payees) { payee in
                    Button { viewModel.select(payee) } label: {
                        HStack {
                            Text(payee.displayName.prefix(1).uppercased())
                                .frame(width: 36, height: 36)
                                .background(Color.teal.opacity(0.2), in: Circle())
                            VStack(alignment: .leading) {
                                Text(payee.displayName)
                                if let vpa = payee.vpa { Text(vpa).font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Pay a Contact")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Request Money

@Observable @MainActor
final class RequestMoneyViewModel {
    enum State { case idle, loading, success(PaymentReceipt), error(VaultError) }
    private(set) var state: State = .idle
    var fromVPA = ""
    var amount = ""
    var note = ""
    private let useCase: any RequestMoneyUseCasing
    private let onSuccess: (PaymentReceipt) -> Void

    init(useCase: any RequestMoneyUseCasing, onSuccess: @escaping (PaymentReceipt) -> Void) {
        self.useCase = useCase
        self.onSuccess = onSuccess
    }

    func request() async {
        guard let decimal = Decimal(string: amount) else { return }
        state = .loading
        do {
            let r = try await useCase.execute(fromVPA: fromVPA, amount: Money(amount: decimal), note: note.isEmpty ? nil : note)
            state = .success(r)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func doneTapped() {
        if case .success(let r) = state { onSuccess(r) }
    }
}

struct RequestMoneyView: View {
    @Bindable var viewModel: RequestMoneyViewModel
    var body: some View {
        if case .success(let receipt) = viewModel.state {
            PaymentSuccessView(receipt: receipt, onDone: viewModel.doneTapped)
        } else {
            requestForm
        }
    }

    private var requestForm: some View {
        Form {
            Section("Request from (UPI ID)") { TextField("name@bank", text: $viewModel.fromVPA).keyboardType(.emailAddress).autocorrectionDisabled().textInputAutocapitalization(.never) }
            Section("Amount") { TextField("₹0", text: $viewModel.amount).keyboardType(.decimalPad) }
            Section("Note (optional)") { TextField("Reason", text: $viewModel.note) }
            if case .loading = viewModel.state { ProgressView() }
            if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            Section { Button("Request Money") { Task { await viewModel.request() } }.disabled(viewModel.fromVPA.isEmpty || viewModel.amount.isEmpty) }
        }
        .navigationTitle("Request Money")
    }
}

// MARK: - Bills Home

@Observable @MainActor
final class BillsHomeViewModel {
    private(set) var savedBills: [SavedBill] = []
    private(set) var isLoading = true
    private let billersRepository: any BillersRepositorying
    private let onCategory: (Biller.Category) -> Void
    private let onSavedBill: (BillFetchResult) -> Void

    init(billersRepository: any BillersRepositorying, onCategory: @escaping (Biller.Category) -> Void, onSavedBill: @escaping (BillFetchResult) -> Void) {
        self.billersRepository = billersRepository
        self.onCategory = onCategory
        self.onSavedBill = onSavedBill
    }

    func onAppear() async {
        isLoading = true
        savedBills = (try? await billersRepository.savedBills()) ?? []
        isLoading = false
    }

    func tapCategory(_ category: Biller.Category) { onCategory(category) }
}

struct BillsHomeView: View {
    @Bindable var viewModel: BillsHomeViewModel
    let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !viewModel.savedBills.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Saved Bills").padding(.horizontal)
                        ForEach(viewModel.savedBills) { bill in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(bill.billerName).font(.subheadline.weight(.medium))
                                    if let nick = bill.nickname { Text(nick).font(.caption).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text(bill.amountDue.formatted()).font(.subheadline.weight(.semibold))
                                    Text("Due \(bill.dueDate.formatted(.dateTime.day().month()))").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Categories").padding(.horizontal)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Biller.Category.allCases, id: \.self) { category in
                            Button { viewModel.tapCategory(category) } label: {
                                HStack {
                                    Image(systemName: category.icon).foregroundStyle(.tint)
                                    Text(category.displayName).font(.subheadline)
                                    Spacer()
                                }
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Bills")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Billers List

@Observable @MainActor
final class BillersListViewModel {
    private(set) var billers: [Biller] = []
    private(set) var isLoading = true
    var searchText = ""
    let category: Biller.Category
    private let billersRepository: any BillersRepositorying
    private let onBillerSelected: (Biller) -> Void

    var filtered: [Biller] {
        searchText.isEmpty ? billers : billers.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    init(category: Biller.Category, billersRepository: any BillersRepositorying, onBillerSelected: @escaping (Biller) -> Void) {
        self.category = category
        self.billersRepository = billersRepository
        self.onBillerSelected = onBillerSelected
    }

    func onAppear() async {
        isLoading = true
        billers = (try? await billersRepository.billers(in: category)) ?? []
        isLoading = false
    }

    func select(_ biller: Biller) { onBillerSelected(biller) }
}

struct BillersListView: View {
    @Bindable var viewModel: BillersListViewModel
    var body: some View {
        Group {
            if viewModel.isLoading { LoadingView() }
            else {
                List(viewModel.filtered) { biller in
                    Button { viewModel.select(biller) } label: {
                        HStack {
                            Image(systemName: biller.icon).foregroundStyle(.tint).frame(width: 24)
                            VStack(alignment: .leading) {
                                Text(biller.name)
                                if !biller.regions.isEmpty { Text(biller.regions.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
                .searchable(text: $viewModel.searchText)
            }
        }
        .navigationTitle(viewModel.category.displayName)
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Bill Fetch

@Observable @MainActor
final class BillFetchViewModel {
    enum State { case idle, loading, fetched(BillFetchResult), error(VaultError) }
    private(set) var state: State = .idle
    var consumerNumber = ""
    let billerID: UUID
    let billerName: String
    let consumerNumberLabel: String
    private let fetchBillUseCase: any FetchBillUseCasing
    private let onFetched: (BillFetchResult) -> Void

    init(billerID: UUID, billerName: String, consumerNumberLabel: String, fetchBillUseCase: any FetchBillUseCasing, onFetched: @escaping (BillFetchResult) -> Void) {
        self.billerID = billerID
        self.billerName = billerName
        self.consumerNumberLabel = consumerNumberLabel
        self.fetchBillUseCase = fetchBillUseCase
        self.onFetched = onFetched
    }

    func fetch() async {
        guard !consumerNumber.isEmpty else { return }
        state = .loading
        do {
            let result = try await fetchBillUseCase.execute(billerID: billerID, consumerNumber: consumerNumber)
            state = .fetched(result)
            onFetched(result)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }
}

struct BillFetchView: View {
    @Bindable var viewModel: BillFetchViewModel
    var body: some View {
        Form {
            Section(viewModel.consumerNumberLabel) {
                TextField(viewModel.consumerNumberLabel, text: $viewModel.consumerNumber)
            }
            Section {
                Button("Fetch Bill") { Task { await viewModel.fetch() } }
                    .disabled(viewModel.consumerNumber.isEmpty)
                if case .loading = viewModel.state { ProgressView() }
                if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            }
        }
        .navigationTitle(viewModel.billerName)
    }
}

// MARK: - Bill Payment

@Observable @MainActor
final class BillPaymentViewModel {
    enum State { case idle, loading, success(PaymentReceipt), error(VaultError) }
    private(set) var state: State = .idle
    var amount: String
    let fetchResult: BillFetchResult
    var selectedAccountID: UUID?
    private(set) var accounts: [Account] = []
    private let payBillUseCase: any PayBillUseCasing
    private let accountsRepository: any AccountsRepositorying
    private let onSuccess: (PaymentReceipt) -> Void
    private let onCancel: () -> Void

    init(fetchResult: BillFetchResult, payBillUseCase: any PayBillUseCasing, accountsRepository: any AccountsRepositorying, onSuccess: @escaping (PaymentReceipt) -> Void, onCancel: @escaping () -> Void) {
        self.fetchResult = fetchResult
        self.amount = "\(fetchResult.amount.amount)"
        self.payBillUseCase = payBillUseCase
        self.accountsRepository = accountsRepository
        self.onSuccess = onSuccess
        self.onCancel = onCancel
    }

    func onAppear() async {
        accounts = (try? await accountsRepository.fetchAccounts()) ?? []
        selectedAccountID = accounts.first?.id
    }

    func pay() async {
        guard let id = selectedAccountID, let decimal = Decimal(string: amount) else { return }
        state = .loading
        do {
            let r = try await payBillUseCase.execute(billID: fetchResult.billID, amount: Money(amount: decimal), sourceAccountID: id)
            state = .success(r)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func doneTapped() {
        if case .success(let r) = state { onSuccess(r) }
    }

    func cancel() { onCancel() }
}

struct BillPaymentView: View {
    @Bindable var viewModel: BillPaymentViewModel
    var body: some View {
        if case .success(let receipt) = viewModel.state {
           PaymentSuccessView(receipt: receipt, onDone: viewModel.doneTapped)
        } else {
            billForm
        }
    }

    private var billForm: some View {
        Form {
            Section("Bill Details") {
                LabeledContent("Biller", value: viewModel.fetchResult.billerName)
                LabeledContent("Consumer No.", value: viewModel.fetchResult.consumerNumber)
                LabeledContent("Due Date", value: viewModel.fetchResult.dueDate.formatted(.dateTime.day().month().year()))
            }
            Section("Amount") {
                TextField("Amount", text: $viewModel.amount)
                    .keyboardType(.decimalPad)
                    .disabled(!viewModel.fetchResult.isAmountEditable)
            }
            if !viewModel.accounts.isEmpty {
                Section("Pay from") {
                    Picker("Account", selection: $viewModel.selectedAccountID) {
                        ForEach(viewModel.accounts) { Text("•••\($0.accountNumberSuffix)").tag(Optional($0.id)) }
                    }
                }
            }
            Section {
                Button("Pay Bill") { Task { await viewModel.pay() } }
                if case .loading = viewModel.state { ProgressView() }
                if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            }
        }
        .navigationTitle("Pay Bill")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: viewModel.cancel) } }
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Recharge Home

@Observable @MainActor
final class RechargeHomeViewModel {
    var phone = ""
    private(set) var detectedOperator: MobileOperator?
    private(set) var isDetecting = false
    private let operatorsRepository: any OperatorsRepositorying
    private let onProceed: (UUID, String, String) -> Void

    init(operatorsRepository: any OperatorsRepositorying, onProceed: @escaping (UUID, String, String) -> Void) {
        self.operatorsRepository = operatorsRepository
        self.onProceed = onProceed
    }

    func detectOperator() async {
        guard phone.count >= 6 else { detectedOperator = nil; return }
        isDetecting = true
        detectedOperator = try? await operatorsRepository.detectOperator(for: phone)
        isDetecting = false
    }

    func proceed() {
        guard let op = detectedOperator else { return }
        onProceed(op.id, op.name, phone)
    }
}

struct RechargeHomeView: View {
    @Bindable var viewModel: RechargeHomeViewModel
    var body: some View {
        Form {
            Section("Mobile Number") {
                TextField("+91 XXXXX XXXXX", text: $viewModel.phone)
                    .keyboardType(.phonePad)
                    .onChange(of: viewModel.phone) { _, _ in Task { await viewModel.detectOperator() } }
                if viewModel.isDetecting { ProgressView() }
                else if let op = viewModel.detectedOperator {
                    HStack {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(FinColors.gain)
                        Text(op.name)
                    }
                }
            }
            Section {
                Button("View Plans") { viewModel.proceed() }
                    .disabled(viewModel.detectedOperator == nil || viewModel.phone.isEmpty)
            }
        }
        .navigationTitle("Recharge")
    }
}

// MARK: - Recharge Plans

@Observable @MainActor
final class RechargePlansViewModel {
    private(set) var plans: [RechargePlan] = []
    private(set) var isLoading = true
    var selectedCategory: RechargePlan.Category = .popular
    let operatorID: UUID
    let operatorName: String
    let phone: String
    private let operatorsRepository: any OperatorsRepositorying
    private let onPlanSelected: (RechargePlan) -> Void

    var filteredPlans: [RechargePlan] { plans.filter { $0.category == selectedCategory } }

    init(operatorID: UUID, operatorName: String, phone: String, operatorsRepository: any OperatorsRepositorying, onPlanSelected: @escaping (RechargePlan) -> Void) {
        self.operatorID = operatorID
        self.operatorName = operatorName
        self.phone = phone
        self.operatorsRepository = operatorsRepository
        self.onPlanSelected = onPlanSelected
    }

    func onAppear() async {
        isLoading = true
        plans = (try? await operatorsRepository.plans(for: operatorID)) ?? []
        isLoading = false
    }

    func select(_ plan: RechargePlan) { onPlanSelected(plan) }
}

struct RechargePlansView: View {
    @Bindable var viewModel: RechargePlansViewModel
    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(RechargePlan.Category.allCases, id: \.self) { cat in
                        Button(cat.displayName) { viewModel.selectedCategory = cat }
                            .buttonStyle(.bordered)
                            .tint(viewModel.selectedCategory == cat ? Color.accentColor : Color.secondary)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            if viewModel.isLoading { LoadingView() }
            else {
                List(viewModel.filteredPlans) { plan in
                    Button { viewModel.select(plan) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(plan.amount.formatted()).font(.headline)
                                Spacer()
                                if plan.validity > 0 { Text("\(plan.validity) days").font(.caption).foregroundStyle(.secondary) }
                            }
                            Text(plan.description).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("\(viewModel.operatorName) · \(viewModel.phone)")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Recharge Checkout

@Observable @MainActor
final class RechargeCheckoutViewModel {
    enum State { case idle, loading, success(PaymentReceipt), error(VaultError) }
    private(set) var state: State = .idle
    var selectedAccountID: UUID?
    private(set) var accounts: [Account] = []
    let plan: RechargePlan
    let phone: String
    private let rechargeUseCase: any RechargeUseCasing
    private let accountsRepository: any AccountsRepositorying
    private let onSuccess: (PaymentReceipt) -> Void
    private let onCancel: () -> Void

    init(plan: RechargePlan, phone: String, rechargeUseCase: any RechargeUseCasing, accountsRepository: any AccountsRepositorying, onSuccess: @escaping (PaymentReceipt) -> Void, onCancel: @escaping () -> Void) {
        self.plan = plan
        self.phone = phone
        self.rechargeUseCase = rechargeUseCase
        self.accountsRepository = accountsRepository
        self.onSuccess = onSuccess
        self.onCancel = onCancel
    }

    func onAppear() async {
        accounts = (try? await accountsRepository.fetchAccounts()) ?? []
        selectedAccountID = accounts.first?.id
    }

    func recharge() async {
        guard let id = selectedAccountID else { return }
        state = .loading
        do {
            let r = try await rechargeUseCase.execute(planID: plan.id, phone: phone, sourceAccountID: id)
            state = .success(r)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func doneTapped() {
        if case .success(let r) = state { onSuccess(r) }
    }

    func cancel() { onCancel() }
}

struct RechargeCheckoutView: View {
    @Bindable var viewModel: RechargeCheckoutViewModel
    var body: some View {
        if case .success(let receipt) = viewModel.state {
            PaymentSuccessView(receipt: receipt, onDone: viewModel.doneTapped)
        } else {
            rechargeForm
        }
    }

    private var rechargeForm: some View {
        Form {
            Section("Plan") {
                LabeledContent("Amount", value: viewModel.plan.amount.formatted())
                if viewModel.plan.validity > 0 { LabeledContent("Validity", value: "\(viewModel.plan.validity) days") }
                Text(viewModel.plan.description).font(.caption).foregroundStyle(.secondary)
            }
            Section("Recharging") { Text(viewModel.phone) }
            if !viewModel.accounts.isEmpty {
                Section("Pay from") {
                    Picker("Account", selection: $viewModel.selectedAccountID) {
                        ForEach(viewModel.accounts) { Text("•••\($0.accountNumberSuffix)").tag(Optional($0.id)) }
                    }
                }
            }
            Section {
                Button("Recharge \(viewModel.plan.amount.formatted())") { Task { await viewModel.recharge() } }
                if case .loading = viewModel.state { ProgressView() }
                if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            }
        }
        .navigationTitle("Recharge")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: viewModel.cancel) } }
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Travel Home

struct TravelHomeView: View {
    let coordinator: TransactionsTabCoordinator
    @State private var selection = 0
    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selection) {
                Text("Train").tag(0)
                Text("Flight").tag(1)
            }
            .pickerStyle(.segmented)
            .padding()
            if selection == 0 {
                Button("Search Trains") { coordinator.openTrainSearch() }
                    .buttonStyle(.borderedProminent)
                    .padding()
            } else {
                Button("Search Flights") { coordinator.openFlightSearch() }
                    .buttonStyle(.borderedProminent)
                    .padding()
            }
            Spacer()
        }
        .navigationTitle("Travel")
    }
}

// MARK: - Train Search

@Observable @MainActor
final class TrainSearchViewModel {
    var fromQuery = ""
    var toQuery = ""
    var fromStation: TrainStation?
    var toStation: TrainStation?
    var date: Date = Date()
    private(set) var fromSuggestions: [TrainStation] = []
    private(set) var toSuggestions: [TrainStation] = []
    private let searchUseCase: any SearchTrainsUseCasing
    private let onSearch: (TrainSearchQuery) -> Void

    init(searchUseCase: any SearchTrainsUseCasing, onSearch: @escaping (TrainSearchQuery) -> Void) {
        self.searchUseCase = searchUseCase
        self.onSearch = onSearch
    }

    func searchFrom() async { fromSuggestions = (try? await searchUseCase.stations(matching: fromQuery)) ?? [] }
    func searchTo() async { toSuggestions = (try? await searchUseCase.stations(matching: toQuery)) ?? [] }
    func selectFrom(_ station: TrainStation) { fromStation = station; fromQuery = "\(station.name) (\(station.code))"; fromSuggestions = [] }
    func selectTo(_ station: TrainStation) { toStation = station; toQuery = "\(station.name) (\(station.code))"; toSuggestions = [] }

    func search() {
        guard let from = fromStation, let to = toStation else { return }
        onSearch(TrainSearchQuery(fromStation: from, toStation: to, date: date))
    }
}

struct TrainSearchView: View {
    @Bindable var viewModel: TrainSearchViewModel
    var body: some View {
        Form {
            Section("From") {
                TextField("Station name or code", text: $viewModel.fromQuery)
                    .onChange(of: viewModel.fromQuery) { _, _ in Task { await viewModel.searchFrom() } }
                ForEach(viewModel.fromSuggestions) { s in
                    Button("\(s.name) (\(s.code))") { viewModel.selectFrom(s) }.buttonStyle(.plain)
                }
            }
            Section("To") {
                TextField("Station name or code", text: $viewModel.toQuery)
                    .onChange(of: viewModel.toQuery) { _, _ in Task { await viewModel.searchTo() } }
                ForEach(viewModel.toSuggestions) { s in
                    Button("\(s.name) (\(s.code))") { viewModel.selectTo(s) }.buttonStyle(.plain)
                }
            }
            Section("Date") { DatePicker("Journey Date", selection: $viewModel.date, displayedComponents: .date) }
            Section {
                Button("Search Trains") { viewModel.search() }
                    .disabled(viewModel.fromStation == nil || viewModel.toStation == nil)
            }
        }
        .navigationTitle("Train Search")
    }
}

// MARK: - Train Results

@Observable @MainActor
final class TrainResultsViewModel {
    enum State { case loading, loaded([TrainOption]), empty, error(VaultError) }
    private(set) var state: State = .loading
    let query: TrainSearchQuery
    private let searchUseCase: any SearchTrainsUseCasing
    private let onSelectClass: (TrainOption, TrainClass.Code) -> Void

    init(query: TrainSearchQuery, searchUseCase: any SearchTrainsUseCasing, onSelectClass: @escaping (TrainOption, TrainClass.Code) -> Void) {
        self.query = query
        self.searchUseCase = searchUseCase
        self.onSelectClass = onSelectClass
    }

    func onAppear() async {
        state = .loading
        do {
            let results = try await searchUseCase.execute(query: query)
            state = results.isEmpty ? .empty : .loaded(results)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func selectClass(_ option: TrainOption, classCode: TrainClass.Code) { onSelectClass(option, classCode) }
}

struct TrainResultsView: View {
    @Bindable var viewModel: TrainResultsViewModel
    var body: some View {
        Group {
            switch viewModel.state {
            case .loading: LoadingView()
            case .empty:   EmptyStateView(title: "No trains found", message: "Try nearby dates.")
            case .error(let e): ErrorView(error: e, retry: { Task { await viewModel.onAppear() } })
            case .loaded(let trains):
                List(trains) { train in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(train.trainNumber) · \(train.trainName)").font(.headline)
                        HStack {
                            Text(train.departureTime.formatted(.dateTime.hour().minute()))
                            Text("→")
                            Text(train.arrivalTime.formatted(.dateTime.hour().minute()))
                            Text("· \(train.durationMinutes / 60)h \(train.durationMinutes % 60)m").foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                        FlowLayout(spacing: 8) {
                            ForEach(train.classes, id: \.code) { cls in
                                Button {
                                    viewModel.selectClass(train, classCode: cls.code)
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(cls.code.rawValue).font(.caption.bold())
                                        switch cls.availability {
                                        case .available(let n): Text("Avbl \(n)").font(.caption2).foregroundStyle(FinColors.gain)
                                        case .waitlisted(let n): Text("WL \(n)").font(.caption2).foregroundStyle(FinColors.warning)
                                        case .notAvailable: Text("N/A").font(.caption2).foregroundStyle(.secondary)
                                        }
                                        Text(cls.fare.formatted()).font(.caption2)
                                    }
                                    .padding(8)
                                    .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("\(viewModel.query.fromStation.code) → \(viewModel.query.toStation.code)")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Train Booking Review

@Observable @MainActor
final class TrainBookingReviewViewModel {
    enum State { case idle, loading, success(TravelBooking), error(VaultError) }
    private(set) var state: State = .idle
    let option: TrainOption
    let classCode: TrainClass.Code
    var passengers: [TrainPassenger] = [TrainPassenger(id: UUID(), name: "", age: 25, berthPreference: .noPreference)]
    var selectedAccountID: UUID?
    private(set) var accounts: [Account] = []
    private let accountsRepository: any AccountsRepositorying
    private let bookUseCase: any BookTrainUseCasing
    private let onSuccess: (TravelBooking) -> Void

    var selectedClass: TrainClass? { option.classes.first { $0.code == classCode } }

    init(option: TrainOption, classCode: TrainClass.Code, accountsRepository: any AccountsRepositorying, bookUseCase: any BookTrainUseCasing, onSuccess: @escaping (TravelBooking) -> Void) {
        self.option = option
        self.classCode = classCode
        self.accountsRepository = accountsRepository
        self.bookUseCase = bookUseCase
        self.onSuccess = onSuccess
    }

    func onAppear() async {
        accounts = (try? await accountsRepository.fetchAccounts()) ?? []
        selectedAccountID = accounts.first?.id
    }

    func addPassenger() {
        guard passengers.count < 4 else { return }
        passengers.append(TrainPassenger(id: UUID(), name: "", age: 25, berthPreference: .noPreference))
    }

    func removePassenger(at offsets: IndexSet) {
        guard passengers.count > 1 else { return }
        passengers.remove(atOffsets: offsets)
    }

    func book() async {
        guard let id = selectedAccountID else { return }
        state = .loading
        do {
            let booking = try await bookUseCase.execute(option: option, classCode: classCode, passengers: passengers, sourceAccountID: id)
            state = .success(booking)
            onSuccess(booking)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }
}

struct TrainBookingReviewView: View {
    @Bindable var viewModel: TrainBookingReviewViewModel
    var body: some View {
        Form {
            Section("Train") {
                LabeledContent("Train", value: "\(viewModel.option.trainNumber) \(viewModel.option.trainName)")
                LabeledContent("Class", value: viewModel.classCode.displayName)
                if let cls = viewModel.selectedClass { LabeledContent("Fare/person", value: cls.fare.formatted()) }
            }
            Section("Passengers") {
                ForEach($viewModel.passengers) { $pax in
                    VStack(alignment: .leading) {
                        TextField("Name", text: $pax.name)
                        HStack {
                            Stepper("Age: \(pax.age)", value: $pax.age, in: 1...120)
                            Picker("Berth", selection: $pax.berthPreference) {
                                ForEach(TrainPassenger.BerthPreference.allCases, id: \.self) { Text($0.displayName).tag($0) }
                            }
                            .labelsHidden()
                        }
                    }
                }
                .onDelete(perform: viewModel.removePassenger)
                if viewModel.passengers.count < 4 {
                    Button("Add Passenger", action: viewModel.addPassenger)
                }
            }
            if !viewModel.accounts.isEmpty {
                Section("Pay from") {
                    Picker("Account", selection: $viewModel.selectedAccountID) {
                        ForEach(viewModel.accounts) { Text("•••\($0.accountNumberSuffix)").tag(Optional($0.id)) }
                    }
                }
            }
            Section {
                Button("Book & Pay") { Task { await viewModel.book() } }
                    .disabled(viewModel.passengers.contains { $0.name.isEmpty })
                if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            }
        }
        .navigationTitle("Booking Review")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Flight Search

@Observable @MainActor
final class FlightSearchViewModel {
    var fromQuery = ""
    var toQuery = ""
    var fromAirport: Airport?
    var toAirport: Airport?
    var date: Date = Date()
    var passengers = 1
    var cabinClass: FlightSearchQuery.CabinClass = .economy
    private(set) var fromSuggestions: [Airport] = []
    private(set) var toSuggestions: [Airport] = []
    private let searchUseCase: any SearchFlightsUseCasing
    private let onSearch: (FlightSearchQuery) -> Void

    init(searchUseCase: any SearchFlightsUseCasing, onSearch: @escaping (FlightSearchQuery) -> Void) {
        self.searchUseCase = searchUseCase
        self.onSearch = onSearch
    }

    func searchFrom() async { fromSuggestions = (try? await searchUseCase.airports(matching: fromQuery)) ?? [] }
    func searchTo() async { toSuggestions = (try? await searchUseCase.airports(matching: toQuery)) ?? [] }
    func selectFrom(_ airport: Airport) { fromAirport = airport; fromQuery = "\(airport.city) (\(airport.iataCode))"; fromSuggestions = [] }
    func selectTo(_ airport: Airport) { toAirport = airport; toQuery = "\(airport.city) (\(airport.iataCode))"; toSuggestions = [] }

    func search() {
        guard let from = fromAirport, let to = toAirport else { return }
        onSearch(FlightSearchQuery(origin: from, destination: to, date: date, passengers: passengers, cabinClass: cabinClass))
    }
}

struct FlightSearchView: View {
    @Bindable var viewModel: FlightSearchViewModel
    var body: some View {
        Form {
            Section("From") {
                TextField("City or airport code", text: $viewModel.fromQuery)
                    .onChange(of: viewModel.fromQuery) { _, _ in Task { await viewModel.searchFrom() } }
                ForEach(viewModel.fromSuggestions) { a in
                    Button("\(a.city) (\(a.iataCode))") { viewModel.selectFrom(a) }.buttonStyle(.plain)
                }
            }
            Section("To") {
                TextField("City or airport code", text: $viewModel.toQuery)
                    .onChange(of: viewModel.toQuery) { _, _ in Task { await viewModel.searchTo() } }
                ForEach(viewModel.toSuggestions) { a in
                    Button("\(a.city) (\(a.iataCode))") { viewModel.selectTo(a) }.buttonStyle(.plain)
                }
            }
            Section("Details") {
                DatePicker("Date", selection: $viewModel.date, displayedComponents: .date)
                Stepper("Passengers: \(viewModel.passengers)", value: $viewModel.passengers, in: 1...9)
                Picker("Cabin", selection: $viewModel.cabinClass) {
                    ForEach(FlightSearchQuery.CabinClass.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
            }
            Section {
                Button("Search Flights") { viewModel.search() }
                    .disabled(viewModel.fromAirport == nil || viewModel.toAirport == nil)
            }
        }
        .navigationTitle("Flight Search")
    }
}

// MARK: - Flight Results

@Observable @MainActor
final class FlightResultsViewModel {
    enum State { case loading, loaded([FlightOption]), empty, error(VaultError) }
    private(set) var state: State = .loading
    let query: FlightSearchQuery
    private let searchUseCase: any SearchFlightsUseCasing
    private let onSelectFlight: (FlightOption) -> Void

    init(query: FlightSearchQuery, searchUseCase: any SearchFlightsUseCasing, onSelectFlight: @escaping (FlightOption) -> Void) {
        self.query = query
        self.searchUseCase = searchUseCase
        self.onSelectFlight = onSelectFlight
    }

    func onAppear() async {
        state = .loading
        do {
            let results = try await searchUseCase.execute(query: query)
            state = results.isEmpty ? .empty : .loaded(results)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func select(_ option: FlightOption) { onSelectFlight(option) }
}

struct FlightResultsView: View {
    @Bindable var viewModel: FlightResultsViewModel
    var body: some View {
        Group {
            switch viewModel.state {
            case .loading: LoadingView()
            case .empty:   EmptyStateView(title: "No flights found", message: "Try another date.")
            case .error(let e): ErrorView(error: e, retry: { Task { await viewModel.onAppear() } })
            case .loaded(let flights):
                List(flights) { option in
                    Button { viewModel.select(option) } label: {
                        if let seg = option.segments.first {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(seg.airline).font(.headline)
                                    Text(seg.flightNumber).font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(option.totalFare.formatted()).font(.headline)
                                }
                                HStack {
                                    Text(seg.departure.formatted(.dateTime.hour().minute()))
                                    Text("→")
                                    Text(seg.arrival.formatted(.dateTime.hour().minute()))
                                    Text("· \(option.totalDurationMinutes / 60)h \(option.totalDurationMinutes % 60)m").font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    if option.seatsLeft <= 5 { Text("\(option.seatsLeft) left").font(.caption).foregroundStyle(FinColors.warning) }
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("\(viewModel.query.origin.iataCode) → \(viewModel.query.destination.iataCode)")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Flight Booking Review

@Observable @MainActor
final class FlightBookingReviewViewModel {
    enum State { case idle, loading, success(TravelBooking), error(VaultError) }
    private(set) var state: State = .idle
    let option: FlightOption
    var passengers: [FlightPassenger] = [FlightPassenger(id: UUID(), name: "", age: 25)]
    var selectedAccountID: UUID?
    private(set) var accounts: [Account] = []
    private let accountsRepository: any AccountsRepositorying
    private let bookUseCase: any BookFlightUseCasing
    private let onSuccess: (TravelBooking) -> Void

    init(option: FlightOption, accountsRepository: any AccountsRepositorying, bookUseCase: any BookFlightUseCasing, onSuccess: @escaping (TravelBooking) -> Void) {
        self.option = option
        self.accountsRepository = accountsRepository
        self.bookUseCase = bookUseCase
        self.onSuccess = onSuccess
    }

    func onAppear() async {
        accounts = (try? await accountsRepository.fetchAccounts()) ?? []
        selectedAccountID = accounts.first?.id
    }

    func addPassenger() { passengers.append(FlightPassenger(id: UUID(), name: "", age: 25)) }
    func removePassenger(at offsets: IndexSet) { guard passengers.count > 1 else { return }; passengers.remove(atOffsets: offsets) }

    func book() async {
        guard let id = selectedAccountID else { return }
        state = .loading
        do {
            let booking = try await bookUseCase.execute(option: option, passengers: passengers, sourceAccountID: id)
            state = .success(booking)
            onSuccess(booking)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }
}

struct FlightBookingReviewView: View {
    @Bindable var viewModel: FlightBookingReviewViewModel
    var body: some View {
        Form {
            if let seg = viewModel.option.segments.first {
                Section("Flight") {
                    LabeledContent("Flight", value: "\(seg.airline) \(seg.flightNumber)")
                    LabeledContent("Departure", value: seg.departure.formatted())
                    LabeledContent("Fare", value: viewModel.option.totalFare.formatted())
                }
            }
            Section("Passengers") {
                ForEach($viewModel.passengers) { $pax in
                    HStack {
                        TextField("Full name", text: $pax.name)
                        Stepper("\(pax.age)", value: $pax.age, in: 1...120)
                    }
                }
                .onDelete(perform: viewModel.removePassenger)
                Button("Add Passenger", action: viewModel.addPassenger)
            }
            if !viewModel.accounts.isEmpty {
                Section("Pay from") {
                    Picker("Account", selection: $viewModel.selectedAccountID) {
                        ForEach(viewModel.accounts) { Text("•••\($0.accountNumberSuffix)").tag(Optional($0.id)) }
                    }
                }
            }
            Section {
                Button("Book & Pay") { Task { await viewModel.book() } }
                    .disabled(viewModel.passengers.contains { $0.name.isEmpty })
                if case .error(let e) = viewModel.state { Text(e.localizedDescription).foregroundStyle(FinColors.loss) }
            }
        }
        .navigationTitle("Booking Review")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Booking Confirmation

struct BookingConfirmationView: View {
    let booking: TravelBooking
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(FinColors.gain)
            Text("Booking Confirmed!")
                .font(.title.bold())
            Text(booking.totalFare.formatted())
                .font(.title2)
                .foregroundStyle(.secondary)
            referenceView
            Spacer()
            Button("Done", action: onDone)
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 40)
        }
        .padding()
    }

    @ViewBuilder
    private var referenceView: some View {
        switch booking.kind {
        case .train(_, _, _, let pnr):
            LabeledContent("PNR", value: pnr)
                .padding()
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        case .flight(_, _, let ref):
            LabeledContent("Booking Ref", value: ref)
                .padding()
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Transaction History

@Observable @MainActor
final class TransactionHistoryViewModel {
    enum State { case loading, loaded([PaymentReceipt]), empty, error(VaultError) }
    private(set) var state: State = .loading
    var filterKinds: [PaymentsFilter.Kind]? = nil
    var filterStart: Date? = nil
    var filterEnd: Date? = nil
    private let loadHistoryUseCase: any LoadTransactionHistoryUseCasing
    let initialFilter: PaymentsFilter?
    private let onReceiptTapped: (PaymentReceipt) -> Void

    init(loadHistoryUseCase: any LoadTransactionHistoryUseCasing, initialFilter: PaymentsFilter?, onReceiptTapped: @escaping (PaymentReceipt) -> Void) {
        self.loadHistoryUseCase = loadHistoryUseCase
        self.initialFilter = initialFilter
        self.onReceiptTapped = onReceiptTapped
        if let f = initialFilter { filterStart = f.startDate; filterEnd = f.endDate; filterKinds = f.kinds }
    }

    func onAppear() async {
        state = .loading
        let filter = PaymentsFilter(startDate: filterStart, endDate: filterEnd, kinds: filterKinds, accountSuffix: nil)
        do {
            let receipts = try await loadHistoryUseCase.execute(filter: filter)
            state = receipts.isEmpty ? .empty : .loaded(receipts)
        } catch let e as VaultError { state = .error(e) }
        catch { state = .error(.validation(.unknown)) }
    }

    func tap(_ receipt: PaymentReceipt) { onReceiptTapped(receipt) }

    var grouped: [String: [PaymentReceipt]] {
        guard case .loaded(let receipts) = state else { return [:] }
        return Dictionary(grouping: receipts) { receipt in
            if Calendar.current.isDateInToday(receipt.completedAt) { return "Today" }
            if Calendar.current.isDateInYesterday(receipt.completedAt) { return "Yesterday" }
            return receipt.completedAt.formatted(.dateTime.day().month())
        }
    }
}

struct TransactionHistoryView: View {
    @Bindable var viewModel: TransactionHistoryViewModel

    var body: some View {
        Group {
            switch viewModel.state {
            case .loading: LoadingView()
            case .empty:   EmptyStateView(title: "No transactions", message: "Make your first payment to see history here.")
            case .error(let e): ErrorView(error: e, retry: { Task { await viewModel.onAppear() } })
            case .loaded(let receipts):
                List {
                    let groups = viewModel.grouped
                    ForEach(["Today", "Yesterday"].filter { groups[$0] != nil } + groups.keys.filter { $0 != "Today" && $0 != "Yesterday" }.sorted(by: >), id: \.self) { section in
                        Section(section) {
                            ForEach(groups[section] ?? []) { receipt in
                                Button { viewModel.tap(receipt) } label: { PaymentReceiptRow(receipt: receipt) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("All Transactions")
        .task { await viewModel.onAppear() }
    }
}

// MARK: - Transaction Detail

struct TransactionDetailView: View {
    let receipt: PaymentReceipt

    private var shareText: String {
        var lines = [
            "FinVault Payment Receipt",
            "Reference: \(receipt.referenceID)",
            "Amount: \(receipt.amount.formatted())",
            "To/From: \(receipt.counterpartyName)",
            "Date: \(receipt.completedAt.formatted(.dateTime.day().month().year().hour().minute()))",
            "Account: •••\(receipt.sourceAccountSuffix)"
        ]
        if let note = receipt.note { lines.append("Note: \(note)") }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        List {
            Section {
                LabeledContent("To / From", value: receipt.counterpartyName)
                LabeledContent("Amount", value: receipt.amount.formatted())
                LabeledContent("Type", value: receipt.kind.rawValue.capitalized)
                LabeledContent("Reference", value: receipt.referenceID)
                LabeledContent("Date", value: receipt.completedAt.formatted())
                if let note = receipt.note { LabeledContent("Note", value: note) }
                LabeledContent("Account", value: "•••\(receipt.sourceAccountSuffix)")
            }
        }
        .navigationTitle("Transaction")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: shareText) {
                    Label("Share Receipt", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}

// MARK: - QR Scanner helpers (UIKit bridge)

private final class PreviewUIView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

private struct CameraPreviewView: UIViewRepresentable {
    let scanUseCase: any ScanQRUseCasing
    let onScanned: (UPIPrefill) -> Void
    let onError: (String) -> Void

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        var parent: CameraPreviewView
        let session = AVCaptureSession()
        private var hasScanned = false

        init(parent: CameraPreviewView) { self.parent = parent }

        func metadataOutput(_ output: AVCaptureMetadataOutput,
                            didOutput objects: [AVMetadataObject],
                            from connection: AVCaptureConnection) {
            guard !hasScanned,
                  let obj = objects.first as? AVMetadataMachineReadableCodeObject,
                  let raw = obj.stringValue else { return }
            hasScanned = true
            let useCase = parent.scanUseCase
            let onScanned = parent.onScanned
            let onError = parent.onError
            Task { @MainActor in
                do {
                    let prefill = try await useCase.execute(rawPayload: raw)
                    onScanned(prefill)
                } catch let e as VaultError {
                    onError(e.localizedDescription)
                    try? await Task.sleep(for: .seconds(2))
                    self.hasScanned = false
                } catch {
                    self.hasScanned = false
                }
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        let session = context.coordinator.session
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        DispatchQueue.global(qos: .userInitiated).async {
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return }
            session.addInput(input)
            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else { return }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(context.coordinator, queue: .main)
            output.metadataObjectTypes = [.qr]
            session.startRunning()
        }
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: PreviewUIView, coordinator: Coordinator) {
        coordinator.session.stopRunning()
    }
}

// MARK: - QR Scanner

struct QRScannerView: View {
    let onScanned: (UPIPrefill) -> Void
    let onCancel: () -> Void
    let scanUseCase: any ScanQRUseCasing
    @State private var errorMessage: String?
    @State private var permissionStatus = AVCaptureDevice.authorizationStatus(for: .video)

    var body: some View {
        Group {
            switch permissionStatus {
            case .denied, .restricted:
                permissionDeniedView
            case .notDetermined:
                ProgressView().task {
                    await AVCaptureDevice.requestAccess(for: .video)
                    permissionStatus = AVCaptureDevice.authorizationStatus(for: .video)
                }
            default:
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    scannerBody
                } else {
                    noCameraView
                }
            }
        }
    }

    private var scannerBody: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreviewView(
                scanUseCase: scanUseCase,
                onScanned: onScanned,
                onError: { msg in errorMessage = msg }
            )
            .ignoresSafeArea()
            VStack {
                HStack {
                    Button { onCancel() } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(.white)
                            .padding(16)
                    }
                    Spacer()
                }
                Spacer()
                finderOverlay
                Text("Align QR code inside the frame")
                    .foregroundStyle(.white)
                    .font(.subheadline)
                    .padding(.top, 16)
                Spacer()
                if let err = errorMessage {
                    Text(err)
                        .foregroundStyle(FinColors.loss)
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                        .padding(.bottom, 24)
                }
            }
        }
        .ignoresSafeArea()
    }

    private var finderOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.white.opacity(0.4), lineWidth: 1)
                .frame(width: 240, height: 240)
            cornerMarks
        }
    }

    private var cornerMarks: some View {
        let size: CGFloat = 24
        let thickness: CGFloat = 3
        let r: CGFloat = 6
        let corners: [(h: CGFloat, v: CGFloat)] = [(-1,-1),(1,-1),(-1,1),(1,1)]
        return ZStack {
            ForEach(0..<4) { i in
                let hSign = corners[i].h
                let vSign = corners[i].v
                Path { p in
                    let ox: CGFloat = 120 * hSign
                    let oy: CGFloat = 120 * vSign
                    p.move(to: CGPoint(x: ox, y: oy - vSign * (size - r)))
                    p.addArc(center: CGPoint(x: ox - hSign * r, y: oy - vSign * r),
                             radius: r,
                             startAngle: .degrees(vSign > 0 ? 90 : -90),
                             endAngle: .degrees(hSign > 0 ? 0 : 180),
                             clockwise: hSign > 0 ? vSign > 0 : vSign < 0)
                    p.addLine(to: CGPoint(x: ox - hSign * (size - r), y: oy))
                }
                .stroke(Color.white, lineWidth: thickness)
            }
        }
        .frame(width: 240, height: 240)
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Camera access required").font(.headline)
            Text("Enable camera access in Settings to scan QR codes.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(.borderedProminent)
            Button("Cancel", action: onCancel)
        }
        .padding()
    }

    private var noCameraView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("No camera available").font(.headline)
            Text("Scanner requires a device. Try 'Pay to UPI ID' instead.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Cancel", action: onCancel)
        }
        .padding()
    }
}

// MARK: - Flow Layout (for train class pills)

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        var x: CGFloat = 0; var y: CGFloat = 0; var rowHeight: CGFloat = 0; var maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing; rowHeight = max(rowHeight, size.height); maxX = max(maxX, x)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX; var y = bounds.minY; var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing; rowHeight = max(rowHeight, size.height)
        }
    }
}
