import {beforeEach, describe, expect, it} from 'vitest';
import {coverPage} from './year_splash';

describe('coverPage', () => {
  const inert = (selector) => document.querySelector(selector).hasAttribute('inert');

  beforeEach(() => {
    document.body.innerHTML = `
      <nav></nav>
      <div id="page">
        <div class="wrapped-splash"><a href="/year">See my year</a></div>
        <main></main>
      </div>
      <footer></footer>`;
    coverPage(document.querySelector('.wrapped-splash'));
  });

  it('puts what is beside the splash out of reach', () => {
    expect(inert('main')).toBe(true);
  });

  it('puts the rest of the page out of reach', () => {
    expect(inert('nav') && inert('footer')).toBe(true);
  });

  it('leaves the splash and what it is in within reach', () => {
    expect(inert('#page') || inert('.wrapped-splash')).toBe(false);
  });
});
