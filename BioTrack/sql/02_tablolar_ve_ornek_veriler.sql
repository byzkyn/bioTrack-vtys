-- BSM 211 - Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi


BEGIN;

-- ============================================================
-- 1. KISI VE KALITIM TABLOLARI
-- ============================================================

CREATE TABLE kisi (
    kisi_id  SERIAL PRIMARY KEY,
    ad       VARCHAR(50) NOT NULL,
    soyad    VARCHAR(50) NOT NULL,
    eposta   VARCHAR(100) NOT NULL UNIQUE,
    telefon  VARCHAR(20)
);

CREATE TABLE gozlemci (
    kisi_id          INTEGER PRIMARY KEY,
    kayit_tarihi     DATE NOT NULL DEFAULT CURRENT_DATE,
    deneyim_duzeyi   VARCHAR(20) NOT NULL DEFAULT 'baslangic',
    CONSTRAINT fk_gozlemci_kisi
        FOREIGN KEY (kisi_id) REFERENCES kisi(kisi_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_gozlemci_deneyim
        CHECK (deneyim_duzeyi IN ('baslangic', 'orta', 'ileri'))
);

CREATE TABLE uzman (
    kisi_id          INTEGER PRIMARY KEY,
    uzmanlik_alani   VARCHAR(100) NOT NULL,
    kurum            VARCHAR(150),
    CONSTRAINT fk_uzman_kisi
        FOREIGN KEY (kisi_id) REFERENCES kisi(kisi_id)
        ON DELETE CASCADE
);

-- ============================================================
-- 2. BITKI TAKSONOMISI VE KORUMA DURUMU
-- ============================================================

CREATE TABLE familya (
    familya_id   SERIAL PRIMARY KEY,
    bilimsel_ad  VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE cins (
    cins_id      SERIAL PRIMARY KEY,
    familya_id   INTEGER NOT NULL,
    bilimsel_ad  VARCHAR(100) NOT NULL UNIQUE,
    CONSTRAINT fk_cins_familya
        FOREIGN KEY (familya_id) REFERENCES familya(familya_id)
        ON DELETE RESTRICT
);

CREATE TABLE koruma_durumu (
    koruma_durumu_id  SERIAL PRIMARY KEY,
    kod               VARCHAR(5) NOT NULL UNIQUE,
    aciklama          VARCHAR(200) NOT NULL
);

CREATE TABLE bitki_turu (
    tur_id             SERIAL PRIMARY KEY,
    cins_id            INTEGER NOT NULL,
    koruma_durumu_id   INTEGER NOT NULL,
    bilimsel_ad        VARCHAR(150) NOT NULL UNIQUE,
    turkce_ad          VARCHAR(150),
    endemik_mi         BOOLEAN NOT NULL DEFAULT FALSE,
    aciklama           TEXT,
    CONSTRAINT fk_bitki_turu_cins
        FOREIGN KEY (cins_id) REFERENCES cins(cins_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_bitki_turu_koruma
        FOREIGN KEY (koruma_durumu_id) REFERENCES koruma_durumu(koruma_durumu_id)
        ON DELETE RESTRICT
);

-- ============================================================
-- 3. HABITAT VE GOZLEM ALANLARI
-- ============================================================

CREATE TABLE habitat (
    habitat_id  SERIAL PRIMARY KEY,
    ad          VARCHAR(100) NOT NULL UNIQUE,
    aciklama    TEXT
);

CREATE TABLE gozlem_alani (
    alan_id    SERIAL PRIMARY KEY,
    ad         VARCHAR(150) NOT NULL,
    il         VARCHAR(50) NOT NULL,
    ilce       VARCHAR(50),
    aciklama   TEXT
);

CREATE TABLE alan_habitat (
    alan_id     INTEGER NOT NULL,
    habitat_id  INTEGER NOT NULL,
    CONSTRAINT pk_alan_habitat PRIMARY KEY (alan_id, habitat_id),
    CONSTRAINT fk_alan_habitat_alan
        FOREIGN KEY (alan_id) REFERENCES gozlem_alani(alan_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_alan_habitat_habitat
        FOREIGN KEY (habitat_id) REFERENCES habitat(habitat_id)
        ON DELETE CASCADE
);

-- ============================================================
-- 4. GOZLEM, FOTOGRAF VE UZMAN DEGERLENDIRMESI
-- ============================================================

CREATE TABLE gozlem (
    gozlem_id          SERIAL PRIMARY KEY,
    tur_id             INTEGER NOT NULL,
    gozlemci_id        INTEGER NOT NULL,
    alan_id            INTEGER NOT NULL,
    tarih              DATE NOT NULL,
    birey_sayisi       INTEGER NOT NULL,
    enlem              NUMERIC(9,6),
    boylam             NUMERIC(9,6),
    aciklama           TEXT,
    olusturma_zamani   TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_gozlem_tur
        FOREIGN KEY (tur_id) REFERENCES bitki_turu(tur_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_gozlem_gozlemci
        FOREIGN KEY (gozlemci_id) REFERENCES gozlemci(kisi_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_gozlem_alan
        FOREIGN KEY (alan_id) REFERENCES gozlem_alani(alan_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_gozlem_birey_sayisi
        CHECK (birey_sayisi > 0),
    CONSTRAINT chk_gozlem_enlem
        CHECK (enlem IS NULL OR enlem BETWEEN -90 AND 90),
    CONSTRAINT chk_gozlem_boylam
        CHECK (boylam IS NULL OR boylam BETWEEN -180 AND 180),
    CONSTRAINT chk_gozlem_koordinat_birlikte
        CHECK (
            (enlem IS NULL AND boylam IS NULL)
            OR
            (enlem IS NOT NULL AND boylam IS NOT NULL)
        )
);

CREATE TABLE gozlem_fotograf (
    fotograf_id  SERIAL PRIMARY KEY,
    gozlem_id    INTEGER NOT NULL,
    dosya_yolu   VARCHAR(255) NOT NULL,
    aciklama     VARCHAR(200),
    CONSTRAINT fk_fotograf_gozlem
        FOREIGN KEY (gozlem_id) REFERENCES gozlem(gozlem_id)
        ON DELETE CASCADE
);

CREATE TABLE gozlem_degerlendirme (
    degerlendirme_id     SERIAL PRIMARY KEY,
    gozlem_id            INTEGER NOT NULL UNIQUE,
    uzman_id             INTEGER NOT NULL,
    karar                VARCHAR(20) NOT NULL,
    aciklama             TEXT,
    degerlendirme_zamani TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_degerlendirme_gozlem
        FOREIGN KEY (gozlem_id) REFERENCES gozlem(gozlem_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_degerlendirme_uzman
        FOREIGN KEY (uzman_id) REFERENCES uzman(kisi_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_degerlendirme_karar
        CHECK (karar IN ('onaylandi', 'reddedildi', 'yeniden_inceleme'))
);

-- ============================================================
-- 5. TEHDIT VE KORUMA FAALIYETLERI
-- ============================================================

CREATE TABLE tehdit (
    tehdit_id  SERIAL PRIMARY KEY,
    ad         VARCHAR(100) NOT NULL UNIQUE,
    aciklama   TEXT
);

CREATE TABLE tur_tehdit (
    tur_id     INTEGER NOT NULL,
    tehdit_id  INTEGER NOT NULL,
    aciklama   TEXT,
    CONSTRAINT pk_tur_tehdit PRIMARY KEY (tur_id, tehdit_id),
    CONSTRAINT fk_tur_tehdit_tur
        FOREIGN KEY (tur_id) REFERENCES bitki_turu(tur_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_tur_tehdit_tehdit
        FOREIGN KEY (tehdit_id) REFERENCES tehdit(tehdit_id)
        ON DELETE CASCADE
);

CREATE TABLE koruma_faaliyeti (
    faaliyet_id         SERIAL PRIMARY KEY,
    alan_id             INTEGER NOT NULL,
    sorumlu_uzman_id    INTEGER NOT NULL,
    ad                  VARCHAR(150) NOT NULL,
    baslangic_tarihi    DATE NOT NULL,
    bitis_tarihi        DATE,
    durum               VARCHAR(20) NOT NULL DEFAULT 'planlandi',
    CONSTRAINT fk_faaliyet_alan
        FOREIGN KEY (alan_id) REFERENCES gozlem_alani(alan_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_faaliyet_uzman
        FOREIGN KEY (sorumlu_uzman_id) REFERENCES uzman(kisi_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_faaliyet_tarih
        CHECK (bitis_tarihi IS NULL OR bitis_tarihi >= baslangic_tarihi),
    CONSTRAINT chk_faaliyet_durum
        CHECK (durum IN ('planlandi', 'devam_ediyor', 'tamamlandi', 'iptal'))
);

CREATE TABLE faaliyet_tur (
    faaliyet_id  INTEGER NOT NULL,
    tur_id       INTEGER NOT NULL,
    CONSTRAINT pk_faaliyet_tur PRIMARY KEY (faaliyet_id, tur_id),
    CONSTRAINT fk_faaliyet_tur_faaliyet
        FOREIGN KEY (faaliyet_id) REFERENCES koruma_faaliyeti(faaliyet_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_faaliyet_tur_tur
        FOREIGN KEY (tur_id) REFERENCES bitki_turu(tur_id)
        ON DELETE RESTRICT
);

-- ============================================================
-- 6. ISLEM GECMISI
-- ============================================================

CREATE TABLE islem_gecmisi (
    log_id        BIGSERIAL PRIMARY KEY,
    tablo_adi     VARCHAR(50) NOT NULL,
    kayit_id      INTEGER NOT NULL,
    islem         VARCHAR(10) NOT NULL,
    eski_veri     JSONB,
    yeni_veri     JSONB,
    islem_yapan   VARCHAR(100) NOT NULL DEFAULT CURRENT_USER,
    islem_zamani  TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_islem_gecmisi_islem
        CHECK (islem IN ('UPDATE', 'DELETE'))
);

-- ============================================================
-- 7. YABANCI ANAHTARLAR ICIN YARDIMCI INDEKSLER
-- ============================================================

CREATE INDEX idx_bitki_turu_cins ON bitki_turu(cins_id);
CREATE INDEX idx_bitki_turu_koruma ON bitki_turu(koruma_durumu_id);
CREATE INDEX idx_gozlem_tur ON gozlem(tur_id);
CREATE INDEX idx_gozlem_gozlemci ON gozlem(gozlemci_id);
CREATE INDEX idx_gozlem_alan_tarih ON gozlem(alan_id, tarih);
CREATE INDEX idx_fotograf_gozlem ON gozlem_fotograf(gozlem_id);
CREATE INDEX idx_degerlendirme_uzman ON gozlem_degerlendirme(uzman_id);
CREATE INDEX idx_tur_tehdit_tehdit ON tur_tehdit(tehdit_id);
CREATE INDEX idx_faaliyet_alan ON koruma_faaliyeti(alan_id);
CREATE INDEX idx_faaliyet_uzman ON koruma_faaliyeti(sorumlu_uzman_id);
CREATE INDEX idx_faaliyet_tur_tur ON faaliyet_tur(tur_id);

-- ============================================================
-- 8. ORNEK VERILER
-- ============================================================

-- Kişiler: kisi_id=2 hem gözlemci hem uzmandır (overlapping kalıtım örneği).
INSERT INTO kisi (kisi_id, ad, soyad, eposta, telefon) VALUES
(1, 'Ayşe',  'Demir',  'ayse.demir@example.com',  '05000000001'),
(2, 'Deniz', 'Kaya',   'deniz.kaya@example.com',  '05000000002'),
(3, 'Ece',   'Yılmaz', 'ece.yilmaz@example.com',  '05000000003'),
(4, 'Mert',  'Arslan', 'mert.arslan@example.com', '05000000004');

INSERT INTO gozlemci (kisi_id, kayit_tarihi, deneyim_duzeyi) VALUES
(1, DATE '2025-03-10', 'orta'),
(2, DATE '2025-04-15', 'ileri');

INSERT INTO uzman (kisi_id, uzmanlik_alani, kurum) VALUES
(2, 'Bitki sistematiği', 'Örnek Botanik Araştırma Merkezi'),
(3, 'Bitki ekolojisi', 'Örnek Üniversite');

INSERT INTO familya (familya_id, bilimsel_ad) VALUES
(1, 'Rosaceae'),
(2, 'Asteraceae'),
(3, 'Pinaceae'),
(4, 'Orchidaceae');

INSERT INTO cins (cins_id, familya_id, bilimsel_ad) VALUES
(1, 1, 'Rosa'),
(2, 2, 'Bellis'),
(3, 3, 'Pinus'),
(4, 4, 'Orchis');

-- Örnek türlerin koruma kategorileri demo amacıyla NE olarak atanmıştır.
-- Bu atamalar gerçek türlerin güncel IUCN statülerini iddia etmez.
INSERT INTO koruma_durumu (koruma_durumu_id, kod, aciklama) VALUES
(1, 'EX', 'Nesli tükendi'),
(2, 'EW', 'Doğada nesli tükendi'),
(3, 'CR', 'Kritik tehlikede'),
(4, 'EN', 'Tehlikede'),
(5, 'VU', 'Hassas'),
(6, 'NT', 'Tehdide yakin'),
(7, 'LC', 'Asgari endise'),
(8, 'DD', 'Yetersiz veri'),
(9, 'NE', 'Degerlendirilmedi');

INSERT INTO bitki_turu
    (tur_id, cins_id, koruma_durumu_id, bilimsel_ad, turkce_ad, endemik_mi, aciklama)
VALUES
(1, 1, 9, 'Rosa canina', 'Kuşburnu', FALSE, 'Ornek bitki turu kaydi.'),
(2, 2, 9, 'Bellis perennis', 'Çayır papatyası', FALSE, 'Ornek bitki turu kaydi.'),
(3, 3, 9, 'Pinus nigra', 'Karaçam', FALSE, 'Ornek bitki turu kaydi.'),
(4, 4, 9, 'Orchis mascula', 'Erkek salebi', FALSE, 'Ornek bitki turu kaydi.');

INSERT INTO habitat (habitat_id, ad, aciklama) VALUES
(1, 'Orman', 'Ağaç ve çalılardan oluşan yaşam alanı.'),
(2, 'Cayir', 'Otsu bitkilerin ağırlıkta olduğu açık alan.'),
(3, 'Sulak alan', 'Suya doygun veya su etkisindeki habitat.'),
(4, 'Maki', 'Akdeniz iklimine özgü çalılık habitat.');

INSERT INTO gozlem_alani (alan_id, ad, il, ilce, aciklama) VALUES
(1, 'Kent Ormanı Örnek Alanı', 'Sakarya', 'Adapazari', 'Örnek gözlem alanı.'),
(2, 'Göl Çevresi Örnek Alanı', 'Sakarya', 'Sapanca', 'Örnek gözlem alanı.'),
(3, 'Longoz Örnek Alanı', 'Sakarya', 'Karasu', 'Örnek gözlem alanı.');

INSERT INTO alan_habitat (alan_id, habitat_id) VALUES
(1, 1),
(1, 2),
(2, 3),
(2, 1),
(3, 3),
(3, 1);

-- Tarihler geçmiş tarihlidir; gelecek tarih kontrolü tetikleyicisi sonraki bölümde eklenecektir.
INSERT INTO gozlem
    (gozlem_id, tur_id, gozlemci_id, alan_id, tarih, birey_sayisi, enlem, boylam, aciklama)
VALUES
(1, 1, 1, 1, DATE '2026-05-12', 8, 40.756000, 30.394000, 'Örnek saha gözlemi 1.'),
(2, 2, 2, 2, DATE '2026-06-18', 15, 40.690000, 30.270000, 'Örnek saha gözlemi 2.'),
(3, 3, 1, 3, DATE '2026-07-03', 4, NULL, NULL, 'Koordinatı kaydedilmemiş örnek gözlem.'),
(4, 4, 2, 1, DATE '2026-08-21', 3, 40.758000, 30.396000, 'Örnek saha gözlemi 4.');

INSERT INTO gozlem_fotograf (fotograf_id, gozlem_id, dosya_yolu, aciklama) VALUES
(1, 1, 'uploads/gozlem_1_1.jpg', 'Örnek bitki fotoğrafı.'),
(2, 1, 'uploads/gozlem_1_2.jpg', 'Bitkinin yaprak görünümü.'),
(3, 2, 'uploads/gozlem_2_1.jpg', 'Örnek bitki fotoğrafı.'),
(4, 4, 'uploads/gozlem_4_1.jpg', 'Örnek bitki fotoğrafı.');

INSERT INTO gozlem_degerlendirme
    (degerlendirme_id, gozlem_id, uzman_id, karar, aciklama)
VALUES
(1, 1, 2, 'onaylandi', 'Örnek uzman değerlendirmesi: kayıt uygun bulundu.'),
(2, 2, 3, 'reddedildi', 'Örnek uzman değerlendirmesi: tür bilgisi yeniden kontrol edilmeli.'),
(3, 4, 3, 'onaylandi', 'Örnek uzman değerlendirmesi: kayıt uygun bulundu.');

INSERT INTO tehdit (tehdit_id, ad, aciklama) VALUES
(1, 'Habitat kaybı', 'Doğal yaşam alanının daralması veya bozulması.'),
(2, 'Orman yangini', 'Yangın nedeniyle bitki örtüsünün zarar görmesi.'),
(3, 'İstilacı türler', 'Yerli türler üzerinde baskı oluşturan yabancı türler.'),
(4, 'Asiri toplama', 'Bitkilerin doğadan kontrolsüz toplanması.');

INSERT INTO tur_tehdit (tur_id, tehdit_id, aciklama) VALUES
(1, 1, 'Örnek tehdit ilişkisi.'),
(1, 4, 'Örnek tehdit ilişkisi.'),
(3, 2, 'Örnek tehdit ilişkisi.'),
(4, 1, 'Örnek tehdit ilişkisi.'),
(4, 4, 'Örnek tehdit ilişkisi.');

INSERT INTO koruma_faaliyeti
    (faaliyet_id, alan_id, sorumlu_uzman_id, ad, baslangic_tarihi, bitis_tarihi, durum)
VALUES
(1, 1, 2, 'Örnek habitat izleme çalışması', DATE '2026-04-01', NULL, 'devam_ediyor'),
(2, 3, 3, 'Örnek bitki çeşitliliği koruma çalışması', DATE '2026-05-01', DATE '2026-09-30', 'tamamlandi');

INSERT INTO faaliyet_tur (faaliyet_id, tur_id) VALUES
(1, 1),
(1, 3),
(2, 4);

-- islem_gecmisi bilerek boş bırakılmıştır. Gerçek UPDATE/DELETE işlemleri
-- ve bunları kaydeden tetikleyiciler sonraki aşamada oluşturulacaktır.

-- SERIAL dizilerini elle verdiğimiz örnek kimliklerin sonrasına getir.
SELECT setval(pg_get_serial_sequence('kisi', 'kisi_id'), (SELECT MAX(kisi_id) FROM kisi));
SELECT setval(pg_get_serial_sequence('familya', 'familya_id'), (SELECT MAX(familya_id) FROM familya));
SELECT setval(pg_get_serial_sequence('cins', 'cins_id'), (SELECT MAX(cins_id) FROM cins));
SELECT setval(pg_get_serial_sequence('koruma_durumu', 'koruma_durumu_id'), (SELECT MAX(koruma_durumu_id) FROM koruma_durumu));
SELECT setval(pg_get_serial_sequence('bitki_turu', 'tur_id'), (SELECT MAX(tur_id) FROM bitki_turu));
SELECT setval(pg_get_serial_sequence('habitat', 'habitat_id'), (SELECT MAX(habitat_id) FROM habitat));
SELECT setval(pg_get_serial_sequence('gozlem_alani', 'alan_id'), (SELECT MAX(alan_id) FROM gozlem_alani));
SELECT setval(pg_get_serial_sequence('gozlem', 'gozlem_id'), (SELECT MAX(gozlem_id) FROM gozlem));
SELECT setval(pg_get_serial_sequence('gozlem_fotograf', 'fotograf_id'), (SELECT MAX(fotograf_id) FROM gozlem_fotograf));
SELECT setval(pg_get_serial_sequence('gozlem_degerlendirme', 'degerlendirme_id'), (SELECT MAX(degerlendirme_id) FROM gozlem_degerlendirme));
SELECT setval(pg_get_serial_sequence('tehdit', 'tehdit_id'), (SELECT MAX(tehdit_id) FROM tehdit));
SELECT setval(pg_get_serial_sequence('koruma_faaliyeti', 'faaliyet_id'), (SELECT MAX(faaliyet_id) FROM koruma_faaliyeti));

COMMIT;

-- ============================================================
-- 9. KURULUM KONTROL SORGULARI
-- ============================================================

-- Tablo sayısı: 18 olmalıdır.
SELECT COUNT(*) AS tablo_sayisi
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE';

-- Örnek bitki türleri:
SELECT bt.tur_id, bt.bilimsel_ad, bt.turkce_ad,
       f.bilimsel_ad AS familya,
       kd.kod AS koruma_kodu
FROM bitki_turu bt
JOIN cins c ON c.cins_id = bt.cins_id
JOIN familya f ON f.familya_id = c.familya_id
JOIN koruma_durumu kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
ORDER BY bt.tur_id;

-- Gözlem ve değerlendirme durumları:
SELECT g.gozlem_id, bt.bilimsel_ad, g.tarih, g.birey_sayisi,
       COALESCE(gd.karar, 'bekliyor') AS degerlendirme_durumu
FROM gozlem g
JOIN bitki_turu bt ON bt.tur_id = g.tur_id
LEFT JOIN gozlem_degerlendirme gd ON gd.gozlem_id = g.gozlem_id
ORDER BY g.gozlem_id;
