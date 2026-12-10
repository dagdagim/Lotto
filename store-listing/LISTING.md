# Nati Lotto: store listing

Everything to paste into the TobiyaStudio "Publish New Application" form.
Files to upload are in `store-listing/upload/`.

---

## Step 1: Store Listing & Graphics

### App Name (max 30)
```
Nati Lotto: Lowest Unique Bid
```

### Short Description (max 80)
```
Win cars, phones and more with the lowest unique bid. Built for Ethiopia.
```

### Full Description (max 4000)
```
Nati Lotto is a lowest-unique-bid prize platform made for Ethiopia. Pick a prize, buy a ticket at the entry price, and enter one sealed number. When the prize closes, the lowest number that nobody else picked wins.

HOW IT WORKS
• Choose a prize: cars, phones, laptops, TVs, home appliances and more.
• Buy a ticket and enter your bid, for example 4.56 ETB.
• Your number stays sealed. You only see whether it is currently unique or a duplicate.
• If another player picks the same number, the app tells you right away so you can try another one before the prize closes.
• When the countdown ends, the lowest unique bid wins and the result is published.

FEATURES
• Live prizes with countdowns, Flash drops and a weekly Super Bid headline prize.
• Up to 10 tickets per prize, paid in one combined payment.
• Telebirr, CBE Birr, Chapa and card payment options.
• My Bids: track every ticket as Currently Unique, Duplicate, Won or Lost.
• Push notifications: new prizes, your bid status, the winner announcement, and closing reminders 2 days, 1 day, 10 hours, 1 hour and 30 seconds before a prize closes.
• Verified winners page. Winner initials and city are shown only with consent.
• Sign in with an Ethiopian mobile number (SMS code), email or Google.
• Light and dark themes, built for small and large phones.

BUILT WITH
• Mobile and web app: Flutter (Android, iOS, web).
• Backend: NestJS and PostgreSQL, running serverless on Vercel.
• Admin dashboard: Next.js, for publishing prizes, approving results and sending broadcasts.
• Firebase Cloud Messaging for push and Upstash QStash for timed reminders.
• Sealed-bid logic settles winners on the server, so results can't be changed from the app.

Try it on the web: https://natilotto.pro.et

18+ only. The entry price is shown on every prize; winning is never guaranteed.
Payments in this build run in demo (sandbox) mode.

Developed by Dagim Bekele: https://dagiapps.pro.et/
```

### Primary Category
**Entertainment** (if the list has no Entertainment, use **Lifestyle** or **Shopping**)

### Platform
**Android (APK / AAB)**

### App Icon / Logo (512 × 512)
`upload/app_icon_512.png`

### Feature Graphic Banner (1024 × 500)
`upload/feature_graphic_1024x500.png`

### Phone Screenshots (8, in this order)
`upload/screenshots/01_home.png` … `08_onboarding.png`

1. Home: the Super Bid headline prize
2. Prize detail: range, countdown, sealed-bid integrity
3. Place your bid: tickets and payment method
4. Bid confirmed: ticket issued, currently unique
5. Auctions: browse prizes with live countdowns
6. My Bids: unique and duplicate tickets
7. Official winners: verified results
8. Onboarding: "One ticket, one bid."

### Search Tags (comma separated)
```
lottery, auction, lowest unique bid, prizes, Ethiopia, Telebirr, CBE Birr, win, Flutter, NestJS
```

### Key Highlights / Features (add one at a time)
```
Lowest unique bid wins: one sealed number per ticket
Instant alert when your number is no longer unique
Closing reminders 2 days, 1 day, 10 h, 1 h and 30 s before close
Telebirr, CBE Birr, Chapa and card payment options
Verified winners page with consent-based initials
Flutter app + NestJS/PostgreSQL backend + Next.js admin
```

---

## Step 2: App Releases & Package

| Field | Value |
| --- | --- |
| Package / Application ID | `com.natilotto.nati_lotto` |
| Version name | `1.0.0` |
| Version code | `1` |
| APK file | `upload/nati-lotto-1.0.0.apk` (about 60 MB, signed release build) |
| Release track | Production |
| APK direct download URL | https://github.com/dagdagim/Lotto/releases/download/v1.0.0/nati-lotto-1.0.0.apk |
| GitHub release page | https://github.com/dagdagim/Lotto/releases/tag/v1.0.0 |
| Minimum Android | Android 7.0 (API 24) or newer; targets Android 16 (API 36) |

### Release notes
```
First release.
• Lowest-unique-bid prizes with live countdowns and Flash drops
• Push notifications for new prizes, bid status, winners and closing reminders
• Instant alert when another player picks your number
• Telebirr, CBE Birr, Chapa and card checkout
• Light and dark themes
```

---

## Step 3: Policy & Questionnaires

| Question | Answer |
| --- | --- |
| Target age | 18+ (the app shows an 18+ notice at sign-in) |
| Contains ads | No |
| In-app purchases / payments | Yes: ticket entry fees (sandbox in this build) |
| Gambling / contests | Yes: prize contest with paid entry |
| Collects personal data | Name, phone number or email, and bid history, used for the account and for delivering prizes |
| Shares data with third parties | Payment providers, SMS provider (SMSEthiopia), Firebase for push notifications |
| Data encrypted in transit | Yes (HTTPS) |
| Users can delete their account | Yes, in Profile → Delete Account |
| Privacy policy URL | https://natilotto.pro.et (Profile → Privacy Policy in the app) |
| Website | https://natilotto.pro.et |
| Developer | Dagim Bekele: https://dagiapps.pro.et/ |
