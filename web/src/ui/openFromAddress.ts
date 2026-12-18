// A cloud storage file named in the app's address, as a host's own pages
// link to one (/design/?open=mine/shirt.sloper, issue #465), opened at its
// latest version as the cloud storage dialog's Open does. The path comes
// from a link, so it is untrusted: it is only ever a path to ask the storage
// for (Storage.fileAt), and text to show.
import type { Storage, StoredFile } from './storage.ts';
import { STRINGS } from './strings.ts';

const OPEN_PARAM = 'open';

// The path the address names, if any; the address loses the parameter, so
// reloading the page does not open the file again
export function pathFromAddress(): string | undefined {
  const address = new URL(window.location.href);
  const path = address.searchParams.get(OPEN_PARAM);
  if (path === null) {
    return undefined;
  }
  address.searchParams.delete(OPEN_PARAM);
  window.history.replaceState(window.history.state, '', address);
  return path === '' ? undefined : path;
}

// The file read, with the file it came from, or what to say, with a button
// where one helps
export type AddressFile =
  { file: File; handle: StoredFile } | { problem: string; action?: [caption: string, action: () => void] };

// The file at the path. Signed out, Sign in goes to the host's page, which
// comes back to this one with the path, so the file opens then; when cloud
// storage cannot be reached, Try again calls Retry.
export async function readAddressed(files: Storage | undefined, path: string, retry: () => void): Promise<AddressFile> {
  if (files === undefined) {
    return { problem: STRINGS.openAddressNoCloud(path) };
  }
  const at = await files.fileAt(path);
  if ('file' in at) {
    return { file: await files.read(at.file), handle: at.file };
  }
  if (at.problem === 'signedOut') {
    const back = new URL(window.location.pathname, window.location.origin);
    back.searchParams.set(OPEN_PARAM, path);
    const signIn = new URL(at.signIn);
    signIn.searchParams.set('next', `${back.pathname}${back.search}`);
    return {
      problem: STRINGS.openAddressSignedOut(path),
      action: [
        STRINGS.librarySignIn,
        () => {
          window.location.assign(signIn);
        },
      ],
    };
  }
  if (at.problem === 'unreachable') {
    return { problem: STRINGS.openAddressUnreachable(path), action: [STRINGS.libraryTryAgain, retry] };
  }
  return { problem: at.problem === 'missing' ? STRINGS.openAddressMissing(path) : STRINGS.openAddressNoCloud(path) };
}
