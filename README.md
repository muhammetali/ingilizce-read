# Litline

Okuyarak ve dinleyerek dil öğreten mobil uygulama. Hikâyeler kolaydan zora sıralanır, yavaş ve tane tane seslendirilir; okunan kelime metinde işaretlenir. Her cümlenin Türkçesi vardır, kelimeye dokununca o cümledeki anlamı görünür. İlk kurs, Türkçe konuşanlar için İngilizce.

Uygulama geliştirme aşamasındadır.

## Depo

| Klasör | Ne var |
|---|---|
| `backend` | Yönetim paneli, API ve içerik üretimi (Django) |
| `contracts` | Sunucu ile uygulama arasındaki sözleşme; `make gen` yazar |
| `docs` | Canlı sunucuyu işletme ve acil durumda yapılacaklar |
| `infra` | Docker ve Caddy ayarları |
| `mobile` | Uygulama (Flutter, iOS ve Android) |
| `packages/api_client` | Sözleşmeden üretilen Dart sınıfları; `make gen` yazar |
| `packages/design_system` | Renkler, yazı tipleri, ölçüler ve ortak bileşenler |
| `packages/reader` | Okuma ekranı: metin, ses ve kelime işareti |
| `site` | Tanıtım sayfası, gizlilik metinleri ve koşullar; `make up` ile `http://litline.localhost:8080` adresinde görünür |
| `tools` | Üretim ve denetim betikleri |

## Yerelde çalıştırma

Gerekenler: Docker ve [FVM](https://fvm.app). Python paketleri bilgisayara kurulmaz, Docker içinde çalışır.

```sh
make setup   # ilk kurulum: .env, imajlar, veritabanı
make admin   # panel için yönetici kullanıcı oluşturur
make up      # http://localhost:8080
make demo-content # iki örnek hikâye üretip yayınlar (ağ ve anahtar gerekmez)
make mobile-run   # uygulamayı telefonda ya da simülatörde açar
make help    # bütün komutlar
make check   # bütün denetimler ve testler
```

Panel `http://localhost:8080/admin/` adresindedir. `make setup` yerel parolaları kendisi üretip `.env` dosyasına yazar; bu dosya depoya girmez.

Uygulamanın bağlandığı adresler `mobile/env/dev.json` dosyasındadır; ilk `make mobile-run` bunu örnekten oluşturur. Gerçek bir iPhone için imza takımı `mobile/ios/Flutter/Team.xcconfig` dosyasına yazılır (`DEVELOPMENT_TEAM = ...`). İki dosya da depoya girmez.

## Akıcılık ölçümü

Kare süreleri, telefon bağlı ve kilidi açıkken, bilgisayarda (Docker dışında) ölçülür:

```sh
python3 tools/measure_frames.py android <adb seri no>
python3 tools/measure_frames.py iphone <udid>
```

Ölçüm sessizdir ve sunucu istemez. Sonuç ne olursa olsun normal uygulama telefona geri kurulur.

## Logo ve simgeler

Çizimler `packages/design_system/brand/` altındadır. Simgeler, açılış ekranı ve uygulama içi yazı onlardan üretilir; elle düzenlenmez:

```sh
tools/brand/make.sh mobile
```

## Üçüncü taraf malzeme

`NOTICE` dosyasındadır.

## Lisans

Tüm hakları saklıdır. Kod görülebilir, ama izin alınmadan kullanılamaz, kopyalanamaz ve dağıtılamaz. Üçüncü taraf malzeme kendi lisansına tabidir.
