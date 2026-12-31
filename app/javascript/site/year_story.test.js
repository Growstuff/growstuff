import { describe, it, expect, beforeEach, vi } from 'vitest';
import { initYearStory, shareYear } from './year_story';

describe('initYearStory', () => {
  let root;
  let story;
  let leave;

  beforeEach(() => {
    document.body.innerHTML = `
      <div data-year-story>
        <section class="wrapped-card" data-dark>One</section>
        <section class="wrapped-card">Two</section>
        <section class="wrapped-card" data-dark="false">Three</section>
        <div class="wrapped-nav" hidden>
          <button data-story-step="-1">Back</button>
          <span class="wrapped-position" data-template="{current} of {total}"></span>
          <button data-story-step="1" data-done-label="Done" data-done-url="/members/shiny">Next</button>
        </div>
      </div>`;
    root = document.querySelector('[data-year-story]');
    leave = vi.fn();
    story = initYearStory(root, leave);
  });

  const visible = () => Array.from(root.querySelectorAll('.wrapped-card')).filter((card) => !card.hidden)
    .map((card) => card.textContent);

  it('shows the first card alone', () => {
    expect(visible()).toEqual(['One']);
  });

  it('goes on with Next', () => {
    root.querySelector('[data-story-step="1"]').click();
    expect(visible()).toEqual(['Two']);
  });

  it('stops at the last card', () => {
    story.show(5);
    expect(visible()).toEqual(['Three']);
  });

  it('says where you are', () => {
    story.show(1);
    expect(root.querySelector('.wrapped-position').textContent).toBe('2 of 3');
  });

  it('goes back with the left arrow', () => {
    story.show(2);
    document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft', bubbles: true }));
    expect(visible()).toEqual(['Two']);
  });

  it('says Done on the last card', () => {
    story.show(2);
    expect(root.querySelector('[data-story-step="1"]').textContent).toBe('Done');
  });

  it('leaves the story with Done', () => {
    story.show(2);
    root.querySelector('[data-story-step="1"]').click();
    expect(leave).toHaveBeenCalledWith('/members/shiny');
  });

  it('shows the Back and Next buttons', () => {
    expect(root.querySelector('.wrapped-nav').hidden).toBe(false);
  });

  it('draws the progress light on a dark card', () => {
    expect(root.querySelector('.wrapped-progress').classList.contains('wrapped-progress-light')).toBe(true);
  });
});

describe('shareYear', () => {
  let button;

  beforeEach(() => {
    document.body.innerHTML = '<button data-share-url="https://example.org/y" data-share-title="Year" data-shared="Copied">Share</button>';
    button = document.querySelector('button');
  });

  it('uses the share sheet when there is one', async () => {
    const share = vi.fn(() => Promise.resolve());
    await shareYear(button, { share });
    expect(share).toHaveBeenCalledWith({ title: 'Year', url: 'https://example.org/y' });
  });

  it('copies the link when there is no share sheet', async () => {
    const writeText = vi.fn(() => Promise.resolve());
    await shareYear(button, { clipboard: { writeText } });
    expect(button.textContent).toBe('Copied');
  });
});
