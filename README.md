# 🏥 MediSeena

> **Navigating You Closer To Care**

MediSeena is a Flutter-based mobile application that helps users locate nearby medical facilities — hospitals, clinics, and pharmacies — using an interactive map. Users can browse, search, filter, add, and navigate to medical facilities with ease.

---

## 📱 Features

### 🗺️ Interactive Map
- Full-screen OpenStreetMap-powered map via `flutter_map`
- Real-time user location marker
- Color-coded facility pins by type (Hospital, Clinic, Pharmacy)
- Tap a pin to highlight and focus a facility
- Recenter button to snap back to your location

### 🔍 Search & Filter
- Live search across facility name, address, and services
- Filter chips for: All, Hospital, Clinic, Pharmacy
- Draggable bottom sheet listing all filtered facilities
- Swipe-to-reveal delete on each facility card

### 🏥 Facility Management
- Add new facilities via a polished bottom sheet form
- Select facility type (Hospital, Clinic, Pharmacy)
- Pin the exact location using an in-app map picker
- Fields: Name, Address, Phone, Services
- Delete with undo support via snackbar

### 📋 Facility Detail Screen
- Full info card (address, phone, coordinates)
- Services displayed as chip tags
- Call button (opens phone dialer)
- Directions button (opens turn-by-turn map)

### 🧭 Directions / Navigation
- OSRM-powered route calculation
- Displays distance and estimated travel time
- Polyline route drawn on map
- Fallback to straight-line route if OSRM is unavailable
- "Open in OpenStreetMap" button for external turn-by-turn navigation

### 🔐 Authentication
- Register and login with local SQLite database
- Session persistence across app launches (auto-login)
- Secure logout with confirmation dialog

### 🏠 Landing Screen
- Personalized greeting by first name
- Animated hero banner with "Explore Map" shortcut
- Browse by Category cards (Hospital, Clinic, Pharmacy)
- "How It Works" step-by-step guide
- Staggered entrance animations

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Dart) |
| Maps | flutter_map + OpenStreetMap |
| Location | geolocator |
| Routing | OSRM (Open Source Routing Machine) |
| Database | sqflite (local SQLite) |
| Navigation | url_launcher |
| HTTP | http |

---

## 📂 Project Structure

```
lib/
├── main.dart
├── models/
│   ├── facility.dart
│   └── user.dart
├── database/
│   └── database_helper.dart
└── screens/
    ├── splash_screen.dart
    ├── login_screen.dart
    ├── register_screen.dart
    ├── landing_screen.dart
    ├── home_screen.dart
    ├── facility_detail_screen.dart
    └── map_screen.dart
```

---

## 🚀 Getting Started

### Prerequisites

- Flutter SDK `>=3.0.0`
- Dart SDK `>=3.0.0`
- Android Studio / VS Code with Flutter plugin
- Android or iOS device / emulator

### Installation

```bash
# 1. Clone the repository
git clone https://github.com/your-username/mediseena.git
cd mediseena

# 2. Install dependencies
flutter pub get

# 3. Run the app
flutter run
```

### Required Permissions

Add the following to your platform config files:

**Android** (`android/app/src/main/AndroidManifest.xml`):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```

**iOS** (`ios/Runner/Info.plist`):
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>MediSeena needs your location to find nearby facilities.</string>
```

---

## 📦 Dependencies

```yaml
dependencies:
  flutter_map: ^latest
  latlong2: ^latest
  geolocator: ^latest
  sqflite: ^latest
  path: ^latest
  http: ^latest
  url_launcher: ^latest
```

---

## 🗃️ Database Schema

### `facilities`
| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-incremented |
| name | TEXT | Facility name |
| type | TEXT | Hospital / Clinic / Pharmacy |
| address | TEXT | Street address |
| phone | TEXT | Contact number |
| services | TEXT | Comma-separated services |
| latitude | REAL | GPS latitude |
| longitude | REAL | GPS longitude |
| addedBy | INTEGER | FK → users.id |

### `users`
| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-incremented |
| name | TEXT | Full name |
| email | TEXT UNIQUE | Login email |
| password | TEXT | Plain-text password |

### `session`
| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Always 1 (single session) |
| user_id | INTEGER | FK → users.id |

### `deleted_facilities`
| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-incremented |
| name | TEXT | Facility name |
| type | TEXT | Facility type |
| latitude | REAL | GPS latitude |
| longitude | REAL | GPS longitude |
| deletedBy | INTEGER | FK → users.id |

---

## 🎨 Design System

| Token | Value |
|---|---|
| Primary (Teal) | `#0B9E8A` |
| Dark Text | `#0B2D2A` |
| Sub Text | `#6B8F8C` |
| Background | `#F0FAFA` |
| Hospital Color | `#E05252` |
| Clinic Color | `#4A90D9` |
| Pharmacy Color | `#0B9E8A` |

---

## 📸 Screens Overview

| Screen | Description |
|---|---|
| Splash | Animated logo, auto-session check |
| Login | Email + password sign-in |
| Register | Create new account |
| Landing | Personalized home with category cards |
| Home (Map) | Full-screen map with facility pins and bottom sheet |
| Facility Detail | Info, services, call, and directions |
| Map (Directions) | Route from user to facility |

---

## 📝 Notes

- Passwords are stored as plain text. For production use, implement hashing (e.g., `bcrypt` or `crypto`).
- The app uses OSRM's public demo server for routing. For production, consider hosting your own OSRM instance.
- Map tiles are served by OpenStreetMap. Review their [Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/) for production use.

---

## 👨‍💻 Author

Built with Flutter · Powered by OpenStreetMap & OSRM