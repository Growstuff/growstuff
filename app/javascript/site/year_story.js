// A member's year in the garden as a story: one card at a time. A tap on the left third of a card goes back, anywhere
// else on it goes on, as do the Back and Next buttons and the arrow keys. Without this the cards are a column.
export function initYearStory(root) {
  const cards = Array.from(root.querySelectorAll('.wrapped-card'));
  if (cards.length < 2) return null;

  const nav = root.querySelector('.wrapped-nav');
  const position = root.querySelector('.wrapped-position');
  const progress = document.createElement('div');
  progress.className = 'wrapped-progress';
  progress.setAttribute('aria-hidden', 'true');
  cards.forEach(() => progress.appendChild(document.createElement('span')));
  root.prepend(progress);
  root.classList.add('wrapped-story');
  if (nav) nav.hidden = false;

  let current = 0;

  const show = (index) => {
    current = Math.max(0, Math.min(cards.length - 1, index));
    cards.forEach((card, i) => { card.hidden = i !== current; });
    Array.from(progress.children).forEach((bar, i) => bar.classList.toggle('wrapped-progress-done', i <= current));
    progress.classList.toggle('wrapped-progress-light', cards[current].dataset.dark === 'true');
    if (position) {
      position.textContent = (position.dataset.template || '{current} of {total}')
        .replace('{current}', current + 1).replace('{total}', cards.length);
    }
    return current;
  };

  root.addEventListener('click', (event) => {
    const step = event.target.closest('[data-story-step]');
    if (step) {
      show(current + Number(step.dataset.storyStep));
      return;
    }
    if (event.target.closest('a, button, input, label')) return;
    const card = event.target.closest('.wrapped-card');
    if (!card) return;
    const rect = card.getBoundingClientRect();
    show(event.clientX - rect.left < rect.width / 3 ? current - 1 : current + 1);
  });

  root.addEventListener('keydown', (event) => {
    if (event.key === 'ArrowRight') show(current + 1);
    if (event.key === 'ArrowLeft') show(current - 1);
  });

  show(0);
  return { show, current: () => current };
}

// Shares the year with the device's share sheet, or copies its link where there is none, and says so for a moment.
export function shareYear(button, nav = navigator) {
  const url = button.dataset.shareUrl;
  if (nav.share) return nav.share({ title: button.dataset.shareTitle, url }).catch(() => {});

  const label = button.textContent;
  return nav.clipboard.writeText(url).then(() => {
    button.textContent = button.dataset.shared || label;
    setTimeout(() => { button.textContent = label; }, 2000);
  });
}

document.addEventListener('click', (event) => {
  const button = event.target.closest('.wrapped-share');
  if (button) shareYear(button);
});

document.addEventListener('DOMContentLoaded', () => {
  const root = document.querySelector('[data-year-story]');
  if (root) initYearStory(root);
});
