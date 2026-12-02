/// Alamat server Reverb. Samakan dengan .env backend:
///   REVERB_APP_KEY  -> reverbKey
/// Di HP lewat kabel: jalankan  adb reverse tcp:8080 tcp:8080
const String reverbHost = '127.0.0.1';
const int reverbPort = 8080;
const String reverbScheme = 'ws'; // 'wss' bila sudah memakai HTTPS
const String reverbKey = 'adu59eghjyexwcft3uvp';
