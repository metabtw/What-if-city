# Yayın kontrol listesi

## Bu derlemede doğrulananlar

- [x] Godot Compatibility projesi, ikonu ve splash görseli
- [x] Beş şehir ve 20 görev için otomatik test
- [x] Seed olay tekrarı, araç takip boşluğu ve kayıt kurtarma
- [x] Web derlemesi ve 9:16 video akışı
- [x] Android ve iOS export ön ayarları
- [x] İlk mağaza metinleri ve yasal taslaklar

## Mağaza başvurusundan önce

- [ ] Godot export templates, Android SDK 36, yayın anahtarı ve Play App Signing yapılandır.
- [ ] Xcode 26+ ve iOS 26+ SDK ile imzalı iOS derlemesi al. Team ID, dağıtım sertifikası ve App Store Connect kaydını ekle.
- [ ] Play Billing Library 8+ ve StoreKit 2 adaptörlerini bağla. Tek seferlik ürünü iki mağazada tanımla. Satın alma, bekleme, iptal, geri yükleme ve iade testlerini çalıştır.
- [ ] 16 KB Android sayfa boyutu, Play Data safety ve Apple App Privacy beyanlarını gerçek paketle doğrula.
- [ ] Native MP4 çekim ve OS paylaşımını gerçek Android ve iOS cihazlarında test et.
- [ ] 500 aktif araçla hedef FPS, bellek ve arka plan davranışını ölç.
- [ ] Mağaza ikonlarını, cihaz sınıflarına uygun ekran görüntülerini, destek adresini, yaş derecesini ve gizlilik URL’sini yüklemeye hazırla.
- [ ] Play internal testing ve TestFlight dağıtımlarını tamamla. Kritik ve yüksek öncelikli hataları kapat.

11 Aralık 2026’da resmi kaynaklardan doğrulanan gereksinimler Android’de API 36 ve Billing Library 8+, iOS’ta Xcode 26+ ile iOS 26+ SDK, ayrıca geri yüklenebilir satın almalara geri yükleme akışı. Konsol ve imzalı paket doğrulaması yayın öncesine açık.

- [Google Play hedef API](https://support.google.com/googleplay/android-developer/answer/11926878)
- [Play Billing sürüm takvimi](https://developer.android.com/google/play/billing/deprecation-faq)
- [Apple başvuru gereksinimleri](https://developer.apple.com/news/upcoming-requirements/)
- [Apple App Review kuralları](https://developer.apple.com/app-store/review/guidelines/)
- [Apple ekran görüntüsü ölçüleri](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications)
