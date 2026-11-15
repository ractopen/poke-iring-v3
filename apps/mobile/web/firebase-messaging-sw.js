const INACTIVITY_TAG = 'pokeiring-inactivity';
const DEFAULT_INACTIVITY_TITLE = 'Neighborhood Cats Miss You';
const DEFAULT_INACTIVITY_BODY =
  'A calico might be loafing nearby. Open Poke: Iring to scan a cat and claim Paw Points!';

let inactivityTimerId = null;

function clearScheduledInactivity() {
  if (inactivityTimerId !== null) {
    clearTimeout(inactivityTimerId);
    inactivityTimerId = null;
  }
}

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('message', (event) => {
  const data = event.data;
  if (!data || typeof data !== 'object') {
    return;
  }

  if (data.type === 'CANCEL_INACTIVITY') {
    clearScheduledInactivity();
    return;
  }

  if (data.type === 'SCHEDULE_INACTIVITY') {
    clearScheduledInactivity();

    const rawDelay = Number(data.delayMs);
    const delayMs =
      Number.isFinite(rawDelay) && rawDelay >= 0 ? rawDelay : 120000;
    const title =
      typeof data.title === 'string' && data.title.trim().length > 0
        ? data.title.trim()
        : DEFAULT_INACTIVITY_TITLE;
    const body =
      typeof data.body === 'string' && data.body.trim().length > 0
        ? data.body.trim()
        : DEFAULT_INACTIVITY_BODY;

    inactivityTimerId = setTimeout(() => {
      inactivityTimerId = null;
      self.registration
        .showNotification(title, {
          body,
          icon: 'icons/Icon-192.png',
          badge: 'icons/Icon-192.png',
          tag: INACTIVITY_TAG,
          renotify: true,
          data: { url: './' },
        })
        .catch(() => {});
    }, delayMs);
  }
});

self.addEventListener('push', (event) => {
  let payload = {};
  if (event.data) {
    try {
      payload = event.data.json();
    } catch (_) {
      try {
        payload = { notification: { body: event.data.text() } };
      } catch (_) {
        payload = {};
      }
    }
  }

  const notification = payload.notification || {};
  const data = payload.data || {};
  const title = notification.title || data.title || 'Poke: Iring';
  const body =
    notification.body || data.body || DEFAULT_INACTIVITY_BODY;
  const tag = notification.tag || data.tag || 'pokeiring-fcm';

  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      tag,
      data: Object.assign({ url: './' }, data),
    })
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const targetUrl =
    (event.notification.data && event.notification.data.url) || './';

  event.waitUntil(
    self.clients
      .matchAll({ type: 'window', includeUncontrolled: true })
      .then((clientList) => {
        for (const client of clientList) {
          if ('focus' in client) {
            return client.focus();
          }
        }
        if (self.clients.openWindow) {
          return self.clients.openWindow(targetUrl);
        }
        return undefined;
      })
  );
});
