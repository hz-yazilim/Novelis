# Novelis

Novelis, kurgu ve kurgu dışı yazarları için geliştirilen Flutter tabanlı, Android öncelikli AI yazı stüdyosudur.

## Teknoloji yönü
- Flutter + Dart
- Material 3 tasarım sistemi
- Yerel öncelikli SQLite veri katmanı
- Özellik bazlı klasör yapısı
- İleride Supabase senkronizasyonu ve güvenli AI backend entegrasyonu

## Android Studio ile APK
Flutter, Android Studio'dan APK alınmasına engel değildir. Flutter SDK ile Android Studio Flutter/Dart eklentileri kurulduğunda Android platform host projesi üzerinden APK üretilebilir. Platform host klasörü henüz bu geçiş dalında oluşturulmadı; Flutter SDK ile kontrollü biçimde üretilecek.

## Geliştirme durumu
Flutter temel uygulama kabuğu, tema, SQLite şeması, proje modeli, repository ve proje oluşturma/listeleme ekranı eklendi. Derleme veya APK üretimi bu aşamada yapılmadı.

Mevcut Kotlin/Compose başlangıcı `main` dalında korunur. Flutter geçişi ayrı `flutter-migration` dalında ilerletilir; eski kaynaklar geçiş tamamlanmadan silinmez.

## Temel ürün ilkeleri
- Yazarın metni AI tarafından açık onay olmadan değiştirilmez.
- Çevrimdışı yazma ve kurtarılabilir revizyonlar temel gereksinimdir.
- Her proje ve belge kendi AI hafıza alanına sahip olur.
- API anahtarları ve kullanım limitleri mobil uygulamada tutulmaz; backend tarafında korunur.
