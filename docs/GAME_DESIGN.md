# Oyun tasarımı

## Oyuncu döngüsü

Şehri aç, bir kuralı değiştir, hareketi gözlemle, ölçümleri karşılaştır veya sonucu tekrar olarak sakla. Serbest oyun 21 simülasyon saniyesi kadar ısınmış trafikle açılır. Görev ve karşılaştırma boş yol ağıyla başlar. Oyun hızlandırıcısı simülasyon süresini etkiler.

## Şehirler

| Şehir | Trafik deseni |
| --- | --- |
| Small Town | Nehir ve sınırlı köprü geçişleri, kıyılarda küçük mahalleler |
| Downtown | Sık bağlantılı ızgara ve çevreye dağılan gelişler |
| Coastal City | Doğu kıyısında seyrek bağlantılar ve batıda toplanan geçişler |
| Crossroads | Az sayıda girişe yoğunlaşan ana caddeler |
| Metropolitan District | Daha yüksek talep ve kalabalık merkez geçişleri |

Her şehir bekleme azaltma, yolculuk süresi, yoğun saat ve ışık değişimi görevleri sunar. İki süre görevi örneklem büyüklüğü olarak en az 40 biten yolculuk ister. Yoğun saat görevi 75 saniyede bir bitiş adedine ulaşmayı ister. Işık görevi en az üç kavşak ışığını kapatmayı ve yeterli yolculuk bitirmeyi ister. Hedefler varsayılan kurallarla başarısız ve referans müdahaleyle başarılı olacak şekilde test edilir.

## Ölçümler ve video

Ortalama bekleme ve yolculuk, biten araçların sürelerinden hesaplanır. Kuyruk, son adımda hareket sınırının altında kalan araçları sayar. Şerit doluluğu araçlar için ayrılan takip alanının toplam şerit uzunluğuna oranıdır. Karşılanamayan gelişler dolu veya erişilemez girişlerin etkisini gösterir.

Klip koşusunun ilk değişiklik çevresindeki bölümü 8× ilerler. İlk ve son kart oyunda ölçülen değerleri gösterir. Kaydedilmiş değişiklik yoksa klip, ışıkları kapatan bir örnek deneyi oynatır. Renk dostu modda ışık rengiyle birlikte simgenin şekli değişir.
