#!/bin/bash
# Pardus Yedekleme ve Geri Yükleme Aracı
# BLM0365 Linux Araçları ve Kabuk Programlama - Dönem Projesi

BETIK_DIZINI="$(cd "$(dirname "$0")" && pwd)"
# Ayar dosyası ortam değişkeniyle de verilebilir
AYAR_DOSYASI="${AYAR_DOSYASI:-$BETIK_DIZINI/ayarlar.conf}"

# Ayar dosyasını okur ve hedef dizini hazırlar
ayarlari_yukle() {
    if [ ! -f "$AYAR_DOSYASI" ]; then
        echo "HATA: Ayar dosyası bulunamadı: $AYAR_DOSYASI" >&2
        exit 1
    fi
    # shellcheck source=/dev/null
    source "$AYAR_DOSYASI"

    # Yedek dizini oluşturulabiliyor ve yazılabiliyor mu?
    if ! mkdir -p "$HEDEF_DIZIN" 2> /dev/null || [ ! -w "$HEDEF_DIZIN" ]; then
        echo "HATA: Yedek dizinine yazma izniniz yok: $HEDEF_DIZIN" >&2
        exit 1
    fi
}

# Log dosyasına tarihli kayıt ekler
log_yaz() {
    local seviye="$1"
    shift
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$seviye] $*" >> "$LOG_DOSYASI"
}

