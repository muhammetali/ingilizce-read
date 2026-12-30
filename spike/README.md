# spike

Faz 0'ın deneme okuyucusu ve telefonda akıcılık ölçümü. Kalıcı kod değildir; Faz 3'teki okuyucu ekranı yerini alınca silinir.

Metin, seslendirme ve birleştirme betikleri işlerini asıl üretim hattına (`backend/apps/pipeline`) bıraktı ve silindi. Son hâlleri `c805cd3` commit'indedir. Okuyucunun hikâye ve ses dosyaları onlarla üretilmişti; `reader_app/assets/generated/` yalnızca üretildiği bilgisayarda doludur.

## Okuyucuyu cihazda denemek

`reader_app/` içinde:

```sh
fvm flutter run
```

Cihazda uçtan uca test (ses kısık çalar, ekran görüntüleri `build/screenshots/` altına yazılır):

```sh
fvm flutter drive --driver=test_driver/integration_test.dart --target=integration_test/reader_flow_test.dart -d <cihaz>
```

## Akıcılık ölçümü

Uzun metinle (648 kelime). Ölçüm, telefon bağlı ve kilidi açıkken bilgisayarda çalıştırılır:

```sh
python3 measure.py android <adb seri no>
python3 measure.py iphone <udid>
```

Ölçüm sürümü duraklatılmış başlar ve bilgisayarı bekler. `measure.py` her adıma süre sınırı koyar ve sonuç ne olursa olsun normal uygulamayı telefona geri kurar. Ölçüm sırasında ses çalmaz.

## Logo ve simgeler

Çizimler `packages/design_system/brand/` altındadır. Simgeler, açılış ekranı ve uygulama içi yazı onlardan üretilir; elle düzenlenmez. Depo kökünden:

```sh
tools/brand/make.sh spike/reader_app   # Docker ve FVM gerekir
```
