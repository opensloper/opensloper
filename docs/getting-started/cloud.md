---
description: "Open and save patterns, measurement files, layouts and drapes in a site's cloud storage from the OpenSloper desktop apps."
---

# Files in cloud storage

Some sites keep your files for you. The desktop apps can open and save files
there, so a pattern begun in the browser can be carried on at your desk and
saved back to the same place.

You do not need this. With no site set, the apps ask the network nothing, and
your files stay on your computer.

This page is about the desktop apps. For the browser, see [Saving in the web
app](files.md#saving-in-the-web-app).

## Sign in

1. Choose **Connect…** in the **Cloud** tab, first in the side panel. It opens
   Edit → Preferences → General → Cloud Storage. Type the site's address in
   **Host**, such as `example.com`.
2. Choose **Sign in…**. The site's own page opens in your browser. Sign in
   there if it asks, and allow OpenSloper on this computer.
3. Go back to the app. Preferences says who is signed in.

You sign in once for all the apps. Later, when you are signed out, the
Cloud tab has **Connect…** again.

The apps never see your password: the site gives this computer a key of its own,
and lists it under the computer's name.

- **If the browser cannot get back to the app,** choose **Use a code…** while
  it waits. The site's page opens again and shows a code, which you type into
  the app. Type it only there, and give it to nobody. The button is greyed on
  a site that has no codes.
- **Sign out** removes the key from this computer and tells the site to stop
  accepting it. Offline, the key is still removed, and Preferences says that
  the site was not told; remove the computer on the site's own pages too. The
  same goes for a key the app can no longer read.
- **To use another site,** sign out first.
- **The key is kept in your system's own store:** the keyring on Linux, the
  Keychain on macOS, and encrypted for your account on Windows.
- **On Linux and macOS it may be kept in a file instead,** which only your
  account can read but which is not encrypted. That is so when there is no
  keyring, when the store refuses the key, as when you cancel its question to
  unlock it, and when the apps run in portable mode. To move the key to the
  store, sign out, then sign in again and unlock the store when asked.

## The Cloud tab

The **Cloud** tab is first in the side panel. Its title
says who is signed in. Under it is the site's name for its storage, then:

- **The file you have open,** with its folder and name as the title, or **No
  File** when none from the cloud is open. It says whether your changes are
  saved.
- **Your files,** with the folder shown as the title. `Files: /` is the top.

| To | Do |
| --- | --- |
| Open a folder or a file | Double-click it, or choose it and click **Open** |
| Go back up a folder | Open **..**, first in the list |
| Save the file you have open | **Save**, or ++ctrl+s++ |
| Save it under another name | **Save as…**, or ++ctrl+shift+s++, in the folder shown |
| See earlier versions, move or delete it | **Manage file…**, which opens the site's own page |
| Make folders and look after your files | **Manage files…**, the same |

The two Manage buttons are there only when the site has such pages.

Some sites offer Claude too, and the Claude tab can then [go through the
site](../design/claude.md#through-a-site).

Each app lists the files it works on:

| App | Opens |
| --- | --- |
| Design | Patterns |
| Measurements | Measurement files |
| Publish | Layouts, and patterns to start a layout for |
| Drape | Drapes, and patterns to start a drape for |

If you do not use cloud storage, you can hide the tab in every app: untick
**Show the Cloud tab** in Edit → Preferences → General. While you are signed in it
stays. It also comes back while you have a file from cloud storage open.

## Where a file is saved

Each file has one home, this computer or the cloud. The title shows which:
`shirt.sloper` is on your computer, and `shirt.sloper (…)`, with the site's
name for its storage, is in the cloud.

- **++ctrl+s++** saves to the file's home. A new pattern or an example is saved
  on your computer.
- **The toolbar and the File menu** are always for this computer. Save there,
  with a cloud file open, asks where on your computer to keep it.
- **Saving to the other place** makes that its home from then on. The file you
  had before stays as it was last saved.
- **A layout or a drape started for a pattern in the cloud** asks for its name
  the first time, and is saved beside the pattern.

You can go on working during a plain save. Opening a file, and a save that has
to ask you something, wait, with a **Stop** button when they take a while.

PDF, SVG and DXF files, and everything else you export, go to your computer.

## The files that go with it

A pattern needs its measurement file. A layout or a drape needs its patterns
and their measurement files. In the cloud they are kept in the same folder,
so the file opens again with all it needs.

- **Saving to the cloud** asks to put copies of them in the folder.
- **Saving a cloud file on your computer** asks to put copies beside it.
- **When the folder has a different file of that name,** you choose: use that
  one, or save yours under the next free name, such as `ada2.slm`.
- If you say no to the copies, the file is not saved there.

Once they are in place, a save sends only the file you are working on.

**From app to app,** Publish…, Drape… and Edit in Measurements App… in the
design app work for a pattern in the cloud. Save in the Measurements tab saves
the values to the cloud.

**A second file** is chosen in the cloud when your file is kept there. It may
be another measurement file, a pattern to add to a layout, or one to import
variables from. **On this computer...** in that dialog chooses one of your own.

When a measurement file or an added pattern is from your computer or another
folder, the next save asks to put a copy beside yours in the cloud.

## When a save is not done

A dialog says why. Your work stays open and unsaved until a save succeeds, and
**Save on this computer…** is always there.

| What happened | What you can do |
| --- | --- |
| The file was changed elsewhere since you opened it | **Open that version**, which drops your changes, or **Save as in the cloud…** to keep both |
| The same, for a measurement file | **Merge** takes that change in with yours. It asks only about a measurement changed in both |
| Its folder is gone | **Save as in the cloud…** in another folder |
| You are signed out | **Sign in…**, and the file is saved once you have |
| The site cannot be reached, or refuses | **Try again** |

A change made elsewhere is never overwritten. A file that was moved, renamed
or deleted there meanwhile is put back under its old name, and the status bar
says so.

## Drapes and Blender

[Drape in Blender…](../drape/blender.md) works for a drape in the cloud, but
what Blender makes is not kept there. The `.blend` file and the fit go when
you close the drape.

- **Save fit view…** in the drape app's Cloud tab saves how the garment fits,
  beside the drape. The [web drape viewer](../drape/viewer.md) opens it.
- Closing a drape asks when its fit has not been saved. It cannot ask once
  you have changed the drape after draping it, as the fit is then of an
  earlier one.
- To keep the `.blend` file, save the drape on your computer and drape it
  again there.

## Good to know

- **Working offline.** A cloud file you have open can still be edited, and
  saved on your computer. Opening one needs the site.
- **Copies on your computer.** While a cloud file is open, the apps keep a
  copy of it in their cache folder, which only you can read. The copies are
  deleted when the last window with a cloud file closes.
- **If an app stops unexpectedly,** it offers your unsaved work at the next
  start, even offline. See [Backups](backups.md).
- **File → Open Recent** lists files in the cloud too, with the site's name for
  its storage. Only those of the site set in Preferences are shown.
- **Claude** cannot save a cloud file for you. Save it yourself.
- **The name of a file or folder** cannot hold `\ : * ? " < > |`.
