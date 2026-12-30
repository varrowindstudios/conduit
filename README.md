<img src="Artwork/Conduit%20Icon.png" width="128" alt="Conduit's icon, a wormhole made of glass panels">

# Conduit

Build your Xcode projects on your Mac and install them on your iPhone, iPad or Apple Vision Pro, wherever you are.

Conduit is a Mac app that lives in the menu bar, and an app for your devices. Choose a project on your device and tap **Run**. Your Mac builds it, and your device installs it. **Archive** uploads a project to TestFlight.

## What you need

- A Mac with macOS 26 and Xcode
- An iPhone, iPad or Vision Pro with version 26 of its system
- An Apple account added to Xcode
- [Tailscale](https://tailscale.com/download), which is free for personal use

Download Conduit from the [latest release](https://github.com/varrowindstudios/conduit/releases/latest). The [Installation Guide](Installation%20Guide.md) explains how to set everything up.

Vision Pro support is new, and has only been tried in Apple's simulator so far.

## Build it yourself

1. Make a file named `Local.xcconfig` in the `Config` folder, with your own values:

   ```
   DEVELOPMENT_TEAM = your team's ID
   BUNDLE_ID_PREFIX = com.yourcompany
   ```

2. Open `Conduit.xcodeproj` and run **Conduit for Mac**. To use it without Xcode, choose **Product > Show Build Folder in Finder** and copy **Conduit** from **Products > Debug** to **Applications**.
3. Choose **Set Up Conduit…** in its menu. It installs the app on your device.

Your copy doesn't look for updates, because the official version would replace it. `Config/Signing.xcconfig` explains how to offer updates of your own.

Conduit uses Apple's frameworks, and [Sparkle](https://sparkle-project.org) to update the Mac app. Xcode downloads Sparkle by itself.

## Privacy and security

- Your Mac and your devices talk over your own Tailscale network. Conduit has no online service of its own and collects nothing.
- The Mac app asks before it looks for updates by itself. It gets them from this repository's releases, and only installs those signed with Conduit's own key.
- On your local network, Conduit announces your Mac's Tailscale name, so that your devices can wake it. Xcode's tools also install apps on nearby devices over it.
- Only devices signed in to Tailscale with the same account as your Mac can use it.
- An App Store Connect key is kept in your Mac's keychain. Xcode's own tool gets a temporary copy during an upload, which is deleted afterwards.
- Building a project runs its build scripts, as Xcode does. Only add projects that you trust.

To report a security problem, use **Report a vulnerability** on this repository's **Security** page instead of opening an issue.

## License

[MIT](LICENSE). Sparkle has [its own license](Mac/Updating/Sparkle%20License.txt). Conduit isn't affiliated with Apple or Tailscale.
