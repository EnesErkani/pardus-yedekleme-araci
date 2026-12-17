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
    mkdir -p "$HEDEF_DIZIN"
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
    for komut in tar gzip date df du; do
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

    mapfile -t yedekler < <(ls -1t "$HEDEF_DIZIN"/yedek_*.tar.gz 2> /dev/null)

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
    *)
        echo "Kullanım: $0 [--yedekle | --listele | --icerik <yedek> | --geri-yukle <yedek> [hedef_dizin]]"
        ;;
esac