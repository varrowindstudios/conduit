# Conduit Installation Guide

Conduit builds your Xcode projects on your Mac and installs them on your iPhone, iPad or Apple Vision Pro, wherever you are. It has two parts: a Mac app and an app for your devices, which the Mac app installs for you.

## What you need

- A Mac with macOS 26 or later and at least 5 GB of free space
- An iPhone with iOS 26, an iPad with iPadOS 26 or a Vision Pro with visionOS 26, or later
- A cable for your iPhone or iPad. Vision Pro connects over Wi-Fi.
- Xcode, opened at least once. For Vision Pro, install its visionOS support in **Xcode > Settings > Components**.
- An Apple account added to Xcode. A paid developer account works best. With a free one, apps stop opening after 7 days, until you install them again.
- A Tailscale account, which is free for personal use

Vision Pro support is new, and has only been tried in Apple's simulator so far.

## 1. Install the Mac app

1. Download the disk image from the [latest release](https://github.com/varrowindstudios/conduit/releases/latest), open it and drag **Conduit** to the **Applications** folder. If you were given the disk image, you don't have to download it. You can also [build it yourself](https://github.com/varrowindstudios/conduit#build-it-yourself).
2. Open it. Its wormhole icon appears in the menu bar at the top of your screen.
3. Click the icon and choose **Set Up Conduit…**

The setup window walks you through steps 2 to 4 below, and checks off each one when it's done.

## 2. Set up Tailscale

Tailscale is a private connection between your own devices.

1. Download Tailscale on your Mac from [tailscale.com/download](https://tailscale.com/download), open it and sign in.
2. Open [Tailscale's DNS page](https://console.tailscale.com/admin/dns). Turn on **MagicDNS** if it's off, then click **Enable HTTPS**. This puts your Mac's Tailscale name in a public list, so rename the Mac in Tailscale first if its name is private.
3. Install Tailscale from the App Store on your device and sign in with the **same account**.

## 3. Install Conduit on your device

1. Connect your device to your Mac:
   - **iPhone or iPad:** use a cable, unlock the device and tap **Trust**.
   - **Vision Pro:** put it on the same Wi-Fi network as your Mac. On it, open **Settings > General > Remote Devices**. In Xcode, choose **Window > Devices and Simulators**, select it and pair it.
2. On your device, turn on **Settings > Privacy & Security > Developer Mode**. Your device restarts.
3. In Conduit's setup window, click **Install**. If you have several devices, choose which one first. This can take a few minutes.

If Conduit doesn't open on your device, go to **Settings > General > VPN & Device Management** and trust your Apple account.

## 4. Connect your device

Conduit normally opens on your device already connected, and there's nothing left to do. If your device or Mac asks to use the local network, allow it. Conduit uses it to wake your Mac.

If it isn't connected on an iPhone or iPad, scan the code in the setup window with your iOS device's camera, then open the link in Conduit. On Vision Pro, choose **Install on Device…** in the Mac menu again.

## 5. Add your projects

1. On your Mac, click Conduit's icon in the menu bar and choose **Add Project…**
2. Choose an Xcode project or workspace that makes an iOS or visionOS app. It then appears on your device.

If the project has several schemes, choose the one to build in its menu. Run the project from Xcode once first, to make sure that it builds and signs there.

## 6. Build and install

1. Open Conduit on your device and choose a project.
2. Choose **Run**. Your Mac builds the project. It doesn't have to be open in Xcode.
3. If your device asks, choose **Install**.

You can unplug the cable now. This works from anywhere, as long as your Mac is awake and Tailscale is on for both devices. Choose **Open at Login** in Conduit's Mac menu so that it opens by itself.

Conduit tries to wake a sleeping Mac, but that only works on the same local network, and usually needs an Apple TV or HomePod there. To build while you're away, keep your Mac from sleeping in **System Settings > Energy**, or **Battery > Options** on a MacBook.

**Optional:** to use **Archive**, which uploads to TestFlight, you need a paid developer account. Choose **App Store Connect Key…** in the Mac menu and add your key.

## If something doesn't work

| Problem | What to do |
| --- | --- |
| "Can't reach your Mac." | Check that your Mac is awake, Conduit is open, and Tailscale is on for both devices with the same account. |
| No team or signing error | In Xcode, go to **Settings > Apple Accounts** and sign in. Then click **Manage Certificates** and add **Apple Development**. |
| Your iPhone or iPad isn't found | Reconnect the cable, unlock the device and tap **Trust**. |
| Your Vision Pro isn't found | Put it on, check that it's on the same Wi-Fi network as your Mac, and pair it in Xcode again. |
| There's no Developer Mode setting | Connect your device, open Xcode and choose **Window > Devices and Simulators**. Then look again. |
| Conduit stopped opening on your device | Connect your device and choose **Install on Device…** in the Mac menu. |

**To update Conduit,** choose **Check for Updates…** in the Mac menu. Then connect your device and choose **Install on Device…** Version 1.0 can't update itself, so quit it, replace it in Applications with the new version and open that.
