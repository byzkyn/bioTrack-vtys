-- BSM 211 - Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi
-- 4 bağımsız fonksiyon ve 6 tetikleyici.

BEGIN;

-- ============================================================
-- 1. BAĞIMSIZ FONKSİYONLAR (4 ADET)
-- ============================================================

-- FONKSİYON 1: Türleri ada, familyaya ve koruma koduna göre arar.
CREATE OR REPLACE FUNCTION fn_tur_ara(
    p_ad VARCHAR DEFAULT NULL,
    p_familya_id INTEGER DEFAULT NULL,
    p_koruma_kodu VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    tur_id INTEGER,
    bilimsel_ad VARCHAR,
    turkce_ad VARCHAR,
    familya_ad VARCHAR,
    koruma_kodu VARCHAR,
    endemik_mi BOOLEAN
)
LANGUAGE SQL
AS $$
    SELECT bt.tur_id, bt.bilimsel_ad, bt.turkce_ad,
           f.bilimsel_ad, kd.kod, bt.endemik_mi
    FROM bitki_turu bt
    JOIN cins c ON c.cins_id = bt.cins_id
    JOIN familya f ON f.familya_id = c.familya_id
    JOIN koruma_durumu kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
    WHERE (p_ad IS NULL
           OR bt.bilimsel_ad ILIKE '%' || p_ad || '%'
           OR COALESCE(bt.turkce_ad, '') ILIKE '%' || p_ad || '%')
      AND (p_familya_id IS NULL OR f.familya_id = p_familya_id)
      AND (p_koruma_kodu IS NULL OR kd.kod = UPPER(p_koruma_kodu))
    ORDER BY bt.bilimsel_ad;
$$;


