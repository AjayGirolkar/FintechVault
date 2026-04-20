# Payment Module - Production Integration Guide

## ⚠️ Current Status: NOT PRODUCTION READY

This payment module is currently a **UI prototype with simulated payment processing**. It does NOT process real payments.

## 🎯 Individual Developer? You're in the Right Place!

**Good News**: You CAN integrate payment gateways as an individual developer without business registration!

**Requirements**:
- ✅ Personal PAN Card
- ✅ Bank account in your name
- ✅ Aadhaar for KYC
- ❌ NO business registration needed to start
- ❌ NO GST registration required initially

**Transaction Limits (Individual Account)**:
- Razorpay: ₹50,000 per transaction, ₹10 lakh/month
- Stripe: Higher limits, more flexible
- Can upgrade to business account anytime for higher limits

**Quick Start for Individual Developers** (Jump to Section 2):
1. Sign up for Razorpay/Stripe as "Individual/Freelancer"
2. Complete KYC with personal documents (2-3 days)
3. Get test keys immediately (start developing today!)
4. Get live keys after KYC approval
5. Start accepting payments!

---

## What You Have Now

✅ Complete payment UI/UX
✅ Form validation
✅ Multiple payment methods (Card, UPI, Net Banking, Wallet)
✅ MVVM architecture
✅ Error handling UI

❌ NO actual payment gateway integration
❌ NO server communication
❌ NO transaction processing
❌ NO security measures

## Steps to Make Production Ready

### 1. Choose a Payment Gateway

#### For India (Recommended for your app):

**Option A: Razorpay** (Most popular in India)
- Supports UPI, Cards, Net Banking, Wallets
- Indian company, optimized for Indian payments
- Easy integration with Swift SDK
- Cost: 2% per transaction

**Option B: Stripe** (Global)
- Best for international payments
- Supports Indian payment methods via Stripe India
- Excellent documentation
- Cost: 2.9% + ₹2 per transaction

**Option C: PayU** (India-focused)
- Lower fees for high volume
- Supports all Indian payment methods

**Option D: Cashfree** (India)
- Competitive pricing
- Good for startups

#### Recommendation:
Start with **Razorpay** for Indian market - it has the best support for UPI, Indian cards, and wallets.

### 2. Register with Payment Gateway

#### 🎯 For Individual Developers (No Business Required)

**Yes, you can integrate payments as an individual developer!**

##### Option 1: Razorpay Individual Account (Recommended for India)

1. **Create Individual/Freelancer Account**
   - Go to https://razorpay.com/
   - Sign up and select "Individual/Freelancer/Proprietor"
   - No business registration required
   
2. **KYC Requirements (Individual)**
   - PAN Card (mandatory)
   - Bank Account in your name
   - Aadhaar Card for verification
   - Address proof
   - Takes 2-3 business days for approval
   
3. **Transaction Limits (Individual)**
   - ₹50,000 per transaction
   - ₹10 lakh per month initially
   - Can be increased with business registration later
   
4. **Get API Keys**
   - Dashboard → Settings → API Keys
   - Get Test Keys immediately (for development)
   - Get Live Keys after KYC approval
   
5. **Install SDK**
```bash
# Add to your Podfile
pod 'razorpay-pod', '~> 1.3.0'

# Or use Swift Package Manager
https://github.com/razorpay/razorpay-pod
```

##### Option 2: Stripe Individual Account (Good for Global)

1. **Create Account**
   - Go to https://stripe.com/
   - Sign up with personal details
   - Individual accounts accepted
   
2. **KYC Requirements**
   - PAN Card
   - Bank Account
   - Address proof
   - Easier approval than Razorpay for individuals
   
3. **Install SDK**
```bash
# Add to your Podfile
pod 'Stripe'

# Or Swift Package Manager
https://github.com/stripe/stripe-ios
```

##### Option 3: Apple Pay (Easiest - No Payment Gateway KYC Needed)

1. **Requirements**
   - Apple Developer Account ($99/year)
   - Merchant ID in Apple Developer Portal
   - Connect to Stripe or Razorpay backend
   
