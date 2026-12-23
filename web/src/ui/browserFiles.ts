// Files on the user's machine where the browser has no File System Access,
// as the storage CloudStorage turns to for "On this computer": a file is
// uploaded through the browser's file chooser, and saving downloads it, so
// the browser asks where or puts it in Downloads. Nothing leaves the machine.
// Where there is no cloud storage the apps upload and download files themselves.
import { downloadText } from './download.ts';
import { LAYOUT_EXTENSION, MEASUREMENTS_EXTENSION, PATTERN_EXTENSION } from './fileAccess.ts';
import type {
  BrowserFile,
  CopiesResult,
  FileAt,
  FileKind,
  Found,
  Storage,
  StoredFile,
  WriteResult,
} from './storage.ts';

const JSON_EXTENSION = '.json';
const EXTENSIONS: Record<FileKind, string> = {
  pattern: PATTERN_EXTENSION,
  measurements: MEASUREMENTS_EXTENSION,
  layout: LAYOUT_EXTENSION,
};

function browserFile(file: StoredFile): BrowserFile | undefined {
  return 'storage' in file && file.storage === 'browser' ? file : undefined;
}

export class BrowserFiles implements Storage {
  get computer(): Storage {
    return this;
  }

  readonly cloud = undefined;

  cloudFile(): undefined {
    return undefined;
  }

  nameOf(file: StoredFile): string {
    return browserFile(file)?.name ?? '';
  }

  async read(file: StoredFile): Promise<File> {
    const found = browserFile(file);
    return Promise.resolve(found?.file ?? new File([], found?.name ?? ''));
  }

  // An upload cannot be told from another of the same name
  async same(): Promise<boolean> {
    return Promise.resolve(false);
  }

  async openPattern(): Promise<StoredFile[]> {
    return this.upload([PATTERN_EXTENSION, MEASUREMENTS_EXTENSION], true);
  }

  async openLayout(): Promise<StoredFile[]> {
    return this.upload([LAYOUT_EXTENSION, PATTERN_EXTENSION, MEASUREMENTS_EXTENSION], true);
  }

  async openSources(kind: 'pattern' | 'measurements'): Promise<StoredFile[]> {
    return this.upload(
      kind === 'pattern' ? [PATTERN_EXTENSION, MEASUREMENTS_EXTENSION] : [MEASUREMENTS_EXTENSION],
      true,
    );
  }

  async openOtherPattern(): Promise<StoredFile | undefined> {
    return (await this.upload([PATTERN_EXTENSION], false))[0];
  }

  async openMeasurements(): Promise<StoredFile | undefined> {
    return (await this.upload([MEASUREMENTS_EXTENSION], false))[0];
  }

  // Any JSON, as the viewer's own file input takes
  async openFitView(): Promise<StoredFile | undefined> {
    return (await this.upload([JSON_EXTENSION], false))[0];
  }

  // The file is named now and downloaded when written
  async chooseSave(suggestedName: string, kind: FileKind): Promise<StoredFile | undefined> {
    const extension = EXTENSIONS[kind];
    const name = suggestedName.toLowerCase().endsWith(extension) ? suggestedName : `${suggestedName}${extension}`;
    return Promise.resolve({ storage: 'browser', name, file: undefined });
  }

  async mayWrite(): Promise<boolean> {
    return Promise.resolve(true);
  }

  async write(file: StoredFile, text: string): Promise<WriteResult> {
    const name = this.nameOf(file);
    downloadText(name, text);
    return Promise.resolve({ written: true, file: { storage: 'browser', name, file: new File([text], name) } });
  }

  // Uploads come one by one, so nothing is found beside them
  async findBeside(): Promise<Found> {
    return Promise.resolve({ file: undefined, needsLeave: false });
  }

  placeFor(): undefined {
    return undefined;
  }

  async pathBetween(): Promise<string | undefined> {
    return Promise.resolve(undefined);
  }

  async grantFolder(): Promise<boolean> {
    return Promise.resolve(false);
  }

  // Each is downloaded, as the file was
  async writeBeside(_file: StoredFile, texts: () => Promise<ReadonlyMap<string, string>>): Promise<CopiesResult> {
    for (const [name, text] of await texts()) {
      downloadText(name, text);
    }
    return 'done';
  }

  // Only cloud storage has the host's pages
  manageAddress(): undefined {
    return undefined;
  }

  // Only cloud storage holds files by path
  async fileAt(): Promise<FileAt> {
    return Promise.resolve({ problem: 'none' });
  }

  // The browser's file chooser, while the user's click counts; empty when cancelled
  private async upload(extensions: string[], multiple: boolean): Promise<StoredFile[]> {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = extensions.join(',');
    input.multiple = multiple;
    return new Promise((resolve) => {
      input.addEventListener('change', () => {
        resolve([...(input.files ?? [])].map((file) => ({ storage: 'browser', name: file.name, file })));
      });
      input.addEventListener('cancel', () => {
        resolve([]);
      });
      input.click();
    });
  }
}
