# Towerrush for Expo

The Expo app opens the existing Godot game in a WebView. The Android build bundles the exported game in the APK. Expo Go loads the same game from the development PC.

## Expo Go on Android

1. From this folder, run `npm install`.
2. Run `npm run game:export` after changing the Godot game. Godot 4.7.2 needs its single-threaded Web release template. Set `GODOT_BIN` if Godot is installed at a custom path.
3. Run `npm start` and leave the terminal open.
4. Connect your phone using one of these methods from a second terminal.
   - **Wi-Fi (Android 11 or later).** Enable **Developer options → Wireless debugging** on your phone. Run `npm run phone -- --pair-qr` with Android Platform Tools 37 or later. Open **Pair device with QR code** in the phone settings and scan the terminal QR. After pairing, use `npm run phone` on subsequent runs.
     If the QR stays on its waiting screen, open **Pair device with pairing code** on your phone. Leave the code visible, run `npm run phone -- --pair-code`, and enter the six-digit code in the terminal.
   - **USB.** Connect the phone, enable USB debugging, and accept its debugging prompt. Run `npm run phone` to forward the Expo and game ports.
5. Scan the Expo Go QR code from `npm start` or open `exp://127.0.0.1:8085` in Expo Go.

Godot needs a secure browser context. ADB forwarding lets Expo Go reach the game at the trusted loopback address. To preview using a game build that already has an HTTPS host, set `EXPO_PUBLIC_GAME_URL` to the game URL and run `npm start -- --lan`.

## Android test APK

From this folder, link the app to your Expo account with `eas project:init`. Run `npm run game:export` before starting a build so the latest game files go in the APK.

```sh
eas build --platform android --profile preview
```

The preview profile produces an installable APK. After installation, the game opens from its bundled Android assets and keeps local saves on the device.
