import {beforeEach, expect, test} from 'vitest';
import {initSelectAll} from './select_all';

beforeEach(() => {
  document.body.innerHTML = `
    <input type="checkbox" id="all" data-select-all=".member">
    <input type="checkbox" class="member"><input type="checkbox" class="member"><input type="checkbox" class="other">`;
  initSelectAll();
});

const ticked = (selector) => [...document.querySelectorAll(selector)].map((box) => box.checked);

test('ticks every checkbox it is for', () => {
  document.getElementById('all').click();
  expect(ticked('.member')).toEqual([true, true]);
});

test('leaves the others alone', () => {
  document.getElementById('all').click();
  expect(ticked('.other')).toEqual([false]);
});

test('clears them again', () => {
  document.getElementById('all').click();
  document.getElementById('all').click();
  expect(ticked('.member')).toEqual([false, false]);
});
