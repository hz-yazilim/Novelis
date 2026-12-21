# Novelis

Novelis, kurgu ve kurgu dışı yazarları için geliştirilen Flutter tabanlı, Android öncelikli AI yazı stüdyosudur.

## Teknoloji yönü
- Flutter + Dart
- Material 3 tasarım sistemi
- Yerel öncelikli SQLite veri katmanı
- Özellik bazlı klasör yapısı
- İleride Supabase senkronizasyonu ve güvenli AI backend entegrasyonu

## Android Studio ile APK/AAB
**Tek uygulama kaynağı Flutter'dır.** Android Studio'da depo kök klasörünü (içinde `pubspec.yaml` bulunan Novelis klasörü) aç; `android/` alt klasörünü veya `legacy-kotlin/` klasörünü ayrı proje olarak açma. Kök dizindeki eski Kotlin/Compose Gradle projesi kaldırıldı; eski kaynaklar yalnızca referans arşivi olarak `legacy-kotlin/` altında tutulur ve uygulamanın derlemesine katılmaz.

İlk kurulumda depo kökünde `flutter create --platforms=android --project-name novelis --org com.hzyazilim .` ve ardından `flutter pub get` çalıştır. Android Studio'da Flutter ve Dart eklentileri kurulu olmalı. APK için `flutter build apk --release`, AAB için `flutter build appbundle --release` komutlarını kullan. Ayrıntılı adımlar için [FLUTTER_MIGRATION.md](FLUTTER_MIGRATION.md) dosyasına bak.

## Mevcut geliştirme durumu
- Kurgu / kurgu dışı proje oluşturma ve listeleme
- Projeye bağlı bölüm oluşturma, adlandırma, silme ve sürükleyerek sıralama
- Kurgu projelerinde aranabilir karakter profilleri, karakterler arası ilişkiler ekleme/düzenleme/silme
- Kurgu dışı projelerde kaynakça, yayın bilgileri ve künye kopyalama
- Kurgu projelerinde evren notları (mekân, kurum, kural, nesne, kültür) ve sürüklenebilir olay zaman çizelgesi
- Proje düzenleme, arşivleme, geri yükleme ve çöp kutusu
- Yerel SQLite üzerinden bölüm metni saklama
- 850 ms debounce ile otomatik kayıt
- Kelime ve karakter sayacı
- Kitabın tamamı için sayfa sayfa okuma modu: A4, A5 ve roman sayfası oranı; otomatik metin sayfalama, sayfa numarası/toplam sayfa, kaydedilen okuma konumu, yazı boyutu, satır aralığı ve krem/beyaz/koyu sayfa teması.
- Sürüm geçmişi ve yazar onayıyla sürüm geri yükleme
- Ana ekrandan PDF seçerek yeni kitap oluşturma veya mevcut projeye TXT / Markdown / DOCX / metin tabanlı PDF / EPUB belgesi ekleme; PDF'nin orijinal kopyası uygulamanın özel belgeler alanına kaydedilir ve uygulama içindeki PDF görüntüleyicide açılır. PDF metni düzenlenebilir bölüm olarak saklanır; taranmış PDF için OCR henüz yoktur.
- Tek bölümü TXT veya Markdown olarak dışa aktarma
- Kitabın tamamını TXT, Markdown, DOCX, PDF veya EPUB olarak dışa aktarma
- Editörde tüm eşleşmeleri bulma ve değiştirme
- Kurgu projeleri için kategoriye göre filtrelenebilir/aranabilir evren hafızası ve sıralanabilir olay zaman çizelgesi
- AI için proje bağlamı derleyicisi; karakter, ilişki, evren notu, zaman çizelgesi ve kaynakça bilgisini sınırlandırılmış biçimde hazırlar
- AI her istekte kitabın son 24 dolu bölümünden kısa, metinden seçilmiş hafıza özeti ve son 12 bölümün daha geniş kesitlerini yerel veritabanından yeniden derler; karakter, ilişki, evren notu ve olay çizelgesiyle beraber sunucuya gönderir
- Bölüm editöründen tek dokunuşla AI tutarlılık raporu alınabilir; rapor metne uygulanmaz, yazar incelemesine sunulur
- Supabase Edge Function üzerinden kimlik doğrulamalı AI istek altyapısı ve kullanıcı başına günlük kota
- İsteğe bağlı Supabase bulut senkronizasyonu: hesap bazlı RLS, zaman damgasına göre birleştirme ve silme tombstone kayıtları
- Google Play aylık/yıllık Pro aboneliği, sunucu tarafı satın alma doğrulaması ve ücretsiz/Pro AI günlük kotaları
- SQLite veritabanı sürüm 6 ve mevcut kurulumlar için güvenli şema yükseltmeleri
- Bölüm başına kalıcı kelime hedefi ve yazma aralıklarına göre gruplanmış geri al/yinele
- SQLite foreign key ve eşzamanlı bağlantı açılışına karşı koruma

## Temel ürün ilkeleri
- Yazarın metni AI tarafından açık onay olmadan değiştirilmez.
- Çevrimdışı yazma ve kurtarılabilir revizyonlar temel gereksinimdir.
- Her proje ve belge kendi AI hafıza alanına sahip olur.
- API anahtarları ve kullanım limitleri mobil uygulamada tutulmaz; backend tarafında korunur.

## Build durumu
Flutter Android host kaynakları eklendi. Bu çalışma sırasında Flutter/Gradle derlemesi veya APK/AAB üretimi yapılmadı. Yerel Flutter SDK ile platform dosyaları/Gradle Wrapper tamamlandıktan sonra kullanıcı Android Studio'dan derleyebilir.

Supabase bulut ve AI kurulumu için [supabase/README.md](supabase/README.md) dosyasını incele. Google OAuth, Supabase SQL kurulumları ve sunucu sırları yapılandırılmadan çevrimiçi özellikler çalışmaz; yerel yazma işlevleri çalışmaya devam eder.

AI hafızası tam metinleri veya modelin oturumlar arası gizli belleğini saklamaz. Bölüm özetleri her istekte cihazdaki metinden çıkarılır; uzun kitaplarda bağlam bütçesi nedeniyle eski özetler kapsam dışında kalabilir. Önemli kanon bilgilerini karakter profillerine, evren notlarına ve zaman çizelgesine eklemek tutarlılığı artırır.

Pro abonelik ürün kimlikleri: `novelis_pro_monthly` ve `novelis_pro_yearly`. Gerçek fiyatlar Google Play Console'da belirlenir ve uygulamada mağazanın yerelleştirilmiş fiyatıyla gösterilir. Satın alma doğrulaması için `supabase/README.md` içindeki Google Play servis hesabı kurulumunu tamamlamak gerekir.
