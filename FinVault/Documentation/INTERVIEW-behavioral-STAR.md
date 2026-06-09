---
title: Behavioral / Leadership — STAR Stories
companion: INTERVIEW-PREP-ROADMAP.md
status: active
last-updated: 2026-06-09
---

# Behavioral / Leadership — STAR Bank (Senior / Lead iOS Loop)

Eight stories, each in **S**ituation / **T**ask / **A**ction / **R**esult, ≤200 words.
Grounded in real FinVault decisions and an 11-year banking/fintech career (Blazeclan → TCS → HSBC → TIAA).

> **Delivery rules.** Lead with the *decision you owned*, not the team's. Keep S+T to two sentences — interviewers want **Action** and **Result**. Always close on a **measurable or behavioral result** ("zero downtime", "0 secrets in history", "team adopted it"). Use "I" for what you did, "we" for context. Stories 5 & 4 (mentoring, disagreement) lean on TIAA/HSBC — swap in your own concrete names/numbers where you have them; the structure holds.

---

## 1. Hard backend migration — incremental, zero-downtime (FinVault)

**S** — FinVault ran entirely on bundled JSON fixtures. I needed a real Supabase (Postgres + Auth) backend wired in **without ever breaking the running demo** — it's a portfolio piece people open and run live.

**T** — Migrate ~15 repositories from mock to live REST, plus auth, with no big-bang cutover and no broken builds in between.

**A** — Every repository already sat behind a `protocol` (Clean layering), so the data source was swappable. I migrated in **small batches** — networking/auth/security first, then repos in pairs (batch 1+2, then 3+4) — each batch shipped and verified independently. Kept JSON fixtures as a fallback path so the app still runs offline with no credentials. Wired live email/password and native Google sign-in (Supabase `id_token` grant) behind the same session abstraction.

**R** — Backend came up incrementally across several commits; the demo never regressed — it still launches on fixtures with zero setup. The protocol seams that made unit tests possible were the same seams that made the migration safe.

---

## 2. A security call — bind the key to *this* enrollment (FinVault)

**S** — The vault unlock and the Keychain-stored secrets needed biometric protection. The default Keychain biometric flag (`.biometryAny`) keeps a key valid even if an attacker later **adds their own face/fingerprint** to the device.

**T** — Decide the access-control policy for biometric-gated secrets — security vs. user friction.

**A** — I chose `.biometryCurrentSet` over `.biometryAny`: the Secure Enclave key is invalidated the moment the biometric enrollment set changes. That closes the "attacker enrolls their biometric" path, at a known cost — a legitimate user who re-enrolls Face ID must re-authenticate and re-provision. I made that trade explicit, paired it with a passcode fallback and a 3-strike lockout + audit entry, and documented the rationale so it wasn't silently reversible.

**R** — Secrets are cryptographically bound to the enrollment that existed when they were written — the stronger posture a regulated app is expected to defend. In interviews this is my go-to example of a **security decision with a stated trade-off**, not a checkbox.

---

## 3. Enforcing conventions so they outlive me (FinVault)

**S** — Solo-built, but I wanted FinVault to look and behave like code from a disciplined team — consistent design, no stringly-typed failures, no silent `try?`.

**T** — Make the conventions *enforceable*, not aspirational comments in a wiki.

**A** — Two moves. (1) A **design-token layer** (`FinColors`, `FinTypography`, `FinSpacing`) with a hard rule — **no raw colors or fonts in feature code** — so the visual language can't drift screen by screen. (2) A single typed `VaultError` model: every cross-layer failure maps to it, no stringly-typed errors, no swallowed `try?`. Then I codified both into reusable **Claude skills** (`finvault-design-system`, `finvault-conventions`) so the rules are applied automatically on every new file instead of remembered.

**R** — New screens inherit the conventions for free; the design system is documented and self-enforcing. The skill approach is the scalable version of a style guide — guidance that's *executed*, not just read.

---

## 4. A disagreement I lost on purpose — drop the 3rd-party SDKs (FinVault)

**S** — Early FinVault shipped with Firebase (auth) and Razorpay (payments) — the fast, conventional choice, and the one I initially argued for to move quickly.

**T** — Decide the long-term dependency posture for a project whose entire pitch is *"this person ships regulated apps."*

**A** — I changed my own position after weighing it. For a security-credibility portfolio piece, every third-party runtime SDK is an unverifiable trust boundary and a thing a reviewer can't inspect. I **ripped out Firebase and Razorpay** and rebuilt on first-party Apple APIs — `LocalAuthentication`, Keychain, App Attest, CryptoKit, a pinned `URLSession` — and routed auth through Supabase directly. I held the bar even though it cost rework.

**R** — Zero third-party runtime dependencies in the app target; every security claim now links to inspectable code. The lesson I tell interviewers: **strong opinions, loosely held** — I'll argue a position hard, then reverse it the moment the goal (here, verifiable trust) outranks the convenience that motivated it.

---

