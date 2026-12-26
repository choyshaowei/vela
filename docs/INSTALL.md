# Installing Vela

Vela needs macOS 26 or later on a Mac with Apple silicon.

## With Homebrew

```sh
brew install --cask choyshaowei/tap/vela
```

Homebrew checks the download and puts Vela in Applications, so go straight to
[step 3](#3-open-it-the-first-time).

## 1. Download

Get `Vela-<version>.zip` from the [Releases page](https://github.com/choyshaowei/vela/releases). Don't use copies from
anywhere else.

To check that the download is complete and unchanged, also download the `.sha256` file and run this in Terminal:

```sh
cd ~/Downloads
shasum -a 256 -c Vela-*.zip.sha256
```

It should end with `OK`. If Safari already opened the zip for you, move it from the Trash
back to Downloads first.

## 2. Move it to Applications

Open the zip and drag Vela to your Applications folder before you open it.

## 3. Open it the first time

macOS blocks Vela the first time. The message says "Vela" Not Opened, and that Apple could not verify it is free of malware.

1. Click **Done**. Don't click Move to Trash.
2. Open **System Settings > Privacy & Security** and scroll down to **Security**.
3. Next to the message about Vela, click **Open Anyway**. The button stays for about an hour after you try to open Vela, so
   open Vela again if it's gone.
4. Confirm that you want to open it, and enter your login password if macOS asks.

After that, Vela opens normally. You repeat this once for each new version.

### Why does macOS block it?

Apple checks apps from the App Store, and apps that a developer sends to Apple to be *notarized*. Notarizing needs a paid
Apple Developer membership, which Vela doesn't have yet. The message means that Apple hasn't checked Vela, not that
something was found.

Apple advises care with apps it hasn't checked, and so do we. If you'd rather not allow it, you can read the source and
[build Vela yourself](../CONTRIBUTING.md#set-up). On a Mac managed by a company or school, Open Anyway may be turned off.

You never need to turn off Gatekeeper or run a command to install Vela. Don't follow instructions that tell you to.

## Fan control (optional)

Vela can show fan speeds without any extra setup. To change them, go to Settings > Fans and install the fan helper, which
needs an administrator password. Read [how fan control works](../README.md#fan-control) first.

After each update, go to Settings > Fans again and click **Update…**. Until then, macOS controls the fans.

## Update

1. In Vela, go to Settings > About and click **Check for Updates**.
2. Download the new version, quit Vela, and replace the copy in Applications.
3. Open it and allow it again as in step 3 above.

If you installed Vela with Homebrew, run `brew update` and `brew upgrade --cask choyshaowei/tap/vela` instead of steps 1
and 2. A new version reaches Homebrew within a few hours.

Your settings are kept.

## Remove

1. If you installed the fan helper, go to Settings > Fans and click **Remove…** first. macOS doesn't remove it with the app.
2. Turn off **Launch at login** in Settings > General, then quit Vela.
3. Move Vela from Applications to the Trash, or run `brew uninstall --cask vela` if you installed it with Homebrew.

To delete its settings too, run `defaults delete com.shaoweichoy.vela` in Terminal.

## Problems

| What you see | What to do |
|---|---|
| No **Open Anyway** button | Try to open Vela again, then go straight back to Privacy & Security |
| "Vela is damaged and can't be opened" | Delete it, download it again from Releases, and check it as in step 1 |
| Nothing in the menu bar | The menu bar may be full. Open Vela again from Applications to show Settings |
| A temperature or fan is missing | [Report the sensor](https://github.com/choyshaowei/vela/issues/new/choose) with your Mac's chip |

Apple's own instructions are in
[Open a Mac app from an unknown developer](https://support.apple.com/guide/mac-help/mh40616/mac).
