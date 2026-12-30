import {celebrate} from './job_celebration';

// A dialog may reload the page immediately after saving. Keep the offer until
// either that new page, or the current page after the dialog closes, can show it.
function showPending(event) {
  let html = event.detail;
  try {
    html = sessionStorage.getItem('job-completion-prompt') || html;
    sessionStorage.removeItem('job-completion-prompt');
  } catch (_) {
    // The current page can still show the offer when storage is unavailable.
  }
  if (!html) return;
  document.querySelector('main')?.insertAdjacentHTML('afterbegin', html);
}

document.addEventListener('DOMContentLoaded', showPending);
document.addEventListener('job-completion-ready', showPending);

document.addEventListener('click', (event) => {
  if (event.target.closest('.job-completion-dismiss')) event.target.closest('.job-completion-prompt').remove();
});

document.addEventListener('submit', async (event) => {
  const form = event.target.closest('.job-completion-form');
  if (!form) return;
  event.preventDefault();
  const prompt = form.closest('.job-completion-prompt');
  const button = form.querySelector('button');
  const box = button.getBoundingClientRect();
  button.disabled = true;
  const send = async (finished) => {
    const body = new FormData(form);
    body.set('job[finished]', finished);
    const response = await fetch(form.action, {
      method: 'POST', credentials: 'same-origin', body,
      headers: {'X-Requested-With': 'XMLHttpRequest'},
    });
    if (!response.ok) throw new Error('update failed');
    return Number(response.headers.get('X-Jobs-Done-This-Week'));
  };
  try {
    const done = await send('1');
    form.hidden = true;
    celebrate({
      words: JSON.parse(prompt.dataset.celebrations), name: form.dataset.name,
      done, streak: 1, origin: {x: box.left + box.width / 2, y: box.top},
      onUndo: async () => {
        try {
          await send('0');
          form.hidden = false;
          button.disabled = false;
        } catch (_) {
          window.alert(prompt.dataset.error);
        }
      },
    });
  } catch (_) {
    button.disabled = false;
    window.alert(prompt.dataset.error);
  }
});
