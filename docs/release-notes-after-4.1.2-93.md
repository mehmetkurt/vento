# VentoPOS Sürüm Notları — 4.1.2+93 sonrası → 4.1.3 (build 94)

**Baseline pin:** VentoPOS **4.1.2 (build 93)** (önceki delta hedefi; saha SSOT hâlâ **4.0.0+90**)  
**Hedef sürüm:** VentoPOS **4.1.3 (build 94)**  
**Kapsam:** `docs/release-notes-after-4.1.1-92.md` dosyasında **yazılmamış** `develop` gelişmeleri: çoklu marka (Gmail/WhatsApp/sipariş sahipliği), Soft UI Overlok düzenleme kaydı, PowerSync A–G (şema v40 + Soft UI senkron/yedek), analyze lint temizliği. Önceki notlardaki overlok m² türetme, satır ayrımı, sipariş kaydetme hızı ve rota sıra şablonları bu dosyada tekrar edilmez.  
**Tarih:** 15 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri — birden fazla marka / WhatsApp hesabı kullanan, Soft UI ile overlok giren ve cihazlar arası senkron çalışan ekipler  
**Dal:** Yalnızca **`develop`** — `master`/`main`’e yükseltme yok

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Önceki not hedefi | **4.1.2+93** |
| Bu notların hedefi | **4.1.3+94** |
| Bugün `pubspec.yaml` + `AppInfoConstants` (ventoPOS `develop` = `cd0ad2d`) | **4.0.0+90** |
| Saha SSOT (Mehmet, preferences) | **4.0.0+90** |

Bu dosya sürüm numarasını **değiştirmez**; 4.1.3+94 yalnızca hedef etikettir. Resmî pin hâlâ **4.0.0+90**’dır.

