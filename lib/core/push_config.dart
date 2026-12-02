/// Nilai dari google-services.json (bukan rahasia; ikut terpasang di setiap APK).
const firebaseApiKey = 'AIzaSyCHEHUt1DGvkBkL52T1uGE53uXbLFAPrW8';
const firebaseAppId = '1:213680455187:android:4558d182cab18a0f9889e6';
const firebaseSenderId = '213680455187';
const firebaseProjectId = 'mind-hub-33423';

bool get firebaseConfigured =>
    !firebaseAppId.startsWith('GANTI') && !firebaseApiKey.startsWith('GANTI');
