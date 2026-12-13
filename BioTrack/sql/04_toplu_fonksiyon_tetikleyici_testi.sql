-- BSM 211 - Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi
-- TOPLU TEST BETİĞİ: 4 bağımsız fonksiyon ve 6 tetikleyiciyi test eder.

BEGIN;

DO $$
DECLARE
    v_test_gozlem_id       INTEGER;
    v_kendi_gozlem_id      INTEGER;
    v_degerlendirme_id     INTEGER;
    v_karar                VARCHAR(20);
    v_sayi                 INTEGER;
    v_eski_log_sayisi      INTEGER;
    v_yeni_koruma_id       INTEGER;
BEGIN
    RAISE NOTICE '--- FONKSIYON TESTLERI ---';

    -- TEST 1: fn_tur_ara: örnek veri setinde 4 bitki türü dönmeli.
    SELECT COUNT(*) INTO v_sayi FROM fn_tur_ara();
    IF v_sayi <> 4 THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: fn_tur_ara 4 yerine % kayıt döndürdü.', v_sayi;
    END IF;
    RAISE NOTICE 'OK: fn_tur_ara() -> % bitki türü döndürdü.', v_sayi;

    -- TEST 2: fn_alan_tur_ozeti: 1 numaralı alanda 2 onaylı tür bulunmalı.
    SELECT COUNT(*) INTO v_sayi FROM fn_alan_tur_ozeti(1);
    IF v_sayi <> 2 THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: fn_alan_tur_ozeti(1) 2 yerine % tür döndürdü.', v_sayi;
    END IF;
    RAISE NOTICE 'OK: fn_alan_tur_ozeti(1) -> % doğrulanmış tür döndürdü.', v_sayi;

    -- TEST 3: fn_gozlem_ekle geçerli yeni gözlem oluşturmalı.
    v_test_gozlem_id := fn_gozlem_ekle(
        1,  -- tur_id: Rosa canina
        1,  -- gozlemci_id: Ayşe
        2,  -- alan_id: Göl Çevresi Örnek Alanı
        CURRENT_DATE - 1,
        6,
        NULL,
        NULL,
        'Toplu test için geçici gözlem kaydı.'
    );

    IF NOT EXISTS (SELECT 1 FROM gozlem WHERE gozlem_id = v_test_gozlem_id) THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: fn_gozlem_ekle gözlem kaydı oluşturmadı.';
    END IF;
    RAISE NOTICE 'OK: fn_gozlem_ekle() -> geçici gözlem ID: %.', v_test_gozlem_id;

    -- TEST 4: fn_gozlem_degerlendir geçerli uzman değerlendirmesi oluşturmalı.
    -- Uzman 2, gözlemci 1 tarafından girilen bu gözlemi değerlendirebilir.
    v_degerlendirme_id := fn_gozlem_degerlendir(
        v_test_gozlem_id,
        2,
        'onaylandi',
        'Toplu test için geçici uzman değerlendirmesi.'
    );

    SELECT karar INTO v_karar
    FROM gozlem_degerlendirme
    WHERE degerlendirme_id = v_degerlendirme_id;

    IF v_karar IS DISTINCT FROM 'onaylandi' THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: fn_gozlem_degerlendir onaylandi kararı oluşturmadı.';
    END IF;
    RAISE NOTICE 'OK: fn_gozlem_degerlendir() -> geçerli değerlendirme oluşturdu.';

    RAISE NOTICE '--- TETIKLEYICI TESTLERI ---';

    -- TEST 5: Gelecek tarihli gözlem reddedilmeli (trg_gozlem_tarih_kontrol).
    BEGIN
        PERFORM fn_gozlem_ekle(
            1, 1, 2, CURRENT_DATE + 1, 1, NULL, NULL,
            'Bu kayıt oluşturulmamalı; gelecek tarih testi.'
        );
        RAISE EXCEPTION 'TEST BAŞARISIZ: Gelecek tarihli gözlem kabul edildi.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'OK: trg_gozlem_tarih_kontrol gelecek tarihli gözlemi engelledi.';
    END;

    -- TEST 6: Uzman kendi gözlemini değerlendirememeli (trg_cikar_catismasi_kontrol).
    v_kendi_gozlem_id := fn_gozlem_ekle(
        1, 2, 2, CURRENT_DATE - 1, 2, NULL, NULL,
        'Kendi gözlemini değerlendirme testi için geçici kayıt.'
    );

    BEGIN
        PERFORM fn_gozlem_degerlendir(
            v_kendi_gozlem_id, 2, 'onaylandi',
            'Bu değerlendirme çıkar çatışması nedeniyle reddedilmelidir.'
        );
        RAISE EXCEPTION 'TEST BAŞARISIZ: Uzman kendi gözlemini değerlendirebildi.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'OK: trg_cikar_catismasi_kontrol uzmanın kendi gözlemini değerlendirmesini engelledi.';
    END;

    -- TEST 7: Gözlemci, mevcut değerlendirmeyi yapan uzmanla aynı kişi yapılmamalı.
    -- Mevcut değerlendirmeyi uzman 2 yaptı; gözlemciyi 2 yapma girişimi engellenmelidir.
    BEGIN
        UPDATE gozlem
        SET gozlemci_id = 2
        WHERE gozlem_id = v_test_gozlem_id;
        RAISE EXCEPTION 'TEST BAŞARISIZ: Çıkar çatışması oluşturacak gözlemci değişikliği kabul edildi.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'OK: trg_gozlem_tarih_kontrol çıkar çatışması oluşturacak gözlemci değişikliğini engelledi.';
    END;

    -- TEST 8: Gözlemde önemli alan değişince değerlendirme yeniden incelemeye alınmalı.
    UPDATE gozlem
    SET birey_sayisi = birey_sayisi + 1
    WHERE gozlem_id = v_test_gozlem_id;

    SELECT karar INTO v_karar
    FROM gozlem_degerlendirme
    WHERE gozlem_id = v_test_gozlem_id;

    IF v_karar IS DISTINCT FROM 'yeniden_inceleme' THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Gözlem değişince değerlendirme yeniden_inceleme olmadı.';
    END IF;
    RAISE NOTICE 'OK: trg_degerlendirme_gecersizlestir gözlem değişikliğinde değerlendirmeyi yeniledi.';

    -- TEST 9: Aynı değerle UPDATE yapılması değerlendirmeyi gereksiz yere bozmamalı.
    PERFORM fn_gozlem_degerlendir(
        v_test_gozlem_id, 3, 'onaylandi',
        'Aynı değer güncelleme testi öncesi onay.'
    );
    UPDATE gozlem
    SET tarih = tarih
    WHERE gozlem_id = v_test_gozlem_id;

    SELECT karar INTO v_karar
    FROM gozlem_degerlendirme
    WHERE gozlem_id = v_test_gozlem_id;

    IF v_karar IS DISTINCT FROM 'onaylandi' THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Değişmeyen değer değerlendirmeyi gereksiz yere geçersizleştirdi.';
    END IF;
    RAISE NOTICE 'OK: Değer değişmediğinde değerlendirme korunuyor.';

    -- TEST 10: Fotoğraf eklenince değerlendirme yeniden incelemeye alınmalı.
    INSERT INTO gozlem_fotograf (gozlem_id, dosya_yolu, aciklama)
    VALUES (v_test_gozlem_id, 'test/gecici_fotograf.jpg', 'Tetikleyici testi için geçici fotoğraf.');

    SELECT karar INTO v_karar
    FROM gozlem_degerlendirme
    WHERE gozlem_id = v_test_gozlem_id;

    IF v_karar IS DISTINCT FROM 'yeniden_inceleme' THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Fotoğraf eklenince değerlendirme yeniden incelemeye alınmadı.';
    END IF;
    RAISE NOTICE 'OK: trg_fotograf_degisim_kontrol fotoğraf değişikliğinde yeniden inceleme başlattı.';

    -- TEST 11: Gözlem UPDATE işlemi işlem geçmişine yazılmalı.
    SELECT COUNT(*) INTO v_eski_log_sayisi
    FROM islem_gecmisi
    WHERE tablo_adi = 'gozlem'
      AND kayit_id = v_test_gozlem_id
      AND islem = 'UPDATE';

    IF v_eski_log_sayisi < 2 THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Gözlem UPDATE kayıtları işlem geçmişinde bulunamadı.';
    END IF;
    RAISE NOTICE 'OK: trg_gozlem_degisiklik_log gözlem güncellemelerini kaydetti.';

    -- TEST 12: Türün koruma durumu değişince işlem geçmişine yazılmalı.
    SELECT CASE WHEN koruma_durumu_id = 8 THEN 9 ELSE 8 END
      INTO v_yeni_koruma_id
    FROM bitki_turu
    WHERE tur_id = 1;

    UPDATE bitki_turu
    SET koruma_durumu_id = v_yeni_koruma_id
    WHERE tur_id = 1;

    SELECT COUNT(*) INTO v_sayi
    FROM islem_gecmisi
    WHERE tablo_adi = 'bitki_turu'
      AND kayit_id = 1
      AND islem = 'UPDATE';

    IF v_sayi < 1 THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Tür koruma durumu değişikliği işlem geçmişine yazılmadı.';
    END IF;
    RAISE NOTICE 'OK: trg_tur_koruma_degisim_log koruma durumu değişikliğini kaydetti.';

    -- TEST 13: Gözlem silinince silme işlemi geçmişe yazılmalı.
    DELETE FROM gozlem WHERE gozlem_id = v_test_gozlem_id;

    SELECT COUNT(*) INTO v_sayi
    FROM islem_gecmisi
    WHERE tablo_adi = 'gozlem'
      AND kayit_id = v_test_gozlem_id
      AND islem = 'DELETE';

    IF v_sayi <> 1 THEN
        RAISE EXCEPTION 'TEST BAŞARISIZ: Gözlem silme işlemi geçmişe yazılmadı.';
    END IF;
    RAISE NOTICE 'OK: trg_gozlem_degisiklik_log gözlem silme işlemini kaydetti.';

    DELETE FROM gozlem WHERE gozlem_id = v_kendi_gozlem_id;

    RAISE NOTICE '--- TÜM TOPLU TESTLER BAŞARIYLA TAMAMLANDI. ---';
END;
$$;


ROLLBACK;


