# How to Add Your Razorpay Test Key

## Quick Start (2 Methods)

### Method 1: Direct in Code ⚡ (Easiest - Recommended)

**Perfect for**: Testing, development, demo

1. **Get Your Test Key**:
   - Go to https://dashboard.razorpay.com/signup
   - Sign up (takes 2 minutes)
   - Navigate to: Settings → API Keys
   - Copy your **Key ID** (starts with `rzp_test_`)
   - Example: `rzp_test_1A2B3C4D5E6F7G8H`

2. **Add to Code**:
   - Open: `PaymentConfiguration.swift`
   - Find line 26 (inside the `keyId` computed property)
   - Replace the return statement:

```swift
// FIND THIS (Line 23-29):
static var keyId: String {
    #if DEBUG
    return ProcessInfo.processInfo.environment["RAZORPAY_KEY_ID"] ?? "rzp_test_YOUR_KEY_HERE"
    #else
    return ProcessInfo.processInfo.environment["RAZORPAY_KEY_ID"] ?? "rzp_live_YOUR_KEY_HERE"
    #endif
}

// CHANGE TO THIS:
static var keyId: String {
    #if DEBUG
    return "rzp_test_1A2B3C4D5E6F7G8H"  // ← Your actual test key
    #else
    return ProcessInfo.processInfo.environment["RAZORPAY_KEY_ID"] ?? "rzp_live_YOUR_KEY_HERE"
    #endif
}
```

3. **Run the App**:
   - Press **⌘R** to build and run
   - Done! ✅

**Pros**:
- ✅ Super quick (30 seconds)
- ✅ Works immediately
- ✅ Perfect for testing

**Cons**:
- ⚠️ Key visible in code
- ⚠️ Might commit to Git (add .gitignore)

---

### Method 2: Environment Variables 🔒 (More Secure)

**Perfect for**: Production, team projects, security

#### Step 1: Open Scheme Editor

**Option A - Menu**:
```
Xcode Menu Bar → Product → Scheme → Edit Scheme...
```

**Option B - Keyboard**:
```
Press: ⌘ + < (Command + Shift + Comma)
```

#### Step 2: Navigate to Environment Variables

1. In the left sidebar, select **Run** (should already be selected)
2. Click the **Arguments** tab at the top
3. Scroll down to find **Environment Variables** section

#### Step 3: Add Your Variables

Click the **+** button below Environment Variables and add:

**For Razorpay Test Key**:
```
Name:  RAZORPAY_KEY_ID
Value: rzp_test_1A2B3C4D5E6F7G8H
```

**For Backend URL** (optional):
```
Name:  BACKEND_URL
Value: http://localhost:3000
```

#### Step 4: Visual Layout

```
Edit Scheme: ReferenceiOSProject
┌──────────────────────────────────────────────────┐
│                                                  │
│  Left Sidebar:          Top Tabs:                │
│  ┌─────────────┐       ┌──────────────────┐    │
│  │ ▸ Build     │       │ Info | Arguments │    │
│  │ ▸ Run       │◄──    └──────────────────┘    │
│  │   Test      │ Select this                    │
│  │   Profile   │                                │
│  │   Analyze   │                                │
│  │   Archive   │                                │
│  └─────────────┘                                │
│                                                  │
│  Arguments Passed On Launch                     │
│  ┌────────────────────────────────────────────┐ │
│  │ (Leave this empty)                         │ │
│  │                                  [+] [-]   │ │
│  └────────────────────────────────────────────┘ │
│                                                  │
│  Environment Variables                          │
│  ┌────────────────────────────────────────────┐ │
│  │ ┌─────────────────┬───────────────────────┐│ │
│  │ │ Name            │ Value                 ││ │
│  │ ├─────────────────┼───────────────────────┤│ │
│  │ │ RAZORPAY_KEY_ID │ rzp_test_1A2B3C...    ││ │
│  │ │ BACKEND_URL     │ http://localhost:3000 ││ │
│  │ └─────────────────┴───────────────────────┘│ │
│  │                                  [+] [-] ◄─┼─┼─ Click + to add
│  └────────────────────────────────────────────┘ │
│                                                  │
│                              [Close]             │
└──────────────────────────────────────────────────┘
```

#### Step 5: Save and Run

1. Click **Close** button
2. Build and run: **⌘R**
3. Done! ✅

**Pros**:
- ✅ Keys not in code
- ✅ Won't commit to Git
- ✅ More secure
- ✅ Easy to change per environment

