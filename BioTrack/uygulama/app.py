# BSM 211 - Veritabanı Yönetim Sistemleri
# Bitki Biyoçeşitliliği Gözlem ve Koruma Yönetim Sistemi (BioTrack)
#
# Bu uygulama PostgreSQL'de hazır duran veritabanına bağlanır (Database-First).
# Tabloları ve fonksiyonları veritabanında oluşturduk, burada sadece kullanıyoruz.
#
# Çalıştırmak için:  python app.py   ->  tarayıcıda http://127.0.0.1:5000

import os
from pathlib import Path

import psycopg2
from psycopg2.extras import RealDictCursor
from flask import Flask, render_template, request, redirect, url_for, flash
from dotenv import load_dotenv

# .env dosyasındaki PostgreSQL bağlantı bilgilerini okuyoruz.
# Gerçek parola Python kodunun içinde tutulmaz.
UYGULAMA_KLASORU = Path(__file__).resolve().parent
load_dotenv(UYGULAMA_KLASORU / ".env")

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET_KEY", "yerel-bio-track-anahtari")

# ---------------------------------------------------------------
# VERİTABANI BAĞLANTI BİLGİLERİ
# Varsayılan veritabanı, daha önce kurduğumuz bitki_biyocesitliligi'dir.
# Parolayı uygulama klasöründeki .env dosyasına yaz.
# ---------------------------------------------------------------
SUNUCU = os.getenv("DB_HOST", "localhost")
PORT = int(os.getenv("DB_PORT", "5432"))
VERITABANI = os.getenv("DB_NAME", "bitki_biyocesitliligi")
KULLANICI = os.getenv("DB_USER", "postgres")
SIFRE = os.getenv("DB_PASSWORD", "")


def calistir(sql, parametreler=()):
    # Bu fonksiyon her sorgu için 3 adımı yapar (derste Java'da gördüğümüz gibi):
    # 1) veritabanına bağlan  2) sorguyu çalıştır  3) bağlantıyı kapat
    baglanti = psycopg2.connect(host=SUNUCU, port=PORT, dbname=VERITABANI,
                                user=KULLANICI, password=SIFRE)
    try:
        # RealDictCursor: satırları sözlük olarak verir, sütun adıyla ulaşırız
        imlec = baglanti.cursor(cursor_factory=RealDictCursor)
        imlec.execute(sql, parametreler)   # %s yerine parametreler gelir
        if imlec.description:              # SELECT ise sonuç satırları vardır
            sonuc = imlec.fetchall()
        else:                              # INSERT/UPDATE/DELETE ise sonuç yok
            sonuc = []
        baglanti.commit()                  # değişiklikleri kaydet
        return sonuc
    except Exception:
        baglanti.rollback()                # hata olursa işlemi geri al
        raise
    finally:
        baglanti.close()                   # bağlantıyı her durumda kapat


def bos_ise_none(deger):
    # Formda boş bırakılan alan veritabanına NULL olarak gitsin diye None yapıyoruz
    if deger is None or deger.strip() == "":
        return None
    return deger.strip()


def hata_mesaji(hata):
    # Veritabanından gelen hatayı ekranda göstermek için yazıya çeviriyoruz.
    # Trigger veya fonksiyondaki RAISE EXCEPTION mesajı olduğu gibi görünür.
    tanilama = getattr(hata, "diag", None)
    mesaj = getattr(tanilama, "message_primary", None)
    if mesaj is None:        # bağlantı hatası gibi durumlarda mesaj böyle gelmez
        mesaj = str(hata)

    # Sık görülen kısıt hataları için başa Türkçe açıklama ekliyoruz (hata kodları PostgreSQL'e ait)
    if hata.pgcode == "23505":
        return "Bu değer zaten kayıtlı (UNIQUE kısıtı): " + mesaj
    if hata.pgcode == "23503":
        return "Bu kayıt başka tablolarla ilişkili (FOREIGN KEY kısıtı): " + mesaj
    if hata.pgcode == "23514":
        return "Girilen değer CHECK kısıtına uymuyor: " + mesaj
    return mesaj


