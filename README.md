# 💎 My Finance — Expense & Savings Tracker

A modern, offline-first **Progressive Web App (PWA)** built with **Flutter Web**, designed with an **iOS 26 Liquid Glass** aesthetic for tracking daily expenses, wallet balances, and budget savings.

🔗 **Live App:** [pawara-abey.github.io/expense_savings_tracker](https://pawara-abey.github.io/expense_savings_tracker/)

---

## ✨ Key Features

- **iOS 26 Liquid Glass Interface:** Frosted-glass cards (`BackdropFilter`), ambient mesh background glow, floating glass navigation dock, and adaptive **High-Contrast Light** & **Midnight Obsidian Dark** modes.
- **Dual-Account Wallet Management:** Tracks separate **Cash** and **Card** balances with starting balances, money received, and automatic expense deductions.
- **Daily Budget & Savings Engine:** Calculates daily spending limits, tracks budget overruns, and aggregates monthly/yearly savings automatically.
- **Interactive Analytics (`fl_chart`):**
  - Monthly Expenses vs. Savings grouped bar chart
  - Cash vs. Card spending split
  - Category-wise expense breakdown
  - Daily spending trend with budget threshold indicators
- **Full CRUD & CSV Backup:** Quick-entry modal sheets with live budget previews, edit/delete confirmations, and Excel-compatible CSV export/import.

---

## 🛠️ Tech Stack

- **Framework:** Flutter (Web / PWA)
- **Language:** Dart
- **State Management:** Provider
- **Local Storage:** Hive (`hive_flutter`)
- **Charts & Visualization:** `fl_chart`
- **Hosting:** GitHub Pages (`gh-pages`)

---

## 🚀 Run Locally

```bash
git clone [https://github.com/pawara-abey/expense_savings_tracker.git](https://github.com/pawara-abey/expense_savings_tracker.git)
cd expense_savings_tracker
flutter pub get
flutter run -d chrome
