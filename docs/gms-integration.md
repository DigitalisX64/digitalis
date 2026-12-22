# Local GMS Integration (Option A)

Digitalis keeps its default `sdk_phone64_x86_64_digitalis` image GMS-free. When you need Google Mobile
Services (for apps that depend on Firebase, Crashlytics, Play Services, or Play Store), build the
opt-in `sdk_phone64_x86_64_digitalis_gms` product using binaries extracted locally from your own
Android SDK emulator system image.

No Google APK, APEX, or XML file is ever committed to or redistributed from this repository.

## Prerequisites

- Python 3 (standard library only).
- `debugfs` from `e2fsprogs` (for rootless extraction of `ext4` logical partitions).
- `fsck.erofs` (for `erofs` logical partitions such as API 36.1 Play Store images; falls back to
  `out/host/linux-x86/bin/fsck.erofs` if not on `PATH`).
- A local Android SDK `x86_64` system image under `$ANDROID_HOME`, `$ANDROID_SDK_ROOT`, or
  `~/Android/Sdk`:
  - **Android 17 (API 37):** `system-images/android-37.1/google_apis_playstore_ps16k/x86_64/system.img`
    (or `android-37.0/google_apis_playstore` / `android-37.0/google_apis`).
  - **Android 16 (API 36):** `system-images/android-36.1/google_apis_playstore/x86_64/system.img`
    (or `android-36/google_apis_playstore` / `android-36/google_apis`).

## How it works

`digitalis/scripts/extract-gms-from-sdk.py` parses the GPT `super` partition and `LpMetadata` v10.0,
slices out `product` and `system_ext`, and extracts only Core GMS (plus Play Store when present) and
the required allowlist XMLs into `vendor/google/gms/`:

- **Android 17 (APEX-based):** `com.google.android.gmssystem.prodvic.apex` (`PrebuiltGmsCoreVic`),
  `Phonesky` (Play Store, if present), `PartnerSetupPrebuilt`, `ConfigUpdater`,
  `GoogleServicesFramework`, `GoogleFeedback`, Chimera Dynamite APKs (emitted as `android_app_import`
  with `relative_install_path` because Make forbids `.apk` files in `PRODUCT_COPY_FILES`), and 12 XMLs.
- **Android 16 (APK-based):** `PrebuiltGmsCore`, `Phonesky` (Play Store, if present),
  `PartnerSetupPrebuilt`, `ConfigUpdater`, `GoogleOneTimeInitializer`, `GoogleServicesFramework`,
  `GoogleFeedback`, and 9 XMLs.

SetupWizard and consumer Google apps are intentionally excluded. The generated `vendor/google/gms/`
directory includes a `.gitignore` containing `*` so extracted artifacts stay strictly untracked.

## Build and run

1. Extract GMS from your local SDK image (add `--sdk-image <path>` to pick a specific image, or
   `--list` to inspect what will be extracted without writing files):

```bash
python3 digitalis/scripts/extract-gms-from-sdk.py
```

2. Select the opt-in GMS product and build. Its `PRODUCT_DEVICE` is `emu64xa_gms`, so its outputs live
   in `out/target/product/emu64xa_gms/` and coexist cleanly with the GMS-less `out/target/product/emu64xa/`.

```bash
source digitalis/scripts/lunch-digitalis.sh --gms
m
```

   On hosts with limited RAM where parallel R8/KSP steps hit OOM (`exit=137`), pass `m -j4`.

3. Boot the emulator:

**Android 17:**

```bash
emulator -memory 6144 -writable-system -feature VirtioGpuNativeSync,VirtioGpuFenceContexts -qemu -cpu host
```

**Android 16:**

```bash
emulator -memory 6144 -writable-system -qemu -cpu host
```

## Product configuration details

- `device/generic/goldfish/board/emu64xa_gms/` isolates build artifacts from `emu64xa`.
- `device/generic/goldfish/64bitonly/product/sdk_phone64_x86_64_digitalis_gms.mk` sets
  `BOARD_EMULATOR_DYNAMIC_PARTITIONS_SIZE := 4096 MiB` before inheriting
  `sdk_phone64_x86_64_digitalis.mk` (the stock `1800 MiB` budget overflows with Core GMS + Play Store)
  and fails fast with a clear error if `vendor/google/gms/gms.mk` has not been generated yet.
- Both Digitalis products ship a `40G` emulator data partition (`config.ini.digitalis`).
- Extracted presigned APKs are verified by Soong (`check_prebuilt_presigned_apk.py`) with
  `skip_preprocessed_apk_checks` omitted.
- `ro.control_privapp_permissions=enforce` stays enabled; required allowlists are copied from the SDK
  image into `product/etc/` and `system_ext/etc/`.
- GMS runs natively as `x86_64` while third-party ARM64 apps translate through Digitalis.

## Verification

After boot (`sys.boot_completed=1`), check:

```bash
adb shell df -h /data
adb shell getprop ro.control_privapp_permissions
adb shell pm list packages | grep -E "gms|vending|gsf"
adb shell dumpsys package com.google.android.gms | grep -E "primaryCpuAbi|versionName"
adb logcat -d | grep -iE "Privileged permission|Privapp|apexd.*gms|FATAL EXCEPTION"
adb logcat -d | grep "avc: denied" | grep -E "gmscore|priv_app|vending|gsf"
```
