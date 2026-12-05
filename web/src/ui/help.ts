// Help, at the end of each web app's toolbar, as the desktop's Help menu:
// User Guide opens the guide's section for the app in a new tab, and About
// shows the desktop's About box. The version and the addresses are
// editor_about's; the texts are the desktop's resourcestrings.
import { stringField, type JsonRecord } from '../engine/replies.ts';
import { STRINGS } from './strings.ts';

// What an app's About box and guide show
export interface HelpApp {
  // The app's name, as its window title, such as OpenSloper Publish
  title: string;
  // A line on what it does
  summary: string;
  // Its logo, beside the page
  logo: string;
  // Its section of the guide, under the guide's address
  section: string;
}

// editor_about's answer
export interface AboutInfo {
  version: string;
  guide: string;
  source: string;
}

export function parseAbout(answer: JsonRecord): AboutInfo {
  return {
    version: stringField(answer, 'version') ?? '',
    guide: stringField(answer, 'guide') ?? '',
    source: stringField(answer, 'source') ?? '',
  };
}

// The guide's page for App
export function guideAddress(about: AboutInfo, app: HelpApp): string {
  return new URL(app.section, about.guide).href;
}

// An item an app adds to its Help box, after User Guide
export interface HelpItem {
  caption: string;
  hint: string;
  action: () => void;
}

// The Help box, which goes back to its caption once an item is chosen
export function helpBox(about: AboutInfo, app: HelpApp, extra: readonly HelpItem[] = []): HTMLSelectElement {
  const box = document.createElement('select');
  box.id = 'help-box';
  box.title = STRINGS.helpBoxHint;
  box.add(new Option(STRINGS.helpBox, '', true, true));
  const items: [string, string, string][] = [
    ['guide', STRINGS.userGuide, STRINGS.userGuideHint],
    ...extra.map((item, index): [string, string, string] => [`extra${String(index)}`, item.caption, item.hint]),
    ['about', STRINGS.aboutTitle(app.title), STRINGS.aboutHint],
  ];
  for (const [value, caption, hint] of items) {
    const option = new Option(caption, value);
    option.title = hint;
    box.add(option);
  }
  box.addEventListener('change', () => {
    const chosen = box.value;
    box.value = '';
    if (chosen === 'guide') {
      window.open(guideAddress(about, app), '_blank', 'noopener');
    } else if (chosen === 'about') {
      showAbout(about, app);
    } else if (chosen.startsWith('extra')) {
      extra[Number(chosen.slice('extra'.length))]?.action();
    }
  });
  return box;
}

// The desktop's About box: the logo, the name and version, what the app
// does, the licence, and where the source code is
export function showAbout(about: AboutInfo, app: HelpApp): void {
  const make = window.document.createElement.bind(window.document);
  const dialog = make('dialog');
  dialog.className = 'about-dialog';
  dialog.ariaLabel = STRINGS.aboutTitle(app.title);
  const logo = make('img');
  logo.className = 'about-logo';
  logo.src = app.logo;
  logo.alt = '';
  const text = make('div');
  text.className = 'about-text';
  const title = make('h2');
  title.textContent = app.title;
  const version = make('p');
  version.className = 'about-version';
  version.textContent = STRINGS.aboutVersion(about.version);
  const summary = make('p');
  summary.textContent = app.summary;
  const licence = make('p');
  licence.className = 'about-licence';
  licence.textContent = STRINGS.aboutLicence;
  const source = make('a');
  source.className = 'about-source';
  source.href = about.source;
  source.target = '_blank';
  source.rel = 'noopener';
  source.textContent = STRINGS.aboutSource;
  const buttons = make('div');
  buttons.className = 'about-buttons';
  const ok = make('button');
  ok.type = 'button';
  ok.className = 'default';
  ok.textContent = STRINGS.aboutOK;
  ok.addEventListener('click', () => {
    dialog.close();
  });
  buttons.append(ok);
  text.append(title, version, summary, licence, source, buttons);
  dialog.append(logo, text);
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  window.document.body.append(dialog);
  dialog.showModal();
  ok.focus();
}
