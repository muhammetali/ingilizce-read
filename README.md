# Litline

Okuyarak ve dinleyerek dil öğreten mobil uygulama. Hikâyeler kolaydan zora sıralanır, yavaş ve tane tane seslendirilir; okunan kelime metinde işaretlenir. Her cümlenin Türkçesi vardır, kelimeye dokununca o cümledeki anlamı görünür. İlk kurs, Türkçe konuşanlar için İngilizce.

Uygulama geliştirme aşamasındadır.

## Depo

| Klasör | Ne var |
|---|---|
| `packages/design_system` | Renkler, yazı tipleri, ölçüler ve ortak bileşenler |
| `packages/reader` | Okuma ekranı: metin, ses ve kelime işareti |
| `spike` | İlk denemeler ve deneme uygulaması |
| `tools` | Üretim ve denetim betikleri |

## Yerelde çalıştırma

Gerekenler: Docker ve [FVM](https://fvm.app). Python paketleri bilgisayara kurulmaz, Docker içinde çalışır.

```sh
make help    # bütün komutlar
make check   # bütün denetimler ve testler
```

Deneme uygulamasını telefonda açmak için `spike/README.md` dosyasına bakın.

## Üçüncü taraf malzeme

`NOTICE` dosyasındadır.
