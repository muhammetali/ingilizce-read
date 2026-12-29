# spike

Faz 0 deneme betikleri. Amaç, ürünün dayandığı riskleri (ses doğallığı, kelime vurgusu, telefonda okuma) tek bir örnek hikâyeyle denemektir.

Buradaki kod kalıcı değildir; işe yarayan parçalar sonraki fazlarda asıl yapıya testleriyle birlikte taşınır. Üretilen dosyalar (`spike/out/`) depoya girmez.

## Çalıştırma

Bu klasörden, Docker içinde. Tek imaj hem testleri hem üretimi çalıştırır.

Model dosyaları depoya girmez; `models/` klasörüne indirilir (yaklaşık 350 MB):

```bash
mkdir -p models && cd models
curl -sSLO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/kokoro-v1.0.onnx
curl -sSLO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/voices-v1.0.bin
shasum -a 256 kokoro-v1.0.onnx voices-v1.0.bin
# beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a  kokoro-v1.0.onnx
# bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d  voices-v1.0.bin
cd ..
docker build -t litline-spike .
docker run --rm -v "$PWD:/spike" litline-spike python -m pytest -q -p no:cacheprovider
docker run --rm -v "$PWD:/spike" litline-spike python build_content.py  # stories/ -> out/<ad>/base.json, support-tr.json
docker run --rm -v "$PWD:/spike" litline-spike python narrate.py        # her ses: m4a, zamanlar, sync.html
docker run --rm -v "$PWD:/spike" litline-spike python tts_listen.py    # ses karşılaştırma sayfası
```

Hikâyeler `stories/<ad>/` altındadır: `story.json` (metin) ve `annotation.json` (Türkçe açıklamalar). Sonuçlar `out/<ad>/` altındadır: `base.json`, `support-tr.json`, `audio-<ses>.m4a`, `timings-<ses>.json`, `sync.html`. Ses karşılaştırma sayfası `out/listen/index.html`.

Model ve sesler Apache 2.0; kullanılan espeak-ng GPL 3.0 lisanslıdır ve yalnızca içerik üretiminde çalışır, uygulamaya girmez.

## Okuyucuyu cihazda denemek

`build_content.py` ve `narrate.py` sonrasında, `reader_app/` içinde:

```sh
../copy_assets.sh   # out/ -> assets/generated
fvm flutter run
```

Cihazda uçtan uca test (ses kısık çalar, ekran görüntüleri `build/screenshots/` altına yazılır):

```sh
fvm flutter drive --driver=test_driver/integration_test.dart --target=integration_test/reader_flow_test.dart -d <cihaz>
```

Uzun metinle akıcılık ölçümü (648 kelime; sonuç `build/integration_response_data.json` dosyasına yazılır):

```sh
python make_long.py && python narrate.py long-story   # imajın içinde, build_content.py'den sonra
../copy_assets.sh                                     # reader_app/ içinden
fvm flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart -d <cihaz>
```

Gerçek iPhone'da `--no-dds` eklenmelidir. Ölçüm, telefondaki uygulamanın yerine duraklatılmış başlayan bir test kurulumu koyar; Mac bağlanamazsa uygulama açılış ekranında kalır. Ölçümden sonra normal sürüm yeniden kurulur:

```sh
fvm flutter build ios --release
xcrun devicectl device install app --device <cihaz> build/ios/iphoneos/Runner.app
```

## Logo ve simgeler

Çizimler `packages/design_system/brand/` altındadır. Simgeler, açılış ekranı ve uygulama içi yazı onlardan üretilir; elle düzenlenmez. Depo kökünden:

```sh
tool/brand/make.sh spike/reader_app   # Docker ve FVM gerekir
```
