# Run and demonstrate VERTEX

Work from the existing `Mobile` directory. Regular builds use Firebase project `vertex-82993`. The Android application ID is `com.vertex.vertex`.

The app opens directly to the branded Sign In form after splash. All roles use this form, including the Administrator. The latest hosted Firestore rules are deployed for multi-slot reservations and the new profile validation. Cleanup and the Administrator handoff are tracked in the [manual QA report](MANUAL_QA_FIXES_REPORT.md).

## Windows and Edge

```powershell
flutter pub get
flutter run -d edge
```

To run the supplied release export, serve `build/web` on loopback and open the printed URL in Edge.

```powershell
python -m http.server 8791 --bind 127.0.0.1 --directory build/web
```

For the final hosted demonstration, use the owner's permanent Administrator account. The former QA logins were removed during the approved cleanup. [Final hosted inventory](verification/manual-qa-hosted-final.json)

## Isolated development and testing

```powershell
npm ci
npm test
flutter analyze
flutter test
```

The Firebase integration tests use `demo-vertex-mobile` and require loopback emulator addresses. For a manual browser walkthrough, run the emulator command in one terminal and the Flutter command in another.

```powershell
firebase emulators:start --only auth,firestore --project demo-vertex-mobile
flutter run --debug -d edge --dart-define=VERTEX_EMULATOR=true
```

For a local Android emulator, select the device ID and add `--dart-define=VERTEX_EMULATOR_HOST=10.0.2.2`. Firebase Auth emulator use in a web app requires a Flutter debug build. The local emulator project has its own users and catalogue.

## Install the debug APK on a physical Android device

1. On the authorized phone, open **Settings → About phone** and tap **Build number** seven times. Some phones place the build number under **Software information**. Enter the device PIN if Android prompts for it.
2. Open **Settings → System → Developer options**, or the equivalent menu on the phone. Turn on **USB debugging**.
3. Connect a USB data cable. Unlock the phone and approve the **Allow USB debugging** prompt for the Windows computer.
4. Run the commands below from `Mobile`. Confirm that `adb devices -l` reports `device`. An `unauthorized` entry means the phone is still waiting for approval.

```powershell
& 'E:\Android\Sdk\platform-tools\adb.exe' devices -l
flutter devices
& 'E:\Android\Sdk\platform-tools\adb.exe' install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

If more than one device is connected, add `-s <serial>` before `install`. Open **VERTEX** from the launcher. For the physical walkthrough, check the branded launch, Firebase sign-in, keyboard, photo chooser, role navigation, booking and inbox, then close and reopen the app to check session restoration. Keep changes limited to approved QA accounts and sample records. [Debug APK](build/app/outputs/flutter-apk/app-debug.apk), [Android USB debugging guide](https://developer.android.com/studio/debug/dev-options)

## Facility map and Administrator handoff

Select a facility entrance on the map and save the pin. For editing, the previously saved pin is restored. Tiles are fetched from OpenStreetMap during interactive use. Usage follows attribution, identification and caching requirements. The default tile URL can be overridden with `--dart-define=VERTEX_MAP_TILE_URL=<approved-tile-template>`. [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/)

The existing verified owner identity now has a matching `admin` profile. Firebase sent the reset request for private password entry. The owner can also request a fresh link with **Forgot password?** on the normal Sign In screen. After setting a unique password on the Firebase reset page, sign in through VERTEX and verify that the Administrator dashboard opens.

Generate a read-only inventory from an authorized Firebase CLI session before proposing cleanup.

```powershell
node backend_test/hosted_inventory.mjs <owner-email>
```
