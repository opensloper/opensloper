---
description: "Ask Claude, Anthropic's AI model, to draft or change the open sewing pattern in your own words."
---

# Asking Claude

The **Claude** tab in the side panel, its icon a speech bubble with a
question mark, lets you ask Claude, Anthropic's AI model,
to work on the pattern you have open, in your own words:

- "Add 2 cm ease at the hip."
- "Why is point C invalid?"
- "Move the shoulder dart to the side seam."
- "Make the selected curve meet the waist at a right angle."

Claude reads the pattern, makes the changes with the same operations you use,
and says what it changed. Each change appears on the canvas at once and is one
step on the undo history, labelled *Claude*, such as **Edit → Undo Claude: Add
variable**, so you can look at what it did and undo any of it.

## Three ways to use an assistant

| Way | Where you ask | Who pays for Claude | Works in |
| --- | --- | --- | --- |
| [A key of your own](#with-a-key-of-your-own) | The Claude tab | You, billed by Anthropic for what you use | The desktop apps |
| [A site you sign in to](#through-a-site) | The Claude tab | The site, which limits how much you can use | The web and desktop apps |
| [An assistant you already have](#with-an-assistant-you-already-have), such as Claude Code | In that assistant | You, as you do now | The desktop design app, and pattern files |

To choose:

- **You already use Claude Code, Claude Desktop or another assistant with
  MCP:** connect it. You need no key, and it can work on other things
  beside the pattern.
- **You have an account on a site that offers Claude:** use the Claude tab
  through the site. There is nothing more to set up.
- **Neither, or you do not want a limit set by a site:** get a key.

You need only one, and can have all three. None of them is needed for anything
else in OpenSloper.

## Setting it up

### With a key of your own

You get an Anthropic API key from the
[Claude Console](https://platform.claude.com). Requests are billed to that key's
account. With your own key, the Claude tab uses the model Claude Opus 5.6.

1. Choose **Assistance → Assistant Settings…**, which opens **Edit →
   Preferences → General → AI Assistants**, and paste the key into **Anthropic API key**.
2. Choose **Assistance → Ask Claude**, or open the **Claude** tab, type your
   question and press ++enter++ (++shift+enter++ starts a new line), or click
   **Ask**.

About the key:

- The publish and drape apps have the same two items in their **Assistance**
  menu, and their Claude tabs use the same key, so you set it
  once, in any of the apps.
- The key is kept in a file of its own that only you can read, not in the
  settings file. It is sent to Anthropic alone, never to a site.
- If the `ANTHROPIC_API_KEY` environment variable is set, that key is used
  instead.

### Through a site

Some sites that keep your files [in cloud storage](../getting-started/cloud.md)
offer Claude too. The site passes your questions on to Anthropic, and chooses
the model.

- **In the desktop apps,** [sign in to the
  site](../getting-started/cloud.md#sign-in) once for all the apps. The Claude
  tab then uses it, unless you have a key of your own.
- **In the web apps,** the design and publish apps have the Claude tab on a
  site that offers it. Sign in to the site as usual.

Then open the **Claude** tab and ask, as with a key.

The tab shows how much of your share is left, when the site sets a limit. When
Claude cannot be used, it says why:

| The tab says | What you can do |
| --- | --- |
| You are signed out | Click **Sign in…** |
| Your share is used up | Wait until the time it gives, if any, then click **Try again** |
| The site cannot offer Claude for now, or cannot be reached | Click **Try again** later |
| The site does not offer Claude, or not to you | Ask the site |

In the desktop apps you can also change to a key of your own. Your files on the
site are not affected.

### Choosing between your key and a site

In the desktop apps, **Claude uses** says which of the two the Claude tabs go
through. It is in two places:

- **Above the question box,** as a list, when there is another one to change
  to.
- **In Edit → Preferences → General → AI Assistants,** always. Under it is what
  each one still needs.

Until you choose, your own key is used if there is one, and otherwise the site.

- The choice is for all the apps.
- A change starts a new conversation. In the middle of one, the tab asks
  first. The changes made so far stay.
- A conversation in another window goes on as it was, until you choose **New
  Conversation** there.
- It never changes by itself. When your share is used up, the tab does not go
  over to your key, which would cost you money, until you choose it.

### With an assistant you already have

Claude Code, Claude Desktop and other assistants can work on the pattern
through MCP, with **Assistance → Allow Assistants to Connect**. You ask in the
assistant, not in the Claude tab, and watch the pattern change. See
[An assistant in the design
window](../scripting/index.md#an-assistant-in-the-design-window).

### In the other apps

The publish and drape apps have a Claude tab of their own, which arranges the
layout or places the pieces on the body (see
[Arrange pieces](../publish/arrange.md#asking-claude) and
[Draping](../drape/index.md#asking-claude)).

### If it cannot connect

This is for the desktop apps with a key of your own. Run
`opensloper-cli check-connection` (in the downloads it is beside the apps; on
macOS in `OpenSloper.app/Contents/MacOS`). It says whether OpenSSL loads,
which certificates it trusts and whether the API answers; it sends no key.

- **Linux** uses the system's OpenSSL 3 (`libssl3`, which most systems have).
- **Windows and macOS** downloads bring their own OpenSSL 3 and trust the root
  certificates in `data/cacert.pem`, not the system's. If your network checks
  HTTPS through a proxy with a certificate of its own, set the `SSL_CERT_FILE`
  environment variable to a file with that certificate, or try it with
  `check-connection --ca-file=FILE`.

## Working with it

- Claude can see what you have selected and which part of the draft is in
  view, so "this point" and "the curve I selected" work. It can also look at
  the draft as a picture to check the shape of what it made.
- **Stop** ends the answer in progress; changes already made stay, each one
  undoable.
- A long piece of work can reach a limit before Claude has finished. The tab
  then says that it is taking longer than usual, and **Continue** takes the
  place of **Stop**: click it to have Claude carry on, or ask something else.
- **New Conversation** starts afresh. Claude remembers the conversation until
  then, so you can say "now do the same on the back". When a conversation
  becomes too long to go on, the tab says so; start a new one, and the changes
  made so far stay.
- Claude does not open other patterns, and saves only when you ask. While you
  are dragging, it waits.
- Claude asks before it reads or writes a file outside the pattern's folder,
  and before it replaces any file but the pattern and its measurements.
- In the web app, Claude cannot save or export files, or change a measurement.
  It says which value to change, and you change it in the Measurements tab.

## Privacy

Everything you make stays on your computer, except what Claude reads to
answer you. Your questions, and the parts of the pattern Claude reads (names,
formulas, values, notes and, when it looks, a picture of the draft), are sent.
Before your first question, the Claude tab says to whom:

- **With a key of your own,** to Anthropic alone. Anthropic keeps what is sent
  to it for 30 days, and may refuse an account set to keep no data (zero data
  retention).
- **Through a site,** to the site, and from there to Anthropic. What the site
  keeps is for the site to say.

After you change from one site to another, your next question starts a new
conversation, so nothing said to one goes to the other.

Text in a pattern someone else made is treated as data, not as
instructions to Claude.

Nothing that could put a name to the measurements is sent:

- **No folders.** The pattern is named by its file name alone, such as
  `bodice.sloper`, never the folder it is in.
- **No measurement file name.** Claude is told only that there is a
  measurement file, never what it is called, so a file named after the person
  measured does not give them away.

The measurement values themselves are sent when Claude asks for them, so it
can say which measurement a problem comes from or add a missing one. To keep
them back, turn off **Let AI assistants read the measurements** in
**Edit → Preferences → General → AI Assistants**, or in the web app **Let Claude read the
measurements** under the question box, which lasts until you close the page.
Claude then cannot read or change them, though it still
sees the pattern's points and lengths, which are worked out from them. A
change of this setting starts a new conversation at your next question, so
values Claude has already read are not sent again. The setting applies to any AI assistant connected to the window too (see
[Privacy](../scripting/index.md#privacy) under Scripting). The Claude tab says
which way it is set before you ask your first question.

What you type into the pattern is sent as written, so keep people's names out
of a pattern Claude will read: in notes, piece and variable names, and the
descriptions in the measurement file.

To have Claude work on the pattern from Claude Code or Claude Desktop instead,
see [An assistant in the design window](../scripting/index.md#an-assistant-in-the-design-window).
