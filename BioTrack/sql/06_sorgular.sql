-- BSM 211 - Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi


-- SORGU 1 - INNER JOIN
SELECT bt.tur_id, bt.bilimsel_ad, bt.turkce_ad,
       c.bilimsel_ad AS cins, f.bilimsel_ad AS familya,
       kd.kod AS koruma_kodu, kd.aciklama AS koruma_durumu, bt.endemik_mi
FROM bitki_turu AS bt
INNER JOIN cins AS c ON c.cins_id = bt.cins_id
INNER JOIN familya AS f ON f.familya_id = c.familya_id
INNER JOIN koruma_durumu AS kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
ORDER BY f.bilimsel_ad, c.bilimsel_ad, bt.bilimsel_ad;

-- SORGU 2 - LEFT JOIN
SELECT g.gozlem_id, bt.bilimsel_ad AS tur,
       k.ad || ' ' || k.soyad AS gozlemci,
       ga.ad AS alan_adi, g.tarih, g.birey_sayisi,
       gd.karar
FROM gozlem AS g
INNER JOIN bitki_turu AS bt ON bt.tur_id = g.tur_id
INNER JOIN kisi AS k ON k.kisi_id = g.gozlemci_id
INNER JOIN gozlem_alani AS ga ON ga.alan_id = g.alan_id
LEFT JOIN gozlem_degerlendirme AS gd ON gd.gozlem_id = g.gozlem_id
ORDER BY g.tarih DESC;

-- SORGU 3 - GROUP BY + COUNT + HAVING
SELECT ga.ad AS alan_adi, ga.il, COUNT(g.gozlem_id) AS gozlem_sayisi
FROM gozlem_alani AS ga
INNER JOIN gozlem AS g ON g.alan_id = ga.alan_id
GROUP BY ga.alan_id, ga.ad, ga.il
HAVING COUNT(g.gozlem_id) >= 2
ORDER BY gozlem_sayisi DESC;

-- SORGU 4 - GROUP BY + SUM + MAX
-- Her tür için gözlem sayısı, bildirilen birey sayısı toplamı, son gözlem tarihi.
SELECT bt.bilimsel_ad, bt.turkce_ad,
       COUNT(g.gozlem_id) AS gozlem_kayit_sayisi,
       SUM(g.birey_sayisi) AS toplam_birey,
       MAX(g.tarih) AS son_gozlem_tarihi
FROM bitki_turu AS bt
INNER JOIN gozlem AS g ON g.tur_id = bt.tur_id
GROUP BY bt.tur_id, bt.bilimsel_ad, bt.turkce_ad
ORDER BY toplam_birey DESC;

-- SORGU 5 - Alt sorgu (SELECT içinde)
SELECT bt.bilimsel_ad, bt.turkce_ad,
       (SELECT COUNT(*) FROM gozlem AS g WHERE g.tur_id = bt.tur_id) AS gozlem_sayisi
FROM bitki_turu AS bt
ORDER BY gozlem_sayisi DESC, bt.bilimsel_ad;

-- SORGU 6 - Alt sorgu + IN
SELECT DISTINCT ga.ad AS alan_adi, ga.il, ga.ilce
FROM gozlem_alani AS ga
WHERE ga.alan_id IN (
    SELECT g.alan_id
    FROM gozlem AS g
    INNER JOIN bitki_turu AS bt ON bt.tur_id = g.tur_id
    INNER JOIN koruma_durumu AS kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
    WHERE kd.kod IN ('CR', 'EN')
)
ORDER BY ga.ad;

-- SORGU 7 - RIGHT JOIN.
SELECT kd.kod, kd.aciklama AS koruma_durumu, COUNT(bt.tur_id) AS tur_sayisi
FROM bitki_turu AS bt
RIGHT JOIN koruma_durumu AS kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
GROUP BY kd.koruma_durumu_id, kd.kod, kd.aciklama
ORDER BY kd.koruma_durumu_id;

-- SORGU 8 - FULL OUTER JOIN
SELECT k.ad || ' ' || k.soyad AS uzman_ad, u.uzmanlik_alani,
       kf.ad AS faaliyet_adi, kf.durum AS faaliyet_durumu