2. **Advantages**
   - No separate payment gateway registration needed initially
   - Native iOS experience
   - Works through your Stripe/Razorpay account
   - Apple handles payment UI
   
3. **Setup**
   - Create Merchant ID in Apple Developer Portal
   - Enable Apple Pay capability in Xcode
   - Connect to your Stripe/Razorpay account

##### Comparison for Individual Developers

| Feature | Razorpay Individual | Stripe Individual | Apple Pay |
|---------|-------------------|------------------|-----------|
| Business Registration | Not required | Not required | Not required |
| Approval Time | 2-3 days | 1-2 days | Same day |
| Transaction Limit | ₹50K/txn | No strict limit | Depends on backend |
| Monthly Limit | ₹10L/month | Higher | Depends on backend |
| Fees | 2% | 2.9% + ₹2 | Backend fees apply |
| Indian Methods | Excellent | Good | Through backend |
| Setup Difficulty | Medium | Easy | Easy |
| Best For | Indian market | Global market | iOS-first apps |

##### Recommended Path for Individual Developers

**Phase 1: Development (0-2 months)**
- Use Razorpay/Stripe test mode
- Integrate SDK and test all flows
- No KYC required for test mode
- Free to use

**Phase 2: Launch Preparation (Month 3)**
- Apply for individual account with Razorpay or Stripe
- Complete KYC with personal documents
- Get live API keys
- Start with small transaction limits

**Phase 3: Growth (Month 4+)**
- Monitor transaction volume
- If you hit limits, register as business
- Upgrade account for higher limits
- Add Apple Pay for better UX

### 3. Backend Integration Required

**CRITICAL: You CANNOT process payments directly from the iOS app!**

You need a backend server to:
- Create payment orders
- Verify payment signatures
- Store transaction records
- Handle webhooks
- Protect API keys (NEVER store in app)

#### Backend Architecture:

```
iOS App → Your Backend → Payment Gateway → Bank
         ←            ←                   ←
```

#### Required Backend Endpoints:

```swift
// 1. Create Order
POST /api/payments/create-order
Request: {
    "amount": 1299,
    "currency": "INR",
    "customer_id": "user_123"
}
Response: {
    "order_id": "order_xyz",
    "amount": 1299,
    "currency": "INR",
    "razorpay_key": "rzp_test_xxx"
}

// 2. Verify Payment
POST /api/payments/verify
Request: {
    "razorpay_order_id": "order_xyz",
    "razorpay_payment_id": "pay_123",
    "razorpay_signature": "signature_abc"
}
Response: {
    "success": true,
    "transaction_id": "txn_456"
}

// 3. Get Payment Status
GET /api/payments/status/{order_id}
Response: {
    "status": "captured",
    "amount": 1299,
    "method": "upi",
    "created_at": "2026-04-14T10:30:00Z"
}
```

### 4. Code Changes Required

#### Create Payment Service Layer

Create a new file: `PaymentService.swift`

