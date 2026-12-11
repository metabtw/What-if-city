# Teknik mimari

## Çalışma zamanı

- `world/cities.gd` kent topolojisini, girişleri ve seed’leri sağlar.
- `simulation/traffic` yönlü yol grafiğini ve A* erişimini kurar. Hedef düğüm ağırlıkları her 20 adımda kuyruk yoğunluğuyla değişir. Kapalı yönler grafikten çıkarılır. Mevcut araç kapalı yoldan çıkabilir ve kapalı bir sonraki kesitten önce yeniden rota arar.
- `simulation/agents` araç durumunu tutar. Kullanılmış araçlar havuza döner. Her adımda şerit kovaları ilerlemeye göre önden arkaya sıralanır. Araç hızlanır veya frenler ve öndeki araca asgari boşluk bırakır.
- Kavşak erişimi sinyal fazına, çıkış şeridi boşluğuna ve tek geçiş rezervasyonuna bağlıdır. Model, yön başına tek şerit ve basit geçiş önceliği kullanır.
- `world/city_view.gd` statik sanatı, TileMapLayer zeminini ve hareketli araç çizimini ayırır. Harita seçimi 32 piksel uzamsal kovalarla yol adaylarını arar. Çizim araç konumunu iki simülasyon adımı arasında yumuşatır.
- `replay/experiment_run.gd` şehri, seed’i, ilk kuralları, ısınma süresini ve adım numaralı olayları taşır. Simülasyonun koşu hızı seed sırasını değiştirmez.
- `core/local_store.gd` sürümlü JSON’u geçici dosyadan ana kayda taşır ve geçerli ana kaydın bir yedeğini korur. Kayıt açarken koşu seed ve olaylardan kurulur. Uzun koşularda yükleme maliyeti adım sayısıyla artar.
- Navigasyon ve render, `ui` içinde kalır. Faz 2’nin şehir düzenleyicisi ileride alternatif topoloji kaynağı sağlayabilir. Faz 3 yeni agent ve ölçüm türlerini aynı sabit adım modeline ekleyebilir.

## Mobil native hizmet sözleşmesi

Godot mobil sürümü `WhatIfNative` adlı bir singleton arar. Sözleşme `monetization/platform_bridge.gd` ve cinematic akışından çağrılır.

| Metot | Beklenen davranış |
| --- | --- |
| `has_verified_entitlement(product_id): bool` | Platformca doğrulanmış, iptal edilmemiş hak. Önceden doğrulanmış hak çevrimdışı güvenli depodan okunabilir |
| `purchase(product_id)` | Platform IAP akışını aç, tamamlanan işlemi doğrula, gerekiyorsa acknowledge et |
| `restore_purchases(product_id)` | İlgili mağazadan aktif hakları geri yükle |
| `share_text(text)` | Sistem paylaşım menüsünü aç |
| `start_portrait_capture(width, height): bool` | Ekranın merkezindeki 9:16 kompozisyonu kaydetmeye başla |
| `stop_portrait_capture(): bool` | Video dosyasını tamamla, başarı durumunda geçici paylaşım dosyası hazırla |
| `share_last_video()` | Geçici MP4 dosyasını sistem menüsüyle paylaş |

Android adaptörü için Play Billing v8+, MediaCodec/MediaMuxer ve FileProvider. iOS adaptörü için StoreKit 2, AVAssetWriter ve UIActivityViewController. Render tamponunu app dışındaki içerik yerine oyun kompozisyonundan besle. Arka plana geçişte kaydı sonlandır, kısmi dosyayı temizle ve paylaşılan dosya yaşam döngüsünü yönet. Ürün kimliği `whatif_city_premium`. İptal, bekleyen ödeme ve doğrulama hatası hak oluşturmaz. Sözleşme mevcut, native adaptörler yayın iş listesinde.

Web dışa aktarma MediaRecorder ile 720×1280 tuvale çizer. Destek varsa H.264 MP4, aksi halde WebM. Web Share API uygun değilse dosya indirilir.