@app.errorhandler(psycopg2.Error)
def veritabani_hatasi(hata):
    # Sayfa açılırken (SELECT) veritabanı hatası olursa hata sayfasını göster
    return render_template("hata.html", mesaj=hata_mesaji(hata)), 500


def liste_getir():
    # Formlardaki açılır listeler (tür, gözlemci, uzman, alan) için gereken veriler
    return {
        "turler": calistir("SELECT tur_id, bilimsel_ad, turkce_ad FROM bitki_turu ORDER BY bilimsel_ad"),
        "gozlemciler": calistir("SELECT k.kisi_id, k.ad || ' ' || k.soyad AS ad_soyad "
                                "FROM kisi k JOIN gozlemci g ON g.kisi_id = k.kisi_id "
                                "ORDER BY k.ad"),
        "uzmanlar": calistir("SELECT k.kisi_id, k.ad || ' ' || k.soyad AS ad_soyad "
                             "FROM kisi k JOIN uzman u ON u.kisi_id = k.kisi_id "
                             "ORDER BY k.ad"),
        "alanlar": calistir("SELECT alan_id, ad, il FROM gozlem_alani ORDER BY ad"),
    }


# ===============================================================
# ANA SAYFA
# ===============================================================
@app.route("/")
def ana_sayfa():
    # Ana sayfadaki sayıları alt sorgularla tek sorguda çekiyoruz
    ozet = calistir("""
        SELECT (SELECT COUNT(*) FROM bitki_turu) AS tur_sayisi,
               (SELECT COUNT(*) FROM gozlem) AS gozlem_sayisi,
               (SELECT COUNT(*) FROM gozlem g
                LEFT JOIN gozlem_degerlendirme d ON d.gozlem_id = g.gozlem_id
                WHERE d.gozlem_id IS NULL) AS bekleyen_sayisi,
               (SELECT COUNT(*) FROM gozlem_degerlendirme
                WHERE karar = 'yeniden_inceleme') AS yeniden_sayisi,
               (SELECT COUNT(*) FROM koruma_faaliyeti) AS faaliyet_sayisi
    """)
    return render_template("ana_sayfa.html", ozet=ozet[0])


# ===============================================================
# 1) ARAMA  ->  veritabanındaki fn_tur_ara fonksiyonunu çağırır
# ===============================================================
@app.route("/tur-ara")
def tur_ara():
    # Arama kutularından gelen değerleri al
    ad = request.args.get("ad", "").strip()
    familya_id = request.args.get("familya_id", "").strip()
    koruma = request.args.get("koruma", "").strip()

    # Kutu boşsa fonksiyona NULL gönderiyoruz (yani o koşula bakma)
    if ad == "":
        ad = None
    if familya_id == "":
        familya_id = None
    else:
        familya_id = int(familya_id)
    if koruma == "":
        koruma = None

    # Fonksiyonu SELECT ile çağırıyoruz
    sonuclar = calistir("SELECT * FROM fn_tur_ara(%s, %s, %s)", (ad, familya_id, koruma))

    # Arama formundaki açılır listeler için
    familyalar = calistir("SELECT familya_id, bilimsel_ad FROM familya ORDER BY bilimsel_ad")
    koruma_listesi = calistir("SELECT kod, aciklama FROM koruma_durumu ORDER BY koruma_durumu_id")

    return render_template("tur_ara.html", sonuclar=sonuclar, familyalar=familyalar,
                           koruma_listesi=koruma_listesi,
                           ad=ad or "", familya_id=familya_id or "", koruma=koruma or "")


