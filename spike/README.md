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
