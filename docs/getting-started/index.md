---
description: "Download and install OpenSloper on Linux, macOS or Windows, or build it from source, and draft your first sewing pattern."
---

# Getting started

OpenSloper runs on Linux, macOS and Windows. Download it from the
[releases page](https://github.com/opensloper/opensloper/releases), or build
it from source.

## Install

| Download | For |
| --- | --- |
| `opensloper_VERSION_amd64.deb` | Debian 13 and Ubuntu 24.04 or later: open it, or run `sudo apt install ./opensloper_VERSION_amd64.deb` |
| `opensloper-VERSION-linux-x86_64.tar.gz` | Other Linux distributions: unpack it and run the programs from its folder; its `README.txt` says how to add them to the menu |
| `opensloper-VERSION-macos-arm64.dmg` | macOS 11 or later on Apple silicon: drag OpenSloper to Applications |
| `opensloper-VERSION-windows-x86_64-setup.exe` | Windows 10 or later: run it to install |
| `opensloper-VERSION-windows-x86_64.zip` | Windows, to run from a folder without installing |

The installers add OpenSloper to the menu, and open patterns (`.sloper`),
measurement files (`.slm`) and layouts (`.slayout`) in their apps when you
double-click them. This guide comes with every download: choose
Help → User Guide in any of the apps.

### Portable

To run OpenSloper from a USB stick or a folder of its own, leaving nothing on
the computer, unpack the `.zip` (Windows) or `.tar.gz` (Linux) and put an
empty file named `portable.ini` beside the programs. On macOS, put it beside
`OpenSloper.app`. The apps then keep everything they write beside it: your
settings, recent files and cache in a `user` folder, and patterns in
`documents` unless you save them elsewhere. Recent files kept on the stick
are found again when it gets another drive letter. Your Claude API key, if you
enter one, is kept in `user` too, and so is the key from signing in to cloud
storage, so keep the stick safe. On Windows that second key works only on the
computer you signed in on.

The programs are not signed yet. If macOS says OpenSloper cannot be opened or
is damaged, run `xattr -cr /Applications/OpenSloper.app` once in Terminal. On
Windows, if SmartScreen asks, choose More info, then Run anyway.

## Build from source

### What you need

- **Lazarus 4.8 with Free Pascal 3.2.2**, from your distribution or
  [lazarus-ide.org](https://www.lazarus-ide.org). Other versions from Free
  Pascal 3.2.0 on should work.
- **Git**, to fetch the code and the libraries it uses.
- **On Linux**, the Qt Pascal bindings: `libQt6Pas` or `libQt5Pas`. Qt 6 is
  used when it is installed.

### Build

```
git clone --recursive https://github.com/opensloper/opensloper.git
cd opensloper
./opensloper-make.sh build
```

The apps are built into `release/`:

```
release/opensloper-design
release/opensloper-measurements
release/opensloper-publish
release/opensloper-cli
```

If you cloned without `--recursive`, fetch the libraries first with
`git submodule update --init --recursive`.

## First steps

1. Start **opensloper-measurements** and make a measurement file (`.slm`) with
   the measurements your pattern needs, or open one you have.
2. Start **opensloper-design**, make a new pattern (File → New) and choose its
   measurement file (File → Measurements → Open Set…). Draw points and lines; their places are formulas that can read
   the measurements.
3. Make pieces from the closed outlines, then open **opensloper-publish** from
   the design app (File → Publish…) to lay the pieces out and print them.

## Preferences

Edit → Preferences… sets the unit you work in (mm, cm or inches), the grid
spacing and the printer calibration. The apps share them. A new pattern
takes the unit from Preferences; a pattern keeps the unit it was made in, and
Tools → Convert Pattern Units… changes it.

### Cloud storage

Some sites keep your files for you. The desktop apps can sign in to one:

1. In Edit → Preferences → General → Cloud Storage, type the site's address
   in **Host**, such as `example.com`.
2. Choose **Sign in…**. The site's own page opens in your browser. Sign in
   there if it asks, and allow OpenSloper on this computer.
3. Go back to the app. Preferences says who is signed in.

If the browser cannot get back to the app, choose **Use a code…** while it
waits. The site's page opens again and shows a code, which you type into the
app. Type it only there, and give it to nobody. The button is greyed on a
site that has no codes.

You sign in once for all the apps. They never see your password: the site
gives this computer a key of its own, and lists it under the computer's name.

- **Sign out** removes the key from this computer and tells the site to stop
  accepting it. Offline, the key is still removed, and Preferences says that
  the site was not told; remove the computer on the site's own pages too.
- To use another site, sign out first.
- The key is kept in your system's own store: the keyring on Linux, the
  Keychain on macOS, and encrypted for your account on Windows. A Linux
  without a keyring keeps it in a file only you can read.

The desktop apps cannot open or save files on such a site yet. The web apps
can, on a site that offers it.

The web app has no Preferences of its own; its New button asks for the unit.
Where the site you use keeps your settings in your account, the web app
starts with them when you are signed in: the unit, the grid spacing, the
line styles, the printer calibration and the Garment tab's shading. You
change them on the site's own page, and a change shows the next time you
open the app.

Settings are kept in `~/.config/opensloper/` on Linux, `%APPDATA%\OpenSloper`
on Windows and `~/Library/Application Support/OpenSloper` on macOS, or in the
`user` folder of a [portable](#portable) copy.
