# Releasing Vyuhbhed

Everything here is reproducible from a clean checkout. Nothing in this file
assumes a machine that has built the app before.

## Identity

| | |
|---|---|
| iOS bundle ID | see `ios/Runner.xcodeproj` |
| Android application ID | `in.vickysolutions.vyuhbhed` |
| Store name | Vyuhbhed |
| Minimum iOS | 16.0 |
| Minimum Android | API 29 (Android 10) |
| Orientation | Portrait only, both platforms |

The version lives in exactly two places and a test enforces that they agree:
`pubspec.yaml` (`version: x.y.z+n`) and `lib/core/app_info.dart`. Bump both, or
`test/app_info_test.dart` fails.

## Before every release

```bash
flutter pub get
flutter analyze          # must be clean, not "only infos"
flutter test
```

Then re-verify the helpline numbers against the operators' own published pages
and bump `Helplines.verifiedOn` in `lib/core/helplines.dart`. Ring each one before a public release.
Also check that `OnlineCoachEngine.modelName` is still listed at
https://ai.google.dev/gemini-api/docs/deprecations: Gemini models are switched
off on a schedule and the app then fails for everyone with a key.

## Android

Release signing reads `android/key.properties`, which is **not** in version
control. Create it on the release machine:

```properties
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/absolute/path/to/upload-keystore.jks
```

Without that file the release build falls back to the debug keystore so
`flutter run --release` still works locally — it just cannot be uploaded.

```bash
flutter build appbundle --release --target-platform android-arm64
# → build/app/outputs/bundle/release/app-release.aab
```

**The `--target-platform` flag is not optional.** `flutter_gemma` ships
LiteRT-LM native libraries for `arm64-v8a` only. Without the flag the bundle
also carries `armeabi-v7a` and `x86_64` splits that install cleanly and then
cannot load a model — an app whose headline feature can never work on the
device that downloaded it. Setting `ndk.abiFilters` in `build.gradle.kts` does
**not** work: the Flutter Gradle plugin overwrites it from this flag.

R8 (`isMinifyEnabled`) and resource shrinking are on. Rules live in
`android/app/proguard-rules.pro`.

### Size, measured

| | |
|---|---|
| AAB, arm64 only | 86.9 MB |
| Native libraries, arm64 | 124.2 MB uncompressed |
| — of which `libLiteRtLm.so` | 25.9 MB |
| — of which Qualcomm QNN HTP skels | ~40 MB across four chip generations |
| Gemma 3 1B model | 584 MB |
| Gemma 3n E2B model | 3.7 GB |

So the smallest realistic path to a working counsellor is roughly **670 MB**:
an ~85 MB install, then a 584 MB download. That is a real barrier in the
market this is aimed at, and it is worth a decision rather than a shrug.

That lever now exists and is measured. `-PsaathExcludeQnn=true` drops the
Qualcomm NPU delegate libraries:

| Build | APK |
|---|---|
| Default | 134 MB |
| `-PsaathExcludeQnn=true` | 77 MB |

57 MB, at the cost of NPU acceleration on Snapdragon — which is most of this
market. It is off by default because a counsellor that answers slowly is a
worse product than a larger download. Measure tokens/sec on the week-1 spike
devices before making it permanent either way.


## iOS

```bash
flutter build ipa --release
```

Signing is configured in Xcode against the team that owns
`in.vickysolutions.vyuhbhed`. `ios/Runner/PrivacyInfo.xcprivacy` is registered in the
Runner target's Resources phase — confirm it is present in the built
`Runner.app` before uploading, because App Store Connect rejects the archive
silently late if it is missing.

## Store build and listing

```bash
./tool/build-store-apk.sh       # signed APK, checked, copied to ~/Desktop/PhonePe-APKs
flutter test --update-goldens tool/screenshots   # store/screenshots/
```

Listing text, in English and Hindi, is in `store/LISTING.md`.

## Store answers already decided in code

- **Data Safety** — the developer collects nothing. With the user's own Gemini
  key, the text they enter and their profile go to Google. Job boards open with
  the role and city. Declare it the way each store asks about data sent to a
  third party at the user's request.
- **Permissions** — INTERNET and biometrics. RECORD_AUDIO is removed.
- **Backups** — Android cloud backup and device transfer are both disabled
  (`android/app/src/main/res/xml/data_extraction_rules.xml`).
- **Age** — 18+, which the Gemini API terms also require.

## Optional: the on-device model

The app ships without one. To offer it, publish a model file with
`tool/publish-model.sh`, build with `SAATH_MODEL_BASE_URL` and
`SAATH_MODEL_IDS`, and try the answers on real phones first.
