<p align="center">
  <img src="SecondScreen/Assets.xcassets/AppIcon.appiconset/icon_512x512.png" alt="SecondScreen app icon" width="180">
</p>

<h1 align="center">SecondScreen</h1>

<p align="center">
  <a href="https://github.com/tian0t/external-screen/raw/refs/heads/main/dist/SecondScreen.dmg">Download the macOS installer</a>
</p>

A macOS menu bar app for managing display sleep and power settings.

## Requirements

- macOS 13 or later
- Xcode 14.1 or later

## Build and install

Run the installer from this directory:

```sh
./install.sh
```

Or open `SecondScreen.xcodeproj` in Xcode and build the `SecondScreen` scheme.

The app is not sandboxed because it calls system power management APIs. Changing power settings may require `sudo` authorization on the Mac where it runs. No credentials or local authorization rules are included in this repository.