**Cons**:
- ⚠️ Slightly more setup
- ⚠️ Team members need to set their own

---

## Verify It's Working

### Check Console Output

When you run the app, you should see:

```
Payment Configuration:
- Razorpay Enabled: true                    ← Should be true
- Razorpay Key: rzp_test_1A2B3C...          ← Your key (truncated)
- Backend Enabled: false
- Backend URL: http://localhost:3000
- Test Mode: true                           ← Should be true
- Default Currency: INR
```

**If you see**:
- ✅ `Razorpay Enabled: true` → **Success!** Key is set
- ❌ `Razorpay Enabled: false` → Key still has placeholder

### Test a Payment

1. Go to **Payment** tab
2. Select amount: **₹1299**
3. Tap **"Proceed to Pay"**
4. Select **Card** payment
5. Enter:
   - Card: `4242 4242 4242 4242`
   - Name: `Test User`
   - Expiry: `12/25`
   - CVV: `123`
6. Tap **"Pay"**
7. Should see success screen! 🎉

---

## Comparison: Which Method to Use?

| Feature | Method 1 (Code) | Method 2 (Env Vars) |
|---------|----------------|---------------------|
| **Setup Time** | 30 seconds | 2 minutes |
| **Security** | Low (key in code) | High (key separate) |
| **Git Safety** | ⚠️ Can commit key | ✅ Won't commit key |
| **Team Use** | ❌ Shares same key | ✅ Each dev has own |
| **Best For** | Solo testing/demo | Team/Production |
| **Ease** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐ |

---

## Troubleshooting

### Problem: "Razorpay Enabled: false"

**Solution 1**: Check your key format
```swift
// ✅ Correct
"rzp_test_1A2B3C4D5E6F7G8H"

// ❌ Wrong (still placeholder)
"rzp_test_YOUR_KEY_HERE"
```

**Solution 2**: Check environment variable name
```
Name must be exactly: RAZORPAY_KEY_ID
                       ↑ No spaces, exact match
```

### Problem: Key Not Loading from Environment

**Check**:
1. Scheme → Run → Arguments → Environment Variables
2. Variable name is **exactly**: `RAZORPAY_KEY_ID`
3. Value starts with `rzp_test_`
4. Clean build: **⌘ + Shift + K**
5. Rebuild: **⌘ + B**

### Problem: App Crashes on Payment

**Likely causes**:
- Not related to key configuration
- Check console for error message
- Make sure you're in test mode

---

## Recommended Approach

### For You (Solo Developer Testing):

Use **Method 1** (Direct in Code):
```swift
return "rzp_test_YOUR_ACTUAL_KEY"  // Simple and works
```

Then add to `.gitignore`:
```
PaymentConfiguration.swift
```

### For Production / Team:

Use **Method 2** (Environment Variables):
- Keeps keys secure
- Each team member has their own
- Easier to manage test vs live keys

---

## Quick Reference Card

```
┌─────────────────────────────────────────────┐
│  RAZORPAY TEST KEY SETUP                   │
├─────────────────────────────────────────────┤
│                                             │
│  1. Get Key:                                │
│     dashboard.razorpay.com/app/keys        │
│                                             │
│  2. Choose Method:                          │
│     A) Code: PaymentConfiguration.swift    │
│        Line 26: return "rzp_test_..."      │
│                                             │
│     B) Xcode: Product → Scheme → Edit      │
│        Run → Arguments → Env Variables     │
│        Add: RAZORPAY_KEY_ID = rzp_test_... │
│                                             │
│  3. Verify:                                 │
│     Run app, check console output          │
│     "Razorpay Enabled: true" ✅            │
│                                             │
│  4. Test:                                   │
│     Payment tab → Card: 4242 4242 4242 4242│
│                                             │
└─────────────────────────────────────────────┘
```

---

## Still Need Help?

Check these files:
- `SETUP_COMPLETE.md` - Overall setup guide
- `RAZORPAY_INTEGRATION_README.md` - Detailed integration
- `PRODUCTION_INTEGRATION_GUIDE.md` - Production setup

Or verify your key:
1. Go to https://dashboard.razorpay.com/app/keys
2. Ensure test mode is enabled (toggle at top)
3. Copy Key ID (not the secret!)
4. Paste in your preferred method above

---

**Recommended**: Start with Method 1 (direct in code) for immediate testing, then switch to Method 2 (environment variables) before production.
