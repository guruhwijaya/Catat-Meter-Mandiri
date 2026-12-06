// Service worker minimal — cukup supaya browser mengizinkan "Pasang ke layar utama".
// Sengaja tidak menyimpan cache data, karena data meter harus selalu yang terbaru.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', () => self.clients.claim());
self.addEventListener('fetch', () => {});