-- FONKSİYON 2: Yeni gözlem ekler ve yeni gözlemin numarasını döndürür.
CREATE OR REPLACE FUNCTION fn_gozlem_ekle(
    p_tur_id INTEGER,
    p_gozlemci_id INTEGER,
    p_alan_id INTEGER,
    p_tarih DATE,
    p_birey_sayisi INTEGER,
    p_enlem NUMERIC DEFAULT NULL,
    p_boylam NUMERIC DEFAULT NULL,
    p_aciklama TEXT DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_sayi INTEGER;
    v_yeni_id INTEGER;
BEGIN
    -- Önce bu kişinin gözlemci olup olmadığını kontrol ediyoruz.
    SELECT COUNT(*) INTO v_sayi
    FROM gozlemci
    WHERE kisi_id = p_gozlemci_id;

    IF v_sayi = 0 THEN
        RAISE EXCEPTION 'Bu kişi gözlemci olarak kayıtlı değil.';
    END IF;

    INSERT INTO gozlem (
        tur_id, gozlemci_id, alan_id, tarih,
        birey_sayisi, enlem, boylam, aciklama
    )
    VALUES (
        p_tur_id, p_gozlemci_id, p_alan_id, p_tarih,
        p_birey_sayisi, p_enlem, p_boylam, p_aciklama
    )
    RETURNING gozlem_id INTO v_yeni_id;

    RETURN v_yeni_id;
END;
$$;


-- FONKSİYON 3: Daha önce değerlendirme yoksa ekler, varsa günceller.
CREATE OR REPLACE FUNCTION fn_gozlem_degerlendir(
    p_gozlem_id INTEGER,
    p_uzman_id INTEGER,
    p_karar VARCHAR,
    p_aciklama TEXT DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_sayi INTEGER;
    v_degerlendirme_id INTEGER;
BEGIN
    -- Gözlem kaydı var mı?
    SELECT COUNT(*) INTO v_sayi
    FROM gozlem
    WHERE gozlem_id = p_gozlem_id;

    IF v_sayi = 0 THEN
        RAISE EXCEPTION 'Gözlem bulunamadı.';
    END IF;

    -- Değerlendiren kişi uzman mı?
    SELECT COUNT(*) INTO v_sayi
    FROM uzman
    WHERE kisi_id = p_uzman_id;

    IF v_sayi = 0 THEN
        RAISE EXCEPTION 'Bu kişi uzman olarak kayıtlı değil.';
    END IF;

    -- Karar geçerli üç değerden biri olmalı.
    IF p_karar NOT IN ('onaylandi', 'reddedildi', 'yeniden_inceleme') THEN
        RAISE EXCEPTION 'Geçersiz karar. Onaylandi, reddedildi veya yeniden_inceleme girin.';
    END IF;

    -- Bu gözleme ait daha önce değerlendirme var mı?
    SELECT COUNT(*) INTO v_sayi
    FROM gozlem_degerlendirme
    WHERE gozlem_id = p_gozlem_id;

    IF v_sayi = 0 THEN
        INSERT INTO gozlem_degerlendirme (gozlem_id, uzman_id, karar, aciklama)
        VALUES (p_gozlem_id, p_uzman_id, p_karar, p_aciklama)
        RETURNING degerlendirme_id INTO v_degerlendirme_id;
    ELSE
        UPDATE gozlem_degerlendirme
        SET uzman_id = p_uzman_id,
            karar = p_karar,
            aciklama = p_aciklama,
            degerlendirme_zamani = NOW()
        WHERE gozlem_id = p_gozlem_id
        RETURNING degerlendirme_id INTO v_degerlendirme_id;
    END IF;

    RETURN v_degerlendirme_id;
END;
$$;


-- FONKSİYON 4: Seçilen alanda onaylanmış gözlemlerin tür özetini verir.
CREATE OR REPLACE FUNCTION fn_alan_tur_ozeti(p_alan_id INTEGER)
RETURNS TABLE (
    tur_id INTEGER,
    bilimsel_ad VARCHAR,
    turkce_ad VARCHAR,
    gozlem_sayisi BIGINT,
    bildirilen_birey_sayisi_toplami BIGINT,
    son_gozlem_tarihi DATE
)
LANGUAGE SQL
AS $$
    SELECT bt.tur_id, bt.bilimsel_ad, bt.turkce_ad,
           COUNT(g.gozlem_id) AS gozlem_sayisi,
           SUM(g.birey_sayisi) AS bildirilen_birey_sayisi_toplami,
           MAX(g.tarih) AS son_gozlem_tarihi
    FROM gozlem g
    JOIN bitki_turu bt ON bt.tur_id = g.tur_id
    JOIN gozlem_degerlendirme gd ON gd.gozlem_id = g.gozlem_id
    WHERE g.alan_id = p_alan_id
      AND gd.karar = 'onaylandi'
    GROUP BY bt.tur_id, bt.bilimsel_ad, bt.turkce_ad
    ORDER BY bt.bilimsel_ad;
$$;


-- ============================================================
-- 2. TETİKLEYİCİLER (6 ADET)
-- Tetikleyici fonksiyonları, yukarıdaki 4 bağımsız fonksiyon sayısına dahil değildir.
-- ============================================================

-- TETİKLEYİCİ 1: Gelecek tarihli gözlemi ve çıkar çatışması yaratacak

CREATE OR REPLACE FUNCTION fn_trg_gozlem_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_uzman_id INTEGER;
BEGIN
    IF NEW.tarih > CURRENT_DATE THEN
        RAISE EXCEPTION 'Gözlem tarihi gelecekte olamaz.'
            USING ERRCODE = 'check_violation';
    END IF;

    IF TG_OP = 'UPDATE' AND NEW.gozlemci_id <> OLD.gozlemci_id THEN
        SELECT uzman_id INTO v_uzman_id
        FROM gozlem_degerlendirme
        WHERE gozlem_id = OLD.gozlem_id;

        IF FOUND AND v_uzman_id = NEW.gozlemci_id THEN
            RAISE EXCEPTION 'Gözlemci, değerlendirmeyi yapan uzmanla aynı kişi olamaz.'
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gozlem_tarih_kontrol ON gozlem;
CREATE TRIGGER trg_gozlem_tarih_kontrol
BEFORE INSERT OR UPDATE ON gozlem
FOR EACH ROW
EXECUTE FUNCTION fn_trg_gozlem_kontrol();


-- TETİKLEYİCİ 2: Gözlem güncellenir veya silinirse eski/yeni satırı
-- islem_gecmisi tablosuna JSONB olarak kaydeder.
CREATE OR REPLACE FUNCTION fn_trg_gozlem_degisiklik_log()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        INSERT INTO islem_gecmisi (
            tablo_adi, kayit_id, islem, eski_veri, yeni_veri, islem_yapan
        )
        VALUES (
            'gozlem', OLD.gozlem_id, 'UPDATE',
            TO_JSONB(OLD), TO_JSONB(NEW), CURRENT_USER
        );
        RETURN NEW;
    ELSE
        INSERT INTO islem_gecmisi (
            tablo_adi, kayit_id, islem, eski_veri, yeni_veri, islem_yapan
        )
        VALUES (
            'gozlem', OLD.gozlem_id, 'DELETE',
            TO_JSONB(OLD), NULL, CURRENT_USER
        );
        RETURN OLD;
    END IF;
END;
$$;

DROP TRIGGER IF EXISTS trg_gozlem_degisiklik_log ON gozlem;
CREATE TRIGGER trg_gozlem_degisiklik_log
AFTER UPDATE OR DELETE ON gozlem
FOR EACH ROW
EXECUTE FUNCTION fn_trg_gozlem_degisiklik_log();


-- TETİKLEYİCİ 3: Bitki türünün koruma durumu değişirse değişikliği kaydeder.
CREATE OR REPLACE FUNCTION fn_trg_tur_koruma_degisim_log()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO islem_gecmisi (
        tablo_adi, kayit_id, islem, eski_veri, yeni_veri, islem_yapan
    )
    VALUES (
        'bitki_turu', OLD.tur_id, 'UPDATE',
        TO_JSONB(OLD), TO_JSONB(NEW), CURRENT_USER
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_tur_koruma_degisim_log ON bitki_turu;
CREATE TRIGGER trg_tur_koruma_degisim_log
AFTER UPDATE OF koruma_durumu_id ON bitki_turu
FOR EACH ROW
WHEN (OLD.koruma_durumu_id <> NEW.koruma_durumu_id)
EXECUTE FUNCTION fn_trg_tur_koruma_degisim_log();


-- TETİKLEYİCİ 4: Gözlem bilgileri değişirse eski uzman kararını yeniden incelemeye alır.
CREATE OR REPLACE FUNCTION fn_trg_degerlendirme_gecersizlestir()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_degisti BOOLEAN;
BEGIN
    v_degisti := FALSE;

    IF NEW.tur_id <> OLD.tur_id
       OR NEW.gozlemci_id <> OLD.gozlemci_id
       OR NEW.alan_id <> OLD.alan_id
       OR NEW.tarih <> OLD.tarih
       OR NEW.birey_sayisi <> OLD.birey_sayisi THEN
        v_degisti := TRUE;
    END IF;


    IF NEW.enlem IS NULL AND OLD.enlem IS NOT NULL THEN
        v_degisti := TRUE;
    ELSIF NEW.enlem IS NOT NULL AND OLD.enlem IS NULL THEN
        v_degisti := TRUE;
    ELSIF NEW.enlem <> OLD.enlem OR NEW.boylam <> OLD.boylam THEN
        v_degisti := TRUE;
    END IF;

    IF NEW.aciklama IS NULL AND OLD.aciklama IS NOT NULL THEN
        v_degisti := TRUE;
    ELSIF NEW.aciklama IS NOT NULL AND OLD.aciklama IS NULL THEN
        v_degisti := TRUE;
    ELSIF NEW.aciklama <> OLD.aciklama THEN
        v_degisti := TRUE;
    END IF;

    IF v_degisti THEN
        UPDATE gozlem_degerlendirme
        SET karar = 'yeniden_inceleme',
            degerlendirme_zamani = NOW()
        WHERE gozlem_id = NEW.gozlem_id
          AND karar <> 'yeniden_inceleme';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_degerlendirme_gecersizlestir ON gozlem;
CREATE TRIGGER trg_degerlendirme_gecersizlestir
AFTER UPDATE ON gozlem
FOR EACH ROW
EXECUTE FUNCTION fn_trg_degerlendirme_gecersizlestir();


-- TETİKLEYİCİ 5: Uzmanın kendi gözlemini değerlendirmesini engeller.
CREATE OR REPLACE FUNCTION fn_trg_cikar_catismasi_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_gozlemci_id INTEGER;
BEGIN
    SELECT gozlemci_id INTO v_gozlemci_id
    FROM gozlem
    WHERE gozlem_id = NEW.gozlem_id;

    IF FOUND AND v_gozlemci_id = NEW.uzman_id THEN
        RAISE EXCEPTION 'Uzman kendi oluşturduğu gözlemi değerlendiremez.'
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cikar_catismasi_kontrol ON gozlem_degerlendirme;
CREATE TRIGGER trg_cikar_catismasi_kontrol
BEFORE INSERT OR UPDATE ON gozlem_degerlendirme
FOR EACH ROW
EXECUTE FUNCTION fn_trg_cikar_catismasi_kontrol();


-- TETİKLEYİCİ 6: Fotoğraf eklenir, silinir veya güncellenirse
-- ilgili gözlemin uzman kararını yeniden incelemeye alır.
CREATE OR REPLACE FUNCTION fn_trg_fotograf_degisim_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE gozlem_degerlendirme
        SET karar = 'yeniden_inceleme', degerlendirme_zamani = NOW()
        WHERE gozlem_id = NEW.gozlem_id
          AND karar <> 'yeniden_inceleme';
        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN
        UPDATE gozlem_degerlendirme
        SET karar = 'yeniden_inceleme', degerlendirme_zamani = NOW()
        WHERE gozlem_id = OLD.gozlem_id
          AND karar <> 'yeniden_inceleme';
        RETURN OLD;

    ELSE
        IF OLD.gozlem_id <> NEW.gozlem_id THEN
            UPDATE gozlem_degerlendirme
            SET karar = 'yeniden_inceleme', degerlendirme_zamani = NOW()
            WHERE gozlem_id = OLD.gozlem_id
              AND karar <> 'yeniden_inceleme';
        END IF;

        UPDATE gozlem_degerlendirme
        SET karar = 'yeniden_inceleme', degerlendirme_zamani = NOW()
        WHERE gozlem_id = NEW.gozlem_id
          AND karar <> 'yeniden_inceleme';
        RETURN NEW;
    END IF;
END;
$$;

DROP TRIGGER IF EXISTS trg_fotograf_degisim_kontrol ON gozlem_fotograf;
CREATE TRIGGER trg_fotograf_degisim_kontrol
AFTER INSERT OR UPDATE OR DELETE ON gozlem_fotograf
FOR EACH ROW
EXECUTE FUNCTION fn_trg_fotograf_degisim_kontrol();

COMMIT;

-- Kurulum kontrolü: 4 bağımsız fonksiyon ve 6 tetikleyici adı listelenmelidir.
SELECT routine_name AS fonksiyon_adi
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_type = 'FUNCTION'
  AND routine_name IN (
      'fn_tur_ara', 'fn_gozlem_ekle',
      'fn_gozlem_degerlendir', 'fn_alan_tur_ozeti'
  )
ORDER BY routine_name;

SELECT DISTINCT trigger_name AS tetikleyici_adi,
       event_object_table AS tablo
FROM information_schema.triggers
WHERE trigger_schema = 'public'
  AND trigger_name IN (
      'trg_gozlem_tarih_kontrol',
      'trg_gozlem_degisiklik_log',
      'trg_tur_koruma_degisim_log',
      'trg_degerlendirme_gecersizlestir',
      'trg_cikar_catismasi_kontrol',
      'trg_fotograf_degisim_kontrol'
  )
ORDER BY trigger_name;
