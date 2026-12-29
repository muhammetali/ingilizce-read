# Litline

Okuyarak ve dinleyerek dil öğreten mobil uygulama. Hikâyeler kolaydan zora sıralanır, yavaş ve tane tane seslendirilir; okunan kelime metinde işaretlenir. Her cümlenin Türkçesi vardır, kelimeye dokununca o cümledeki anlamı görünür. İlk kurs, Türkçe konuşanlar için İngilizce.

Uygulama geliştirme aşamasındadır.

## Depo

| Klasör | Ne var |
|---|---|
| `backend` | Yönetim paneli, API ve içerik üretimi (Django) |
| `contracts` | Sunucu ile uygulama arasındaki sözleşme; `make gen` yazar |
| `infra` | Docker ve Caddy ayarları |
| `packages/api_client` | Sözleşmeden üretilen Dart sınıfları; `make gen` yazar |
| `packages/design_system` | Renkler, yazı tipleri, ölçüler ve ortak bileşenler |
| `packages/reader` | Okuma ekranı: metin, ses ve kelime işareti |
| `spike` | İlk denemeler ve deneme uygulaması |
| `tools` | Üretim ve denetim betikleri |

## Yerelde çalıştırma

Gerekenler: Docker ve [FVM](https://fvm.app). Python paketleri bilgisayara kurulmaz, Docker içinde çalışır.

```sh
make setup   # ilk kurulum: .env, imajlar, veritabanı
make admin   # panel için yönetici kullanıcı oluşturur
make up      # http://localhost:8080
make help    # bütün komutlar
make check   # bütün denetimler ve testler
```

Panel `http://localhost:8080/admin/` adresindedir. `make setup` yerel parolaları kendisi üretip `.env` dosyasına yazar; bu dosya depoya girmez.

Deneme uygulamasını telefonda açmak için `spike/README.md` dosyasına bakın.

## Üçüncü taraf malzeme

`NOTICE` dosyasındadır.

## Lisans

Tüm hakları saklıdır. Kod görülebilir, ama izin alınmadan kullanılamaz, kopyalanamaz ve dağıtılamaz. Üçüncü taraf malzeme kendi lisansına tabidir.
