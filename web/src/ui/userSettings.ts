// The user's settings, which a host that offers cloud storage may keep: the
// address `settings` in its storage.json (cloudStorage.ts) gives them as JSON
// with the desktop's settings file's names. The app reads them once as it
// opens and gives them to the engine, which checks them as the desktop does
// and keeps what it uses itself (editor_preferences). Signed out, offline,
// or a refused, odd, too long or slow answer: the defaults, with no error
// shown. The apps never write settings back; the host's own page changes
// them, and a change applies at the app's next open. The service worker never keeps the answer, as it
// answers only for the app's own files.
import type { Engine } from '../engine/engine.ts';
import { parsePreferences, type Preferences } from '../editor/preferences.ts';
import { readCloudConfig } from './cloudStorage.ts';

// More than any settings need, in bytes, so a wrong answer is not read whole
const MAX_SETTINGS_LENGTH = 256 * 1024;
// How long the app waits for them as it opens before starting without them
const SETTINGS_TIMEOUT_MS = 5000;

// The body as text, or undefined once it passes the limit, which stops reading it
async function limitedText(response: Response): Promise<string | undefined> {
  if (response.body === null) {
    return '';
  }
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let length = 0;
  for (;;) {
    // One chunk after another, as each is counted before the next is read
    // oxlint-disable-next-line no-await-in-loop
    const { done, value } = await reader.read();
    if (done) {
      break;
    }
    length += value.byteLength;
    if (length > MAX_SETTINGS_LENGTH) {
      // Once, as reading ends here
      // oxlint-disable-next-line no-await-in-loop
      await reader.cancel();
      return undefined;
    }
    chunks.push(value);
  }
  const bytes = new Uint8Array(length);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return new TextDecoder().decode(bytes);
}

// The host's answer as text; undefined when there is none to use, as when it
// is refused, too long, or not all there within SETTINGS_TIMEOUT_MS, so a
// stalled host never keeps the app from opening
async function fetchSettings(address: URL): Promise<string | undefined> {
  try {
    const response = await fetch(address, {
      cache: 'no-store',
      credentials: 'same-origin',
      headers: { Accept: 'application/json' },
      // Covers reading the body too
      signal: AbortSignal.timeout(SETTINGS_TIMEOUT_MS),
    });
    if (!response.ok) {
      await response.body?.cancel();
      return undefined;
    }
    return await limitedText(response);
  } catch {
    return undefined;
  }
}

// The user's preferences from the host, given to the engine; undefined when
// the host keeps none or they cannot be read, so the apps work as without a host
export async function loadPreferences(engine: Engine): Promise<Preferences | undefined> {
  const address = (await readCloudConfig())?.settings;
  if (address === undefined) {
    return undefined;
  }
  const text = await fetchSettings(address);
  if (text === undefined) {
    return undefined;
  }
  try {
    return parsePreferences(await engine.call('editor_preferences', { text }));
  } catch {
    return undefined;
  }
}
