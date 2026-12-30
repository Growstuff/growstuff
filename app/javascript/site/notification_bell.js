import {createConsumer} from '@rails/actioncable';

// The bell is told when a notification is added or read, in this page or another, and changes its number and the
// menu under it without a reload. The number and what to say in place of it are on every page of a signed in member.

// `label` is what a screen reader is told in place of the number, and is blank at zero.
export function showUnread({unread, label}) {
  document.querySelectorAll('[data-notification-count]').forEach((count) => {
    count.textContent = unread;
    count.classList.toggle('d-none', unread === 0);
  });
  document.querySelectorAll('[data-notification-label]').forEach((text) => {
    text.textContent = label || '';
  });
}

let menuRefresh = 0;

// The latest few notifications in the menu, as the server draws them.
export async function refreshMenu() {
  const refresh = ++menuRefresh;
  const menu = document.querySelector('.notification-menu');
  if (!menu) return;

  const response = await fetch('/notifications/menu', {credentials: 'same-origin', headers: {'X-Requested-With': 'XMLHttpRequest'}});
  if (!response.ok) return;

  const html = await response.text();
  if (refresh === menuRefresh) menu.innerHTML = html;
}

// Listens for the signed in member's notifications. Does nothing on a page with no bell. Returns the subscription.
export function initNotificationBell(consumer = null) {
  if (!document.querySelector('[data-notification-count]')) return null;

  return (consumer || createConsumer()).subscriptions.create('NotificationsChannel', {
    received(data) {
      showUnread(data);
      refreshMenu();
    },
  });
}
