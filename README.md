# Kcalm — Flutter app

Macro- and micro-precise meal planning with guided, animated recipes. Built from the Kcalm mobile design (white ground, soft pastels, deep green for actions).

## Run it

You need Flutter 3.22 or newer (`flutter --version`).

```bash
cd kcalm_app
flutter create . --platforms=android,ios --org com.kcalm   # generates the android/ and ios/ folders
flutter pub get
flutter test          # calculation and plan tests
flutter run           # pick a simulator or a connected phone
```

`flutter create .` only adds the platform folders; it does not overwrite `lib/`, `test/` or `pubspec.yaml`.

## What's inside

| Area | Screens | What works |
|---|---|---|
| Onboarding | Welcome, Create account, Basics, Lifestyle, Food & kitchen, Targets | Form validation, live Mifflin–St Jeor calculation, protein-per-kg slider that rebalances macros |
| Today | Home, Daily plan, Meal detail, Swap sheet, Quick log sheet | Calories-left ring, macro bars, log/unlog with undo, swap with filters, snacks, regenerate, water tracker, week picker |
| Cook | Recipe player, Steps & ingredients, Meal complete | Animated kitchen scene per step (chop, season, cook, mix, plate), step timers that auto-advance, swipe/tap to skip, voice read-aloud, servings scaling, rating |
| Shop | Grocery list | Tick off items, shopping mode, cost estimate, add items, copy list, add a recipe's missing ingredients |
| Progress | Insights | Week/month calorie chart with target line and tap-to-inspect, KPI rings, weight trend, habit grid, achievements |
| Account | Profile, Notifications, Not found | Edit profile (targets recalculate), preference and device toggles, reminder switches, delete with typed confirmation, log out |

Portions scale every day so the plan lands on the user's calorie target (the PRD's ±5% rule).

## Project layout

```
lib/
  main.dart                 routes and app start
  theme/app_theme.dart      colors (KColors) and type (KText)
  models/models.dart        profile, targets, meals, grocery
  data/sample_data.dart     12 sample meals with steps, snacks, grocery list
  state/app_state.dart      Provider ChangeNotifier, saved with shared_preferences
  widgets/                  cards, buttons, rings, plate art, tab bar
  screens/                  onboarding, home, plan, cook, grocery, insights, profile
test/targets_test.dart
```

## Data

Everything is stored on the device (`shared_preferences`). To add a backend later, keep `AppState`'s public methods and replace `load()` / `_save()` with API calls.

## Not wired up yet

- **Sign in with Apple / Google**: buttons show a message; connect your auth provider.
- **Health data sync**: device toggles are UI only; use the `health` package for HealthKit / Health Connect.
- **Push reminders**: switches are saved but nothing is scheduled; add `flutter_local_notifications`.
- **Membership / payments**: add in-app purchases.
- **Food photos**: meals use drawn plate illustrations. Swap `PlateArt` for `Image` when you have photos.
- **Fonts**: `google_fonts` downloads Bricolage Grotesque, Instrument Serif and Geist at runtime. For offline use, bundle the font files in `assets/` and declare them in `pubspec.yaml`. If a family is missing it falls back to the system font.

## Platform notes

- `flutter_tts` (voice in the recipe player) works out of the box on iOS. On Android 11+, add this inside `<manifest>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<queries>
  <intent>
    <action android:name="android.intent.action.TTS_SERVICE" />
  </intent>
</queries>
```

- Minimum Android SDK 21 and iOS 12 are fine for all packages used.
