# Novelis Flutter geliştirme notları

**Tek ve kanonik uygulama `main` dalındaki Flutter projesidir.** Kotlin/Compose uygulaması artık derleme giriş noktası değildir. Eski Kotlin/Compose kaynakları kaybolmaması için `legacy-kotlin/` altında arşivlenmiştir; kök Gradle ayarları ve `app/` modülü kaldırılmıştır. Kök dizinde yalnızca Flutter uygulaması bulunur.

## Android Studio ve APK

Android Studio'da Flutter ve Dart eklentileri, bilgisayarda Flutter SDK kurulu olmalıdır. **Android Studio ile açılacak klasör, `pubspec.yaml` dosyasının bulunduğu depo köküdür.** `android/` klasörünü tek başına veya `legacy-kotlin/` klasörünü proje olarak açma.

İlk kurulumda depo kökünde:

```bash
flutter create --platforms=android --project-name novelis --org com.hzyazilim .
flutter pub get
```

İlk komut eksik Flutter Android host yardımcı dosyalarını ve Gradle Wrapper dosyalarını yerel Flutter SDK ile tamamlar. Ardından Android Studio'da depo kökünü açıp Flutter çalışma yapılandırmasını kullan. APK/AAB üretimi depo kökünden yapılır:

```bash
flutter build apk --release
flutter build appbundle --release
```

`android/local.properties` yalnızca bilgisayardaki Flutter/Android SDK yollarını tutar ve Git'e eklenmemelidir. CI artık eski Kotlin `:app` modülünü değil, Flutter Android uygulamasını analiz eder, test eder ve debug APK olarak derler.

## Mevcut Flutter mimarisi

- `lib/app`: uygulama kabuğu ve Material 3 tema
- `lib/core/database`: SQLite veritabanı ve şema
- `lib/features/projects`: proje modeli, repository, proje listesi/oluşturma
- `lib/features/chapters`: bölüm modeli, repository, bölüm listesi, metin editörü ve sürüm geçmişi
- `lib/features/characters`: kurgu karakter kartları ve karakterler arası ilişkiler
- `lib/features/sources`: kurgu dışı kaynakça, yayın bilgileri ve künye kopyalama
- `lib/features/story_memory`: kurgu evren notları ve olay zaman çizelgesi
- `lib/features/ai`: proje bağlamı derleyicisi, AI görevleri ve Supabase Edge Function istemcisi
- `lib/features/sync`: hesap bazlı Supabase bulut eşitlemesi, son güncellenme karşılaştırması ve silme tombstone yönetimi

## Şu an çalışan kaynak akışı

1. Kurgu veya kurgu dışı proje oluşturulur.
2. Proje içinden sıralı bölümler oluşturulur.
3. Bölüm metni yerel SQLite'a 850 ms yazma duraklamasından sonra kaydedilir.
4. Editörden çıkarken bekleyen kayıtlar sırayla tamamlanır; son metin kaydedilmeden çıkış yapılmaz.
5. Anlamlı kayıt sınırlarında önceki metin sürümü saklanır.
6. Eski sürüm geri yüklenirken mevcut metin de otomatik olarak yedek sürüm olarak korunur.
7. Projeler düzenlenebilir, arşivlenebilir, arşivden çıkarılabilir ve çöp kutusundan geri yüklenebilir.
8. Kurgu projelerinde karakter profilleri ve karakterler arası ilişkiler ayrı tablolarda tutulur.
9. Kurgu dışı projelerde kitap, makale, web sitesi ve rapor kaynakları proje içinde saklanır; kaynak künyesi kopyalanabilir.
10. Kurgu projelerinde evren notları ve sıralanabilir olay zaman çizelgesi proje kimliğine bağlı olarak yerel veritabanında saklanır.

## Veri güvenliği ve bütünlük kararları

- Proje ve bölüm kimlikleri UUID'dir.
- Boş proje/bölüm başlıkları reddedilir.
- Bölümler projeye yabancı anahtarla bağlıdır; SQLite foreign key etkinleştirilir.
- SQLite açılış Future'ı önbelleğe alınır; eşzamanlı ilk erişimlerde birden fazla bağlantı açılmaz.
- Otomatik kayıt kuyruğu sıralıdır; eski bir yazma işleminin daha yeni metni ezmesi önlenir.
- AI, yazarın metnini açık onay olmadan değiştiremez.
- Bulut senkronizasyonunda çakışan metinler sessizce ezilmemeli; revizyon ve kullanıcı onayıyla çözülmelidir.

## Sonraki geliştirme aşamaları

