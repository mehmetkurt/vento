# VentoPOS Sürüm Notları — 4.1.0+91 sonrası → 4.1.1 (build 92)

**Baseline pin:** VentoPOS **4.1.0 (build 91)**  
**Hedef sürüm:** VentoPOS **4.1.1 (build 92)**  
**Kapsam:** `docs/release-notes-after-4.0.0-90.md` dosyasında (performans dalgası ucu `2d9199b`, umbrella `414c507`) **yazılmamış** gelişmeler: sipariş kaydetme hızlandırması ve rota sıra bildirimi şablonları. Önceki notlardaki Soft UI ve performans maddeleri bu dosyada tekrar edilmez.  
**Tarih:** 14 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri — sipariş alan, rota başlatan ve müşteriye WhatsApp ile sıra bilgisi gönderen ekipler  

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Önceki not hedefi (saha derlemesi) | **4.1.0+91** (`VentoPOS-v4.1.0-build91-release.apk`) |
| Bu notların hedefi | **4.1.1+92** |
| Bugün `pubspec.yaml` (ventoPOS `master` = `origin/master`, commit `4e0a0f4`) | **4.0.0+90** |
| Saha SSOT (Mehmet, preferences) | **4.0.0+90** |

Bu dosya sürüm numarasını **değiştirmez**; 4.1.1+92 yalnızca hedef etikettir. Çalışma kopyasında henüz commit edilmemiş bir `4.1.1+92` yerel değişikliği olabilir; resmî pin hâlâ 4.0.0+90'dır.

**Git aralığı (ürün):** ventoPOS `2d9199b` sonrası → `4ae1c6b` (kullanıcı yüzlü uç)  
**Kod ucu (repo):** ventoPOS `master` = `4e0a0f4` (yalnızca `.gitignore`; kullanıcı yüzü yok)  
**Umbrella:** `414c507` sonrası submodule bump'ları (`f154d1d`, `10d5c30`) ve `.gitignore` düzenlemesi (`f5218c6`)

---

## Kısa özet

**4.1.1+92** iki konuya odaklanır:

1. **Sipariş kaydetme** belirgin biçimde hızlanır; Kaydet'e bastıktan sonra ekranın uzun süre beklemesi azalır.
2. **Ayarlar > Bildirimler** altında, rota başlatıldığında müşteriye giden **sıra numaralı WhatsApp mesajları** artık düzenlenebilir.

Yeni sipariş, ödeme veya fiş kuralı eklenmedi; mevcut davranış ve fiş numaralandırması aynı kalır.

---

## Sipariş kaydetme hızlandı

- Siparişi kaydettikten sonra uygulama tüm sipariş ve müşteri listesini baştan yüklemeyi **beklemez**; kaydedilen sipariş (ve varsa dönüştürülen servis talebi) listeye doğrudan eklenir. Büyük veride (binlerce müşteri, on binlerce sipariş) takılma azalır.
- Silinmiş müşterilerin telefon numarası kontrolü daha hafif çalışır; sipariş formundaki telefon/müşteri eşleme beklemesi kısalır.
- Müşterinin konum bilgisinin (GPS pini) alınması kayıttan **sonra, arka planda** yapılır; kaydı yavaşlatmaz.
- Kayıt sonrası arka plan yenilemeleri **birleştirilir**; aynı anda birden fazla yenileme tetiklendiğinde gereksiz tekrar yüklemeler yapılmaz.
- Siparişle **bakiyesi değişmeyen** müşteriler için gereksiz veri yazılmaz.
- Ekranda yeni düğme veya yeni adım yoktur; fark yalnızca kayıt sırasındaki bekleme süresidir.

---

## Rota Sıra Bildirimi Şablonları (Ayarlar > Bildirimler)

**Ayarlar > Bildirimler** ekranına **«Rota Sıra Bildirimi Şablonları»** kartı eklendi.

- Rota başlatıldığında müşteriye WhatsApp ile giden, **sıra numarasını içeren** bilgilendirme mesajları düzenlenebilir.
- İki ayrı şablon vardır:
  - **Teslimat Rotası Mesajı Şablonu**
  - **Servis Alım Rotası Mesajı Şablonu**
- Sıra için iki değişken kullanılır:
  - `{sira}` — rakamla sıra (ör. 2)
  - `{sira_yazi}` — yazıyla sıra (ör. İkinci)
- Kart içindeki değişken düğmelerine dokunarak imlecin olduğu yere değişken ekleyebilirsiniz.
- Her şablonun altında **Canlı Önizleme** gösterilir (Teslimat · 2. Durak ve Servis Alım · 2. Durak örnekleriyle).
- **Varsayılana Dön** ile şablonları fabrika metnine geri alabilirsiniz; **Şablonları Kaydet** ile kaydedersiniz.
- Servis alım mesajında fiş numarası, tutar, kalan tutar ve adet bilgileri henüz olmadığı için **boş bırakılır**.
- Şablon değiştirmezseniz mesajlar **eskisiyle birebir aynı** kalır.
- Kaydettiğiniz şablonlar rota bildirim ekranında ve her durağın WhatsApp gönderiminde kullanılır.
- Şablonlar **yedeğe dahildir**; yedekten geri yüklemede korunur. Eski yedekler (bu alanı içermeyen) sorunsuz açılır.

---

## Bu sürümde kullanıcıya görünmeyenler (not düşmeyin)

- Geliştirici ortamı `.gitignore` düzenlemeleri (yerel çalışma klasörü, Dart DevTools ayar dosyası) — saha için etkisi yoktur.

---

## Test ve derleme notu

- Bu notlar `git log` ile commit'lere göre hazırlanmıştır: ventoPOS `830a437`, `48b6fc0` (sipariş kaydetme), `4ae1c6b` (rota şablonları).
- İlgili otomatik testler commit'lerle birlikte eklenmiştir: sipariş kaydetme gecikme bütçesi ve silinmiş telefon anahtarı denkliği, birleştirilmiş yenileme, rota şablon ayarları ve yedek testleri.
- Bu notlar yazılırken **APK derlenmedi**; tam test koşusu da yapılmadı (yalnızca birleştirilmiş yenileme testleri geçti; diğerleri yerel `sqlite3.dll` kilidi nedeniyle çalıştırılamadı). Saha sürümü öncesi `flutter analyze` ve test paketi ile imzalı APK doğrulaması gerekir.
- Sürüm numarası bu belgeyle **artırılmadı**.

---

## Güncelleme notu

- Mevcut sürüm üzerine **doğrudan (in-place)** kurulabilir; veri tabanı şeması bu aralıkta değişmez.
- Android imza, `applicationId` ve Ed25519 lisans protokolü değişmez; lisans, müşteri, sipariş ve kasa verileri korunur.
- Önerilen APK adı: `VentoPOS-v4.1.1-build92-release.apk`
- Bu notlar yalnızca `2d9199b` / `414c507` sonrası gelişmeleri listeler; önceki Soft UI ve performans notlarını tekrar yazmaz.
