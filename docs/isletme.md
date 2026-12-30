# Canlı sunucuyu işletme

Komutlar bilgisayardan verilir. `SUNUCU`, `~/.ssh/config` içindeki addır; adresler ve parolalar burada yazmaz.

## Acil durumda

Önce ne olduğuna bakılır, sonra **en küçük geri dönüş** seçilir. Düzeltme aramak sonraya kalır.

```sh
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh status'  # hangi sürüm, hangi kap çalışıyor
ssh SUNUCU 'docker logs --since 15m litline-web-1'                      # panel ve API ne diyor
```

| Ne oldu | Ne yapılır |
|---|---|
| Yeni sürümden sonra bozuldu | Önceki sürüme dön (aşağıda) |
| Yayınlanan hikâyede hata var | Panel, Yayınlar: önceki yayını seç, "geçerli yap". Telefonlar bir dakika içinde onu görür |
| Veri silindi ya da bozuldu | Yedekten dön (aşağıda) |
| Uygulamanın eski sürümü zararlı | Panel, uzaktan ayarlar: `min_supported_build` değerini yükselt; eski sürüm güncelleme ister |
| Sunucu kapalı | Uygulama inmiş hikâyelerle çalışmayı sürdürür; acele karar gerekmez |

### Önceki sürüme dönmek

```sh
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh rollback'
```

Yarım dakikadan kısa sürer. Veritabanı olduğu gibi kalır. Aynı komut ikinci kez verilirse yeni sürüme geri gelir.

### Yedekten dönmek

```sh
ssh SUNUCU 'ls litline/backups'
ssh -t SUNUCU 'litline/releases/$(cat litline/current)/release.sh restore backups/AD'
```

O yedekten sonra yazılan her şey gider. Komut önce şu anki durumu yeni bir yedeğe yazar ve onay ister; o sırada site bir dakikadan az kapalı kalır.

### Düzeltilmiş sürümü kurmak

Düzeltme `main` dalına girer, GitHub denetimleri geçer ve imajlar hazırlanır (6-7 dakika). Acil durumda da denetim atlanmaz: beklerken önceki sürüm çalışır.

```sh
make deploy-prod SERVER=SUNUCU
```

Kurulum önce veritabanını saklar, yeni sürümü yanda dener, sonra geçer. Çalışmazsa eski sürüm kendiliğinden devam eder.

## Her zamanki işler

```sh
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh backup'  # veritabanı ve dosyalar, litline/backups altına
make rehearsal                                                          # kurulumun, dönüşün ve yedeğin yerel provası
```

## Dokunulmayacaklar

Sunucuda başka projeler de çalışır. Yalnızca `~/litline` klasörüne, `litline-` ile başlayan kaplara ve Litline'ın nginx dosyasına dokunulur. Docker ya da nginx yeniden başlatılmaz, `docker system prune` çalıştırılmaz.
