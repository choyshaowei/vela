# Vela

**A free, open source system monitor and fan control for the Mac menu bar.** See CPU, GPU, Neural Engine, memory, network,
disk, battery, temperatures and fans at a glance. Built for Apple silicon and macOS 26 or later.

[Download](https://github.com/choyshaowei/vela/releases/latest) · [Install guide](docs/INSTALL.md) ·
[Supported Macs](#supported-macs) · [Contribute](CONTRIBUTING.md)

> [!NOTE]
> Vela is new. It has only been tested on an M3 Max, and Apple hasn't notarized it yet, so macOS blocks it until you
> [allow it in System Settings](docs/INSTALL.md#3-open-it-the-first-time).

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
    <img src="docs/images/panel-light.png" width="300" alt="The Vela panel with tiles for CPU, GPU, memory, network and the Neural Engine, and a list with disk, battery, fans and Bluetooth">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
    <img src="docs/images/settings-light.png" width="460" alt="Vela's Menu Bar settings, with a live preview and a list of components to reorder">
  </picture>
</p>

## Features

- **Menu bar:** CPU, GPU, Neural Engine, memory, network, disk, battery and fans. Choose the order, icons and
  values for each, and graphs for the live ones.
- **Panel:** live graphs, temperatures, the busiest processes and a way to quit them, disks you can eject, and Bluetooth
  battery levels. Click a tile for more detail.
- **Widgets:** CPU, memory, battery and network, for the desktop and Notification Center.
- **Fan control:** a fixed speed, one that follows the temperature, or a quick Full Blast button, with macOS back in charge
  when Vela quits.
- **Private:** no analytics, no third-party dependencies, and no internet use except when you check for updates.

Vela has no history or alerts yet, and it's in English only.

## Install

You need macOS 26 or later on a Mac with Apple silicon.

1. Install Vela with [Homebrew](https://brew.sh):

   ```sh
   brew install --cask choyshaowei/tap/vela
   ```

   Or download `Vela-<version>.zip` from [Releases](https://github.com/choyshaowei/vela/releases), open it, and move Vela
   to Applications.
2. Open Vela. macOS blocks it the first time, because Vela isn't on the App Store or notarized by Apple. Click **Done**.
3. Go to **System Settings > Privacy & Security**, scroll down to Security, and click **Open Anyway**. Enter your login
   password if macOS asks for it.

You only do this once per version. The [installation guide](docs/INSTALL.md) explains the warning, how to check your
download, and how to update or remove Vela.

If the menu bar item is hidden, open Vela again from Finder to get to Settings.

## Fan control

Fan control is off until you install its helper in Settings > Fans, which needs an administrator password. macOS lets only
root change fan speeds, so the helper runs as root while Vela controls the fans, and for a moment when your Mac starts, to
give back fans after a crash. It accepts requests only from the copy of Vela that installed it, so after each update you
click **Update…** in Settings > Fans and enter the password again.

Apple doesn't support third-party fan control, so use it with care. The helper limits the risk:

- It keeps every fan between its slowest and fastest rated speed, and controls all fans together.
- It runs the fans at full speed when the CPU or GPU reaches 95 °C, when a single core reaches 105 °C, or when
  macOS reports serious thermal pressure.
- It gives the fans back to macOS when Vela quits or crashes, when the Mac goes to sleep, and when it can't read the CPU temperature.
  If the hardware refuses, it keeps trying and runs the fans at full speed meanwhile.

It has only been tried on an M3 Max. To remove it, click **Remove…** in Settings > Fans before you delete
Vela, because macOS doesn't remove it with the app.

## Supported Macs

Vela is made for every Mac with Apple silicon and macOS 26 or later. So far it has only been tested on an M3 Max, so
[reports from other Macs](https://github.com/choyshaowei/vela/issues/new/choose) are very welcome.

| Reading | M1 to M6, and A18 Pro | Newer chips |
|---|---|---|
| CPU, GPU, memory, network, disk | Expected to work | Expected to work |
| CPU and GPU temperature | From each chip's own sensors, confirmed only on M3 Max | Estimated, usually a little cool |
| Neural Engine | Load where the chip reports it, otherwise only on or off | Same |
| Fan control | On Macs with fans | Off until Vela knows the chip |
| Battery | On MacBooks | On MacBooks |

When a value can't be read, Vela says so in the panel, and Settings > About lists what is estimated or missing on your Mac.
Good to know:

- **GPU cores:** macOS reports the load of the GPU as a whole, not of each core, so Vela can't show cores separately.
- **Neural Engine (NPU) load** is an estimate, because macOS has no exact figure. Vela uses how much of the time the Neural
  Engine needs fast memory.
- **MacBook Air and MacBook Neo** have no fans, so the fan section is hidden.
- **Mac Studio with M5 Ultra:** some owners of these Macs see no system power, and their GPU driver can report 0% under load.
  Vela corrects the second when it can.
- **Network rates** can differ slightly from Apple's own figures, because macOS rounds the counters that apps can read.

## Contributing

Bug reports, sensor values from other Macs, translations and code are all welcome. You don't need a paid Apple account.

- **Something is wrong:** [open an issue](https://github.com/choyshaowei/vela/issues/new/choose).
- **A question or an idea:** start a [discussion](https://github.com/choyshaowei/vela/discussions).
- **A security problem:** [report it privately](SECURITY.md), not in an issue.
- **Code:** read [CONTRIBUTING.md](CONTRIBUTING.md), then fork the repository and open a pull request.

To build Vela you need Xcode 27:

```sh
git clone https://github.com/choyshaowei/vela.git
cd vela
open Vela.xcodeproj
```

Choose the Vela scheme and press Run. Debug builds are named Vela Dev and keep their own settings, so they can run beside the released app.
Maintainers can find the signing and release steps in [docs/RELEASING.md](docs/RELEASING.md).

## Languages

Vela is in English for now. Translations are welcome: edit `Shared/Localizable.xcstrings` in Xcode.

## License

[MIT](LICENSE). Material from other projects is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
