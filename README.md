# Invoice Generator

A Flutter mobile application for creating, managing, and sharing PDF invoices.

## Features

- **Create Invoices**: Enter billed-by details, client details, line items, and optional tax calculation with auto-incrementing invoice numbers (`INV-001`, `INV-002`, ...).
- **PDF Generation & Sharing**: Generate formatted PDF invoices (`pdf` + `path_provider`) and share them directly (`share_plus`).
- **Invoice History**: View and manage previously created invoices saved locally via `shared_preferences`.
- **Profile & Business Details**: Save business/sender info and pick a business logo (`file_picker`) to auto-fill future invoices.
- **Quick Links**: Launch external links/contact actions using `url_launcher`.

## Tech Stack

- **Framework**: Flutter (Dart SDK `^3.13.4`)
- **Packages**:
  - `pdf` — PDF document generation
  - `path_provider` — Local file storage paths
  - `share_plus` — Native share sheet integration
  - `shared_preferences` — Local persistence for invoices and user profile
  - `file_picker` — Selecting files/images (e.g., business logo)
  - `url_launcher` — Opening external URLs
  - `connectivity_plus` — Network connectivity checks

## Getting Started

### Prerequisites

- Flutter SDK installed and configured
- Android SDK (compileSdk `36`)

### Run Locally

```bash
flutter pub get
flutter run
```

### Build Release APK

```bash
flutter build apk --release
```

The release APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`
