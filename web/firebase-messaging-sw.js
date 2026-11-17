importScripts("https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js");

firebase.initializeApp({
  apiKey: "AIzaSyBw2wTBK2d7Zn7wQbdvDh2xTbA6xis1L2M",
  authDomain: "redirect-error-f0f65.firebaseapp.com",
  projectId: "redirect-error-f0f65",
  storageBucket: "redirect-error-f0f65.firebasestorage.app",
  messagingSenderId: "618654763778",
  appId: "1:618654763778:web:eb789454d316d1665e501b",
  measurementId: "G-E3XGN0395E",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const notification = payload.notification || {};
  const data = payload.data || {};
  const title = notification.title || (data.class ? `[${data.app || 'Laravel'}] ${data.class}` : 'Error Alert');
  const options = {
    body: notification.body || data.message || 'A new error was recorded.',
    data,
  };

  return self.registration.showNotification(title, options);
});
