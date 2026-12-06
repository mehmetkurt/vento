# VentoPOS Sürüm Notları — 4.0.0+90 sonrası → 4.1.0 (build 91)

**Baseline pin:** VentoPOS **4.0.0 (build 90)**  
**Hedef sürüm:** VentoPOS **4.1.0 (build 91)**  
**Kapsam:** Soft UI / 4.0.0 kümülatif notlarda olmayan **performans ve akış hızlandırma** gelişmeleri. Soft UI ürün girişi, iade seçici, overlok/DW ve m² yuvarlama bu dosyada yok.  
**Tarih:** 6 Aralık 2026 (Europe/Istanbul)  
**Kimler için:** Saha operatörleri — panel, borçlular, rota, kasa ve yedekleme kullanan ekipler  

### Sürüm pin doğrulama (uydurma yok)

| Kaynak | Sürüm |
| --- | --- |
| Baseline Soft UI field pin (`946fae8`) | **4.0.0+90** |
| Performans dalgası ucu (`2d9199b`, 90 pin’inin atası) | ürün kodu (sürüm etiketi o anda hâlâ Soft UI pin sürecindeydi) |
| Analyze temizliği (`a486953`) | kullanıcı yüzü yok; ardından tip yeniden **4.0.0+90** (`946fae8`) |
| Saha derlemesi / APK | **4.1.0+91** (`VentoPOS-v4.1.0-build91-release.apk`) |
| Saha SSOT (Mehmet, preferences) | **4.0.0+90** (bu notlar bir sonraki alan paketini anlatır) |

**Git aralığı (ürün):** Soft UI VEN-263 ucu `f953673` sonrası → `2d9199b` (yedekleme + kasa penceresi)  
**Kod ucu (repo):** ventoPOS `origin/master` = `946fae8` (**4.0.0+90** pin; performans commit’leri bu tipin içinde)  
**Umbrella:** `origin/main` submodule → `946fae8`

---

## Kısa özet

**4.1.0+91**, Soft UI **4.0.0+90** alan paketi üzerine yeni sipariş/ürün özelliği eklemez. Panel, borçlular, telefon eşleme, rota planı, Soft UI arama, kasa/gider ve yedekleme **daha hafif ve daha akıcı** çalışır; büyük listelerde takılma azalır.

---

## Panel, takip ve listeler

- Ana panel özetleri ve sipariş/takip listeleri daha az yükle yenilenir; kaydırma ve sekme geçişleri daha akıcıdır.
- Aynı anda tüm geçmişi çekmek yerine özet / dar kapsam kullanılır; yoğun günlerde kasma azalır.

---

## Borçlular ve telefon eşleme

- **Borçlular** listesi ve açık bakiye hesapları hızlandı.
- Cihaz rehberi / telefon numarası eşlemesi toplu sorgularla yapılır; müşteri ararken beklemeler kısalır.

---

## Soft UI arama (yalnızca akış)

- Soft UI katalog / sepet aramasında yazarken kısa bir gecikmeli yenileme vardır; her harfte ekranın titremesi azalır.
- Soft UI’nin kendisi (ürün kartı, sepet, iade seçici vb.) bu notta tekrar anlatılmaz.

---

## Rota ve dağıtım

- Rota planında yalnızca **rotadaki müşteriler** yüklenir; tüm müşteri defteri çekilmez.
- Eski geniş sipariş / servis talebi akışları sınırlandı; dağıtım ekranları daha hızlı açılır.

---

## Kasa, gider ve banka

- Kasa / gider izleme varsayılan olarak **bu takvim ayı** ile sınırlıdır (tüm geçmiş yerine).
- Kasa defteri ve banka raporları tarih aralıklı sorgu kullanır; açılış ve yenileme hafifler.
- Siparişe bağlı tahsilat hesapları sipariş kapsamıyla sınırlıdır.

---

## Yedekleme

- Yedek alırken yalnızca seçilen modüller ve sayfalı (parça parça) çağrı kaydı / kasa verisi yüklenir.
- Büyük yedeklerde «önce her şeyi yükle, sonra süz» davranışı kalkmıştır; yedekleme sırasında donma riski azalır.
- Mevcut `.vpbk` formatı ve banka / IBAN şablon kapsamı korunur.

---

## Fiş ve veri tabanı (arka plan)

- Silinmiş kayıt filtreleri ve fiş numarası üretimi daha hızlı / güvenli sorgulara geçti (şema **v39**, yerinde yükseltme).
- Operatör ekranında yeni düğme yoktur; güncelleme sonrası ilk açılışta migration sessizce uygulanır.

---

## Güncelleme notu

- **4.0.0+90** (veya Soft UI 4.0.0+89) üzerine **doğrudan (in-place)** kurulabilir.
- Android imza, `applicationId` ve Ed25519 lisans protokolü değişmez; lisans ve müşteri / sipariş / kasa verileri korunur.
- Önerilen APK adı: `VentoPOS-v4.1.0-build91-release.apk`
- Bu notlar **yalnızca Soft UI 4.0.0 kümülatifi dışında kalan performans dalgasını** listeler; Soft UI özelliklerini tekrar yazmaz.
