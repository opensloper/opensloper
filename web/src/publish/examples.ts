import { STRINGS } from '../ui/strings.ts';

export const PUBLISH_EXAMPLES = () => [
  {
    caption: STRINGS.publishExampleCircleSkirt,
    layout: 'circle-skirt/circle-skirt.slayout',
    sources: ['circle-skirt/circle-skirt.sloper', 'measurements/size-table.slm'],
  },
  {
    caption: STRINGS.publishExampleTShirt,
    layout: 't-shirt/t-shirt.slayout',
    sources: ['t-shirt/t-shirt.sloper', 'measurements/size-table.slm'],
  },
];
