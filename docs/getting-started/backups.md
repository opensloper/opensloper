---
description: "The OpenSloper desktop apps back up unsaved work and keep earlier versions of your files: get work back after a crash, or go back to an older version."
---

# Backups

The desktop apps keep two kinds of backup, on this computer:

- **Unsaved work**, offered again if an app or the computer stops.
- **Earlier versions** of your files, from each time you save over one.

Both are on from the start. They do not replace a copy on another disk: if this
computer is lost, so are they.

The web apps keep unsaved work in the browser instead, and this page is not
about them.

## After a crash

Start the same app again. If it has unsaved work to offer, a list shows each
one's name, where it came from and when it was backed up.

| Button | What it does |
| --- | --- |
| **Open** | Opens the chosen work. Any others are offered at the next start |
| **Discard…** | Deletes the chosen backup, after asking |
| **Not Now** | Keeps them all for the next start |

Opened work is not saved yet. Look it over, then save it with ++ctrl+s++. It
goes to the file it came from, and the backup is deleted.

If something changed while the app was closed, the list says so:

- **A pattern, layout or drape changed since:** Save asks before replacing the
  file. To keep both, use **Save as…**.
- **A measurement file changed since:** those changes are merged with your
  work. You are asked only about a measurement changed in both.
- **The file is gone:** Save writes it again.

Work on a file [in cloud storage](cloud.md) opens even when you are offline.
Saving it there never overwrites a change made elsewhere.

### What is backed up

- A backup is made every 5 minutes while there are unsaved changes, and just
  before each save to cloud storage. A crash can lose the last few minutes.
- Your own file changes only when you save.
- The backup is deleted when you save, or when you close the file and choose
  not to save.

These are not in it:

- The undo history.
- A value you are still typing.
- Values changed in the design app's Measurements tab and not saved there.
- What Blender made of a drape. Drape it again.

## Go back to an earlier version

When you save over a pattern, measurement file, layout or drape, the version it
replaces is kept. The last 5 of each file are kept, and you can change the
number.

1. Open the backup folder, then `versions`. See [where it
   is](#where-backups-are-kept). Each of your files has a folder there, which
   starts with the file's name.
2. Find the version by its date and time, such as
   `bodice 2026-12-26 14-30-05.sloper`.
3. Copy it to the folder your file is in.
4. Open the copy there.

Copy it first, rather than opening it in the backup folder: a pattern looks for
its measurement file beside itself, and would not find it.

- A file you rename or move starts again with no earlier versions. The older
  ones stay under its old name.
- To keep a version for good, copy it somewhere else, or rename it. The apps
  delete only names they gave.
- Files in cloud storage have no earlier versions on this computer. The site
  may keep some: choose **Manage file…** in the **Files** tab.
- Exports, such as PDF and DXF files, are not kept.
- **Deleting a file does not delete its earlier versions.** To remove them too,
  delete the file's folder in `versions`.

## Change the settings

The settings are in **Edit → Preferences → General → Backup**. All four apps
share them.

| Setting | What it does |
| --- | --- |
| **Back up open files automatically** | Turns both kinds of backup on or off |
| **Versions to keep** | How many earlier versions of each file, from 0 to 10. 0 keeps none |
| **Folder** | Where backups are kept. **Choose…** picks another folder, and **Use the standard folder** goes back |

- **Turned off,** no new backups are made. Earlier versions already kept stay.
- **A lower number** counts from each file's next save, which deletes the oldest
  over it.
- **In another folder,** the apps make a folder of their own,
  `opensloper-backups`. The backups you have are moved there.
- Backups can hold body measurements, so choose a folder others cannot see or
  change.
- **Files on a USB stick or an encrypted disk** are backed up in the same folder,
  so copies of them stay on this computer. To avoid that, choose a folder on
  that disk, or turn backups off.

## Where backups are kept

| System | Standard folder |
| --- | --- |
| Linux | `~/.local/share/opensloper/backups/` |
| Windows | `%APPDATA%\OpenSloper\backups` |
| macOS | `~/Library/Application Support/OpenSloper/backups` |
| A [portable](index.md#portable) copy | `user/data/backups`, beside the programs |

If you chose a folder on a disk that is not connected, unsaved work is backed up
in the standard folder until it is back. Earlier versions are not kept
meanwhile.

If a backup cannot be made, the status bar says why. You can go on working, and
the app tries again.