# ===============================================================
# 2) BİTKİ TÜRÜ: listeleme, ekleme, güncelleme, silme
# ===============================================================
def tur_formu_listeleri():
    # Tür ekleme/düzenleme formundaki cins ve koruma durumu listeleri
    cinsler = calistir("""
        SELECT c.cins_id, c.bilimsel_ad, f.bilimsel_ad AS familya_adi
        FROM cins c JOIN familya f ON f.familya_id = c.familya_id
        ORDER BY f.bilimsel_ad, c.bilimsel_ad
    """)
    koruma_listesi = calistir("""
        SELECT koruma_durumu_id, kod, aciklama
        FROM koruma_durumu ORDER BY koruma_durumu_id
    """)
    return cinsler, koruma_listesi


@app.route("/turler")
def turler():
    # Türleri cins, familya ve koruma durumuyla birlikte listele (JOIN)
    # Gözlem ve faaliyet sayıları alt sorgu ile hesaplanıyor
    tur_listesi = calistir("""
        SELECT t.tur_id, t.bilimsel_ad, t.turkce_ad, t.endemik_mi, t.aciklama,
               t.cins_id, t.koruma_durumu_id,
               c.bilimsel_ad AS cins_adi, f.bilimsel_ad AS familya_adi,
               kd.kod AS koruma_kodu,
               (SELECT COUNT(*) FROM gozlem g WHERE g.tur_id = t.tur_id) AS gozlem_sayisi,
               (SELECT COUNT(*) FROM faaliyet_tur ft WHERE ft.tur_id = t.tur_id) AS faaliyet_sayisi
        FROM bitki_turu t
        JOIN cins c ON c.cins_id = t.cins_id
        JOIN familya f ON f.familya_id = c.familya_id
        JOIN koruma_durumu kd ON kd.koruma_durumu_id = t.koruma_durumu_id
        ORDER BY t.bilimsel_ad
    """)
    cinsler, koruma_listesi = tur_formu_listeleri()
    return render_template("turler.html", tur_listesi=tur_listesi,
                           cinsler=cinsler, koruma_listesi=koruma_listesi)


