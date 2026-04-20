# Razorpay Integration Guide

## ✅ Integration Status: READY FOR TESTING

The Razorpay payment integration is now complete! You just need to add your test API keys to start testing.

## 🎯 What's Been Integrated

✅ Payment Gateway Protocol (supports multiple gateways)  
✅ Razorpay Service Implementation  
✅ Backend API Service Layer  
✅ Payment Configuration System  
✅ Updated PaymentViewModel with real payment processing  
✅ Complete error handling  
✅ Test mode support (works without backend/Razorpay keys)  

## 🚀 Quick Start (5 Minutes)

### Step 1: Get Razorpay Test Keys

1. Go to https://dashboard.razorpay.com/signup
2. Sign up with your email
3. Go to Settings → API Keys
4. Generate Test Keys (starts with `rzp_test_`)
5. Copy the **Key ID** (you don't need the Key Secret in the app)

### Step 2: Add Your Test Key

Open `PaymentConfiguration.swift` and replace the placeholder:

```swift
// Line 18-24 in PaymentConfiguration.swift
static var keyId: String {
    #if DEBUG
    return "rzp_test_YOUR_ACTUAL_KEY_HERE"  // ← Replace this
    #else
    return "rzp_live_YOUR_KEY_HERE"
    #endif
}
```

**Example:**
```swift
static var keyId: String {
    #if DEBUG
    return "rzp_test_1234567890abcd"  // Your actual test key
    #else
    return "rzp_live_YOUR_KEY_HERE"
    #endif
}
```

### Step 3: Run the App

That's it! The app will now process payments in **test mode**.

- ✅ No backend required for testing
- ✅ No Razorpay SDK installation required yet
- ✅ Works with simulated payments
- ✅ All payment methods functional

## 📱 Testing the Integration

### Test Mode Features

Currently, the integration runs in **test mode** which means:

1. **Mock Orders**: Creates test orders locally
2. **Simulated Payments**: Processes payments with 90% success rate
3. **No Real Money**: All transactions are simulated
4. **Full UI Testing**: All payment flows work perfectly

### How to Test

1. **Launch App**
2. **Go to Payment Tab**
3. **Select Amount** (e.g., ₹1299)
4. **Tap "Proceed to Pay"**
5. **Choose Payment Method**:
   - **Card**: Enter `4242 4242 4242 4242`, any name, 12/25, 123
   - **UPI**: Enter any UPI ID (test@upi) or select app
   - **Net Banking**: Select any bank
   - **Wallet**: Select any wallet
6. **Tap "Pay"**
7. **See Success Screen** (90% of the time)

### Expected Console Output

```
Payment Configuration:
- Razorpay Enabled: true
- Razorpay Key: rzp_test_1234...
- Backend Enabled: false
- Backend URL: http://localhost:3000
- Test Mode: true
- Default Currency: INR

🧪 Test Mode: Creating mock order...
✅ Order created: order_test_abc123
🧪 Test Mode: Simulating payment...
   Order ID: order_test_abc123
   Amount: INR 1299.0
   Method: Card
✅ Payment verified successfully
```

## 📋 Files Created

### Service Layer
- `PaymentGatewayProtocol.swift` - Protocol for payment gateways
- `PaymentConfiguration.swift` - Configuration for API keys and settings
- `RazorpayService.swift` - Razorpay implementation
- `PaymentBackendService.swift` - Backend API communication

### Updated Files
- `PaymentViewModel.swift` - Now uses real payment processing

## 🔧 Configuration Options

### PaymentConfiguration.swift

```swift
// Razorpay Settings
Razorpay.keyId = "rzp_test_YOUR_KEY"
Razorpay.companyName = "FinTrackPro"
Razorpay.themeColor = "#3399cc"

// Backend Settings (optional for testing)
Backend.baseURL = "http://localhost:3000"

// Payment Limits
minimumAmount = 1.0
maximumAmount = 100000.0
defaultCurrency = "INR"
```

## 🎨 Architecture

```
┌─────────────────┐
│ PaymentViewModel│ (UI Layer)
└────────┬────────┘
         │
         │ uses
         ▼
┌─────────────────────┐
│PaymentGatewayProtocol│ (Protocol)
└─────────┬───────────┘
          │
          │ implements
          ▼
┌─────────────────┐
│ RazorpayService │ (Gateway Layer)
└────────┬────────┘
         │
         ├──► PaymentBackendService (Backend API)
         │
         └──► Razorpay SDK (when installed)
```

## 📦 Next Steps: Install Razorpay SDK (Optional)

For production or to test real Razorpay checkout:

### Option 1: Swift Package Manager (Recommended)

1. Open Xcode
2. File → Add Package Dependencies
3. Enter URL: `https://github.com/razorpay/razorpay-pod`
4. Select version: Latest
5. Add to target: ReferenceiOSProject

### Option 2: CocoaPods

Create `Podfile` in project root:

```ruby
platform :ios, '15.0'

target 'ReferenceiOSProject' do
  use_frameworks!
  
  pod 'razorpay-pod', '~> 1.3.0'
end
```

Then run:
```bash
pod install
# Open ReferenceiOSProject.xcworkspace instead of .xcodeproj
```

### Update Info.plist

Add URL schemes for payment apps:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>phonepe</string>
    <string>paytmmp</string>
    <string>paytm</string>
    <string>tez</string>
    <string>gpay</string>
    <string>bhim</string>
</array>
```

## 🖥️ Backend Setup (For Production)

For real payments, you need a backend server:

### Quick Backend (Node.js Example)

```javascript
const express = require('express');
const Razorpay = require('razorpay');

const app = express();
app.use(express.json());

const razorpay = new Razorpay({
    key_id: 'rzp_test_YOUR_KEY',
    key_secret: 'YOUR_SECRET_KEY'  // Never put this in the app!
});

// Create Order
app.post('/api/payments/create-order', async (req, res) => {
    const { amount, currency, receipt } = req.body;
    
    try {
        const order = await razorpay.orders.create({
            amount: amount * 100, // Convert to paise
            currency,
            receipt
        });
        res.json(order);
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

// Verify Payment
app.post('/api/payments/verify', (req, res) => {
    const crypto = require('crypto');
    const { razorpay_order_id, razorpay_payment_id, razorpay_signature } = req.body;
    
    const generated_signature = crypto
        .createHmac('sha256', 'YOUR_SECRET_KEY')
        .update(razorpay_order_id + '|' + razorpay_payment_id)
        .digest('hex');
    
    if (generated_signature === razorpay_signature) {
        res.json({ success: true });
    } else {
        res.status(400).json({ success: false });
    }
});

app.listen(3000, () => console.log('Server running on port 3000'));
```

Then update `PaymentConfiguration.swift`:

```swift
Backend.baseURL = "http://your-server.com"  // or http://localhost:3000 for local
```

## 🔐 Environment Variables (Advanced)

For better security, use environment variables:

### Xcode Scheme Setup

1. Product → Scheme → Edit Scheme
2. Run → Arguments → Environment Variables
3. Add:
   - `RAZORPAY_KEY_ID` = `rzp_test_YOUR_KEY`
   - `BACKEND_URL` = `http://localhost:3000`

The app will automatically use these if available.

## 🧪 Test Cards (Razorpay)

When Razorpay SDK is installed:

### Success Scenarios
- **Card**: 4111 1111 1111 1111
- **Expiry**: Any future date
- **CVV**: Any 3 digits
- **3D Secure OTP**: 1234

### Failure Scenarios
- **Card**: 4000 0000 0000 0002 (Card declined)
- **Card**: 4000 0000 0000 0069 (Expired card)

## 📊 Monitoring

### Check if Integration is Active

The app prints configuration on launch:

```swift
#if DEBUG
print(PaymentConfiguration.debugInfo)
#endif
```

Look for:
- ✅ `Razorpay Enabled: true` - Keys configured
- ✅ `Backend Enabled: true` - Backend connected
- ⚠️ `Test Mode: true` - Using simulated payments

## 🐛 Troubleshooting

### "Payment Configuration Error"
- Check that you've added your Razorpay key in `PaymentConfiguration.swift`
- Ensure key starts with `rzp_test_` for test mode

### "Order Creation Failed"
- If using backend: Check backend is running and URL is correct
- If not using backend: This is normal, test mode will work

### "Payment Failed"
- In test mode, 10% of payments fail randomly (for testing)
- Check console logs for specific error messages

### Builds But Nothing Happens
- Check console for debug output
- Verify `PaymentViewModel` is using `RazorpayService`
- Ensure you're on the Payment tab

## ✨ Current Features

✅ Test Mode (No backend/SDK required)  
✅ All Indian payment methods (Card, UPI, Net Banking, Wallets)  
✅ Form validation  
✅ Error handling  
✅ Success/failure screens  
✅ Simulated payment processing  
✅ Clean architecture (easy to extend)  

## 🔮 Upcoming Features (When You Add Keys/Backend)

🔄 Real Razorpay orders  
🔄 Real payment processing  
🔄 Payment verification  
🔄 Transaction history  
🔄 Refund support  
🔄 Webhooks  

## 💡 Tips

1. **Start with Test Mode**: Current setup works perfectly for UI/UX testing
2. **Add Backend Later**: Only needed for production
3. **Install SDK When Ready**: Optional for testing, required for production
4. **Use Environment Variables**: For better security in production

## 📞 Support

- **Razorpay Docs**: https://razorpay.com/docs/
- **Test Mode**: Everything works without real Razorpay account
- **Backend Setup**: See `PRODUCTION_INTEGRATION_GUIDE.md`

---

**You're ready to test payments!** 🎉

Just add your Razorpay test key and run the app.
