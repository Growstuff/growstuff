import {globSync, readFileSync} from 'node:fs';
import {describe, expect, it, vi} from 'vitest';

import {registerIslands} from './islands';
import './react_islands';

vi.mock('./islands', () => ({mountIslands: vi.fn(), registerIslands: vi.fn()}));

const rendered = globSync('app/{views,helpers}/**/*.{haml,erb,rb}').flatMap((file) =>
  [...readFileSync(file, 'utf8').matchAll(/react_component[ (]\s*['"](\w+)['"]/g)].map(([, name]) => name),
);

describe('react_islands', () => {
  const [registry] = registerIslands.mock.calls[0];

  it.each([...new Set(rendered)].sort())('registers %s, which a page renders', (name) => {
    expect(registry[name]).toBeTypeOf('function');
  });
});
