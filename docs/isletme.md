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
| Panel parolayı kabul etmiyor | Yeni parola belirle: `ssh -t SUNUCU 'docker exec -it litline-web-1 python manage.py changepassword admin'`. Bir dakikada altıdan çok deneme bir süre geri çevrilir |
| Sunucu kapalı | Uygulama inmiş hikâyelerle çalışmayı sürdürür; acele karar gerekmez |

### Önceki sürüme dönmek

```sh
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh rollback'
```

Yarım dakikadan kısa sürer; geçişte site birkaç saniye yanıt vermez (canlıda denendi). Veritabanı olduğu gibi kalır. Aynı komut ikinci kez verilirse yeni sürüme geri gelir.

### Yedekten dönmek

```sh
ssh SUNUCU 'ls litline/backups litline/backups/nightly'
ssh -t SUNUCU 'litline/releases/$(cat litline/current)/release.sh restore backups/nightly/AD'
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
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh backup'  # elle yedek, litline/backups altına
make fetch-backup SERVER=SUNUCU                                         # son gece yedeğinin bu bilgisayara kopyası
make daily-copy SERVER=SUNUCU                                           # aynısı her gün kendiliğinden (Mac); durdurmak: make daily-copy-off
make rehearsal                                                          # kurulumun, dönüşün ve yedeğin yerel provası
```

Kelimelerin seviyesi bir listeden gelir (`NOTICE`). Liste depoda durmaz; sahibinden indirilen dosya şöyle okunur. Yeniden çalıştırılabilir: panelde elle verilen seviyeler korunur.

```sh
ssh SUNUCU 'docker exec -i litline-web-1 python manage.py import_wordlist - --language en --source cefrj' <DOSYA
```

Sunucu her gece 04.15'te kendi yedeğini alır ve son on dördünü saklar. Zamanlayıcı bir kez kurulur:

```sh
ssh SUNUCU 'litline/releases/$(cat litline/current)/release.sh schedule'
ssh SUNUCU 'systemctl --user status litline-backup.service'             # son gece yedeği alındı mı
```

Bilgisayar her gün 10.00'da, kapalıysa ya da uykudaysa açılınca, son yedeği kopyalar ve son otuzunu saklar. Kopyalayamazsa ekranda bildirim çıkar.

Yedekte panel kullanıcılarının parola özetleri vardır: depoya, karta ya da herkese açık bir yere konmaz.

## Site çökünce gelen haber

Cloudflare'de duran küçük bir program, nöbetçi (`infra/watch`), beş dakikada bir canlı siteye `infra/watch/questions.json` içindeki soruları sorar: uygulamanın sunucusu ve veritabanı, yayındaki hikâyeler, tanıtım sitesi ve oradaki e-posta adresi, gece yedeği. Bir soru iki dakika boyunca doğru yanıt almazsa e-posta atar. Aynı sorun için bir daha yazmaz; sorun değişince ya da düzelince yazar. Bunun için Cloudflare'in ücretsiz planı yeter.

```sh
make watchman                                        # nöbetçiyi Cloudflare'e koyar, değişince yeniler
cd infra/watch
wrangler kv key put --binding MEMORY --remote drill 1    # tatbikat: beş dakika içinde "Litline: tatbikat" e-postası gelmeli
wrangler tail litline-watchman                       # ne gördüğünü canlı izler
wrangler delete                                      # nöbetçiyi kaldırır
```

`make watchman`, adresleri `infra/watch/.env` dosyasından alır; örneği `.env.example` dosyasıdır. Depo herkese açık olduğu için bu dosya depoya girmez. Gönderen adresin alan adı Cloudflare'in e-posta gönderimine açık, alıcı adres de orada doğrulanmış olmalıdır. Cloudflare bir programı saatle uyandırmak için hesapta bir `workers.dev` adı da ister; ad bir kez açılır, nöbetçi oradan yayınlanmaz.

GitHub da günde dört kez aynı soruları sorar (`.github/workflows/watch.yml`); nöbetçinin kendisi susarsa sorunu o görür. Yanlış yanıt alırsa denetim kalır ve GitHub e-posta atar. GitHub bu saatlere uymayabilir, bu yüzden asıl haberci o değildir.

```sh
gh workflow run watch.yml -f drill=true  # tatbikat: olmayan bir siteyi yoklar, e-posta gelmeli
gh workflow enable watch.yml             # depoya altmış gün hiçbir şey gönderilmezse GitHub yoklamayı kapatır
```

GitHub'ın yokladığı adresler deponun gizli ayarlarındadır: `API_BASE_URL`, `CONTENT_BASE_URL` ve `SITE_BASE_URL`.

Gece yedeği alınmadıysa sunucuda bakılacak yer: `journalctl --user -u litline-backup.service`.

## Tanıtım sitesi

Sayfalar `site/` klasöründedir ve sürümle birlikte gider. Site, sunucudaki `.env` dosyasında adı yazana kadar kapalıdır:

| Değer | Ne |
|---|---|
| `SITE_HOST` | Sitenin adı. Boşsa site yoktur |
| `SITE_OWNER` | Metinlerdeki veri sorumlusu |
| `SITE_CONTACT` | Metinlerdeki e-posta adresi |
| `ADS_PUBLISHER` | Reklam ağındaki hesap (`pub-...`). Boşsa `app-ads.txt` yoktur |

`SITE_HOST` doluyken `SITE_OWNER` ya da `SITE_CONTACT` boşsa sürüm kurulmaz. İlk açılışta sırayla: metinler onaylanır, DNS kaydı açılır, sertifikaya yeni ad eklenir, değerler `.env` dosyasına yazılır, sürüm kurulur ve `release.sh site` çıktısı nginx dosyasının yerine konur (sertifika ve nginx dosyası yönetici yetkisi ister).

## Dokunulmayacaklar

Sunucuda başka projeler de çalışır. Yalnızca `~/litline` klasörüne, `litline-` ile başlayan kaplara ve Litline'ın nginx dosyasına dokunulur. Docker ya da nginx yeniden başlatılmaz, `docker system prune` çalıştırılmaz.
