// A checkbox that ticks or clears every checkbox its data-select-all selector finds.
export function initSelectAll(root = document) {
  root.querySelectorAll('[data-select-all]').forEach((all) => {
    all.addEventListener('change', () => {
      root.querySelectorAll(all.dataset.selectAll).forEach((box) => { box.checked = all.checked; });
    });
  });
}

document.addEventListener('DOMContentLoaded', () => initSelectAll());
