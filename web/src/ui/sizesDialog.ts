// The box Sizes… opens, as Sloper.Publish.SizesDialog: which sizes of a
// pattern's size table are laid out over each other as one nest, with All and
// None. One size ticked, or none, is a single size.
import { STRINGS } from './strings.ts';

// The sizes of the table ticked, starting from those chosen; undefined when
// cancelled
export function chooseLayoutSizes(table: readonly string[], chosen: readonly string[]): Promise<string[] | undefined> {
  const make = window.document.createElement.bind(window.document);
  const button = (caption: string, action: () => void): HTMLButtonElement => {
    const made = make('button');
    made.type = 'button';
    made.textContent = caption;
    made.addEventListener('click', action);
    return made;
  };
  const dialog = make('dialog');
  dialog.className = 'sizes-dialog';
  const heading = make('h2');
  heading.textContent = STRINGS.sizesTitle;
  const help = make('p');
  help.textContent = STRINGS.sizesHelp;
  const list = make('div');
  list.className = 'sizes-list';
  const boxes = table.map((size) => {
    const label = make('label');
    const box = make('input');
    box.type = 'checkbox';
    box.value = size;
    box.checked = chosen.includes(size);
    label.append(box, size);
    list.append(label);
    return box;
  });
  const tick = (on: boolean): void => {
    for (const box of boxes) {
      box.checked = on;
    }
  };
  let ticked: string[] | undefined;
  const accept = button(STRINGS.aboutOK, () => {
    ticked = boxes.filter((box) => box.checked).map((box) => box.value);
    dialog.close();
  });
  accept.classList.add('default');
  const buttons = make('div');
  buttons.className = 'sizes-buttons';
  const gap = make('span');
  gap.className = 'sizes-gap';
  buttons.append(
    button(STRINGS.sizesAll, () => {
      tick(true);
    }),
    button(STRINGS.sizesNone, () => {
      tick(false);
    }),
    gap,
    accept,
    button(STRINGS.deleteCancel, () => {
      dialog.close();
    }),
  );
  dialog.append(heading, help, list, buttons);
  window.document.body.append(dialog);
  dialog.showModal();
  boxes[0]?.focus();
  // Escape closes it too, with nothing chosen
  return new Promise((resolve) => {
    dialog.addEventListener('close', () => {
      dialog.remove();
      resolve(ticked);
    });
  });
}