# Gerekli komutların sistemde olup olmadığını kontrol eder
bagimliliklari_kontrol_et() {
    local eksikler=()
    local komut
    for komut in tar gzip date df du find; do
        if ! command -v "$komut" > /dev/null 2>&1; then
            eksikler+=("$komut")
        fi
    done

    if [ ${#eksikler[@]} -gt 0 ]; then
        echo "HATA: Eksik komutlar: ${eksikler[*]}" >&2
        log_yaz HATA "Eksik bağımlılık: ${eksikler[*]}"
        exit 1
    fi
}

# Yedek dosyalarını yeniden eskiye doğru, tam yollarıyla yazdırır
yedek_dosyalarini_bul() {
    find "$HEDEF_DIZIN" -maxdepth 1 -type f -name 'yedek_*.tar.gz' -printf '%T@ %p\n' 2> /dev/null \
        | sort -rn \
        | cut -d' ' -f2-
}

# Ayar dosyasındaki dizinlerin sıkıştırılmış yedeğini alır
yedek_al() {
    local dizinler=()
    local gecerli_dizinler=()
    local dizin

    # Ayardaki dizin listesini diziye çevir
    read -ra dizinler <<< "$KAYNAK_DIZINLER"

    for dizin in "${dizinler[@]}"; do
        if [ -d "$dizin" ]; then
            gecerli_dizinler+=("$dizin")
        else
            echo "UYARI: $dizin bulunamadı, atlanıyor." >&2
            log_yaz UYARI "Dizin bulunamadı, atlandı: $dizin"
        fi
    done

    if [ ${#gecerli_dizinler[@]} -eq 0 ]; then
        echo "HATA: Yedeklenecek geçerli bir dizin yok." >&2
        log_yaz HATA "Yedeklenecek geçerli dizin yok"
        return 1
    fi

    local dosya_adi
    dosya_adi="yedek_$(date '+%Y-%m-%d_%H-%M-%S').tar.gz"
    local hedef="$HEDEF_DIZIN/$dosya_adi"

    # tar'ın hata çıktısı log dosyasına eklenir
    if tar -czf "$hedef" "${gecerli_dizinler[@]}" 2>> "$LOG_DOSYASI"; then
        echo "Yedek alındı: $hedef"
        log_yaz BILGI "Yedek alındı: $dosya_adi"
        eski_yedekleri_sil
    else
        echo "HATA: Yedek alınamadı. Ayrıntılar için: $LOG_DOSYASI" >&2
        log_yaz HATA "Yedek alınamadı: $dosya_adi"
        return 1
    fi
}

# Hedef dizindeki yedekleri yeniden eskiye doğru listeler
yedekleri_listele() {
    local yedekler=()
    local yedek

    mapfile -t yedekler < <(yedek_dosyalarini_bul)

    if [ ${#yedekler[@]} -eq 0 ]; then
        echo "Henüz alınmış bir yedek yok."
        return 1
    fi

    for yedek in "${yedekler[@]}"; do
        printf "%-40s %8s\n" "$(basename "$yedek")" "$(du -h "$yedek" | cut -f1)"
    done
}

# Verilen yedek dosyasının içindeki dosyaları listeler
yedek_icerigi_goster() {
    local yedek="$1"

    if [ -z "$yedek" ]; then
        echo "HATA: Yedek dosyası belirtilmedi." >&2
        return 1
    fi

    # Yalnızca dosya adı verildiyse yedek dizinine göre tamamla
    if [ ! -f "$yedek" ]; then
        yedek="$HEDEF_DIZIN/$yedek"
    fi

    if [ ! -f "$yedek" ]; then
        echo "HATA: Yedek bulunamadı: $yedek" >&2
        log_yaz HATA "İçerik gösterilemedi, yedek yok: $yedek"
        return 1
    fi

    if ! tar -tzf "$yedek" 2>> "$LOG_DOSYASI"; then
        echo "HATA: Yedek okunamadı, dosya bozuk olabilir." >&2
        log_yaz HATA "Yedek okunamadı: $yedek"
        return 1
    fi
}

# Yedeği verilen dizine açar (varsayılan: ~/geri_yuklenenler)
geri_yukle() {
    local yedek="$1"
    local hedef="${2:-$HOME/geri_yuklenenler}"

    if [ -z "$yedek" ]; then
        echo "HATA: Geri yüklenecek yedek belirtilmedi." >&2
        return 1
    fi

    if [ ! -f "$yedek" ]; then
        yedek="$HEDEF_DIZIN/$yedek"
    fi

    if [ ! -f "$yedek" ]; then
        echo "HATA: Yedek bulunamadı: $yedek" >&2
        log_yaz HATA "Geri yükleme başarısız, yedek yok: $yedek"
        return 1
    fi

    if ! mkdir -p "$hedef" 2>> "$LOG_DOSYASI"; then
        echo "HATA: Hedef dizin oluşturulamadı: $hedef" >&2
        return 1
    fi

    if tar -xzf "$yedek" -C "$hedef" 2>> "$LOG_DOSYASI"; then
        echo "Geri yüklendi: $(basename "$yedek") -> $hedef"
        log_yaz BILGI "Geri yüklendi: $(basename "$yedek") -> $hedef"
    else
        echo "HATA: Geri yükleme başarısız. Ayrıntılar: $LOG_DOSYASI" >&2
        log_yaz HATA "Geri yükleme başarısız: $yedek"
        return 1
    fi
}

# TUTULACAK_YEDEK sayısından fazla olan en eski yedekleri siler
eski_yedekleri_sil() {
    local silinecek
    local sayac=0

    # Ayardaki değer pozitif bir sayı mı?
    if ! [[ "$TUTULACAK_YEDEK" =~ ^[0-9]+$ ]] || [ "$TUTULACAK_YEDEK" -lt 1 ]; then
        echo "HATA: TUTULACAK_YEDEK pozitif bir sayı olmalı (şu an: $TUTULACAK_YEDEK)" >&2
        log_yaz HATA "Geçersiz TUTULACAK_YEDEK değeri: $TUTULACAK_YEDEK"
        return 1
    fi

    # Yeniden eskiye sırala -> dosya adını al -> yedek adlarını süz -> ilk N tanesini atla
    while read -r silinecek; do
        if rm -f "$HEDEF_DIZIN/$silinecek" 2>> "$LOG_DOSYASI"; then
            echo "Eski yedek silindi: $silinecek"
            log_yaz BILGI "Eski yedek silindi: $silinecek"
            sayac=$((sayac + 1))
        fi
    done < <(yedek_dosyalarini_bul \
             | sed 's|.*/||' \
             | grep -E '^yedek_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}\.tar\.gz$' \
             | tail -n +"$((TUTULACAK_YEDEK + 1))")

    if [ "$sayac" -eq 0 ]; then
        echo "Silinecek eski yedek yok."
    fi
}

# Yedekleri, boyutlarını ve disk durumunu raporlar, raporu dosyaya da yazar
rapor_olustur() {
    local rapor

    rapor="$(
        echo "===== YEDEKLEME RAPORU ====="
        echo "Tarih        : $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Yedek dizini : $HEDEF_DIZIN"
        echo "Yedek sayısı : $(yedek_dosyalarini_bul | wc -l)"
        echo "Toplam boyut : $(du -ch "$HEDEF_DIZIN"/yedek_*.tar.gz 2> /dev/null | tail -n 1 | cut -f1)"
        echo
        echo "--- Yedekler ---"
        yedekleri_listele
        echo
        echo "--- Disk durumu ---"
        df -h "$HEDEF_DIZIN" | awk 'NR==2 {print "Toplam: "$2"  Kullanılan: "$3"  Boş: "$4"  Doluluk: "$5}'
    )"

    echo "$rapor"

    if echo "$rapor" > "$RAPOR_DOSYASI"; then
        echo
        echo "Rapor kaydedildi: $RAPOR_DOSYASI"
        log_yaz BILGI "Rapor oluşturuldu: $RAPOR_DOSYASI"
    else
        echo "HATA: Rapor dosyaya yazılamadı: $RAPOR_DOSYASI" >&2
        log_yaz HATA "Rapor yazılamadı: $RAPOR_DOSYASI"
        return 1
    fi
}

# Crontab'daki satırımızı tanımak için kullanılan işaret
CRON_ISARETI="# pardus-yedekleme-araci"

# Yedek alma ve rapor işlemini crontab'a ekler
cron_ekle() {
    local betik_yolu
    local satir

    if ! command -v crontab > /dev/null 2>&1; then
        echo "HATA: crontab komutu bulunamadı. Kurmak için: sudo apt install cron" >&2
        log_yaz HATA "crontab bulunamadı"
        return 1
    fi

    # Zaman ifadesi 5 alandan oluşmalı
    if [ "$(echo "$CRON_ZAMANI" | wc -w)" -ne 5 ]; then
        echo "HATA: CRON_ZAMANI geçersiz: '$CRON_ZAMANI' (5 alan olmalı)" >&2
        log_yaz HATA "Geçersiz CRON_ZAMANI: $CRON_ZAMANI"
        return 1
    fi

    if crontab -l 2> /dev/null | grep -qF "$CRON_ISARETI"; then
        echo "Zamanlanmış görev zaten ekli."
        return 0
    fi

    betik_yolu="$BETIK_DIZINI/$(basename "$0")"
    satir="$CRON_ZAMANI $betik_yolu --yedekle > /dev/null 2>&1; $betik_yolu --rapor > /dev/null 2>&1 $CRON_ISARETI"

    if (crontab -l 2> /dev/null; echo "$satir") | crontab -; then
        echo "Zamanlanmış görev eklendi: $CRON_ZAMANI"
        log_yaz BILGI "Cron görevi eklendi: $CRON_ZAMANI"
    else
        echo "HATA: Cron görevi eklenemedi." >&2
        log_yaz HATA "Cron görevi eklenemedi"
        return 1
    fi
}

# Crontab'dan bu araca ait satırı kaldırır
cron_kaldir() {
    if ! crontab -l 2> /dev/null | grep -qF "$CRON_ISARETI"; then
        echo "Kaldırılacak zamanlanmış görev yok."
        return 0
    fi

    if crontab -l 2> /dev/null | grep -vF "$CRON_ISARETI" | crontab -; then
        echo "Zamanlanmış görev kaldırıldı."
        log_yaz BILGI "Cron görevi kaldırıldı"
    else
        echo "HATA: Cron görevi kaldırılamadı." >&2
        log_yaz HATA "Cron görevi kaldırılamadı"
        return 1
    fi
}

# Kullanım bilgisini gösterir
yardim_goster() {
    cat << EOF
Pardus Yedekleme Aracı

Kullanım: $(basename "$0") [SEÇENEK]

Seçenekler:
  --yedekle                     Ayardaki dizinlerin yedeğini alır
  --listele                     Alınmış yedekleri listeler
  --icerik <yedek>              Yedeğin içindeki dosyaları gösterir
  --geri-yukle <yedek> [dizin]  Yedeği geri yükler (varsayılan: ~/geri_yuklenenler)
  --temizle                     Fazla olan eski yedekleri siler
  --rapor                       Rapor üretir ve dosyaya kaydeder
  --cron-ekle                   Otomatik yedeklemeyi crontab'a ekler
  --cron-kaldir                 Otomatik yedeklemeyi crontab'dan kaldırır
  --gui                         Grafik arayüzü (Zenity) açar
  --tui                         Terminal arayüzü (whiptail) açar
  -h, --yardim                  Bu yardım mesajını gösterir

Ayar dosyası: $AYAR_DOSYASI
(Farklı bir ayar dosyası için: AYAR_DOSYASI=/yol/ayar.conf $(basename "$0") ...)
EOF
}

# =================== GUI (Zenity) ===================

# zenity'nin GTK uyarılarını terminale basmasını engeller
zenity() {
    command zenity "$@" 2> /dev/null
}

# Bir işlemi çalıştırır, sonucu başarı ya da hata penceresinde gösterir
gui_sonuc_goster() {
    local cikti
    if cikti="$("$@" 2>&1)"; then
        zenity --info --no-markup --title="Başarılı" --text="$cikti" --width=420
    else
        zenity --error --no-markup --title="Hata" --text="$cikti" --width=420
    fi
}

# Uzun çıktıları kaydırılabilir bir pencerede gösterir
gui_metin_goster() {
    local baslik="$1"
    shift
    "$@" 2>&1 | zenity --text-info --title="$baslik" --width=650 --height=450 --font="Monospace 10"
}

# Kullanıcıya listeden bir yedek seçtirir, seçilen dosya adını yazdırır
gui_yedek_sec() {
    local yedekler=()
    mapfile -t yedekler < <(yedek_dosyalarini_bul | sed 's|.*/||')

    if [ ${#yedekler[@]} -eq 0 ]; then
        zenity --warning --title="Uyarı" --text="Henüz alınmış bir yedek yok." --width=300
        return 1
    fi

    zenity --list --title="Yedek seçin" --text="Bir yedek seçin:" \
        --column="Yedek dosyası" --width=450 --height=350 "${yedekler[@]}"
}

# Grafik arayüzün ana menüsü
gui_calistir() {
    local secim yedek hedef

    # type -P yalnızca gerçek programı arar (yukarıdaki zenity fonksiyonunu saymaz)
    if ! type -P zenity > /dev/null 2>&1; then
        echo "HATA: zenity kurulu değil. Kurmak için: sudo apt install zenity" >&2
        log_yaz HATA "zenity bulunamadı"
        return 1
    fi

    if [ -z "$DISPLAY" ] && [ -z "$WAYLAND_DISPLAY" ]; then
        echo "HATA: Grafik ortam bulunamadı. Terminal arayüzü için --tui kullanın." >&2
        return 1
    fi

    log_yaz BILGI "GUI başlatıldı"

    while true; do
        secim=$(zenity --list --title="Pardus Yedekleme Aracı" \
            --text="Yapmak istediğiniz işlemi seçin:" \
            --column="İşlem" --width=420 --height=430 \
            "Yedek al" \
            "Yedekleri listele" \
            "Yedek içeriğini göster" \
            "Geri yükle" \
            "Eski yedekleri temizle" \
            "Rapor oluştur" \
            "Otomatik yedeklemeyi aç" \
            "Otomatik yedeklemeyi kapat" \
            "Çıkış") || break

        case "$secim" in
            "Yedek al")
                gui_sonuc_goster yedek_al
                ;;
            "Yedekleri listele")
                gui_metin_goster "Alınmış yedekler" yedekleri_listele
                ;;
            "Yedek içeriğini göster")
                yedek=$(gui_yedek_sec) && gui_metin_goster "Yedek içeriği: $yedek" yedek_icerigi_goster "$yedek"
                ;;
            "Geri yükle")
                yedek=$(gui_yedek_sec) || continue
                hedef=$(zenity --file-selection --directory --title="Geri yüklenecek dizini seçin") || continue
                gui_sonuc_goster geri_yukle "$yedek" "$hedef"
                ;;
            "Eski yedekleri temizle")
                if zenity --question --title="Onay" --width=350 \
                    --text="En fazla $TUTULACAK_YEDEK yedek tutulacak, fazlası silinecek. Devam edilsin mi?"; then
                    gui_sonuc_goster eski_yedekleri_sil
                fi
                ;;
            "Rapor oluştur")
                gui_metin_goster "Yedekleme raporu" rapor_olustur
                ;;
            "Otomatik yedeklemeyi aç")
                gui_sonuc_goster cron_ekle
                ;;
            "Otomatik yedeklemeyi kapat")
                gui_sonuc_goster cron_kaldir
                ;;
            "Çıkış" | "")
                break
                ;;
        esac
    done

    log_yaz BILGI "GUI kapatıldı"
}

