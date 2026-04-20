# Fix Razorpay SDK "Module Not Found" Issue

## Problem

Build error: `Unable to find module dependency: 'RazorpayCheckout'`

This happens because the Razorpay package is installed but not linked to your target.

---

## ✅ Solution (2 Minutes)

### Step 1: Open Project Settings

1. In Xcode, click on **ReferenceiOSProject** (blue icon) in the file navigator
2. Select **ReferenceiOSProject** target (under TARGETS)
3. Go to **General** tab

### Step 2: Add Razorpay to Frameworks

1. Scroll down to **Frameworks, Libraries, and Embedded Content**
2. Click the **+** button
3. In the popup, find **RazorpayCheckout** in the list
4. Select **RazorpayCheckout** and click **Add**
5. Ensure it shows as "Do Not Embed" (this is correct for SPM)

### Step 3: Build

1. Clean: **⌘ + Shift + K**
2. Build: **⌘ + B**
3. ✅ Should compile successfully!

---

## Visual Guide

```
Project Navigator
┌────────────────────────────────────┐
│ ReferenceiOSProject (blue icon) ◄──┼─ Click here
│   ├─ ReferenceiOSProject           │
│   ├─ FinTrackPro                   │
│   └─ ...                           │
└────────────────────────────────────┘

Main Window (after clicking project)
┌────────────────────────────────────┐
│ PROJECT                            │
│   ReferenceiOSProject              │
│                                    │
│ TARGETS                            │
│   ReferenceiOSProject          ◄───┼─ Select this
│   ReferenceiOSProjectTests         │
└────────────────────────────────────┘

General Tab (after selecting target)
┌────────────────────────────────────┐
│ General | Signing | ... | Build   │◄─ Click General
│                                    │
│ Frameworks, Libraries, and         │
│ Embedded Content                   │
│ ┌────────────────────────────┐    │
│ │ FirebaseAuth               │    │
│ │ GoogleSignIn               │    │
│ │ RazorpayCheckout       ◄───┼────┼─ Should be here
│ │                            │    │
│ │                    [+] [-] │    │◄─ Click + to add
│ └────────────────────────────┘    │
└────────────────────────────────────┘
```

---

## Alternative: Re-add Package

If the above doesn't work:

### Remove Package

1. **File** → **Packages** → **Resolve Package Versions**
2. Wait for resolution
3. **File** → **Packages** → **Reset Package Caches**

### Re-add Package

1. **File** → **Add Package Dependencies...**
2. Paste: `https://github.com/razorpay/razorpay-pod`
3. Version: **1.5.3**
4. **Add to Target**: Check ✅ **ReferenceiOSProject**
5. Click **Add Package**

---

## Verify Installation

After adding to target, run this in terminal:

```bash
cd "/Users/ajaygirolkar/Documents/iOS Development/ReferenceiOSProject"
xcodebuild -project ReferenceiOSProject.xcodeproj -target ReferenceiOSProject -showBuildSettings | grep -i razorpay
```

Should show:
```
RazorpayCheckout: https://github.com/razorpay/razorpay-pod @ 1.5.3
```

---

## Still Not Working?

If you still see the error after following the steps above, the package might not be properly added to the target. Try this:

1. Close Xcode completely
2. Delete derived data:
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/ReferenceiOSProject*
   ```
3. Reopen Xcode
4. Clean build folder: **⌘ + Shift + Option + K**
5. Build: **⌘ + B**

---

## Need Help?

The SDK is installed (you can see it in Package.resolved), it just needs to be linked to your target. The steps above should fix it.