FROM uzman AS u
INNER JOIN kisi AS k ON k.kisi_id = u.kisi_id
FULL OUTER JOIN koruma_faaliyeti AS kf ON kf.sorumlu_uzman_id = u.kisi_id
ORDER BY uzman_ad, kf.ad;

-- SORGU 9 - UNION
SELECT k.ad || ' ' || k.soyad AS ad_soyad, 'Gözlemci' AS rol,
       gz.deneyim_duzeyi AS detay
FROM kisi AS k
INNER JOIN gozlemci AS gz ON gz.kisi_id = k.kisi_id
UNION
SELECT k.ad || ' ' || k.soyad AS ad_soyad, 'Uzman' AS rol,
       u.uzmanlik_alani AS detay
FROM kisi AS k
INNER JOIN uzman AS u ON u.kisi_id = k.kisi_id
ORDER BY ad_soyad, rol;

-- SORGU 10 - INTERSECT
SELECT k.ad || ' ' || k.soyad AS ad_soyad, k.eposta
FROM kisi AS k
INNER JOIN gozlemci AS gz ON gz.kisi_id = k.kisi_id
INTERSECT
SELECT k.ad || ' ' || k.soyad AS ad_soyad, k.eposta
FROM kisi AS k
INNER JOIN uzman AS u ON u.kisi_id = k.kisi_id
ORDER BY ad_soyad;

-- SORGU 11 - EXCEPT
SELECT k.ad || ' ' || k.soyad AS ad_soyad, k.eposta
FROM kisi AS k
INNER JOIN gozlemci AS gz ON gz.kisi_id = k.kisi_id
EXCEPT
SELECT k.ad || ' ' || k.soyad AS ad_soyad, k.eposta
FROM kisi AS k
INNER JOIN uzman AS u ON u.kisi_id = k.kisi_id
ORDER BY ad_soyad;

-- SORGU 12 - Çok tablolu JOIN + GROUP BY + HAVING
SELECT f.bilimsel_ad AS familya, COUNT(bt.tur_id) AS tur_sayisi
FROM familya AS f
INNER JOIN cins AS c ON c.familya_id = f.familya_id
INNER JOIN bitki_turu AS bt ON bt.cins_id = c.cins_id
GROUP BY f.familya_id, f.bilimsel_ad
HAVING COUNT(bt.tur_id) >= 1
ORDER BY tur_sayisi DESC;

-- SORGU 13 - LEFT JOIN + GROUP BY
SELECT gd.karar, COUNT(g.gozlem_id) AS gozlem_sayisi
FROM gozlem AS g
LEFT JOIN gozlem_degerlendirme AS gd ON gd.gozlem_id = g.gozlem_id
GROUP BY gd.karar
ORDER BY gozlem_sayisi DESC;

-- SORGU 14 - LEFT JOIN + GROUP BY (tehdit raporu)
SELECT bt.bilimsel_ad, bt.turkce_ad, kd.kod AS koruma_kodu,
       COUNT(tt.tur_id) AS tehdit_sayisi
FROM bitki_turu AS bt
INNER JOIN koruma_durumu AS kd ON kd.koruma_durumu_id = bt.koruma_durumu_id
LEFT JOIN tur_tehdit AS tt ON tt.tur_id = bt.tur_id
GROUP BY bt.tur_id, bt.bilimsel_ad, bt.turkce_ad, kd.kod
ORDER BY tehdit_sayisi DESC, bt.bilimsel_ad;

-- SORGU 15 - Çoklu JOIN + alt sorgu
SELECT ga.ad AS alan_adi, ga.il, ga.ilce, h.ad AS habitat,
       (SELECT COUNT(*) FROM gozlem AS g WHERE g.alan_id = ga.alan_id) AS gozlem_sayisi
FROM gozlem_alani AS ga
INNER JOIN alan_habitat AS ah ON ah.alan_id = ga.alan_id
INNER JOIN habitat AS h ON h.habitat_id = ah.habitat_id
ORDER BY ga.ad, h.ad;