# =================== TUI (whiptail) ===================

# Bir işlemi çalıştırır, sonucunu mesaj kutusunda gösterir
tui_sonuc_goster() {
    local cikti
    local baslik="Başarılı"
    if ! cikti="$("$@" 2>&1)"; then
        baslik="Hata"
    fi
    whiptail --title "$baslik" --msgbox "$cikti" 15 70
}

# Uzun çıktıları kaydırılabilir bir kutuda gösterir
tui_metin_goster() {
    local baslik="$1"
    shift
    local gecici
    gecici=$(mktemp)
    "$@" > "$gecici" 2>&1
    whiptail --title "$baslik" --scrolltext --textbox "$gecici" 22 76
    rm -f "$gecici"
}

# Kullanıcıya listeden bir yedek seçtirir, seçilen dosya adını yazdırır
tui_yedek_sec() {
    local secenekler=()
    local yedek

    while read -r yedek; do
        secenekler+=("$(basename "$yedek")" "$(du -h "$yedek" | cut -f1)")
    done < <(yedek_dosyalarini_bul)

    if [ ${#secenekler[@]} -eq 0 ]; then
        whiptail --title "Uyarı" --msgbox "Henüz alınmış bir yedek yok." 8 40
        return 1
    fi

    whiptail --title "Yedek seçin" --menu "Bir yedek seçin:" 20 70 10 \
        "${secenekler[@]}" 3>&1 1>&2 2>&3
}

# Terminal arayüzünün ana menüsü
tui_calistir() {
    local secim yedek hedef

    if ! command -v whiptail > /dev/null 2>&1; then
        echo "HATA: whiptail kurulu değil. Kurmak için: sudo apt install whiptail" >&2
        log_yaz HATA "whiptail bulunamadı"
        return 1
    fi

    log_yaz BILGI "TUI başlatıldı"

    while true; do
        # whiptail seçimi stderr'e yazar, 3>&1 1>&2 2>&3 ile değişkene alınır
        secim=$(whiptail --title "Pardus Yedekleme Aracı" \
            --menu "Yapmak istediğiniz işlemi seçin:" 20 60 10 \
            "1" "Yedek al" \
            "2" "Yedekleri listele" \
            "3" "Yedek içeriğini göster" \
            "4" "Geri yükle" \
            "5" "Eski yedekleri temizle" \
            "6" "Rapor oluştur" \
            "7" "Otomatik yedeklemeyi aç" \
            "8" "Otomatik yedeklemeyi kapat" \
            "0" "Çıkış" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1)
                tui_sonuc_goster yedek_al
                ;;
            2)
                tui_metin_goster "Alınmış yedekler" yedekleri_listele
                ;;
            3)
                yedek=$(tui_yedek_sec) && tui_metin_goster "Yedek içeriği: $yedek" yedek_icerigi_goster "$yedek"
                ;;
            4)
                yedek=$(tui_yedek_sec) || continue
                hedef=$(whiptail --title "Geri yükleme" \
                    --inputbox "Yedeğin açılacağı dizin:" 10 60 "$HOME/geri_yuklenenler" \
                    3>&1 1>&2 2>&3) || continue
                tui_sonuc_goster geri_yukle "$yedek" "$hedef"
                ;;
            5)
                if whiptail --title "Onay" --yesno \
                    "En fazla $TUTULACAK_YEDEK yedek tutulacak, fazlası silinecek. Devam edilsin mi?" 10 60; then
                    tui_sonuc_goster eski_yedekleri_sil
                fi
                ;;
            6)
                tui_metin_goster "Yedekleme raporu" rapor_olustur
                ;;
            7)
                tui_sonuc_goster cron_ekle
                ;;
            8)
                tui_sonuc_goster cron_kaldir
                ;;
            0)
                break
                ;;
        esac
    done

    clear
    log_yaz BILGI "TUI kapatıldı"
}

# ---- Ana akış ----
ayarlari_yukle
bagimliliklari_kontrol_et

case "$1" in
    --yedekle)
        yedek_al
        ;;
    --listele)
        yedekleri_listele
        ;;
    --icerik)
        yedek_icerigi_goster "$2"
        ;;
    --geri-yukle)
        geri_yukle "$2" "$3"
        ;;
    --temizle)
        eski_yedekleri_sil
        ;;
    --rapor)
        rapor_olustur
        ;;
    --cron-ekle)
        cron_ekle
        ;;
    --cron-kaldir)
        cron_kaldir
        ;;
    --gui)
        gui_calistir
        ;;
    --tui)
        tui_calistir
        ;;
    -h | --yardim | "")
        yardim_goster
        ;;
    *)
        echo "HATA: Bilinmeyen seçenek: $1" >&2
        echo "Yardım için: $(basename "$0") --yardim" >&2
        log_yaz HATA "Bilinmeyen seçenek: $1"
        exit 1
        ;;
esac