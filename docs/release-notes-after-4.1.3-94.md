# VentoPOS Sürüm Notları — 4.1.3+94 sonrası → 4.1.4 (build 95)

**Baseline pin:** VentoPOS **4.1.3 (build 94)** (önceki delta hedefi; saha SSOT hâlâ **4.0.0+90**)  
**Hedef sürüm:** VentoPOS **4.1.4 (build 95)**  
**Kapsam:** `docs/release-notes-after-4.1.2-93.md` dosyasında **yazılmamış** `develop` gelişmeleri: Soft UI Overlok/Saçak ana satıra bağlama + metre TL yukarı yuvarlama (VEN-295), etiket/fişte `OVERLOK` işareti (VEN-296), WhatsApp şablonlarında ana–alt satır (VEN-297), Soft UI analyze lint (VEN-298). Önceki notlardaki çoklu marka, Soft UI düzenleme kaydı, PowerSync A–G ve overlok m² türetme bu dosyada tekrar edilmez.  
**Tarih:** 15 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri — Soft UI ile Overlok/Saçak giren, etiket basan ve WhatsApp fiş gönderen ekipler  
**Dal:** Yalnızca **`develop`** — `master`/`main`’e yükseltme yok

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Önceki not hedefi | **4.1.3+94** |
| Bu notların hedefi | **4.1.4+95** |
| Bugün `pubspec.yaml` + `AppInfoConstants` (ventoPOS `develop` = `0485dba`) | **4.0.0+90** |
| Saha SSOT (Mehmet, preferences) | **4.0.0+90** |

Bu dosya sürüm numarasını **değiştirmez**; 4.1.4+95 yalnızca hedef etikettir. Resmî pin hâlâ **4.0.0+90**’dır. (Çalışma ağacında commit edilmemiş `4.1.1+96` denemesi varsa yok sayılır; tip commit **4.0.0+90**.)

**Git aralığı (ürün):** ventoPOS `cd0ad2d` sonrası → `0485dba`  
**Kod ucu (repo):** ventoPOS `develop` = `0485dba`  
**Umbrella:** `65c022e` sonrası → `6db8ab1` (parent binding #176, label #177, WA templates #178, analyze #179)

---

## Kısa özet

**4.1.4+95** dört operatör konusuna odaklanır:

1. **Overlok ana satıra bağlı** — Overlok/Saçak artık tüm siparişte tek birleşik satır değil; her halı satırının kendi ek işlemi olarak kalır. Metre hesabından gelen tutarlar **bir üst 10 TL’ye** yuvarlanır (ör. 877 → 880).
2. **Etikette OVERLOK** — Halı stickeri ve müşteri ESC/POS fişinde overloklu (ve saçaklı) ana satırlar açıkça işaretlenir.
3. **WhatsApp ana–alt satır** — Şablonlardaki hizmet listesi Soft UI bağını yansıtır; Overlok/Saçak ana halının altında görünür.
4. Analyze lint düzeltmesi saha ekranını değiştirmez (yalnızca derleme hattı).

Yeni fiş veya ödeme kuralı yok. Sürüm numarası bu belgeyle artırılmadı.

---

## Soft UI — Overlok/Saçak ana satıra bağlama + TL yuvarlama (VEN-295)

- Soft UI hizmet detayında Overlok, Saçak ve benzeri kenar işlemleri **ana ürün satırına bağlanır**; aynı tipteki ek işlemler tüm siparişte tek satırda toplanmaz.
- Bir halının overlokunu değiştirmek yalnızca **o halının** ek işlemini günceller; diğer halıların overloku etkilenmez.
- Metre üzerinden hesaplanan Overlok/Saçak tutarı **yukarı**, bir sonraki **10 TL** basamağına yuvarlanır (örnek: `877 TL → 880 TL`; tam 10’luklar aynı kalır: `870 → 870`).
- Sipariş **kopyalanırken** ana–alt bağlantılar yeni satır kimliklerine taşınır; kopyada overlok yanlış satıra yapışmaz.
- En×Boy metreleri eksikken kaydetmek, bağlı ve ücretlendirilmiş Overlok/Saçak satırlarını silmez.

---

## Etiket / ESC-POS — OVERLOK işareti (VEN-296)

Ana satıra bağlı Overlok/Saçak sonrası termal çıktılar:

| Yüzey | Davranış |
| --- | --- |
| Halı stickeri | `HALI: 1/N` → overlok varsa `HALI: 1/N · OVERLOK` (saçak varsa `· SAÇAK`) |
| ESC/POS ana satır | Hizmet adının yanında `[OVERLOK]` / `[SAÇAK]` |
| ESC/POS ek not | Ham `[Parent:]` / `[Halı:]` etiketleri müşteriye gitmez; insan okunur `Kenarlar: …` kalır |

Hangi halının overlok istediği atölyede stickerdan okunabilir.

---

## WhatsApp — ana–alt satır şablonları (VEN-297)

- `{hizmet_detay}` / `{hizmet_kalemleri}` bloklarında Soft UI ile bağlanmış Overlok/Saçak, ana halının **altında** (`↳`) listelenir.
- `{ek_islemler}` bloğunda ilişki `ana → alt` biçiminde gösterilir.
- Varsayılan ve özel/çift aşamalı şablonlar bu token’ları kullandığı sürece aynı hiyerarşiyi alır.
- Eski, bağlanmamış (düz) ek işlem satırları önceki gibi tek satır bullet olarak kalır.

---

## Bu sürümde kullanıcıya görünmeyenler (saha notuna yazmayın)

- Soft UI analyze lint: `prefer_final_locals` / `const` constructor bilgi uyarıları (`0485dba`, umbrella #179) — yalnızca `flutter analyze` / pos-analyze yeşili; operatör ekranı yok.
- Dahili `[Parent:]` / `[Halı:]` makine etiketleri (müşteri metnine yazılmaz).
- Umbrella submodule bump’ları (#176–#179).

---

## Test ve derleme notu

- Commit’ler (ventoPOS): `0bc1d49` / `9845110` / `d39a1d7` (parent binding + round-up + copy remap), `f05472f` (label OVERLOK), `ca9c546` (WA parent–child), `0485dba` (analyze).
- Umbrella: `05de131` / `7c78f10` (#176), `24aba15` (#177), `ff2548a` (#178), `6db8ab1` (#179).
- Doğrulama (VEN-298 anı): `flutter analyze` temiz; `flutter test` **1497** yeşil.
- Bu notlar yazılırken **APK derlenmedi**, sürüm **artırılmadı**, imza / `applicationId` / lisans protokolü **değişmedi**.
- Saha paketi öncesi imzalı APK + `flutter test` doğrulaması ayrıca yapılmalıdır.
- Bu delta **`develop`** üzerindedir; `master`/`main`’e birleştirilmedi.

---

## Güncelleme notu

- Mevcut sürüm üzerine **doğrudan (in-place)** kurulabilir; yeni Drift şema migration’ı yoktur (v40 önceki deltada).
- Android imza, `applicationId` ve Ed25519 lisans protokolü değişmez.
- Önerilen APK adı (hedef etiket): `VentoPOS-v4.1.4-build95-release.apk`
- Bu notlar yalnızca `cd0ad2d` / `65c022e` sonrası gelişmeleri listeler; önceki çoklu marka, PowerSync A–G, Soft UI düzenleme kaydı ve overlok-m² notlarını tekrar yazmaz.
