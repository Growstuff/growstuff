// Same-origin calls to our own Rails controllers: the session cookie plus the
// CSRF token from the page's meta tag. (Not for the public /api/v1.)

export function csrfToken() {
  const meta = document.querySelector('meta[name="csrf-token"]');
  return meta ? meta.content : '';
}

async function parse(response) {
  try {
    return await response.json();
  } catch (error) {
    return null; // no body, or not JSON
  }
}

export async function getJson(url, {signal} = {}) {
  const response = await fetch(url, {credentials: 'same-origin', headers: {Accept: 'application/json'}, signal});
  return {ok: response.ok, status: response.status, data: await parse(response)};
}

async function sendJson(method, url, body) {
  const response = await fetch(url, {
    method,
    credentials: 'same-origin',
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-CSRF-Token': csrfToken(),
    },
    body: JSON.stringify(body),
  });
  const data = await parse(response);
  if (response.ok && data?.job_completion_prompt) {
    try {
      sessionStorage.setItem('job-completion-prompt', data.job_completion_prompt);
    } catch (_) {
      // Storage may be disabled. Saving the activity must still succeed.
    }
    window.setTimeout(() => document.dispatchEvent(new CustomEvent('job-completion-ready', {detail: data.job_completion_prompt})), 0);
  }
  return {ok: response.ok, status: response.status, data};
}

export function postJson(url, body) {
  return sendJson('POST', url, body);
}

export function patchJson(url, body) {
  return sendJson('PATCH', url, body);
}
