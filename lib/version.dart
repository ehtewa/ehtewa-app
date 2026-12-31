/// رقم النسخة الحالي — لازم يتطابق مع pubspec.yaml،
/// وبيتقارن بملف docs/latest.json اللي بيتكتب تلقائيًا مع كل بناء.
const String kAppVersion = '1.2.13';
const int kAppBuild = 25;
const String kLatestJsonUrl = 'https://ehtewa.github.io/ehtewa-app/latest.json';
/// مانيفست صغير للنسخة: versionName / versionCode / url / sha256
const String kVersionJsonUrl = 'https://ehtewa.github.io/ehtewa-app/version.json';
const String kApkUrl = 'https://ehtewa.github.io/ehtewa-app/app-latest.apk';
