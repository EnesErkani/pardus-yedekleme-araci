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

ayarlari_yukle
bagimliliklari_kontrol_et
log_yaz BILGI "Betik başlatıldı"
echo "Yedekleme aracı hazır."