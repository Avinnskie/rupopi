/*
 * Versi web Rupopi ditutup. Browser yang pernah memasangnya mengambil berkas
 * ini, lalu membuang salinan aplikasi lama dan melepas dirinya sendiri.
 */
self.addEventListener("install", () => self.skipWaiting());

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(keys.filter((key) => key.startsWith("rupopi-pwa")).map((key) => caches.delete(key)))
      )
      .then(() => self.registration.unregister())
      .then(() => self.clients.matchAll({ type: "window" }))
      .then((clients) => clients.forEach((client) => client.navigate(client.url)))
  );
});
