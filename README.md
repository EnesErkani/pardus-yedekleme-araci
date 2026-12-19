# Pardus Yedekleme ve Geri Yükleme Aracı

BLM0365 Linux Araçları ve Kabuk Programlama dersi 2026-2027 Güz dönemi projesi.

Seçilen dizinlerin `tar` ile sıkıştırılmış yedeğini alan, yedekleri listeleyen, içeriğini gösteren, geri yükleyen, eski yedekleri otomatik silen ve rapor üreten bir Bash aracıdır. Araç üç farklı kipte kullanılabilir:

- **CLI**: Komut satırı parametreleriyle, pencere açmadan (cron için)
- **GUI**: Zenity ile grafik arayüz
- **TUI**: whiptail ile terminal arayüzü

Üç kip de aynı Bash fonksiyonlarını çağırır, işlem kodu tek bir yerde yazılmıştır.

## 🎬 Tanıtım Videosu

[YouTube'da izle](https://youtu.be/97tgf8IH7i0)

## Özellikler

- Ayar dosyasındaki dizinlerin `.tar.gz` yedeğini alma, yedek adına tarih ve saat ekleme
- Yedekleri yeniden eskiye, boyutlarıyla listeleme
- Bir yedeğin içindeki dosyaları gösterme
- Yedeği seçilen dizine geri yükleme
- Belirlenen sayıdan fazla olan eski yedekleri otomatik silme
- Rapor: yedek sayısı, boyutları ve kalan disk alanı (ekrana ve dosyaya)
- Yedek alma ve rapor işlemini cron ile zamanlama, zamanlamayı kaldırma
- Tüm işlemlerin ve hataların tarihli olarak log dosyasına yazılması

## Gereksinimler

- Pardus 25 (Debian 13 tabanlı), test edildiği sistem
- `bash`, `tar`, `gzip`, `find`, `du`, `df` (sistemde hazır gelir)
- `zenity` (GUI için)
- `whiptail` (TUI için)
- `cron` (zamanlama için)

## Kurulum

```bash
sudo apt update
sudo apt install zenity whiptail cron
git clone https://github.com/EnesErkani/pardus-yedekleme-araci.git
cd pardus-yedekleme-araci
chmod +x yedekle.sh
```

## Ayarlar

Ayarlar `ayarlar.conf` dosyasından okunur:

| Ayar | Açıklama | Varsayılan |
|---|---|---|
| `KAYNAK_DIZINLER` | Yedeklenecek dizinler (boşlukla ayrılmış) | `~/Belgeler ~/Masaüstü` |
| `HEDEF_DIZIN` | Yedeklerin kaydedileceği dizin | `~/yedekler` |
| `TUTULACAK_YEDEK` | En fazla kaç yedek tutulacağı | `5` |
| `LOG_DOSYASI` | Log dosyası | `~/.yedekleme.log` |
| `RAPOR_DOSYASI` | Rapor dosyası | `~/yedekleme_raporu.txt` |
| `CRON_ZAMANI` | Cron zaman ifadesi | `0 2 * * *` (her gün 02:00) |

Farklı bir ayar dosyası ortam değişkeniyle verilebilir:

```bash
AYAR_DOSYASI=/yol/baska.conf ./yedekle.sh --yedekle
```

## Kullanım

### CLI (komut satırı)

```bash
./yedekle.sh --yardim
```

![Yardım](ekran-goruntuleri/08-cli-yardim.png)

| Komut | Açıklama |
|---|---|
| `./yedekle.sh --yedekle` | Yedek alır |
| `./yedekle.sh --listele` | Yedekleri listeler |
| `./yedekle.sh --icerik <yedek>` | Yedeğin içeriğini gösterir |
| `./yedekle.sh --geri-yukle <yedek> [dizin]` | Yedeği geri yükler |
| `./yedekle.sh --temizle` | Fazla olan eski yedekleri siler |
| `./yedekle.sh --rapor` | Rapor üretir |
| `./yedekle.sh --cron-ekle` | Zamanlanmış görevi ekler |
| `./yedekle.sh --cron-kaldir` | Zamanlanmış görevi kaldırır |
| `./yedekle.sh --gui` | Grafik arayüzü açar |
| `./yedekle.sh --tui` | Terminal arayüzünü açar |

**Yedek alma**

![Yedek alma](ekran-goruntuleri/01-cli-yedekle.png)

**Listeleme ve içerik gösterme**

![Listeleme](ekran-goruntuleri/02-cli-listele.png)
![İçerik](ekran-goruntuleri/03-cli-icerik.png)

**Geri yükleme**

![Geri yükleme](ekran-goruntuleri/04-cli-geri-yukle.png)

**Eski yedeklerin otomatik silinmesi** (`TUTULACAK_YEDEK=5`)

![Temizleme](ekran-goruntuleri/05-cli-temizle.png)

**Rapor**

![Rapor](ekran-goruntuleri/06-cli-rapor.png)

**Cron ile zamanlama**

![Cron](ekran-goruntuleri/07-cron.png)

**Hata kontrolü** (bilinmeyen parametre, yazma izni olmayan dizin)

![Hata kontrolü](ekran-goruntuleri/09-hata-kontrolu.png)

### GUI (Zenity)

```bash
./yedekle.sh --gui
```

![GUI ana menü](ekran-goruntuleri/10-gui-ana-menu.png)
![GUI yedek alma](ekran-goruntuleri/11-gui-yedek-al.png)
![GUI yedek seçme](ekran-goruntuleri/12-gui-yedek-sec.png)
![GUI rapor](ekran-goruntuleri/13-gui-rapor.png)

### TUI (whiptail)

```bash
./yedekle.sh --tui
```

![TUI ana menü](ekran-goruntuleri/14-tui-ana-menu.png)
![TUI yedek alma](ekran-goruntuleri/15-tui-yedek-al.png)
![TUI yedek seçme](ekran-goruntuleri/16-tui-yedek-sec.png)
![TUI rapor](ekran-goruntuleri/17-tui-rapor.png)

### Log dosyası

```bash
tail -n 20 ~/.yedekleme.log
```

![Log](ekran-goruntuleri/18-log-dosyasi.png)

### Kod kalitesi

Betik ShellCheck ile denetlenmiş, uyarı yoktur.

![ShellCheck](ekran-goruntuleri/19-shellcheck.png)

## Zorunlu Özellikler Tablosu

| No | Özellik | Dosya | Satır | Açıklama |
|---|---|---|---|---|
| 1 | Üç çalışma kipi | `yedekle.sh` | 539–579, 355, 467 | Kip parametreyle seçilir (`case "$1"`). GUI: `gui_calistir` (355), TUI: `tui_calistir` (467), CLI: diğer parametreler |
| 2 | Cron ile zamanlama | `yedekle.sh` | 239, 275 | `cron_ekle` ve `cron_kaldir` fonksiyonları, crontab'a yazma 264 ve 281 |
| 3 | Log tutma (`>>` ve `2>>`) | `yedekle.sh` | 26–30, 85, 133, 165, 189 | `log_yaz` tarihli kayıt ekler (`>>`, satır 29). tar ve rm hataları `2>>` ile log'a yazılır |
| 4 | Fonksiyonlar | `yedekle.sh` | 10, 26, 33, 50, 57, 97, 114, 141, 176, 205, 239, 275, 292 ... | 20'den fazla fonksiyon |
| 5 | Koşul ve döngüler | `yedekle.sh` | `if`: 11, 19 · `case`: 386, 493, 539 · `for`: 36, 65 · `while`: 188, 372, 453, 478 | |
| 6 | Dizi | `yedekle.sh` | 34, 58–59, 63, 101, 343 | `eksikler`, `dizinler`, `gecerli_dizinler`, `yedekler` dizileri, `read -ra` ve `mapfile` |
| 7 | Pipe zinciri (≥ 3 komut) | `yedekle.sh` | 51–53, 194–197, 213 | `find \| sort \| cut`, `find \| sed \| grep \| tail`, `du \| tail \| cut` |
| 8 | Düzenli ifade | `yedekle.sh` | 196, 195, 181 | `grep -E` ile yedek adı deseni, `sed` ile yol ayıklama, `[[ =~ ]]` ile sayı kontrolü |
| 9 | Ayarlar | `ayarlar.conf`, `yedekle.sh` | 7, 16 | Ayarlar `ayarlar.conf` dosyasından okunur, dosya yolu `AYAR_DOSYASI` ortam değişkeniyle değiştirilebilir |
| 10 | Hata kontrolü | `yedekle.sh` | 33–46, 19–22, 573–578, 85, 181 | Eksik bağımlılık (33), yazma izni (19), bilinmeyen parametre (573), çıkış kodu kontrolü (85), hatalı ayar değeri (181) |

## Proje Yapısı

```
pardus-yedekleme-araci/
├── yedekle.sh          # Ana betik (CLI, GUI ve TUI)
├── ayarlar.conf        # Ayar dosyası
├── ekran-goruntuleri/  # README ekran görüntüleri
└── README.md
```

## Geliştirici

Enes Erkani