@app.route("/tur/ekle", methods=["POST"])
def tur_ekle():
    # EKLEME: formdan gelen bilgilerle INSERT yapılır
    if request.form.get("bilimsel_ad", "").strip() == "":
        flash("Bilimsel ad boş bırakılamaz.", "hata")
        return redirect(url_for("turler"))
    try:
        calistir("""
            INSERT INTO bitki_turu (cins_id, koruma_durumu_id, bilimsel_ad,
                                    turkce_ad, endemik_mi, aciklama)
            VALUES (%s, %s, %s, %s, %s, %s)
        """, (request.form.get("cins_id"),
              request.form.get("koruma_durumu_id"),
              request.form.get("bilimsel_ad", "").strip(),
              bos_ise_none(request.form.get("turkce_ad")),
              request.form.get("endemik_mi") == "on",     # kutu işaretliyse True
              bos_ise_none(request.form.get("aciklama"))))
        flash("Bitki türü eklendi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("turler"))


@app.route("/tur/<int:tur_id>/duzenle", methods=["GET", "POST"])
def tur_duzenle(tur_id):
    # GÜNCELLEME: form gönderilmişse UPDATE yap
    if request.method == "POST":
        if request.form.get("bilimsel_ad", "").strip() == "":
            flash("Bilimsel ad boş bırakılamaz.", "hata")
            return redirect(url_for("tur_duzenle", tur_id=tur_id))
        try:
            calistir("""
                UPDATE bitki_turu
                SET cins_id = %s, koruma_durumu_id = %s, bilimsel_ad = %s,
                    turkce_ad = %s, endemik_mi = %s, aciklama = %s
                WHERE tur_id = %s
            """, (request.form.get("cins_id"),
                  request.form.get("koruma_durumu_id"),
                  request.form.get("bilimsel_ad", "").strip(),
                  bos_ise_none(request.form.get("turkce_ad")),
                  request.form.get("endemik_mi") == "on",
                  bos_ise_none(request.form.get("aciklama")),
                  tur_id))
            flash("Bitki türü güncellendi.", "basarili")
            return redirect(url_for("turler"))
        except psycopg2.Error as e:
            flash(hata_mesaji(e), "hata")

    # Form henüz gönderilmediyse (veya hata olduysa) formu mevcut bilgilerle göster
    tur = calistir("SELECT * FROM bitki_turu WHERE tur_id = %s", (tur_id,))
    if len(tur) == 0:
        flash("Bitki türü bulunamadı.", "hata")
        return redirect(url_for("turler"))
    cinsler, koruma_listesi = tur_formu_listeleri()
    return render_template("tur_duzenle.html", tur=tur[0], cinsler=cinsler,
                           koruma_listesi=koruma_listesi)


@app.route("/tur/<int:tur_id>/sil", methods=["POST"])
def tur_sil(tur_id):
    # SİLME: gözlemi olan tür silinmek istenirse ON DELETE RESTRICT hata verir
    try:
        calistir("DELETE FROM bitki_turu WHERE tur_id = %s", (tur_id,))
        flash("Bitki türü silindi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("turler"))


# ===============================================================
# 3) GÖZLEM: listeleme, ekleme (fonksiyonla), güncelleme, silme
# ===============================================================
def durum_yaz(satirlar):
    # Değerlendirmesi olmayan gözlemin "karar" alanı NULL gelir, ekranda "bekliyor" yazsın
    for satir in satirlar:
        if satir["durum"] is None:
            satir["durum"] = "bekliyor"
    return satirlar


@app.route("/gozlemler")
def gozlemler():
    # Gözlem değerlendirmesi olmayabilir, o yüzden LEFT JOIN kullandık
    gozlem_listesi = calistir("""
        SELECT g.gozlem_id, t.bilimsel_ad, t.turkce_ad,
               k.ad || ' ' || k.soyad AS gozlemci,
               a.ad AS alan, a.il, g.tarih, g.birey_sayisi,
               d.karar AS durum
        FROM gozlem g
        JOIN bitki_turu t ON t.tur_id = g.tur_id
        JOIN kisi k ON k.kisi_id = g.gozlemci_id
        JOIN gozlem_alani a ON a.alan_id = g.alan_id
        LEFT JOIN gozlem_degerlendirme d ON d.gozlem_id = g.gozlem_id
        ORDER BY g.gozlem_id
    """)
    gozlem_listesi = durum_yaz(gozlem_listesi)
    return render_template("gozlemler.html", gozlem_listesi=gozlem_listesi, **liste_getir())


@app.route("/gozlem/ekle", methods=["POST"])
def gozlem_ekle():
    # EKLEME: INSERT yerine veritabanındaki fn_gozlem_ekle fonksiyonunu çağırıyoruz.
    # Kontroller (birey sayısı, enlem/boylam vb.) veritabanında yapılıyor.
    try:
        sonuc = calistir("SELECT fn_gozlem_ekle(%s, %s, %s, %s, %s, %s, %s, %s) AS yeni_id", (
            request.form.get("tur_id"),
            request.form.get("gozlemci_id"),
            request.form.get("alan_id"),
            request.form.get("tarih"),
            request.form.get("birey_sayisi"),
            bos_ise_none(request.form.get("enlem")),
            bos_ise_none(request.form.get("boylam")),
            bos_ise_none(request.form.get("aciklama"))))
        flash("Gözlem eklendi. Gözlem numarası: " + str(sonuc[0]["yeni_id"]), "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("gozlemler"))


@app.route("/gozlem/<int:gozlem_id>")
def gozlem_detay(gozlem_id):
    gozlem = calistir("SELECT * FROM gozlem WHERE gozlem_id = %s", (gozlem_id,))
    if len(gozlem) == 0:
        flash("Gözlem bulunamadı.", "hata")
        return redirect(url_for("gozlemler"))

    fotograflar = calistir("""
        SELECT fotograf_id, gozlem_id, dosya_yolu, aciklama
        FROM gozlem_fotograf WHERE gozlem_id = %s ORDER BY fotograf_id
    """, (gozlem_id,))

    degerlendirme = calistir("""
        SELECT d.karar, d.aciklama, d.degerlendirme_zamani,
               k.ad || ' ' || k.soyad AS uzman
        FROM gozlem_degerlendirme d
        JOIN kisi k ON k.kisi_id = d.uzman_id
        WHERE d.gozlem_id = %s
    """, (gozlem_id,))
    if len(degerlendirme) > 0:
        degerlendirme = degerlendirme[0]
    else:
        degerlendirme = None      # henüz değerlendirilmemiş

    return render_template("gozlem_detay.html", g=gozlem[0], fotograflar=fotograflar,
                           degerlendirme=degerlendirme, **liste_getir())


@app.route("/gozlem/<int:gozlem_id>/guncelle", methods=["POST"])
def gozlem_guncelle(gozlem_id):
    # GÜNCELLEME: UPDATE yapılınca veritabanındaki trigger'lar devreye girer
    try:
        calistir("""
            UPDATE gozlem
            SET tur_id = %s, gozlemci_id = %s, alan_id = %s, tarih = %s,
                birey_sayisi = %s, enlem = %s, boylam = %s, aciklama = %s
            WHERE gozlem_id = %s
        """, (request.form.get("tur_id"),
              request.form.get("gozlemci_id"),
              request.form.get("alan_id"),
              request.form.get("tarih"),
              request.form.get("birey_sayisi"),
              bos_ise_none(request.form.get("enlem")),
              bos_ise_none(request.form.get("boylam")),
              bos_ise_none(request.form.get("aciklama")),
              gozlem_id))
        flash("Gözlem güncellendi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("gozlem_detay", gozlem_id=gozlem_id))


@app.route("/gozlem/<int:gozlem_id>/sil", methods=["POST"])
def gozlem_sil(gozlem_id):
    # SİLME: silinen gözlem trigger sayesinde işlem geçmişine yazılır
    try:
        calistir("DELETE FROM gozlem WHERE gozlem_id = %s", (gozlem_id,))
        flash("Gözlem silindi. Silme işlemi işlem geçmişine kaydedildi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("gozlemler"))


@app.route("/gozlem/<int:gozlem_id>/foto-ekle", methods=["POST"])
def foto_ekle(gozlem_id):
    try:
        calistir("INSERT INTO gozlem_fotograf (gozlem_id, dosya_yolu, aciklama) VALUES (%s, %s, %s)",
                 (gozlem_id,
                  request.form.get("dosya_yolu", "").strip(),
                  bos_ise_none(request.form.get("aciklama"))))
        flash("Fotoğraf kaydı eklendi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("gozlem_detay", gozlem_id=gozlem_id))


@app.route("/gozlem/<int:gozlem_id>/foto/<int:fotograf_id>/sil", methods=["POST"])
def foto_sil(gozlem_id, fotograf_id):
    try:
        calistir("DELETE FROM gozlem_fotograf WHERE fotograf_id = %s AND gozlem_id = %s",
                 (fotograf_id, gozlem_id))
        flash("Fotoğraf kaydı silindi.", "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("gozlem_detay", gozlem_id=gozlem_id))


# ===============================================================
# 4) UZMAN DEĞERLENDİRMESİ  ->  fn_gozlem_degerlendir fonksiyonu
# ===============================================================
@app.route("/degerlendirme")
def degerlendirme():
    gozlem_listesi = calistir("""
        SELECT g.gozlem_id, t.bilimsel_ad,
               kg.ad || ' ' || kg.soyad AS gozlemci,
               g.tarih, d.karar AS durum,
               ku.ad || ' ' || ku.soyad AS uzman
        FROM gozlem g
        JOIN bitki_turu t ON t.tur_id = g.tur_id
        JOIN kisi kg ON kg.kisi_id = g.gozlemci_id
        LEFT JOIN gozlem_degerlendirme d ON d.gozlem_id = g.gozlem_id
        LEFT JOIN kisi ku ON ku.kisi_id = d.uzman_id
        ORDER BY g.gozlem_id
    """)
    gozlem_listesi = durum_yaz(gozlem_listesi)
    uzmanlar = calistir("SELECT k.kisi_id, k.ad || ' ' || k.soyad AS ad_soyad "
                        "FROM kisi k JOIN uzman u ON u.kisi_id = k.kisi_id ORDER BY k.ad")
    return render_template("degerlendirme.html", gozlem_listesi=gozlem_listesi, uzmanlar=uzmanlar)


@app.route("/degerlendir", methods=["POST"])
def degerlendir():
    # Uzmanın kendi gözlemini değerlendirmesi gibi kurallar fonksiyonun içinde kontrol edilir
    try:
        sonuc = calistir("SELECT fn_gozlem_degerlendir(%s, %s, %s, %s) AS degerlendirme_id", (
            request.form.get("gozlem_id"),
            request.form.get("uzman_id"),
            request.form.get("karar"),
            bos_ise_none(request.form.get("aciklama"))))
        flash("Değerlendirme kaydedildi. Değerlendirme numarası: "
              + str(sonuc[0]["degerlendirme_id"]), "basarili")
    except psycopg2.Error as e:
        flash(hata_mesaji(e), "hata")
    return redirect(url_for("degerlendirme"))


# ===============================================================
# 5) ALAN RAPORU  ->  fn_alan_tur_ozeti fonksiyonu
# ===============================================================
@app.route("/alan-raporu")
def alan_raporu():
    alanlar = calistir("SELECT alan_id, ad, il FROM gozlem_alani ORDER BY ad")
    alan_id = request.args.get("alan_id", "")
    sonuclar = None
    secilen_alan = None
    if alan_id != "":                      # bir alan seçilmişse raporu getir
        sonuclar = calistir("SELECT * FROM fn_alan_tur_ozeti(%s)", (alan_id,))
        secilen = calistir("SELECT ad, il FROM gozlem_alani WHERE alan_id = %s", (alan_id,))
        if len(secilen) > 0:
            secilen_alan = secilen[0]
    return render_template("alan_raporu.html", alanlar=alanlar, alan_id=alan_id,
                           sonuclar=sonuclar, secilen_alan=secilen_alan)


# ===============================================================
# 6) İŞLEM GEÇMİŞİ: trigger'ların yazdığı kayıtlar
# ===============================================================
@app.route("/gecmis")
def gecmis():
    # islem_gecmisi tablosunu tetikleyiciler doldurur, biz sadece listeliyoruz (son 100 kayıt)
    kayitlar = calistir("""
        SELECT log_id, tablo_adi, kayit_id, islem, eski_veri, yeni_veri,
               islem_yapan, islem_zamani
        FROM islem_gecmisi
        ORDER BY log_id DESC
        LIMIT 100
    """)
    return render_template("gecmis.html", kayitlar=kayitlar)


@app.route("/baglanti-kontrol")
def baglanti_kontrol():
    # Bağlantı çalışıyor mu diye basit bir sorgu atıyoruz
    sayi = calistir("SELECT COUNT(*) AS sayi FROM bitki_turu")
    return render_template("baglanti.html", veritabani=VERITABANI, tur_sayisi=sayi[0]["sayi"])


if __name__ == "__main__":
    if SIFRE == "":
        print("UYARI: uygulama/.env dosyasında DB_PASSWORD alanını doldurun.")
    print("BioTrack yerel web uygulaması: http://127.0.0.1:5000")
    app.run(host="127.0.0.1", port=5000, debug=False)
