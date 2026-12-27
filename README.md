# ARKTECH Service Marketplace Lab

A Flutter web application with an independent Python standard-library REST service. It demonstrates a customer-to-provider assignment workflow using fictional services and local demo accounts without exposing any private client application.

## Engineering focus

- Responsive service discovery with search and category filtering.
- Customer and provider views backed by a real local HTTP JSON API.
- Login, in-memory bearer-token sessions, logout and role-scoped bookings.
- Server-authoritative pricing, duplicate active-request guard and explicit booking state transitions.
- Asynchronous Flutter screen state, loading/error feedback, typed models and API/widget tests.
- Loopback-only API with bounded input and restricted browser origins.

```mermaid
flowchart LR
 C[Flutter customer] --> A[REST client]
 P[Flutter provider] --> A
 A --> S[Loopback HTTP server]
 S --> G[Auth and role checks]
 G --> M[(Synthetic service and booking state)]
```

## Run locally

Requirements: Flutter 3.47.8 / Dart 3.13.7 (CI pin matches the existing portfolio SDK), Python 3.9+ and Chrome or Edge. Start the REST service in one VS Code terminal:

```powershell
python api/server.py
```

If your Windows Python installation uses the launcher, run `py -3 api/server.py` instead.

In a second terminal, from the same repository:

```powershell
flutter pub get
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8083
```

Use the prefilled fictional customer login or "Use provider". Both use the password `LocalDemoOnly!2026`. Do not enter any real credentials.

1. Browse and filter services as the customer, request one service.
2. Sign out and use `provider@example.test` (service IDs 1, 2, 5) or `provider2@example.test` (3, 4).
3. Accept, decline or complete the assigned request.
4. Sign back in as customer to verify the status.

## REST contract

| Method and path | Purpose |
| --- | --- |
| POST /auth/login | Demo email/password; returns token and user |
| POST /auth/logout | Invalidates token |
| GET /services?q=&category= | Filter service offers |
| GET /bookings | Role-scoped request list |
| POST /bookings | Customer request (service_id only) |
| PATCH /bookings/:id | Assigned provider transition (status) |

No network service except the local loopback API is needed after dependencies are installed. The default API URL is http://127.0.0.1:8765.

## Validation

```powershell
python -m unittest discover -s api -v
flutter pub get
flutter analyze
flutter test
flutter build web --release
```

The Python tests exercise the actual HTTP listener, authentication, filters, role isolation, state transitions, logout, origin restriction and server-authoritative pricing. Six HTTP tests passed in the preparation workspace. Validated on Windows using Python 3.13.17, Flutter 3.47.8 and Dart 3.13.7. All six Python HTTP integration tests and six Flutter automated tests passed. Flutter static analysis reported no issues and the web release build succeeded. Manual browser verification confirmed customer and provider workspaces, service discovery, category filtering, booking creation, provider-specific record visibility, booking acceptance and duplicate-request prevention. Booking state transitions were covered by automated API tests. Check Actions for real results.

## Scope and trade-offs

This is deliberately local-only: accounts, tokens, services and booking records reset when the API restarts. It does not claim multi-user persistent production storage, secure production identity, payment processing, live messaging, push notifications, GPS or native Android/iOS packaging. The repository demonstrates Flutter web and adaptable API/client design; it is not a copy of any private client codebase. No open-source license is granted.