- Android Flutter host klasörünün yerel Flutter SDK ile açılması; Gradle Wrapper dosyalarının tamamlanması ve paket kimliği/izinlerinin doğrulanması
- Kalıcı silme için açık onay ve güvenli saklama süresi politikası
- Kaynak belgelerinin PDF/DOCX içe aktarımı, metin çıkarımı ve kaynaklı alıntı yönetimi
- Karakter kartlarında ayrı görünüş/motivasyon/hedef/çatışma alanları ve karakter ilişkileri grafiği
- Evren notlarında bağlantılı mekân/kurum/nesne kayıtları ve olayların karakterlerle ilişkilendirilmesi
- Supabase Auth/Postgres/Storage ve RLS ile isteğe bağlı bulut senkronizasyonu
- Güvenli backend üzerinden AI önerileri; kabul/ret ve metin farkı gösterimi
- Taranmış PDF belgeleri için cihaz üzerinde OCR ve PDF sayfa düzenini koruyan ayrı arşivleme akışı

## Belge aktarımı

- TXT ve Markdown dosyaları UTF-8 doğrulamasıyla bölüm olarak içe aktarılır; içe aktarma sonrası bölüm editörü açılır.
- DOCX içindeki metin paragrafları ve metin tabanlı PDF içeriği bölüm olarak içe aktarılır; PDF dosyası seçildikten sonra metin editörde düzenlenebilir. Taranmış/görüntü tabanlı PDF için OCR henüz yoktur.
- EPUB içindeki bölüm başlıkları ve HTML gövde metinleri yeni bölüm olarak aktarılır; görseller ve gelişmiş düzen korunmaz.
- İçe aktarma mevcut bölümlerin üzerine yazmaz; içe aktarılan belge yeni bölüm olarak kaydedilir ve editörde açılır. PDF dosyaları mümkün olduğunda dosya yolundan açılır; taranmış PDF için OCR henüz desteklenmez.
- Tek bölüm TXT/Markdown; kitabın tamamı TXT/Markdown/DOCX/PDF/EPUB olarak sistem paylaşım menüsüne gönderilebilir.
- Editörde Bul ve Değiştir tüm eşleşmeleri değiştirir; otomatik kayıt mevcut kuyruk üzerinden sürer.

## Doğrulama notu

Kod değişiklikleri mantıksal olarak gözden geçirildi. Flutter analyze, Gradle, APK veya AAB derlemesi çalıştırılmadı; bu nedenle derleme başarısı iddia edilmez.

## AI ve Supabase kurulumu

- AI işlevi için `supabase/README.md` içindeki kurulum adımları gerekir.
- Supabase proje URL'si ve publishable key çalışma/derleme argümanlarıyla verilir; OpenAI API key yalnızca Edge Function secret olarak tutulur.
- Google OAuth sağlayıcısı ve `com.hzyazilim.novelis://login-callback/` yönlendirmesi Supabase panelinde izin listesine eklenmelidir.
- AI bağlamı yerel veritabanından hazırlanır; seçili metin ve sınırlı proje hafızası kullanıcı isteğiyle sunucuya gönderilir.
- AI önerisi editöre otomatik yazılmaz; yazarın açıkça eklemesi gerekir.
- Bulut eşitleme ilk yüklemeden önce açık onay ister; yerel kitaplık ilk eşitlemede tek Supabase hesabına bağlanır.
- Senkronizasyon silinen bölümleri, karakterleri, ilişkileri, kaynakları, evren notlarını ve zaman çizelgesi olaylarını tombstone kayıtlarıyla diğer cihazlara taşır.
- Ücretsiz günlük AI kotası sunucu tarafında varsayılan 10 istektir. Ücretli abonelik ve Google Play Billing henüz tamamlanmadı.

## Bulut eşitleme

- Supabase SQL Editor'da önce `supabase/setup/cloud_sync.sql`, AI kullanımı için de `supabase/setup/ai_usage.sql` çalıştırılır.
- Bulut eşitleme yalnızca kullanıcı düğmeye bastığında çalışır; arka plan eşitlemesi yoktur.
- Her tablo RLS ile `auth.uid()` hesabına sınırlandırılmıştır.
- Çakışma çözümü son güncellenme zamanına göre yapılır; revision kayıtları değişmezdir.
- Aynı cihazdaki yerel kitaplık farklı bir Supabase hesabına otomatik aktarılmaz.
- Google Play Billing ve ücretli abonelik doğrulaması henüz tamamlanmadı; AI günlük ücretsiz kota şu an sunucu tarafında 10 istek olarak ayarlanmıştır.

## Pro abonelik

- Aylık ve yıllık ürün kimlikleri `novelis_pro_monthly` / `novelis_pro_yearly` olarak tanımlıdır.
- Fiyatlar Google Play Console'dan alınır; kaynak kodda sabit fiyat yoktur.
- Satın alma token'ı Google Play Developer API üzerinden Edge Function'da doğrulanır, onaylanır ve yalnızca SHA-256 özeti saklanır.
- Pro AI kotası varsayılan 100/gün, ücretsiz kota 10/gündür; sunucu sırlarıyla ayarlanabilir.
- Google Play ürünleri, servis hesabı ve Supabase sırları olmadan satın alma akışı canlı çalışmaz.