**Git aralığı (ürün):** ventoPOS `3d4a5ea` sonrası → `cd0ad2d`  
**Kod ucu (repo):** ventoPOS `develop` = `cd0ad2d`  
**Umbrella:** `57bf936` sonrası → `b00394e` (multi-brand #169, overlok edit #170, PowerSync A–G land, analyze bump)

---

## Kısa özet

**4.1.3+94** dört operatör konusuna odaklanır:

1. **Çoklu marka** — müşteri markası, rehber senkron önek/sonek, WhatsApp’ta marka imzası ve seçilen WhatsApp uygulamasının korunması; sipariş markası müşteri markasıyla uyumlu olmalı.
2. **Soft UI Overlok düzenleme** — «Ürünü Düzenle» içinde Overlok/Saçak/ek işlemler artık «Ürünü kaydet» ile gerçekten siparişe yazılır.
3. **PowerSync A–G** — marka alanlarının senkronu, Soft UI En×Boy ölçülerinin cihazlar arası kalması, sipariş kaydı sonrası listenin daha tutarlı güncellenmesi, marka/WhatsApp tercihlerinin yedeğe girmesi.
4. Analyze lint düzeltmesi saha ekranını değiştirmez (yalnızca derleme hattı).

Yeni fiş veya ödeme kuralı yok. Sürüm numarası bu belgeyle artırılmadı.

---

## Çoklu marka (Gmail senkron, WhatsApp, sipariş sahipliği)

- Müşteri kartında **«Müşteri Markası»** seçilir; müşteri artık bir markaya bağlanır.
- **Marka Yönetimi** formunda **«Rehber Öneki»** / **«Rehber Soneki»** alanları vardır. Gmail / cihaz rehberi senkronu markaya özel önek–sonek ile ayrılır; markalar birbirinin rehberine karışmaz.
- WhatsApp şablonlarındaki **`{firma}`** imzası, siparişin / müşterinin markasına göre doldurulur (yanlış marka adı gitmez).
- WhatsApp gönderiminde seçtiğiniz uygulama (kişisel / Business / klon) **birincil uygulamaya geri düşmeden** açılır; «Bir Daha Sorma» tercihi marka/global tercihlerle birlikte hatırlanır.
- Sipariş markası müşteri markasıyla **uyuşmuyorsa** kayıt engellenir: *«Sipariş markası … müşterinin markası … ile uyuşmuyor. Müşteri markasını kullanın veya müşteriyi düzeltin.»*

---

## Soft UI — Overlok / Saçak düzenlemede kayıt

- Soft UI katalogda **«Ürünü Düzenle»** açıp Overlok, Saçak veya ek işlem eklediğinizde / değiştirdiğinizde, alttaki tek düğme **«Ürünü kaydet»** bu seçimleri sipariş satırına **yazar**.
- Ürün alanındaki ayrı «Kaydet» gizlenir; tek kayıt noktası sheet altındaki **«Ürünü kaydet»**’tir.
- Önceki nottaki m²’den En×Boy türetme davranışı aynı kalır; bu düzeltme yalnızca **düzenleme sheet’inden kaydetme** yolunu kapatır.

---

## PowerSync A–G (senkron, Soft UI ölçü, yedek)

Saha etkisi özeti (A–G teknik etiketleri operatöre gösterilmez):

- **Marka senkronu (A–B):** Müşteri `brand_id` ve marka rehber önek/sonek alanları şema **v40** ile senkronlanır. Markası boş kalan müşteriler varsayılan markaya bağlanır; güncelleme sonrası ilk açılışta migration sessizce uygulanır.
- **Soft UI En×Boy (D):** Soft UI’de girilen En × Boy ölçüleri senkron notuna yazılır; başka cihazda / yeniden açılışta ölçü kaybolmaz.
- **Sipariş kaydı sonrası liste (E):** Sipariş kaydettikten sonra takip listesi ve kasa özeti daha tutarlı birleşir; eski sürümün üzerine yazma / titreme riski azalır.
- **Yedek (F):** Seçili marka ve WhatsApp açılış tercihleri yedeğe dahildir; geri yüklemede korunur. Eski yedekler (bu alanları içermeyen) sorunsuz açılır.
- **Eski Soft UI derlemesi (G):** Sunucu tarafında Soft UI için asgari build eşiği vardır (saha pin **90**). Çok eski Soft UI paketleri senkronu reddedebilir; güncel `develop` / hedef **4.1.3+94** paketi bu eşiğin üzerindedir.

---

## Bu sürümde kullanıcıya görünmeyenler (saha notuna yazmayın)

- PowerSync host DDL / `sync_rules` hizalama belgeleri ve alignment testleri (A–B).
- Gateway LWW / JSONB / `X-VentoPOS-Build` başlıkları (C/G) — operatör düğmesi yok.
- Analyze lint: PowerSync v40 SQL fixture’da `const` düzeltmesi (`cd0ad2d`) — yalnızca `flutter analyze` / pos-analyze yeşili.
- Umbrella submodule bump’ları (#169, #170, PowerSync land, analyze bump).

---

## Test ve derleme notu

- Commit’ler (ventoPOS): `3f9c4d5` (multi-brand #84), `015bf07` (overlok edit #85), `739f1d2` / `c391c46` / `8a6e4ab` (PowerSync A–G), `cd0ad2d` (analyze).
- Umbrella: `1ce16cf` / `fb8eaa2`, `a6e3727` / `0f1cdc0`, `de31002`, `b00394e`.
- Bu notlar yazılırken **APK derlenmedi**, sürüm **artırılmadı**, imza / `applicationId` / lisans protokolü **değişmedi**.
- Saha paketi öncesi imzalı APK + `flutter test` doğrulaması ayrıca yapılmalıdır.
- Bu delta **`develop`** üzerindedir; `master`/`main`’e birleştirilmedi.

---

## Güncelleme notu

- Mevcut sürüm üzerine **doğrudan (in-place)** kurulabilir; şema **v40** migration’ı ilk açılışta uygulanır (marka alanları + gerekirse varsayılan marka backfill).
- Android imza, `applicationId` ve Ed25519 lisans protokolü değişmez.
- Önerilen APK adı (hedef etiket): `VentoPOS-v4.1.3-build94-release.apk`
- Bu notlar yalnızca `3d4a5ea` / `57bf936` sonrası gelişmeleri listeler; önceki Soft UI, performans, sipariş-kaydetme, rota-şablon ve overlok-m² notlarını tekrar yazmaz.
