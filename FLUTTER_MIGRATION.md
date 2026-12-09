# Novelis Flutter geçiş planı

Bu dal Flutter istemcisinin ilk temelini içerir. Mevcut Kotlin/Compose uygulaması `main` dalında korunur; geçiş tamamlanıp mantıksal olarak gözden geçirilmeden eski Android kaynakları silinmez.

## Android Studio ve APK

Flutter, Android Studio üzerinden Android APK üretimini engellemez. Android Studio'ya Flutter ve Dart eklentileri, bilgisayara Flutter SDK kurulduğunda proje Android Studio'da açılabilir. Flutter'ın Android platform klasörü `android/` altında bulunur; `flutter build apk` bu Android host projesini kullanır.

Bu dalda özellikle APK/Gradle derlemesi çalıştırılmadı. Flutter platform host dosyaları, Flutter SDK'nın `flutter create --platforms=android .` komutuyla üretilmelidir. Komut çalıştırılmadan önce mevcut native Gradle dosyalarıyla çakışma kontrolü yapılmalıdır; bu nedenle geçiş aşamalı tutuluyor.

## İlk mimari

- `lib/app`: uygulama kabuğu ve tema
- `lib/core/database`: SQLite veritabanı ve şema
- `lib/features/projects/domain`: proje modeli
- `lib/features/projects/data`: proje veri erişimi
- `lib/features/projects/presentation`: proje listesi ve oluşturma arayüzü

## Veri güvenliği ve bütünlük kararları

- Proje kimlikleri UUID'dir.
- Başlık boş bırakılamaz; veritabanında da tür kısıtı vardır.
- Bölümler projeye yabancı anahtarla bağlıdır; proje silinirse bağlı içerik kontrollü şekilde silinir.
- Revizyonlar bölüm içeriğinin anlık görüntüsünü tutar.
- Kullanıcı içeriği AI tarafından sessizce değiştirilmez.
- İleride bulut senkronizasyonu eklenirken yerel kayıt tek gerçek kaynak kabul edilmez; her kayıt için kararlı kimlik, güncelleme zamanı, silme işareti ve çakışma çözümleme politikası gerekir.

## Bilinçli olarak henüz yapılmayanlar

- Android platform host dosyalarının üretilmesi
- Supabase bağlantısı ve kimlik doğrulama
- AI sağlayıcı bağlantıları
- Bölüm editörü, otomatik kayıt ve revizyon geri yükleme
- EPUB/PDF/DOCX içe ve dışa aktarma

Bu özellikler tamamlanmadan uygulamanın hazır veya derlenmiş olduğu iddia edilmez.