```swift
import Foundation

protocol PaymentServiceProtocol {
    func createOrder(amount: Double, currency: String) async throws -> PaymentOrder
    func verifyPayment(orderId: String, paymentId: String, signature: String) async throws -> PaymentVerification
    func getPaymentStatus(orderId: String) async throws -> PaymentStatusResponse
}

struct PaymentOrder: Codable {
    let orderId: String
    let amount: Double
    let currency: String
    let razorpayKey: String
}

struct PaymentVerification: Codable {
    let success: Bool
    let transactionId: String?
    let message: String?
}

struct PaymentStatusResponse: Codable {
    let status: PaymentStatus
    let amount: Double
    let method: String?
    let createdAt: Date
}

class PaymentService: PaymentServiceProtocol {
    private let baseURL = "https://your-api.com" // Replace with your backend
    
    func createOrder(amount: Double, currency: String) async throws -> PaymentOrder {
        let url = URL(string: "\(baseURL)/api/payments/create-order")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = ["amount": amount, "currency": currency]
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw PaymentServiceError.createOrderFailed
        }
        
        return try JSONDecoder().decode(PaymentOrder.self, from: data)
    }
    
    func verifyPayment(orderId: String, paymentId: String, signature: String) async throws -> PaymentVerification {
        let url = URL(string: "\(baseURL)/api/payments/verify")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = [
            "razorpay_order_id": orderId,
            "razorpay_payment_id": paymentId,
            "razorpay_signature": signature
        ]
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw PaymentServiceError.verificationFailed
        }
        
        return try JSONDecoder().decode(PaymentVerification.self, from: data)
    }
    
    func getPaymentStatus(orderId: String) async throws -> PaymentStatusResponse {
        let url = URL(string: "\(baseURL)/api/payments/status/\(orderId)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(PaymentStatusResponse.self, from: data)
    }
}

enum PaymentServiceError: LocalizedError {
    case createOrderFailed
    case verificationFailed
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .createOrderFailed: return "Failed to create payment order"
        case .verificationFailed: return "Payment verification failed"
        case .networkError: return "Network error occurred"
        }
    }
}
```

#### Update PaymentViewModel

Replace the `processPayment()` method:

```swift
// Add payment service
private let paymentService: PaymentServiceProtocol

init(amount: Double, currency: String = "INR", paymentService: PaymentServiceProtocol = PaymentService()) {
    self.amount = amount
    self.currency = currency
    self.paymentService = paymentService
    loadSavedCards()
}

func processPayment() async {
    isProcessing = true
    errorMessage = nil
    paymentStatus = .processing
    
    do {
        // Step 1: Create order on backend
        let order = try await paymentService.createOrder(amount: amount, currency: currency)
        
        // Step 2: Launch Razorpay SDK based on payment method
        switch selectedPaymentMethod {
        case .card:
            try await processCardPayment(order: order)
        case .upi:
            try await processUPIPayment(order: order)
        case .netBanking:
            try await processNetBankingPayment(order: order)
        case .wallet:
            try await processWalletPayment(order: order)
        }
        
        // Step 3: Payment will complete via Razorpay SDK callbacks
        // See RazorpayDelegate implementation below
        
    } catch {
        paymentStatus = .failed
        errorMessage = error.localizedDescription
        isProcessing = false
    }
}

private func processCardPayment(order: PaymentOrder) async throws {
    // Launch Razorpay with prefilled card details
    // This requires Razorpay SDK integration
}

private func processUPIPayment(order: PaymentOrder) async throws {
    // Launch Razorpay with UPI flow
}

// Implement for other methods...
```

### 5. Razorpay SDK Integration (Example)

#### Install Razorpay

Add to your `Info.plist`:
```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>phonepe</string>
    <string>paytm</string>
    <string>tez</string>
    <string>gpay</string>
</array>
```

#### Create Razorpay Manager

```swift
import Razorpay

class RazorpayManager: NSObject, RazorpayPaymentCompletionProtocol {
    static let shared = RazorpayManager()
    private var razorpay: RazorpayCheckout?
    private var paymentCompletion: ((Result<String, Error>) -> Void)?
    
    func initiatePayment(
        order: PaymentOrder,
        prefillDetails: [String: Any],
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        self.paymentCompletion = completion
        
        razorpay = RazorpayCheckout.initWithKey(order.razorpayKey, andDelegate: self)
        
        var options: [String: Any] = [
            "amount": order.amount * 100, // Amount in paise
            "currency": order.currency,
            "order_id": order.orderId,
            "name": "FinTrackPro",
            "description": "Payment for services",
            "prefill": prefillDetails
        ]
        
        razorpay?.open(options)
    }
    
    // Razorpay Delegate Methods
    func onPaymentSuccess(_ payment_id: String, andData response: [AnyHashable: Any]?) {
        paymentCompletion?(.success(payment_id))
    }
    
    func onPaymentError(_ code: Int32, description str: String, andData response: [AnyHashable: Any]?) {
        let error = NSError(domain: "RazorpayError", code: Int(code), userInfo: [NSLocalizedDescriptionKey: str])
        paymentCompletion?(.failure(error))
    }
}
```

