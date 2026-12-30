import {afterEach, beforeEach, describe, expect, it, vi} from 'vitest';
import {postJson} from '../api';
import {celebrate} from './job_celebration';
import './job_completion';

vi.mock('./job_celebration', () => ({celebrate: vi.fn()}));

const html = `<div class="job-completion-prompt" data-celebrations='{}' data-error="Try again">
  <form class="job-completion-form" action="/jobs/beans" data-name="Sow beans">
    <input name="_method" value="patch"><input name="authenticity_token" value="token">
    <input name="job[finished]" value="1"><button>Done</button>
  </form><button class="job-completion-dismiss">Not now</button></div>`;
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));
const submit = () => document.querySelector('form').dispatchEvent(new Event('submit', {bubbles: true, cancelable: true}));

beforeEach(() => {
  document.body.innerHTML = '<main></main>';
  sessionStorage.clear();
  vi.stubGlobal('fetch', vi.fn());
  vi.spyOn(window, 'alert').mockImplementation(() => {});
  vi.mocked(celebrate).mockClear();
});

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe('job completion offer', () => {
  it('shows an offer returned by a successful dialog save', async () => {
    fetch.mockResolvedValue({ok: true, status: 201, json: async () => ({job_completion_prompt: html})});
    await postJson('/plantings.json', {});
    await flush();
    expect(document.querySelector('.job-completion-prompt')).not.toBeNull();
  });

  it('restores a pending offer after a reload', () => {
    sessionStorage.setItem('job-completion-prompt', html);
    document.dispatchEvent(new Event('DOMContentLoaded'));
    expect(document.querySelector('form')).not.toBeNull();
  });

  it('dismisses the offer without updating a job', () => {
    document.querySelector('main').innerHTML = html;
    document.querySelector('.job-completion-dismiss').click();
    expect(fetch).not.toHaveBeenCalled();
  });

  it('celebrates only after the job is saved', async () => {
    document.querySelector('main').innerHTML = html;
    fetch.mockResolvedValue({ok: true, headers: {get: () => '3'}});
    submit();
    await flush();
    expect(celebrate).toHaveBeenCalledWith(expect.objectContaining({name: 'Sow beans', done: 3}));
  });

  it('can undo completion', async () => {
    document.querySelector('main').innerHTML = html;
    fetch.mockResolvedValue({ok: true, headers: {get: () => '1'}});
    submit();
    await flush();
    await vi.mocked(celebrate).mock.calls[0][0].onUndo();
    expect(fetch.mock.calls[1][1].body.get('job[finished]')).toBe('0');
  });

  it('keeps the offer available after a failed update', async () => {
    document.querySelector('main').innerHTML = html;
    fetch.mockResolvedValue({ok: false});
    submit();
    await flush();
    expect(document.querySelector('form button').disabled).toBe(false);
  });

  it('does not celebrate a failed update', async () => {
    document.querySelector('main').innerHTML = html;
    fetch.mockResolvedValue({ok: false});
    submit();
    await flush();
    expect(celebrate).not.toHaveBeenCalled();
  });
});
