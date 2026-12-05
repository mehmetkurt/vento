# VentoPOS Sürüm Notları — 3.2.2+78 sonrası → 4.0.0 (build 89)

**Hedef sürüm:** VentoPOS **4.0.0 (build 89)**  
**Paket tipi:** Soft UI yerel (local-only) APK — `cursor/soft-ui-order-item-entry-fba8`  
**Kapsam:** Yalnızca saha baseline **3.2.2+78** sonrasındaki ürün değişiklikleri (eski notlara ekleme yok; bu dosya replace).  
**Tarih:** 4 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri, sipariş/ürün girişi, iade, etiket ve fason aktarımı yapan ekipler  

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Soft UI `pubspec.yaml` + `AppInfoConstants` (HEAD `6c8fb8c`) | **4.0.0+89** (bu notların hedefi; doğrulandı) |
| Soft UI önceki tip (`d6f7e54`) | `3.3.8-test+86` — 4.0.0 pin’inden hemen önce |
| `origin/master` pin | `3.2.1+73` (master pin alanı SSOT’undan geride; Soft UI master’dan ileri) |
| Saha SSOT (Mehmet, preferences) | **3.2.2+78** |

**Kod ucu (Soft UI):** ventoPOS `6c8fb8c` (özellik ucu `d6f7e54` + sürüm pin) · merge-base master `95e9072`  
**Master’da olup Soft UI’da olmayan:** yok (Soft UI, master ucunun üzerine kuruludur).  
**Soft UI’da olup master’da olmayan:** Soft UI sipariş ürün girişi + iade son-3 seçici + overlok/DW saha düzeltmeleri (aşağıda ayrı bölüm).

---

## Kısa özet

**4.0.0+89** Soft UI yerel APK’sı, saha **3.2.2+78** üzerine kurulur. Siparişe ürün ekleme tam ekran Soft UI akışına geçer; sepet, ek işlemler (Overlok / Saçak / Çift Yıkama) ve ekstra hizmetler canlı görünür. İade siparişlerinde katalog yerine müşterinin **son 3 siparişindeki ürünlerden** seçim yapılır (**0 TL**). Overlok/Saçak kenar ve mt kuralları, sepet hiyerarşisi ve Çift Yıkama fiyatı düzeltilir. Master’dan gelen üst bar standardı, ek işlem adet sayımı, termal etiket talimatları ve yedekleme sertleştirmesi de bu pakette vardır.

---

## Soft UI — yalnızca bu local APK’da (master’da yok)

### Siparişe ürün / hizmet ekleme (Soft UI)

- Sipariş formunda ürün ekleme **tam ekran Soft UI** ekranına taşındı (eski dar kart/akış yerine).
- Katalog kartında **Adet** ve **Birim (m²)** adımları, fiyat kırılımı ve **«Sepete Ekle»** tek bakışta.
- Canlı **sepet** FAB ile eklenen satırlar hemen görünür; düzenleme tek ürün sayfasından yapılır.
- **Adet > 1** iken Overlok / Saçak / Çift Yıkama (Ek İşlemler) kartta gizlenir; yanlış kenar seçimi temizlenir.

### Ek işlemler, etiket ve WhatsApp

- Sepette Extra Hizmet + Overlok / Saçak / Çift Yıkama rozetleri görünür.
- WhatsApp şablonuna **`{ek_islemler}`** alanı eklendi (varsayılan şablonda da).
- Etiket tasarımında **Ek İşlemler** ve **Extra Hizmetler** ayrı chip olarak ayrıldı.

### Overlok / Saçak / Çift Yıkama kuralları (VEN-261)

- Overlok / Saçak ölçüleri halının **En × Boy** alanına kilitlenir; **1–4 kenar** seçilebilir (**4 Kenar** dahil).
- Kenar mt’si için yapay m² tavanı kaldırıldı; birim TL yalnızca kilitli alan kadar sınırlanır.
- Sepette Overlok / Saçak satırları ana ürünün **altında hiyerarşik** görünür; düzenleme ana üründen açılır.
- **Çift Yıkama** katalog fiyatı kart / düzenleme / sepet toplamına eklenir; kayıtta Adet × Birim ölçüsü doğru yazılır.

### İade: son 3 siparişten ürün seçimi (VEN-259)

- Garanti / iade siparişinde Soft UI hizmet kataloğu açılmaz.
- Bunun yerine müşterinin **son 3 standart siparişindeki** fiziksel ürünlerden seçim yapılır.
- Seçilen satırlar **0 TL**; müşteriye ücret yazılmaz; kalite / iade raporlarına yansır.
- İade satırlarında Soft UI düzenleme kapalıdır (yanlış ücret / ölçü değişimi engellenir).

### Fason — Çift Yıkama borç anahtarı

- Fason oturumunda **«Çift Yıkama Dahil Et»** anahtarı (varsayılan kapalı, kaydedilmez).
- Kapalıyken çift yıkama fason borcuna yazılmaz; açıkken dahil edilir (iade dahil etme mantığına benzer).

---

## Soft UI paketinde de var — master’da da var (3.2.2+78 sonrası)

> Bu maddeler `origin/master` ucunda da durur; Soft UI local APK master üzerine kurulduğu için **4.0.0+89** paketinde gelir. Ayrı Soft UI özelliği değildir.

### Üst bar ve okunabilirlik

- Uygulama genelinde üst bar rengi, yazı tipi ve beyaz kontrast standardı.
- Alt pencerelerde çift tutamak temizliği; form kaydet düğmeleri alt sabit alana hizalandı.

### Adet / parça sayımı

- Overlok / Saçak ve mt ek işlem satırları **fiziksel adet** sayılmaz (etiket `/1`, fason adedi, araç yükü, kısmi teslim aynı kural).
- Fiyat ve müşteri kalem listesinde görünmeye devam eder.

### Termal etiket talimatları

- Overlok, Saçak ve Extra Hizmetler siparişte girildiği gibi **atölye etiketine** basılır.

### Yedekleme / veritabanı güvenliği

- Şifreli `.vpbk` yedekte banka hesapları ve IBAN şablonu eksiksiz taşınır (banka backup düzeltmesi).
- Drift şema yükseltme, kısmi geri yükleme ve senkron güvenliği sertleştirildi (saha verisi kaybına karşı).

---

## Master’da olup Soft UI’da olmayan

Yok. Soft UI dalı master ucundan (`95e9072`) dallanır; master’da Soft UI’ya gelmemiş commit yoktur.

---

## Güncelleme notu

- Mevcut saha **3.2.2+78** (veya ara test APK’ları) üzerine **doğrudan (in-place)** kurulabilir.
- Android imza, uygulama kimliği ve Ed25519 lisans protokolü değişmez; **lisans ve mevcut müşteri / sipariş / kasa verileri korunur**.
- Bu paket **Soft UI local APK**dır; Mehmet onayına kadar push / PR / master birleştirme yok.
- Önerilen APK adı: `VentoPOS-v4.0.0-build89-release.apk` (derleme çıktısına göre).
- Bu notlar **yalnızca 3.2.2+78 sonrası** gelişmeleri listeler; banka modülü (3.2.2+78 içinde kalan) buraya tekrar yazılmadı.
