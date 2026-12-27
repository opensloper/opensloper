# Backups

Part of the [OpenSloper design](../opensloper-design-document.md). Built in all four desktop apps (issue #531).

The desktop apps keep two things in a backup folder:

- **Work not saved**, so a crash or a power cut loses at most a few minutes of it. The app offers it at its next start.
- **Earlier versions** of each file a save replaces, up to a number the user sets.

Both are on by default. The web apps keep work in progress in the browser already ([Web version](web-version.md#files-and-storage)), and nothing changes there. `opensloper-cli` keeps no backups.

## Preferences

**Edit → Preferences → General → Backup:**

| Setting | At first | Stored as |
| --- | --- | --- |
| Back up open files automatically | On | `backups` |
| Folder, with **Choose…** and **Use the standard folder** | The standard folder | `backupFolder`, left out for the standard one |
| Versions to keep, 0 to 10 | 5 | `backupVersions` |

- The settings are shared by the four apps. Each reads them again at every save, so a change counts at once in those already open.
- A folder newly chosen that is not there, cannot be written to or is in the working copies of cloud files is refused at Apply, with the reason. Nothing is saved then. One chosen before is not refused, so the other preferences can be changed while its disk is out.
- A note under Folder says that backups can hold body measurements, so a folder others can see is a poor choice.

## Where they are kept

The standard folder is `backups/` in the data folder (`TAppPaths.DataDir`). In a folder the user chooses, the apps make `opensloper-backups/` and keep to it, so they never touch the user's other files there.

```
backups/
  unsaved/
    design-3f9c….json           one open document, by its app and a random id
  versions/
    bodice.sloper-1a2b3c4d/     one file, by its name and a hash of its full path
      bodice 2026-12-26 14-30-05.sloper
```

- **Private:** folders are mode `0700` and files `0600`, as measurements are personal data. A disk without these modes, as a USB stick, keeps none.
- **Written whole:** through a temporary file and a rename, so a crash or a full disk leaves the backup before it.
- **A chosen folder that is away**, as a stick taken out, is not made again at its path. Work not saved then goes to the standard folder, and the apps look in both at start. Earlier versions are not kept until it is back.
- **A chosen folder may be shared,** so what is in it is not trusted. No link in it is followed, and only folders named as the apps name theirs are moved. A backup that names a file of a kind the app does not save has Save ask first, whatever its `base` says. A file on a network disk is not looked at before the user chooses **Open**.
- **Half written:** what a crash leaves of a backup is deleted at the app's next start, and that of a version at the file's next save.
- **A portable install** has the standard folder in its own `user/`, so nothing is left on the computer.

## Work not saved

**When it is written:**

- Every 5 minutes, if the document has changes that are neither saved nor in the backup. The first comes 5 minutes after the first change. With nothing new, nothing is written.
- Just before each save to cloud storage, as it is to be there. If that save fails, again as it still is.
- Never during a drag or another open change. It waits for that to end.

The user's own file is never written to. Edits not yet applied, as a value half typed, are not in it, nor is the undo history, nor what Blender made of a drape.

**When it goes:**

- The document is saved, or undone back to what was saved.
- The user closes the window, or opens another file, and chooses not to save. A new layout or drape starts as not saved, so the window tells the documents apart by a number, not only by whether there is something to save.
- For a cloud file, only once the cloud has answered that it is saved.

**One file holds it all,** so it is replaced whole, and no crash leaves half of an old backup with half of a new one. Its members, after `format` and `version`:

| Member | What it holds |
| --- | --- |
| `name` | What to call it: a file name, or a new document's title |
| `file` | The path of the file it came from; left out for work never saved |
| `base` | The SHA-1 of that file's text when it was read or last saved; left out when the file is only where the first save goes |
| `cloud` | For a cloud file: its `host`, `user`, `path`, the `version` it is based on, and as `pending` the hash of each text perhaps saved, with a space between |
| `written` | When, in UTC, for the user to know it by |
| `text` | The document's text |
| `files` | For each file it uses that would be gone after a crash: its `path`, `text`, and `version` in the cloud |

The app is in the file's name, so each app reads only its own, and one that cannot be read is still offered by the right app. SHA-1 only tells a changed text here, and needs no OpenSSL in the core.

**Paths** in the text are written as the document would write them at its own place, so they work once it is opened for that place. The text is therefore not opened from the backup folder itself.

**The files it uses:**

- Those on this computer are only named, as they are still there after a crash.
- Those of a cloud file are kept in `files`, with the cloud's own text of the document. The next app to start deletes the working copies a crash left, so they would be lost.
- So is a measurement set held only in memory, as an example's.
- A document never saved, or one on this computer, may use a file from the cloud. Its `cloud` then names only whose storage it is, with an empty `path`.
- A layout or drape started for a pattern in the cloud has the `path` its first save is offered at, with an empty `version` and no `pending`.
- A measurement file has one more: itself, as the work was based on it, for a file on this computer too. It is what a merge needs.

### Whose it is

Each window holds a lock while it is open, as it does for the working copies. The system lets go of it when the app crashes.

- The lock is `backup-locks/ID.lock` in the state folder, never in the backup folder. A chosen folder may be on a network disk, where locks are not dependable.
- **Lock held:** the work is open in another window, and is not offered.
- **Lock free:** its window crashed, and the work is offered.
- **No lock file:** the work is another computer's that shares the folder, and is not offered here. It may be open there.

### Offering it

At its start an app looks for work of its own kind whose lock is free. If there is any, a dialog lists it once the window is up, newest first: the name, where it came from and when it was backed up.

| Button | What it does |
| --- | --- |
| **Open** | Opens the one chosen in this window, which takes over its lock. The others stay for the next start |
| **Discard…** | Deletes the one chosen, after asking, as there is no other copy |
| **Not Now** | Leaves all of it for the next start. So does Escape or closing the dialog, so no slip loses work |

Opened, it counts as not saved, and its backup stays until it is saved.

- **Save goes to the file it came from.** If that file has changed since (`base`), the dialog says so, and the first Save asks before replacing it. The same for a file that has come where the first save goes.
- **A measurement file merges instead.** What changed in the file since is merged by key, and a key changed in both is asked about, as when the app is open ([Measurements app](measurements-app.md)). When it is not known what the work was based on, as after a crash during a first save to the cloud, every difference is asked about.
- **A cloud file** opens without asking the host. Its working copies are written again from `files`, each with its version, and the work is opened over them. A copy another window keeps is left, as it is as new or newer. So it opens offline too, and saving never goes over a change made elsewhere ([Cloud files in the desktop apps](web-version.md#cloud-files-in-the-desktop-apps)).
- **A crash during a cloud save** may leave the file saved there. The backup written before the save records the hash of the text sent, with that of an earlier save whose answer never came, so the next save finds out first, as after a lost answer.
- **If it cannot be opened,** its backup stays, to be offered again.
- **An assistant's save** over a file changed since is asked about too.
- Work that cannot be read is listed with the reason, and can be discarded.

## Earlier versions

When a save replaces a file with other text, the text replaced is kept first. Then the oldest are deleted until no more than the number set are left.

- **What counts as a save:** Save and Save as in the four apps, also when Save as replaces a different file, and also when an assistant saves. Exports are not kept.
- **The Save of the design app's Measurements tab** is a save as any other.
- **An assistant sets measurements** one value at a time, each written at once, which would push out every older version in a few steps. So a version is kept only before the first since the pattern was opened, and again when another save or program has changed the file since.
- **Named** after the file, with the time of the save, or just after the newest one kept when the clock has gone back. So the names are always in the order of the saves. A text already kept as the newest is not kept again, so a failed save tried again pushes nothing out.
- **Only files the apps named are counted or deleted.** A version the user renames stays.
- **Files are told apart by their full path.** A file renamed or moved starts anew, and its older versions stay under the old name.
- **A lower number** is taken up at each file's next save. 0 keeps none, and deletes that file's then.
- **Cloud files have none here.** The working copies are deleted when the apps close, so that no personal data stays on the computer. Earlier versions would undo that. A host may keep its own, behind **Manage file…**.

There is no command to restore one. Each is the file as it was, so the user copies it from the folder to where the file is, and opens it there. Opened in the backup folder, a pattern would look for its measurement file there and not find it. The user guide says so.

## Turning off, or another folder

- **Turned off,** no backups are made. The backups of work in the open windows are deleted. Work opened from a backup while they are off keeps that one until it is saved.
- Earlier versions stay, as the user may still want them. So does work a crash left, which is still offered at the next start.
- **Another folder:** the app with Preferences open moves the earlier versions and any work left by a crash. Each open window writes its own work to the new folder, then deletes the old one.
- Preferences open in a second app takes up a folder saved in the first, unless another was chosen there.
- What cannot be moved stays where it is, and the app says so. A file of the same name there is never replaced.

## When a backup fails

Work goes on. The status bar says so once, with the reason, after what the save itself says, and the app tries again at the next backup. A version that cannot be kept never stops a save.

## Units

| Unit | What it does |
| --- | --- |
| `Sloper.Core.Backups` | The folders, earlier versions, and writing, listing and deleting work not saved, with its locks. No LCL |
| `Sloper.Core.PrivateFiles` | Private files and folders, and locks. The working copies of cloud files use them too |
| `Sloper.Core.UserFiles` | Writes the user's own documents (`WriteUserFile`), after telling the handler the desktop apps set. `opensloper-cli` and the web engine set none, and exports are written without it |
| `Sloper.UI.EarlierVersions` | That handler: reads the preferences and keeps the version. It also checks a folder newly chosen |
| `Sloper.UI.WorkKeeper` | One window's work: when to write it and when to delete it. No windows of its own, so tests drive it, with the clock given |
| `Sloper.UI.WorkDialog` | The dialog that offers work left by a crash |
| `Sloper.UI.WindowWork` | Connects the keeper, its timer and the dialog with a window, the same for the four apps |
| `Sloper.UI.DocumentCloud` | Gives a window's document for a backup, with the files it uses, and opens one (`GetWork`, `OpenWork`). Each app's descendant adds what its kind of document needs |

Each document gives its text without counting as saved, and opens a text for a place on the disk, counted as not saved.

## Steps

One pull request each:

1. `Sloper.Core.Backups`, with its tests (built).
2. The Preferences section, and earlier versions in the four apps (built).
3. Work not saved in the design app, with the dialog, for files on the computer and in the cloud (built).
4. The same in the measurements, publish and drape apps (built).
5. The user guide (built): `docs/getting-started/backups.md`.

Tests are in the issue. For a crash, a test starts a second program, ends it without warning, and looks at what is offered.