### 6. Security Checklist

#### CRITICAL Security Requirements:

- [ ] **NEVER store API keys in the app** - Always fetch from backend
- [ ] **All payment APIs must be on backend** - Never call payment gateway directly from app
- [ ] **Use HTTPS only** - No HTTP connections allowed
- [ ] **Implement SSL pinning** - Prevent man-in-the-middle attacks
- [ ] **Encrypt sensitive data** - Card details, UPI IDs before sending
- [ ] **Input validation on backend** - Don't trust client-side validation
- [ ] **Implement rate limiting** - Prevent abuse
- [ ] **Log all transactions** - For audit trail
- [ ] **PCI DSS compliance** - If storing card data (use tokenization instead)
- [ ] **Test in sandbox first** - Never test with real money initially

#### Additional Security:

```swift
// Add to your PaymentService
struct SecurityConfig {
    static let publicKey = "-----BEGIN PUBLIC KEY-----\n...\n-----END PUBLIC KEY-----"
    
    static func encryptCardData(_ cardData: [String: Any]) throws -> String {
        // Implement RSA encryption with public key
        // Send encrypted data to backend
        // Backend decrypts with private key
    }
}
```

### 7. Testing Strategy

#### Phase 1: Test Mode
1. Use Razorpay test API keys
2. Use test cards: 4111 1111 1111 1111
3. Test all payment methods
4. Test failure scenarios

#### Phase 2: Staging
1. Deploy backend to staging
2. Test with real test accounts
3. Verify webhooks
4. Test edge cases

#### Phase 3: Production
1. Complete KYC with payment gateway
2. Get live API keys
3. Start with small amounts
4. Monitor all transactions
5. Have rollback plan

### 8. Backend Sample (Node.js/Express)

```javascript
// server.js
const express = require('express');
const Razorpay = require('razorpay');
const crypto = require('crypto');

const app = express();
app.use(express.json());

const razorpay = new Razorpay({
    key_id: process.env.RAZORPAY_KEY_ID,
    key_secret: process.env.RAZORPAY_KEY_SECRET
});

// Create Order
app.post('/api/payments/create-order', async (req, res) => {
    const { amount, currency } = req.body;
    
    const options = {
        amount: amount * 100, // paise
        currency: currency,
        receipt: `receipt_${Date.now()}`
    };
    
    try {
        const order = await razorpay.orders.create(options);
        res.json({
            order_id: order.id,
            amount: order.amount / 100,
            currency: order.currency,
            razorpay_key: process.env.RAZORPAY_KEY_ID
        });
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

// Verify Payment
app.post('/api/payments/verify', (req, res) => {
    const { razorpay_order_id, razorpay_payment_id, razorpay_signature } = req.body;
    
    const generated_signature = crypto
        .createHmac('sha256', process.env.RAZORPAY_KEY_SECRET)
        .update(razorpay_order_id + '|' + razorpay_payment_id)
        .digest('hex');
    
    if (generated_signature === razorpay_signature) {
        // Payment verified - save to database
        res.json({ success: true, transaction_id: razorpay_payment_id });
    } else {
        res.status(400).json({ success: false, message: 'Invalid signature' });
    }
});

// Webhook to receive payment updates
app.post('/api/payments/webhook', (req, res) => {
    const webhook_signature = req.headers['x-razorpay-signature'];
    const webhook_secret = process.env.RAZORPAY_WEBHOOK_SECRET;
    
    const generated_signature = crypto
        .createHmac('sha256', webhook_secret)
        .update(JSON.stringify(req.body))
        .digest('hex');
    
    if (generated_signature === webhook_signature) {
        const event = req.body.event;
        const payment = req.body.payload.payment.entity;
        
        // Handle events: payment.captured, payment.failed, etc.
        console.log(`Event: ${event}, Payment ID: ${payment.id}`);
        
        // Update database
        
        res.json({ status: 'ok' });
    } else {
        res.status(400).json({ error: 'Invalid signature' });
    }
});

app.listen(3000, () => console.log('Server running on port 3000'));
```

