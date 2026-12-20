// The user's settings, which a host that offers cloud storage may keep: the
// address `settings` in its storage.json (cloudStorage.ts) gives them as JSON
// with the desktop's settings file's names. The app reads them once as it
// opens and gives them to the engine, which checks them as the desktop does
// and keeps what it uses itself (editor_preferences). Signed out, offline, or
// a refused or odd answer: the defaults, with no error shown. The apps never
// write settings back; the host's own page changes them, and a change applies
// at the app's next open. The service worker never keeps the answer, as it
// answers only for the app's own files.
import type { Engine } from '../engine/engine.ts';
import { parsePreferences, type Preferences } from '../editor/preferences.ts';
import { readCloudConfig } from './cloudStorage.ts';

// More than any settings need, so a wrong answer is not handed on whole
const MAX_SETTINGS_LENGTH = 256 * 1024;

// The host's answer as text; undefined when there is none to use
async function fetchSettings(address: URL): Promise<string | undefined> {
  try {
    const response = await fetch(address, {
      cache: 'no-store',
      credentials: 'same-origin',
      headers: { Accept: 'application/json' },
    });
    if (!response.ok) {
      return undefined;
    }
    const text = await response.text();
    return text.length <= MAX_SETTINGS_LENGTH ? text : undefined;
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
