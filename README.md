# SecondScreen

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

## Previews

![Display animation preview](previews/ripple.gif)
