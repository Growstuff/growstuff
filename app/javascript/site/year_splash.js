// While the splash about a member's year covers the page, nothing behind it can be reached: not by the Tab key, a click or
// a screen reader. Looking at the year or putting it aside loads a page without the splash.
export function coverPage(splash) {
  for (let element = splash; element && element !== document.body; element = element.parentElement) {
    Array.from(element.parentElement.children).forEach((sibling) => {
      if (sibling !== element) sibling.setAttribute('inert', '');
    });
  }
}

document.addEventListener('DOMContentLoaded', () => {
  const splash = document.querySelector('.wrapped-splash');
  if (splash) coverPage(splash);
});