## 5. Mentoring at leverage — turn judgment into tooling (career + FinVault)

**S** — Across 11 years and at TIAA, the slow part of mentoring juniors was never the one-off answer — it was the same review comments repeating: force-unwraps, Combine where async/await fits, untested view models.

**T** — Raise the team's floor without becoming a bottleneck on every PR.

**A** — Instead of re-explaining per review, I **encoded the standards**. I push patterns into shared, runnable form — architecture and design-system conventions captured as skills/templates (proven out on FinVault: protocol-injected repos, `@Observable @MainActor` view models, deterministic no-network tests). Juniors get the *why* once, then a scaffold that bakes in the right shape, so their next PR starts correct. I pair that with focused reviews on judgment calls, not syntax.

**R** — Repeated nitpicks dropped; reviews shifted from "fix the force-unwrap" to actual design discussion. Mentoring stopped scaling with my time and started scaling with the tooling — the same multiplier thesis I apply to AI agents.

---

## 6. Failure + recovery — I committed secrets to git (FinVault)

**S** — While wiring backend config, I committed `.xcconfig` files containing secrets into the repo. A public portfolio repo — exactly where that must never happen.

**T** — Contain it, prevent recurrence, and be honest about it rather than quietly amending.

**A** — I **untracked the secret xcconfig files**, added them to `.gitignore`, and treated the committed values as compromised (rotate, don't reuse). Then I fixed the *class* of problem, not the instance: a documented config split so real secrets live outside source control by default, so the next person can't reintroduce it by accident. The commit history names it plainly (`security: untrack secrets xcconfig files`) instead of hiding it.

**R** — Secrets out of the tracked tree, a guardrail so it can't recur, and a clean account of what happened. My takeaway, which I say directly in interviews: a senior engineer is measured less by never erring and more by **how fast and how systemically they contain it** — fix the category, not the symptom.

---

## 7. Scope-cut to ship — stub the server, wire every client path (FinVault)

**S** — A full App Attest flow needs a server-side verifier (key-id registration, attestation + assertion validation). FinVault is a solo portfolio piece with no production backend — building that server could swallow the whole timeline.

**T** — Decide what to build for real vs. stub, so the project actually ships while still proving the skill.

**A** — I drew the line at the **client/server boundary**: every *client* security path is genuinely wired — `DCAppAttest` keygen/attest/assert, CryptoKit, cert pinning, Keychain ACL — and the *server* verifier is an explicitly-marked stub. I documented the cut openly ("stubbed verifier in demo") so it reads as a deliberate scope decision, not a gap I missed. Same logic drove fixtures-first: real UI, real security, mock data.

**R** — Shipped a coherent, runnable showcase on a solo timeline, with the genuinely-hard parts (the on-device crypto/attestation) real and inspectable. The skill I'm demonstrating: **cutting scope along an honest seam** and naming the cut, instead of half-building everything.

---

## 8. Killing duplication — extract a shared package (FinVault → iOSKit)

**S** — Security, networking, theming, and AI primitives started life inside the FinVault app target. As soon as a second project needed them, copy-paste was the obvious-but-wrong path.

**T** — Stop the duplication before it set, without destabilizing the working app.

**A** — I extracted the cross-cutting code into **iOSKit**, a multi-module Swift Package (SecurityKit, NetworkingKit, ThemeKit, AIKit), consumed via SPM and pinned as a remote dependency. I moved one module at a time — wiring it as a local SPM dep first, then migrating AIKit and the security/networking layers out of the app — so the app kept building throughout. Clear module boundaries forced honest public APIs instead of reaching into internals.

**R** — Reusable primitives now live in one versioned package, FinVault consumes them like any client, and the next app starts with a security/networking baseline instead of a blank file. The architectural point I make: **modularize at the seam where reuse actually appears**, not speculatively up front.

---

## Quick map — which story answers which question

| If they ask… | Tell story |
|---|---|
| "Tough technical migration / no downtime" | 1 (Supabase incremental) |
| "A hard technical/security decision + trade-off" | 2 (`.biometryCurrentSet`) |
| "How do you enforce quality / standards" | 3 (token gate + typed errors) / 5 (tooling) |
| "Time you changed your mind / disagreed" | 4 (drop Firebase/Razorpay) |
| "How do you mentor / raise a team" | 5 (judgment → tooling) |
| "A failure / mistake" | 6 (committed secrets) |
| "Tight deadline / what to cut" | 7 (stub server, wire client) |
| "Architecture / reducing tech debt" | 8 (iOSKit extraction) |
| "Why no third-party SDKs" | 4 / 8 |

## Practice checklist
- [ ] Say each story out loud in ≤90 seconds — if it runs long, the **S/T** is too detailed.
- [ ] For 4 & 5, rehearse a TIAA/HSBC variant with real names and numbers.
- [ ] Have one **metric or behavioral outcome** memorized per story (the bold **R** line).
- [ ] Prep two follow-ups per story — interviewers dig into the **A**.
