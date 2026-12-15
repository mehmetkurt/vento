# VentoPOS Sürüm Notları — 4.1.1+92 sonrası → 4.1.2 (build 93)

**Baseline pin:** VentoPOS **4.1.1 (build 92)** (önceki delta hedefi; saha SSOT hâlâ **4.0.0+90**)  
**Hedef sürüm:** VentoPOS **4.1.2 (build 93)**  
**Kapsam:** `docs/release-notes-after-4.1.0-91.md` dosyasında **yazılmamış** gelişmeler: Soft UI Overlok/Saçak ölçüleri (m²’den türetme), sipariş düzenlemede satırların ayrı kalması, güvenli APK derleme düzeltmeleri. Performans dalgası (`docs/release-notes-after-4.0.0-90.md`) ve sipariş kaydetme / rota sıra şablonları bu dosyada tekrar edilmez.  
**Tarih:** 15 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri — Soft UI ile sipariş / overlok giren ekipler; derleme maddeleri yalnızca paketleyenler için  

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Önceki not hedefi | **4.1.1+92** |
| Bu notların hedefi | **4.1.2+93** |
| Bugün `pubspec.yaml` + `AppInfoConstants` (ventoPOS `master` = `3d4a5ea`) | **4.0.0+90** |
| Saha SSOT (Mehmet, preferences) | **4.0.0+90** |

Bu dosya sürüm numarasını **değiştirmez**; 4.1.2+93 yalnızca hedef etikettir. Resmî pin hâlâ **4.0.0+90**’dır.

**Git aralığı (ürün):** ventoPOS `4ae1c6b` sonrası → `3d4a5ea` (overlok m² + satır ayrımı, #83)  
**Kod ucu (repo):** ventoPOS `origin/master` = `3d4a5ea`  
**Umbrella:** `906fe16` sonrası → `9d69c4e` (build JAVA_HOME / sürüm geri alma + submodule bump #167)

---

## Kısa özet

**4.1.2+93** iki operatör konusuna odaklanır:

1. **Overlok / Saçak** ölçüleri yalnızca **Birim m²** girildiğinde artık sabit 200×300’e düşmez; halı alanından şekil ve yön seçimine göre hesaplanır.
2. Sipariş **düzenlerken** Soft UI’de aynı hizmet için ayrı ayrı eklenen satırlar **birbirine karışmaz**; her satır kendi halinde kalır.

Yeni fiş, ödeme veya rota kuralı yok. Sürüm numarası bu belgeyle artırılmadı.

---

## Overlok / Saçak ölçüleri (Birim m²)

Soft UI ürün girişinde **Overlok** veya **Saçak** için yalnızca **Birim m²** verdiğinizde:

- En × Boy artık otomatik **200 × 300** olmaz.
- Ölçüler, girilen m² alanından **şekil** (dikdörtgen / kare / oval) ve **dikey–yatay** yön seçimine göre türetilir.
- Uygula / kaydet sonrası türetilen En × Boy sipariş satırında **kalır**.

Bu sayede etiket ve fiş ölçüleri, yalnızca m² girilen overlok/saçak satırlarında gerçek alana daha yakın olur.

---

## Sipariş düzenlemede Soft UI satır ayrımı

- Aynı hizmeti Soft UI’de **ayrı satırlar** olarak eklediyseniz, siparişi yeniden açıp düzenlediğinizde bu satırlar tek satırda **birleştirilmez**.
- Her satır kendi miktarı / ölçüleri / ek işlemleriyle ayrı düzenlenebilir.
- Yeni sipariş oluşturma akışı değişmez; düzeltme yalnızca **mevcut siparişi düzenleme** sırasında görülür.

---

## Bu sürümde kullanıcıya görünmeyenler (saha notuna yazmayın)

- Geliştirici `.gitignore` / Dart DevTools ayar dosyası (`4e0a0f4`) — saha etkisi yok.
- Güvenli release script (`build/vento-unified-safe-release.bat`):
  - Geçersiz `JAVA_HOME` / Flutter `jdk-dir` olduğunda geçerli bir JDK’ye düşer (`b4e95bd`).
  - Release çalışması **başarısız** veya **iptal** olursa `pubspec` / `AppInfoConstants` sürüm dosyalarını önceki haline **geri alır** (`ae7b14f`) — yarım kalmış sürüm pin’i saha paketinde kalmaz.
- Umbrella submodule bump (#167) yalnızca ventoPOS ucunu `3d4a5ea`’ya bağlar.

---

## Test ve derleme notu

- Commit’ler: ventoPOS `3d4a5ea` (#83); umbrella `b4e95bd`, `ae7b14f`, `9d69c4e` (#167).
- Bu notlar yazılırken **APK derlenmedi**, sürüm **artırılmadı**, imza / `applicationId` / lisans protokolü **değişmedi**.
- Saha paketi öncesi imzalı APK + `flutter test` doğrulaması ayrıca yapılmalıdır.

---

## Güncelleme notu

- Mevcut sürüm üzerine **doğrudan (in-place)** kurulabilir; bu aralıkta veri tabanı şeması değişmez.
- Android imza, `applicationId` ve Ed25519 lisans protokolü değişmez.
- Önerilen APK adı (hedef etiket): `VentoPOS-v4.1.2-build93-release.apk`
- Bu notlar yalnızca `4ae1c6b` / `906fe16` sonrası gelişmeleri listeler; önceki Soft UI, performans ve sipariş-kaydetme / rota-şablon notlarını tekrar yazmaz.
