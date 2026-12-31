import {afterEach, beforeEach, describe, expect, it, vi} from 'vitest';

import {initNotificationBell, refreshMenu, showUnread} from './notification_bell';

const bell = `
  <span class="badge d-none" data-notification-count>0</span>
  <span data-notification-label></span>
  <div class="notification-menu"><p>old</p></div>
`;

function fakeConsumer() {
  const subscriptions = {create: vi.fn((channel, handlers) => ({channel, ...handlers}))};
  return {subscriptions};
}

describe('notification bell', () => {
  beforeEach(() => {
    document.body.innerHTML = bell;
  });
  afterEach(() => vi.unstubAllGlobals());

  describe('showUnread', () => {
    it('shows the number', () => {
      showUnread({unread: 3, label: '3 unread notifications'});
      expect(document.querySelector('[data-notification-count]').textContent).toBe('3');
    });

    it('shows the badge when there is something unread', () => {
      showUnread({unread: 3, label: 'x'});
      expect(document.querySelector('[data-notification-count]')).not.toHaveClass('d-none');
    });

    it('hides the badge at zero', () => {
      showUnread({unread: 3, label: 'x'});
      showUnread({unread: 0, label: null});
      expect(document.querySelector('[data-notification-count]')).toHaveClass('d-none');
    });

    it('says the number for a screen reader', () => {
      showUnread({unread: 3, label: '3 unread notifications'});
      expect(document.querySelector('[data-notification-label]').textContent).toBe('3 unread notifications');
    });

    it('clears what is said at zero', () => {
      showUnread({unread: 3, label: 'x'});
      showUnread({unread: 0, label: null});
      expect(document.querySelector('[data-notification-label]').textContent).toBe('');
    });
  });

  describe('refreshMenu', () => {
    it('ignores an older response after a newer refresh starts', async () => {
      let finishOlder;
      vi.stubGlobal('fetch', vi.fn()
        .mockImplementationOnce(() => new Promise((resolve) => { finishOlder = resolve; }))
        .mockResolvedValueOnce({ok: true, text: async () => '<p>newest</p>'}));

      const older = refreshMenu();
      await refreshMenu();
      finishOlder({ok: true, text: async () => '<p>older</p>'});
      await older;

      expect(document.querySelector('.notification-menu').innerHTML).toBe('<p>newest</p>');
    });

    it('ignores an older body that finishes after a newer refresh', async () => {
      let finishBody;
      const body = new Promise((resolve) => { finishBody = resolve; });
      vi.stubGlobal('fetch', vi.fn()
        .mockResolvedValueOnce({ok: true, text: () => body})
        .mockResolvedValueOnce({ok: true, text: async () => '<p>newest</p>'}));

      const older = refreshMenu();
      await refreshMenu();
      finishBody('<p>older</p>');
      await older;

      expect(document.querySelector('.notification-menu').innerHTML).toBe('<p>newest</p>');
    });

    it('shows the menu the server draws', async () => {
      vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, text: async () => '<p>new</p>'}));
      await refreshMenu();
      expect(document.querySelector('.notification-menu').innerHTML).toBe('<p>new</p>');
    });

    it('keeps the menu when the server cannot draw it', async () => {
      vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: false}));
      await refreshMenu();
      expect(document.querySelector('.notification-menu').innerHTML).toBe('<p>old</p>');
    });
  });

  describe('initNotificationBell', () => {
    it('listens for notifications', () => {
      const consumer = fakeConsumer();
      initNotificationBell(consumer);
      expect(consumer.subscriptions.create).toHaveBeenCalledWith('NotificationsChannel', expect.any(Object));
    });

    it('does nothing without a bell', () => {
      document.body.innerHTML = '';
      const consumer = fakeConsumer();
      initNotificationBell(consumer);
      expect(consumer.subscriptions.create).not.toHaveBeenCalled();
    });

    it('changes the number when told', () => {
      vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, text: async () => ''}));
      initNotificationBell(fakeConsumer()).received({unread: 2, label: '2 unread notifications'});
      expect(document.querySelector('[data-notification-count]').textContent).toBe('2');
    });
  });
});
