
# 🌿 BioTrack
**Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi**  


## Proje
Proje; bitki türlerini, saha gözlemlerini, uzman değerlendirmelerini ve koruma çalışmalarını tek bir veritabanı üzerinden yönetmeyi amaçlar.
Veritabanı PostgreSQL üzerinde **Database-First** yaklaşımıyla oluşturulmuştur. Python ve Flask ile hazırlanan web arayüzü, mevcut veritabanına bağlanarak işlemleri gerçekleştirir.

## Özellikler

- Bitki türlerini arama, ekleme, güncelleme ve silme
- Saha gözlemlerini kaydetme ve yönetme
- Uzman değerlendirmesi: onay, ret ve yeniden inceleme
- Türleri habitat, tehdit ve koruma faaliyetleriyle ilişkilendirme
- Alan bazlı tür özeti ve işlem geçmişini görüntüleme

## Veritabanı

| İçerik | Sayı |
|---|---:|
| Tablo | **18** |
| Yabancı anahtar (Foreign Key) | **19** |
| Bağımsız fonksiyon | **4** |
| Tetikleyici | **6** |



## Proje Dosyaları

| Klasör / Dosya | İçeriği |
|---|---|
| [SQL dosyaları](BioTrack/sql/) | Veritabanı oluşturma, tablolar, örnek veriler, fonksiyonlar, tetikleyiciler ve test betikleri. |
| [Uygulama](BioTrack/uygulama/) | Flask uygulaması ve web arayüzü kaynak kodları. |
| [HTML şablonları](BioTrack/uygulama/templates/) | Ana sayfa ve uygulama ekranlarının HTML dosyaları. |
| [ER diyagramı](BioTrack/ER_Diyagrami.png) | Veritabanının varlık-bağıntı modeli. |
| [Başlatma dosyası](BioTrack/baslat.bat) | Windows üzerinde uygulamayı başlatır. |

## Çalıştırma

1. PostgreSQL 18 ve Python 3 kurulu olmalıdır.
2. İlk kurulumda `BioTrack/sql/` klasöründeki SQL betiklerini sırasıyla çalıştırın.
3. `BioTrack/uygulama/.env.example` dosyasını aynı klasörde `.env` adıyla kopyalayın ve `DB_PASSWORD` alanına kendi PostgreSQL parolanızı yazın.
4. `BioTrack/baslat.bat` dosyasını çalıştırın.
5. Dosya çalıştırılması sonucu verilen adresi kopyalayıp tarayıcıdan giriş sağlayın.

