# WhatIf City

**Change the rules. Watch what happens.**

WhatIf City, mevcut bir minyatür şehrin trafik kurallarıyla deney yapabileceğiniz portre odaklı bir Godot oyunu. Varsayılan dil İngilizce. Menüden Türkçeye geçebilirsiniz. Trafik ölçümleri oyun modelini tanımlar.

## Çalıştırma

Godot 4.7.2 stable ile geliştirildi ve test edildi. Proje Compatibility renderer kullanır.

```bash
godot --editor --path .
```

F6 yerine F5 ile ana sahneyi başlatın. Oyun Small Town serbest oyununda açılır. Kavşağa dokunarak ışığını değiştirin. Yolun ortasına dokunarak yönü veya erişimi değiştirin. Deneyler sekmesi aynı şehir ve seed ile iki 90 saniyelik koşuyu ölçer. Arşiv, kaydedilen koşuyu devam ettirir veya zaman çizelgesinden yeniden oynatır.

## Test ve tarayıcı derlemesi

```bash
godot --headless --editor --import --quit
godot --headless --quit-after 60
godot --headless --script res://tests/simulation_test.gd
./platform/build_web.sh
python3 -m http.server 3000 --directory build/web
```

Web derlemesi, ilgili Godot Web export şablonunu ve Python 3’ü kullanır. Video kaydı, tarayıcı desteğine göre H.264 MP4 veya WebM üretir. Web Share dosya paylaşımını destekleyen tarayıcılarda sistem paylaşımı açılır. Diğer tarayıcılarda klip indirilir.

## Bu derlemenin kapsamı

Beş şehir ve yirmi görev oyun verisinde tanımlı ve otomatik testten geçiyor. Ücretsiz erişim Small Town, Downtown ve sekiz görevi kapsar. Diğer içerikler doğrulanmış Premium hakkı gerektirir. Android ve iOS için dışa aktarma ön ayarları ve native hizmet sözleşmesi vardır. Mağaza hesabı, ödeme adaptörleri, cihaz yakalama adaptörleri, imzalı sürümler ve cihaz betası bekliyor.

- [Faz 1 ilerleme tablosu](docs/PHASE_1_TASKS.md)
- [Mimari ve platform sözleşmesi](docs/TECHNICAL_ARCHITECTURE.md)
- [Yayın kontrol listesi](docs/RELEASE_CHECKLIST.md)
