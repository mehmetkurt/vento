# VentoPOS Sürüm Notları — 3.2.2+78 sonrası → 4.0.0 (build 89)

**Hedef sürüm:** VentoPOS **4.0.0 (build 89)**  
**Paket tipi:** Soft UI sipariş ürün girişi — `origin/master` / umbrella `origin/main` saha paketi (2026-12-06 merge; feature branch kapalı)  
**Kapsam:** Yalnızca saha baseline **3.2.2+78** sonrasındaki ürün değişiklikleri (eski notlara ekleme yok; bu dosya replace).  
**Tarih:** 6 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri, sipariş/ürün girişi, iade, etiket ve fason aktarımı yapan ekipler  

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| `origin/master` `pubspec.yaml` + `AppInfoConstants` (HEAD `f953673`) | **4.0.0+89** (doğrulandı; çelişki yok) |
| Soft UI sürüm pin commit (`6c8fb8c`) | **4.0.0+89** |
| Soft UI pin öncesi tip (`d6f7e54`) | `3.3.8-test+86` |
| Saha SSOT (Mehmet, preferences) | **3.2.2+78** (mevcut alan; 4.0.0 henüz field SSOT olarak pinlenmedi) |

**Kod ucu:** ventoPOS `origin/master` = `f953673` · umbrella Soft UI merge = `843c43c` (submodule `f953673`)  
**Kapsanan iş:** Soft UI sipariş ürün girişi + iade son-3 seçici + overlok/DW + m² yuvarlama (VEN-253 / 259 / 261 / 263) ve 3.2.2+78 sonrası master düzeltmeleri.

---

## Kısa özet

**4.0.0+89**, saha **3.2.2+78** üzerine kurulur. Siparişe ürün ekleme tam ekran Soft UI akışına geçer; sepet, ek işlemler (Overlok / Saçak / Çift Yıkama) ve ekstra hizmetler canlı görünür. İade siparişlerinde katalog yerine müşterinin **son 3 siparişindeki ürünlerden** seçim yapılır (**0 TL**). Overlok/Saçak kenar ve mt kuralları, sepet hiyerarşisi ve Çift Yıkama fiyatı düzeltilir. **Ayarlar → Sipariş** altında m² küsürat yuvarlama seçilebilir. Üst bar standardı, ek işlem adet sayımı, termal etiket talimatları ve yedekleme sertleştirmesi de bu pakette vardır.

---

## Siparişe ürün / hizmet ekleme (Soft UI)

- Sipariş formunda ürün ekleme **tam ekran Soft UI** ekranına taşındı (eski dar kart/akış yerine).
- Katalog kartında **Adet** ve **Birim (m²)** adımları, fiyat kırılımı ve **«Sepete Ekle»** tek bakışta.
- Canlı **sepet** FAB ile eklenen satırlar hemen görünür; düzenleme tek ürün sayfasından yapılır.
- **Adet > 1** iken Overlok / Saçak / Çift Yıkama (Ek İşlemler) kartta gizlenir; yanlış kenar seçimi temizlenir.

---

## Ek işlemler, etiket ve WhatsApp

- Sepette Extra Hizmet + Overlok / Saçak / Çift Yıkama rozetleri görünür.
- WhatsApp şablonuna **`{ek_islemler}`** alanı eklendi (varsayılan şablonda da).
- Etiket tasarımında **Ek İşlemler** ve **Extra Hizmetler** ayrı chip olarak ayrıldı.

---

## Overlok / Saçak / Çift Yıkama kuralları (VEN-261)

- Overlok / Saçak ölçüleri halının **En × Boy** alanına kilitlenir; **1–4 kenar** seçilebilir (**4 Kenar** dahil).
- Kenar mt’si için yapay m² tavanı kaldırıldı; birim TL yalnızca kilitli alan kadar sınırlanır.
- Sepette Overlok / Saçak satırları ana ürünün **altında hiyerarşik** görünür; düzenleme ana üründen açılır.
- **Çift Yıkama** katalog fiyatı kart / düzenleme / sepet toplamına eklenir; kayıtta Adet × Birim ölçüsü doğru yazılır.

---

## İade: son 3 siparişten ürün seçimi (VEN-259)

- Garanti / iade siparişinde Soft UI hizmet kataloğu açılmaz.
- Bunun yerine müşterinin **son 3 standart siparişindeki** fiziksel ürünlerden seçim yapılır.
- Seçilen satırlar **0 TL**; müşteriye ücret yazılmaz; kalite / iade raporlarına yansır.
- İade satırlarında Soft UI düzenleme kapalıdır (yanlış ücret / ölçü değişimi engellenir).

---

## m² küsürat yuvarlama (VEN-263)

- **Ayarlar → Sipariş** altında **«m² Küsürat Yuvarlama»** seçeneği.
- Hizmet eklerken En×Boy sonucu ve Birim m² alanındaki küsüratın nasıl yuvarlanacağını belirler.
- Seçenekler: **0,5 kuralı (varsayılan)** · **Her zaman yukarı** · **Her zaman aşağı** · **Aynı kalsın**.

---

## Fason — Çift Yıkama borç anahtarı

- Fason oturumunda **«Çift Yıkama Dahil Et»** anahtarı (varsayılan kapalı, kaydedilmez).
- Kapalıyken çift yıkama fason borcuna yazılmaz; açıkken dahil edilir (iade dahil etme mantığına benzer).

---

## Üst bar ve okunabilirlik

- Uygulama genelinde üst bar rengi, yazı tipi ve beyaz kontrast standardı.
- Alt pencerelerde çift tutamak temizliği; form kaydet düğmeleri alt sabit alana hizalandı.

---

## Adet / parça sayımı

- Overlok / Saçak ve mt ek işlem satırları **fiziksel adet** sayılmaz (etiket `/1`, fason adedi, araç yükü, kısmi teslim aynı kural).
- Fiyat ve müşteri kalem listesinde görünmeye devam eder.

---

## Termal etiket talimatları

- Overlok, Saçak ve Extra Hizmetler siparişte girildiği gibi **atölye etiketine** basılır.

---

## Yedekleme / veritabanı güvenliği

- Şifreli `.vpbk` yedekte banka hesapları ve IBAN şablonu eksiksiz taşınır (banka backup düzeltmesi).
- Drift şema yükseltme, kısmi geri yükleme ve senkron güvenliği sertleştirildi (saha verisi kaybına karşı).

---

## Güncelleme notu

- Mevcut saha **3.2.2+78** (veya ara test APK’ları) üzerine **doğrudan (in-place)** kurulabilir.
- Android imza, uygulama kimliği ve Ed25519 lisans protokolü değişmez; **lisans ve mevcut müşteri / sipariş / kasa verileri korunur**.
- Soft UI artık **master/main saha paketi**dir; ayrı feature branch yoktur.
- Önerilen APK adı: `VentoPOS-v4.0.0-build89-release.apk` (derleme çıktısına göre).
- Bu notlar **yalnızca 3.2.2+78 sonrası** gelişmeleri listeler; banka modülü (3.2.2+78 içinde kalan) buraya tekrar yazılmadı.