### 9. Cost Estimation

#### Razorpay Pricing (as of 2026):
- UPI: 0% (free, but will change)
- Cards: 2% + GST
- Net Banking: 2% + GST
- Wallets: 2% + GST
- International Cards: 3% + GST

#### Example:
For ₹1,299 payment:
- Transaction Fee: ₹25.98 (2%)
- GST on Fee: ₹4.68 (18%)
- Total Fee: ₹30.66
- You Receive: ₹1,268.34

### 10. Compliance & Legal

- [ ] **PCI DSS**: Payment Card Industry Data Security Standard
- [ ] **RBI Guidelines**: Reserve Bank of India compliance
- [ ] **Terms of Service**: Clear refund/cancellation policy
- [ ] **Privacy Policy**: How payment data is handled
- [ ] **GST Registration**: For receiving payments
- [ ] **Business Registration**: Required for payment gateway approval

### 11. Production Checklist

Before going live:

- [ ] Backend deployed with HTTPS
- [ ] API keys secured (use environment variables)
- [ ] Database setup for transaction storage
- [ ] Webhook endpoint configured
- [ ] Error logging and monitoring (Sentry, DataDog)
- [ ] Customer support system for payment issues
- [ ] Refund process implemented
- [ ] Payment gateway KYC completed
- [ ] Load testing completed
- [ ] Security audit done
- [ ] Terms and privacy policy published
- [ ] Test with real money (small amounts)

### 12. Monitoring & Analytics

Track these metrics:
- Payment success rate
- Payment failure reasons
- Average transaction time
- Preferred payment methods
- Abandonment rate
- Refund rate

Tools:
- Razorpay Dashboard
- Google Analytics
- Firebase Analytics
- Custom backend analytics

## Quick Start for Development

1. **Get Razorpay Test Keys**: https://dashboard.razorpay.com/app/keys
2. **Create a simple backend**: Use the Node.js example above
3. **Add PaymentService.swift**: Use the code provided
4. **Update PaymentViewModel**: Replace simulation with real calls
5. **Test with test cards**: 4111 1111 1111 1111

## Need Help?

- Razorpay Docs: https://razorpay.com/docs/
- Stripe Docs: https://stripe.com/docs/
- Apple Pay Guide: https://developer.apple.com/apple-pay/
- SwiftUI Payment UI: Your current implementation is great!

## Alternative: Apple Pay (Simplest for iOS)

For the simplest integration, use Apple Pay:
- No UI needed (Apple provides it)
- Most secure
- Best user experience
- Works with Stripe/Razorpay

But you'll need:
- Paid Apple Developer account ($99/year)
- Stripe/Razorpay account
- Merchant ID setup

---

## 🚀 Quick Start Guide for Individual Developers (No Business)

### Step-by-Step: From Zero to Accepting Payments (7 Days)

#### Day 1: Sign Up & Get Test Keys (30 minutes)

1. **Sign up for Razorpay**
   ```
   → Go to https://razorpay.com/
   → Click "Sign Up"
   → Select "Individual/Freelancer"
   → Enter personal details
   → Get test keys immediately!
   ```

2. **Test Keys Available Instantly**
   - No KYC needed for test mode
   - Unlimited test transactions
   - All features available

#### Day 2-3: Build Backend (4-6 hours)

You can use:
- **Easiest**: Deploy Node.js example above to Heroku/Railway (Free tier)
- **Medium**: Use Firebase Cloud Functions (Free tier)
- **Advanced**: Your own server

**Quick Backend Setup (Railway.app - Free)**:
```bash
# Clone a starter template
git clone https://github.com/your-backend-template
cd backend
npm install

# Set environment variables
RAZORPAY_KEY_ID=your_test_key
RAZORPAY_KEY_SECRET=your_test_secret

# Deploy to Railway
railway deploy
```

