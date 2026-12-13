-- Bu sorgular salt okunurdur. Tablo veya veri değiştirmez.
SELECT current_database() AS aktif_veritabani;

SELECT COUNT(*) AS tablo_sayisi
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE';

SELECT COUNT(*) AS foreign_key_sayisi
FROM information_schema.table_constraints
WHERE table_schema = 'public'
  AND constraint_type = 'FOREIGN KEY';

SELECT COUNT(*) AS bagimsiz_fonksiyon_sayisi
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_type = 'FUNCTION'
  AND routine_name IN (
      'fn_tur_ara', 'fn_gozlem_ekle',
      'fn_gozlem_degerlendir', 'fn_alan_tur_ozeti'
  );

SELECT DISTINCT trigger_name, event_object_table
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
