# spike

Faz 0 deneme betikleri. Amaç, ürünün dayandığı riskleri (ses doğallığı, kelime vurgusu, telefonda okuma) tek bir örnek hikâyeyle denemektir.

Buradaki kod kalıcı değildir; işe yarayan parçalar sonraki fazlarda asıl yapıya testleriyle birlikte taşınır. Üretilen dosyalar (`spike/out/`) depoya girmez.

## Çalıştırma

Bu klasörden, Docker içinde:

```bash
docker build -t litline-spike .
docker run --rm -v "$PWD:/spike" litline-spike python -m pytest -q -p no:cacheprovider
docker run --rm -v "$PWD:/spike" litline-spike python build_base.py
```

## Seslendirme (Kokoro)

Model dosyaları depoya girmez; `models/` klasörüne indirilir (yaklaşık 350 MB):

```bash
mkdir -p models && cd models
curl -sSLO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/kokoro-v1.0.onnx
curl -sSLO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/voices-v1.0.bin
shasum -a 256 kokoro-v1.0.onnx voices-v1.0.bin
# beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a  kokoro-v1.0.onnx
# bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d  voices-v1.0.bin
cd ..
docker build -f tts.Dockerfile -t litline-tts .
docker run --rm -v "$PWD:/spike" litline-tts python tts_listen.py
```

Sonuç: `out/listen/index.html` (tarayıcıda açılır).

Model ve sesler Apache 2.0; kullanılan espeak-ng GPL 3.0 lisanslıdır ve yalnızca içerik üretiminde çalışır, uygulamaya girmez.