#### Day 4-5: Integrate iOS App (6-8 hours)

1. Install Razorpay SDK
2. Add PaymentService.swift (provided above)
3. Update PaymentViewModel
4. Test with test cards: 4111 1111 1111 1111

#### Day 6: Complete KYC for Live Mode (15 minutes)

**Documents Needed (Individual)**:
- [ ] PAN Card photo
- [ ] Bank account details (passbook/cancelled cheque)
- [ ] Aadhaar Card front and back
- [ ] One selfie
- [ ] Address proof (utility bill/rent agreement)

**Submit via Razorpay Dashboard**:
```
Dashboard → Settings → Account & Settings → KYC
→ Select "Individual"
→ Upload documents
→ Wait 2-3 business days
```

#### Day 7: Go Live! (1 hour)

Once KYC approved:
1. Get live API keys from dashboard
2. Update backend with live keys
3. Test with small real payment (₹10)
4. Launch!

### Transaction Limits (Individual Account)

**Initial Limits**:
- ₹50,000 per transaction
- ₹10 lakh per month
- Unlimited transactions

**How to Increase Limits**:
1. Build transaction history (3-6 months)
2. Register as proprietorship/business
3. Submit GST certificate (if applicable)
4. Request limit increase

### When to Upgrade to Business Account

You should consider business registration when:
- Monthly transactions exceed ₹10 lakh
- Need transactions above ₹50,000
- Want to accept corporate payments
- Need GST invoicing
- Building a serious business

### Cost Breakdown for Individual Developers

**Setup Costs** (Optional):
- Apple Developer Account: $99/year (for Apple Pay)
- Domain: ₹500-1000/year (for backend)
- Hosting: ₹0-500/month (Railway/Heroku free tier works!)

**Per Transaction** (Razorpay Individual):
- UPI: Free initially (Razorpay absorbs cost)
- Cards: 2% + GST
- Net Banking: 2% + GST
- Wallets: 2% + GST

**Example**: ₹1,000 payment
- Fee: ₹20 (2%)
- GST: ₹3.60 (18% on fee)
- You receive: ₹976.40

### FAQ for Individual Developers

**Q: Do I need a company to accept payments?**
A: No! Individual/freelancer accounts work fine.

**Q: Can I use my personal bank account?**
A: Yes, that's required for individual accounts.

**Q: What if I don't have GST registration?**
A: Not required for individual accounts up to certain limits.

**Q: How long does KYC take?**
A: 2-3 business days typically.

**Q: Can I test without KYC?**
A: Yes! Test mode works immediately with no KYC.

**Q: What happens if I exceed ₹10L/month?**
A: Payments may be held. Register as business before hitting limits.

**Q: Can I upgrade to business later?**
A: Yes, seamlessly. Same account, just update KYC documents.

**Q: Is it legal to accept payments as individual?**
A: Yes, perfectly legal for freelancers and consultants.

**Q: Do I need to pay income tax on payments received?**
A: Yes, declare as business income in ITR. Consult a CA.

### Simplest Path: Use Stripe Instead

**Why Stripe Might Be Better for Individuals**:
- Easier approval process
- No strict transaction limits initially
- Better international support
- Excellent documentation
- Can upgrade seamlessly

**Stripe Individual Account**:
```
1. Sign up at stripe.com/in
2. Verify email
3. Submit PAN + Bank details
4. Get approved in 1-2 days
5. Start accepting payments!
```

**Stripe Fees**:
- 2.9% + ₹2 per transaction (slightly higher than Razorpay)
- No setup fees
- No monthly fees

### Your Current App is Ready!

The UI you have now works perfectly with both Razorpay and Stripe. Just:
1. Choose your payment gateway
2. Build the backend (4-6 hours)
3. Replace `simulatePaymentProcessing()` with real API calls
4. Done!

---

**Remember: Current implementation is UI-only. You need backend + payment gateway to accept real payments.**
**For Individual Developers: Start with test mode today, complete KYC by next week, go live in 7 days!**

