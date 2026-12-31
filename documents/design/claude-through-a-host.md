# Claude in the web apps and through a host

Part of the [OpenSloper design](../opensloper-design-document.md). Built (issue #503). The conversation itself is under The Claude tabs in [Automation API](automation-api.md#the-claude-tabs).

A user can ask Claude about the open pattern without an Anthropic API key, when the host they are signed in to offers it:

- **The web apps** get a Claude tab, which always goes through the host.
- **The desktop apps** choose between the user's own key, as now, and the host.
- The apps name no particular service. A host turns it on, and without one nothing changes.
- **A host need not have an assistant.** Cloud storage, signing in and everything else work the same without it ([A host without an assistant](#a-host-without-an-assistant)).

## The three ways to use an assistant

| Way | Where the user talks to it | Who pays for Claude | Where it works |
| --- | --- | --- | --- |
| **The user's own assistant**, over MCP | In that assistant, such as Claude Code or Claude Desktop | The user, through their assistant | The open design window, or pattern files through `opensloper-cli serve`. Built, and not changed here |
| **The user's Anthropic API key** | The Claude tab | The user, by Anthropic's bill for the key | The desktop apps. Built |
| **A host** the user is signed in to | The Claude tab | The host, which limits each user's use | The web and desktop apps. Built |

- MCP is separate from the other two. It has its own switch (**Assistance → Allow Assistants to Connect**) and can be used beside either.
- For the Claude tab the user chooses between the key and the host, in the tab or in Preferences ([The desktop apps](#the-desktop-apps)).
- The web apps have the host only, as they never ask for a key.

## Decisions

| Question | Decision | Why |
| --- | --- | --- |
| Where the conversation's loop runs | In Pascal, for the desktop and the web, as steps that never wait | One set of rules for the history, the tools and the limits, with one set of tests |
| What the app sends to the host | The instructions, tools and conversation. No model, effort or limit | The host pays, so it chooses |
| What the host sends back | The Messages API's own stream, unchanged | `Sloper.Assistant.Stream` reads both |
| Where the user chooses key or host | In the Claude tab and in Preferences, one setting shown in both | It is found where it is used, and beside the key and the sign-in |
| Old pictures of the draft | Stay in the conversation. Nothing sent is ever changed | See [The history is only added to](#the-history-is-only-added-to) |
| The model with the user's own key | `claude-opus-5-6`, fixed, effort still `high` | The current Opus at the same price as `claude-opus-5-5`. It needs the history rule built first |
| Web tools that write files or measurements | Left out | A page cannot write files unasked |

## The conversation in steps

Built (steps 2 to 4 below). The engine runs in a Web Worker and cannot wait on the network. So the loop (`TAssistantConversation`) is a machine the caller drives, and only the caller waits.

| Step | The caller gives | The conversation answers |
| --- | --- | --- |
| Ask, or Continue | The question | A request to send |
| Data | A piece of the answer, as it arrives | The text to show |
| End | The HTTP status, or that the connection failed | What to do next |
| Tool | Nothing | The tool that ran, and what to do next |
| Stop | Nothing | The question is ended |

What to do next is one of: send this request, wait so many seconds and send it again, run the next tool, or finished, with the reason.

- **The desktop** drives it from its worker thread, with `TAssistantTransport`. `TAssistantAsker` adds that to the conversation, and its `Ask` is a loop over the steps.
- **The web** drives it from the page (`ui/assistant.ts`), with `fetch` (`ui/assistantClient.ts`). The engine answers `editor_assistant_` methods for the steps ([The engine's methods](#the-engines-methods)).
- The conversation does not use the transport's unit, so the engine does not take in OpenSSL.
- Each tool is a step of its own, so the web page redraws between tools and Stop takes effect between them.
- The page decodes the answer as UTF-8 across its pieces before giving it to the engine, as a piece can end inside a character.

### The engine's methods

Built. `TAssistantSession` answers them, with the conversation. What Claude works on is its `TAssistantWork`: `TPatternWork`, the pattern open in Design, or `TLayoutWork`, the layout open in Publish, each with an API server of its own, its tools and its instructions. Publish's methods have the same names after `publish_assistant_`, so each app has a conversation of its own. `TAssistantEditorServer` adds it to the editor's methods, in the web engine only, as the API's units do not know the assistant. They are not MCP tools.

| Method `editor_assistant_…` | Takes | Is for |
| --- | --- | --- |
| `start` | `question`, `measurements` | Ask |
| `continue` | `measurements` | Continue |
| `receive` | `text`, a piece of the answer | The `text` to show |
| `end` | `status`, and for a refusal `text` and `retryAfter` in seconds | The answer has ended |
| `lost` | `reason` | No answer, or a lost connection |
| `tool` | `ui`, in Design: the file, selection, labels and view | Runs one tool |
| `picture` | `png` in base64, or `error` | The picture the page drew |
| `stop`, `clear` | Nothing | Stop, and New Conversation |
| `use` | `status`, `text` of the host's answer to `GET usage` | The user's use |

All but `receive` and `use` answer with the `step` the conversation is at:

| `step` | With it |
| --- | --- |
| `send` | `request`, the body to post |
| `wait` | `waitMs`. Then the same body is posted again |
| `tool` | `tool`, the name of the next one |
| `picture` | `svg`, to draw `width` by `height` pixels |
| `finished` | `outcome`, `message`, and `resets` when the host says |

- `note` comes with any of them, when there is something to tell the user: a busy host, or why this is a new conversation.
- `measurements` is whether Claude may read them. A change starts a new conversation at the next question.
- A tool that was not offered is refused, whatever Claude asks for.

The loop in TypeScript was rejected. It would be a second copy of the rules most easily got wrong: rebuilding blocks, fallbacks, unfinished tools and stopping.

## The history is only added to

Current models tie Claude's reasoning to everything sent before it: the instructions, the tools and each message. If any of that changes, the API drops the reasoning after it or refuses the request. It also loses the prompt cache from there on.

This much is built, in the desktop's Claude tabs (step 1 below):

- **Old pictures.** All stay as sent. Read from the cache, they cost little. One over 3000 pixels either way is never sent, as the API refuses it once a request has more than 20; Claude is asked to render a smaller one.
- **Let AI assistants read the measurements.** A change starts a new conversation at the next question, as the tools are different. Turning it off then also stops values already read from being sent again.

It follows that:

- Choosing the other of own key and host starts a new conversation, as reasoning can be tied to the account that made it.
- A conversation too long to send ends with a message that says so and points to **New Conversation**.
- A test compares each request with the one before it: the instructions, tools and earlier messages must be the same.

The one exception is the API's own rule for a turn that holds a fallback, which is applied before the turn is first sent back.

## The host's side

### Turning it on

| Where | For | Member |
| --- | --- | --- |
| `storage.json` | The web apps | `assistant`, optional: the assistant API's address |
| `/.well-known/opensloper.json` | The desktop apps | `assistant`, optional: the same |

- The address ends in `/`, and is on the host's own origin with no query or fragment, as `api` is. Otherwise it is left out, and the rest of the file still counts.
- It needs the storage API beside it, as `session` gives the user and the `X-CSRFToken` value.
- Without it the web apps show no Claude tab, and the desktop's Preferences does not offer the host.

### The assistant API

The web sends the site's cookies and `X-CSRFToken`. The desktop sends its key as `Authorization: Bearer`, the one it has for storage. The app follows no redirect.

| Request | Answer |
| --- | --- |
| `GET usage` | The state of the user's use, below |
| `POST messages` with `{"app", "system", "tools", "messages"}` | The answer as a stream, or a refusal |

`app` is `design`, `publish` or `drape`. The other three are as the Messages API takes them.

**The state of use:**

| Member | Value |
| --- | --- |
| `available` | Whether the user can ask now |
| `left` | The share left, from 0 to 1. Left out when there is no limit |
| `resets` | When the share starts again, as an ISO 8601 time in UTC. Left out when it does not |
| `error`, `message` | When `available` is `false`: the refusal's code, from the table below, and the host's message |

**The answer** is `200` with `Content-Type: text/event-stream` and `Cache-Control: no-store`. It holds the Messages API's events in order, unchanged, `ping` included.

- The host sends each event as it comes, with nothing on the way holding them back. The app takes 60 seconds of silence as a lost connection.
- **The host's own limit.** When the host ends an answer at its own time or length limit, it sends one last event of its own and closes the stream:

  ```
  event: host_end
  data: {"type": "host_end", "reason": "time", "message": "..."}
  ```

  `reason` is `time` or `length`. `message` is optional.
- A stream that ends with neither `message_stop` nor `host_end` is a lost connection.

**Refusals** come before the stream, as a status with `{"error", "message"}`, as the storage API's do. The app shows `message` as it is, as plain text.

| Status | `error` | When | The app |
| --- | --- | --- | --- |
| 401 | `signed_out` | Not signed in, or the key was revoked | Offers to sign in |
| 403 | `not_offered` | The host does not offer this user Claude | Turns the question box off |
| 404 | Any | The host has no assistant there any more | As `not_offered` |
| 429 | `used_up` | The share is used, with `resets` | Says when it starts again. Does not try again |
| 429 | `too_many` | Too many requests at once, with `Retry-After` | Tries again, up to three times |
| 503 | `busy` | Claude or the host is busy, with `Retry-After` if known | Tries again, up to three times |
| 503 | `unavailable` | The host cannot offer Claude for now | Does not try again by itself. Offers **Try again** |
| 413 | `too_large` | The conversation is too long | Points to New Conversation |
| 422 | `invalid` | The request is not one the host takes | Shows the message |

- An unknown code is treated by its status: 429 and 5xx are tried again, others are not. 401 is signed out and 413 too long, whatever the code.
- `Sloper.Assistant.HostAnswers` reads the refusals and the state of use. It is built, and has no networking, so the web engine can use it.
- A 403 with a code not in the table is an ordinary failure, not `not_offered`, as it can be about one request.
- A `Retry-After` over 60 seconds is not waited for. The app shows the message.

### A host without an assistant

A host may offer cloud storage and no assistant, or have one that cannot be used for a time. The apps never take it for granted.

| The host | How the app knows | The web apps | The desktop apps |
| --- | --- | --- | --- |
| Has no assistant | No `assistant` in its file | No Claude tab | The host's choice is off, and says that the host does not offer Claude |
| Does not offer it to this user | 403 `not_offered`, from `usage` or `messages` | The tab shows the host's message, with the question box off | The same, and says that a key of one's own can be used |
| Cannot offer it for now | 503 `unavailable`, or no answer | The tab shows the message, with **Try again** | The same, and says that a key of one's own can be used |
| Has stopped offering it | No `assistant` any more, or 404 from its address | As for one not offered. The tab is gone when the page is next opened | The host's choice is off, and says so |

- **Nothing else is affected.** Files, signing in and settings do not wait for the assistant or fail with it. The apps ask for `usage` only once the Claude tab is opened.
- **The user's key and MCP** never need a host, so they work whatever the host offers.
- **The desktop reads the host's file again** when the Claude tab or Preferences opens, on a thread, as what a host offers can change after signing in. Without an answer, it goes by the last one it had while it is open.
- **A 429 or 5xx in place of the host's file** counts as no answer, as it says nothing of what the host offers.
- **A choice of the host is kept** when the host cannot be used, so it works again by itself when the host does. The tab says why it cannot be used, and never changes to the key by itself.
- **A question under way** when the assistant goes away ends as any refused one: the conversation and the changes made stay.
- The host's own message is shown when it gives one, else the app's.

### What a host must do

This is for a host that has an assistant.


- **Keep its key to itself.** No answer, error or header gives it away. Anthropic's own error text is not passed on before a stream starts, as it can describe the host's account.
- **Choose** the model, effort, `max_tokens`, betas and refusal fallbacks. It refuses a request that names any of them, or any member not in the table.
- **Pass the rest on unchanged:** `system`, `tools` and `messages`, with every block, empty thinking included. It adds nothing inside them.
- **Turn prompt caching on** with the request's own `cache_control`. A question makes many requests with the same start, so without it each costs many times more.
- **Keep to one model and one account** through a conversation where it can. A change loses Claude's reasoning so far.
- **Ask the API to drop reasoning it cannot use** (`prefix_mismatch_behavior` of `drop_block`) rather than refuse the request.
- **Limit** each user's use, requests at once and the request's size. The endpoint is a way to Claude for anyone signed in, whatever their app sends, so the limits are what protects the host.
- **Stop Anthropic's answer** when the app closes the connection, so a stopped question costs no more.
- **Say on its authorize page** that the key also lets the app use Claude on the user's share, when it offers that.

## Stopping at a limit, and Continue

Built, in the desktop's Claude tabs.

Three things end a question before Claude has finished:

- the host's `host_end`;
- the model's own length limit (`max_tokens`);
- the question's 40 requests.

The tab then keeps the text and the changes made, says "This is taking longer than usual. Your changes so far are kept.", and offers **Continue**, in the place of **Stop**. The host's own message is shown instead when `host_end` has one.

What goes in the history from an answer cut off part-way:

- Finished blocks, and text as far as it came.
- No unfinished tool call and no unfinished reasoning. Neither can be sent back.
- No reasoning left at the end with nothing after it.
- A finished tool call is not run. It is answered as not run.
- An answer with nothing left is not kept at all.

**Continue** adds a note to Claude: the answer was cut off at a limit, carry on from there, and a tool answered as not run did not run. It has 40 requests of its own. Asking something else instead of Continue works too.

After Stop or a lost connection there is no Continue, not even when the question lost was itself a Continue, and the history is kept as now.

## The web apps

Built in Design and Publish (`ui/assistantPanel.ts`).

**The tab** is last in the side panel, as the desktop's: the conversation, the question box, **Ask**, **Stop**, **New Conversation**, and the share left. It has one thing more, **Let Claude read the measurements**.

- It starts as `assistantMeasurements` in the host's settings, on when there is none.
- A change starts a new conversation and lasts for the session. The web apps store nothing in the browser for it.

| State | The tab |
| --- | --- |
| No `assistant` in `storage.json` | Not there |
| Not offered to this user, or not for now | Shows the host's message ([A host without an assistant](#a-host-without-an-assistant)) |
| Signed out | Offers **Sign in…**. Work in progress is kept, as for cloud storage |
| Offline | Says it needs a connection. The rest of the app works |
| Used up | Says when the share starts again. The conversation stays |

- `usage` is asked for when the tab is opened, after each question, and with **Try again**. When nothing can be asked, it is asked for again as the window gets the focus back, so signing in on the host's page is seen.
- A question that Claude never began to answer goes back in the question box.
- The question box takes Enter to ask and Shift+Enter for a new line, as the desktop's.

**Tools** run in the engine on the open pattern. The list and instructions come from the same tables as the desktop's.

- **Left out besides `open`:** `save`, `export`, `use_measurements` and `set_measurement`. Claude says which value to change, and the user changes it in the Measurements tab.
- `import_variables` takes text only, as the engine has no files.
- The instructions have a paragraph for the web, saying that the user saves and changes measurements.
- **Pictures.** The engine has no PNG drawing, so it gives the draft as SVG. The page draws that as a PNG of the size asked for, and gives it back as the tool's result.
- **The selection and view** for `ui_state` come from the page with each tool step.
- **While the user drags,** the page holds the next tool until the drag ends.
- Each change is one undo step labelled `Claude: …`, and the canvas follows as after any edit.
- New or Open ends the conversation, and so does closing the page.

**In Publish** the tab is the same, but for these:

- The tools are the layout server's, as the desktop's. None saves, exports or prints, so none is left out and the instructions are the desktop's.
- No tool reads the measurements, so there is no **Let Claude read the measurements**.
- `render` always gives a picture of the sheet, which the page draws.
- Opening or starting another layout ends the conversation.

Measurements and the drape viewer have no tab, as the desktop's Measurements has none.

## The desktop apps

Built. **Claude uses** chooses what the Claude tabs go through:

| Choice | Can be used when |
| --- | --- |
| My Anthropic API key | A key is set, in Preferences or `ANTHROPIC_API_KEY` |
| The host, by its name | The user is signed in to a host with `assistant` |

It is one setting, shown in two places:

- **In the Claude tab,** a drop-down list above the question box, when both can be used, or when the one chosen cannot and the other can. When only the one chosen can be used, its name is there as text. With neither, the tab says how to set up a key, and the host too when it offers Claude, with a button that opens Preferences.
- **In Preferences → General → AI Assistants,** beside the key's box, always with both choices. One that cannot be used yet says what it needs. Signing in stays where it is.

How it behaves:

- A change in the tab is stored at once, and one in Preferences with OK or Apply. Either reaches the apps already open.
- A change starts a new conversation ([The history is only added to](#the-history-is-only-added-to)). With one under way, the tab asks first. The list is off while Claude is answering.
- A change from another window never ends a conversation: that tab goes on as it was until **New Conversation**.
- It is stored as `assistantThrough`, `key` or `host`, in the shared settings.
- With no choice stored, the user's own key is used when there is one, else the host when it offers Claude.
- **The tab never changes over by itself.** With the host chosen and the user signed out, or the share used up, it says so and leaves the choice to the user, as the two are paid for differently.
- **The key goes to Anthropic alone,** and the host's key to the host alone. Each has its own transport, and `ANTHROPIC_BASE_URL` changes only the first.
- Used up, the tab also says that a key of one's own can be chosen instead.

The tools stay as they are, saving and exporting included. A host answers in Claude's place, so the questions about files protect against it too ([Safety](automation-api.md#safety)).

- A conversation with one host is not sent to another. After a change of host, the next question starts a new one, and the tab says so.

**Under it:**

- `Sloper.Assistant.HostAccess` finds the host's assistant: its state, its name, the user's use, and the address and key to ask with. `THostAssistantTask` does so on a thread. Only the Claude tab asks for the use.
- A key the host answers 401 to is removed, as in the other checks of an account.
- `THostTransport` asks the host, and `THttpsTransport` asks Anthropic. They share the streaming, and neither follows a redirect.
- Of a refusal, 64 KB is kept at most.
- An answer over 32 MB, or with a block out of its order, is stopped as one that cannot be read, so a host cannot fill the memory.
- `AssistantThroughNow` says what is used when no choice is stored.
- `Sloper.Assistant.Choice` works out what the tab and Preferences show: what can be used, whether there is a list, what to say, and what to offer (**Try again**, **Sign in…**, **Preferences…**). Without an answer from the host, `LatestAnswer` keeps what it last said.
- `Sloper.UI.AssistantPanel` and Preferences ask the host when they open, and the tab after each question through the host. A tab that is not open asks nothing.

## Privacy

Before the first question the tab says what is sent, and to whom: to the host by its name and on to Anthropic, or to Anthropic alone with the user's own key.

- Folders and the measurement file's name are never sent, as now.
- The host's name is shown as plain text.
- The apps keep no copy of a conversation after the window or page closes.
- What the host keeps is the host's to say, on its own pages.

## Tests

- **The steps,** in the test program: the tests there now, driven as steps; the append-only check; each way an answer is cut off, with Continue; each refusal.
- **A stand-in assistant server,** answering from a script as `fakeCloud.ts` does for storage. The web's is `fakeAssistant.ts`; the desktop's is `TStandInAssistant`, in `Sloper.Tests.HostAssistant`. No test calls Claude.
- **The choice,** in the test program: what is shown for each state of the key and the host (`Sloper.Tests.AssistantChoice`).
- **Hosts without an assistant:** each row of [A host without an assistant](#a-host-without-an-assistant), with cloud files opening and saving as usual.
- **What is sent:** no key, folder, file name, model or limit in a request to a host, and the user's own key in none.

## In steps

Each is a pull request.

1. The history is only added to, with the desktop's model moved to `claude-opus-5-6`. Built.
2. The conversation in steps. Nothing changes for the user. Built.
3. The host's answers in Pascal: refusals, `host_end`, the share, and Continue in the desktop's tab with the user's own key. Built.
4. The web Design app's tab, in two parts: the engine's methods, then the tab. Built.
5. The web Publish app's tab. Built.
6. The host in the desktop apps, in two parts: finding and asking the host's assistant, and the setting; then the choice in the Claude tab and in Preferences. Built.
7. The user guide, with the three ways to use an assistant and how to choose. Built.
