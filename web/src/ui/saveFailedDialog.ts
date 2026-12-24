// The box that says a save was not done, in Design, Publish and Measurements
// (issue #502), as the status bar alone is easy to miss. It has the status
// bar's text and its buttons with Cancel, or OK when there are none. The last
// of the buttons is the default: Save as, which keeps the work.
import { STRINGS } from './strings.ts';

export function showSaveFailedDialog(text: string, actions: readonly [caption: string, action: () => void][]): void {
  const make = document.createElement.bind(document);
  const dialog = make('dialog');
  dialog.className = 'save-failed-dialog';
  // Read out as it opens, its text with its title
  dialog.setAttribute('role', 'alertdialog');
  const title = make('h2');
  title.id = 'save-failed-title';
  title.textContent = STRINGS.saveFailedTitle;
  dialog.setAttribute('aria-labelledby', title.id);
  const message = make('p');
  message.id = 'save-failed-text';
  message.textContent = text;
  dialog.setAttribute('aria-describedby', message.id);
  const buttons = make('div');
  buttons.className = 'save-failed-buttons';
  const addButton = (caption: string, action?: () => void): HTMLButtonElement => {
    const button = make('button');
    button.type = 'button';
    button.textContent = caption;
    // Closed first, which gives the focus back, so the action can move it on
    button.addEventListener('click', () => {
      dialog.close();
      action?.();
    });
    buttons.append(button);
    return button;
  };
  const offered = actions.map(([caption, action]) => addButton(caption, action));
  const close = addButton(offered.length === 0 ? STRINGS.aboutOK : STRINGS.cloudCancel);
  const first = offered.at(-1) ?? close;
  first.className = 'default';
  dialog.append(title, message, buttons);
  // Escape closes it too
  dialog.addEventListener('close', () => {
    dialog.remove();
  });
  document.body.append(dialog);
  dialog.showModal();
  first.focus();
}
