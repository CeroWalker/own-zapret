#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_PATH="${SCRIPT_DIR}/$(basename "${BASH_SOURCE[0]}")"

ZAPRET_VERSION="v72.13"
ZAPRET_TARBALL_URL="https://github.com/bol-van/zapret/releases/download/${ZAPRET_VERSION}/zapret-${ZAPRET_VERSION}.tar.gz"
ZAPRET_DIR="/opt/zapret"

OS_TYPE=""
ISP_PROFILE=""
TMP_FILE=""
TMP_FILES=()

HOSTS=(
    "instagram.com"
    "cdninstagram.com"
    "x.com"
    "twitter.com"
    "twimg.com"
    "t.co"
    "discord.com"
    "discord.gg"
    "discord.media"
    "discordapp.com"
    "discordapp.net"
    "discord.store"
    "gateway.discord.gg"
    "roblox.com"
    "rbxcdn.com"
    "wattpad.com"
    "youtube.com"
    "googlevideo.com"
    "youtube-ui.l.google.com"
    "ytimg.com"
    "torproject.org"
    "proton.me"
    "protonvpn.com"
    "windscribe.com"
    "pastebin.com"
    "4chan.org"
    "4channel.org"
    "4cdn.org"
    "radio.garden"
)

cleanup() {
    if [[ -n "${TMP_FILE:-}" && -f "${TMP_FILE}" ]]; then
        rm -f "${TMP_FILE}"
    fi
    local f
    for f in "${TMP_FILES[@]+${TMP_FILES[@]}}"; do
        if [[ -n "${f}" && -f "${f}" ]]; then
            rm -f "${f}"
        fi
    done
}
trap cleanup EXIT

info() {
    printf '[INFO] %s\n' "$*"
}

warn() {
    printf '[WARN] %s\n' "$*" >&2
}

err() {
    printf '[HATA] %s\n' "$*" >&2
}

print_hostlist() {
    local custom_hosts="${SCRIPT_DIR}/hosts.txt"
    if [[ -f "${custom_hosts}" && -s "${custom_hosts}" ]]; then
        tr -d '\r' < "${custom_hosts}" | grep -Ev '^[[:space:]]*(#|$)' || true
    else
        printf '%s\n' "${HOSTS[@]}"
    fi
}

detect_os() {
    local uname_s
    uname_s="$(uname -s 2>/dev/null || printf 'Unknown')"
    case "${uname_s}" in
        Darwin)
            OS_TYPE="macos"
            ;;
        MINGW*|MSYS*|CYGWIN*)
            err "Windows ortami algilandi. Windows icin bu repodaki install.bat dosyasini kullanin."
            exit 1
            ;;
        Linux)
            if [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
                err "Windows (WSL) ortami algilandi. Windows icin bu repodaki install.bat dosyasini kullanin."
                exit 1
            fi
            OS_TYPE="linux"
            ;;
        *)
            err "Desteklenmeyen isletim sistemi: ${uname_s}"
            exit 1
            ;;
    esac
}

require_root() {
    if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
        if ! command -v sudo >/dev/null 2>&1; then
            err "Bu islem icin root yetkisi gerekiyor fakat 'sudo' bulunamadi."
            exit 1
        fi
        if [[ ! -f "${SCRIPT_PATH}" ]]; then
            err "Betik yolu dogrulanamadi: ${SCRIPT_PATH}"
            exit 1
        fi
        info "Root yetkisi gerekiyor, sudo ile yeniden baslatiliyor..."
        if [[ $# -gt 0 ]]; then
            exec sudo -- bash "${SCRIPT_PATH}" "$@"
        else
            exec sudo -- bash "${SCRIPT_PATH}"
        fi
    fi
}

select_isp() {
    if [[ -n "${ISP_PROFILE}" ]]; then
        case "${ISP_PROFILE}" in
            superonline) return 0 ;;
            tt|turktelekom|vodafone) ISP_PROFILE="tt"; return 0 ;;
            *)
                err "Gecersiz ISP profili: ${ISP_PROFILE} (Desteklenenler: superonline, tt, vodafone)"
                exit 1
                ;;
        esac
    fi

    if [[ -t 0 ]]; then
        local isp_choice
        printf '\n=== ISP (Internet Servis Saglayici) Secimi ===\n'
        printf '[1] Superonline / Genel (Varsayilan)\n'
        printf '[2] Turk Telekom / Vodafone\n'
        printf 'Seciminiz [1-2] (Varsayilan: 1): '
        read -r isp_choice || { printf '\n'; exit 0; }
        case "${isp_choice:-1}" in
            1|superonline) ISP_PROFILE="superonline" ;;
            2|tt|turktelekom|vodafone) ISP_PROFILE="tt" ;;
            *)
                err "Gecersiz ISP secimi: ${isp_choice}"
                exit 1
                ;;
        esac
    else
        ISP_PROFILE="superonline"
    fi
}

download_file() {
    local url="$1"
    local dest="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "${url}" -o "${dest}"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "${dest}" "${url}"
    else
        err "Indirme icin 'curl' veya 'wget' gerekli."
        exit 1
    fi
}

download_and_extract() {
    if ! command -v tar >/dev/null 2>&1; then
        err "'tar' komutu bulunamadi."
        exit 1
    fi
    TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/zapret-${ZAPRET_VERSION}.tar.gz.XXXXXX")"
    info "Zapret ${ZAPRET_VERSION} indiriliyor..."
    download_file "${ZAPRET_TARBALL_URL}" "${TMP_FILE}"
    mkdir -p "${ZAPRET_DIR}"
    info "Arsiv ${ZAPRET_DIR} dizinine cikariliyor..."
    tar -xzf "${TMP_FILE}" --strip-components=1 -C "${ZAPRET_DIR}"
    rm -f "${TMP_FILE}"
    TMP_FILE=""
}

write_hostlists() {
    mkdir -p "${ZAPRET_DIR}/ipset"
    print_hostlist > "${ZAPRET_DIR}/ipset/zapret-hosts-user.txt"
    : > "${ZAPRET_DIR}/ipset/zapret-hosts-user-exclude.txt"
    : > "${ZAPRET_DIR}/ipset/zapret-hosts-user-ipban.txt"
}

# ==============================================================================
# LINUX
# ==============================================================================

linux_install() {
    select_isp
    require_root "install" "${ISP_PROFILE}"

    info "Secilen ISP profili: ${ISP_PROFILE}"

    info "Eski zapret servisleri durduruluyor (varsa)..."
    if command -v systemctl >/dev/null 2>&1; then
        systemctl stop zapret.service 2>/dev/null || true
    fi
    if [[ -x "${ZAPRET_DIR}/init.d/sysv/zapret" ]]; then
        "${ZAPRET_DIR}/init.d/sysv/zapret" stop 2>/dev/null || true
    fi
    pkill -x nfqws 2>/dev/null || true

    local fwtype=""
    if command -v nft >/dev/null 2>&1 && nft list tables >/dev/null 2>&1; then
        fwtype="nftables"
    elif command -v iptables >/dev/null 2>&1; then
        fwtype="iptables"
    else
        err "Calisan bir 'nft' (nftables) veya 'iptables' bulunamadi. Kurulum yapilamiyor."
        exit 1
    fi
    info "Algilanan firewall: ${fwtype}"

    local arch bin_dir
    arch="$(uname -m)"
    case "${arch}" in
        x86_64)        bin_dir="linux-x86_64" ;;
        aarch64|arm64) bin_dir="linux-arm64" ;;
        i386|i686)     bin_dir="linux-x86" ;;
        armv7*)        bin_dir="linux-arm" ;;
        *)
            err "Desteklenmeyen Linux mimarisi: ${arch}"
            exit 1
            ;;
    esac
    info "Algilanan mimari: ${arch} (${bin_dir})"

    download_and_extract

    local src_bin_dir="${ZAPRET_DIR}/binaries/${bin_dir}"
    if [[ ! -d "${src_bin_dir}" ]]; then
        err "Binary dizini bulunamadi: ${src_bin_dir}"
        exit 1
    fi

    mkdir -p "${ZAPRET_DIR}/nfq" "${ZAPRET_DIR}/tpws" "${ZAPRET_DIR}/ip2net" "${ZAPRET_DIR}/mdig"
    rm -f \
        "${ZAPRET_DIR}/nfq/nfqws" \
        "${ZAPRET_DIR}/tpws/tpws" \
        "${ZAPRET_DIR}/ip2net/ip2net" \
        "${ZAPRET_DIR}/mdig/mdig"
    install -m 755 "${src_bin_dir}/nfqws"  "${ZAPRET_DIR}/nfq/nfqws"
    install -m 755 "${src_bin_dir}/tpws"   "${ZAPRET_DIR}/tpws/tpws"
    install -m 755 "${src_bin_dir}/ip2net" "${ZAPRET_DIR}/ip2net/ip2net"
    install -m 755 "${src_bin_dir}/mdig"   "${ZAPRET_DIR}/mdig/mdig"

    local nfqws_opt
    if [[ "${ISP_PROFILE}" == "tt" ]]; then
        nfqws_opt='--filter-tcp=80 --dpi-desync=fake,multisplit --dpi-desync-split-pos=2 --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 <HOSTLIST> --new --filter-tcp=443 --dpi-desync=fake,multisplit --dpi-desync-split-pos=2,midsld --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 <HOSTLIST> --new --filter-udp=443 --dpi-desync=fake --dpi-desync-repeats=6 <HOSTLIST> --new --filter-udp=50000-65535 --filter-l7=discord,stun --dpi-desync=fake --dpi-desync-repeats=6'
    else
        nfqws_opt='--filter-tcp=80 --dpi-desync=fake --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 <HOSTLIST> --new --filter-tcp=443 --dpi-desync=fake --dpi-desync-fooling=badseq --dpi-desync-badseq-increment=0 <HOSTLIST> --new --filter-udp=443 --dpi-desync=fake --dpi-desync-repeats=3 <HOSTLIST> --new --filter-udp=50000-65535 --filter-l7=discord,stun --dpi-desync=fake --dpi-desync-repeats=3'
    fi

    info "${ZAPRET_DIR}/config olusturuluyor (${ISP_PROFILE})..."
    printf 'FWTYPE=%s\n' "${fwtype}" > "${ZAPRET_DIR}/config"
    cat <<'EOF' >> "${ZAPRET_DIR}/config"
SET_MAXELEM=522288
IPSET_OPT="hashsize 262144 maxelem $SET_MAXELEM"
IP2NET_OPT4="--prefix-length=22-30 --v4-threshold=3/4"
IP2NET_OPT6="--prefix-length=56-64 --v6-threshold=5"
AUTOHOSTLIST_RETRANS_THRESHOLD=3
AUTOHOSTLIST_FAIL_THRESHOLD=3
AUTOHOSTLIST_FAIL_TIME=60
AUTOHOSTLIST_DEBUGLOG=0
MDIG_THREADS=30
GZIP_LISTS=1
DESYNC_MARK=0x40000000
DESYNC_MARK_POSTNAT=0x20000000
TPWS_SOCKS_ENABLE=0
TPWS_ENABLE=0
NFQWS_ENABLE=1
NFQWS_PORTS_TCP=80,443
NFQWS_PORTS_UDP=443,50000-65535
NFQWS_TCP_PKT_OUT=$((6+$AUTOHOSTLIST_RETRANS_THRESHOLD))
NFQWS_TCP_PKT_IN=3
NFQWS_UDP_PKT_OUT=$((6+$AUTOHOSTLIST_RETRANS_THRESHOLD))
NFQWS_UDP_PKT_IN=0
EOF
    printf 'NFQWS_OPT="%s"\n' "${nfqws_opt}" >> "${ZAPRET_DIR}/config"
    cat <<'EOF' >> "${ZAPRET_DIR}/config"
MODE_FILTER=hostlist
FLOWOFFLOAD=none
INIT_APPLY_FW=1
DISABLE_IPV6=1
FILTER_TTL_EXPIRED_ICMP=1
EOF

    write_hostlists
    chmod +x "${ZAPRET_DIR}/init.d/sysv/zapret" 2>/dev/null || true

    if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
        info "systemd servisi olusturuluyor ve baslatiliyor..."
        cat <<'EOF' > /etc/systemd/system/zapret.service
[Unit]
Description=Zapret DPI Bypass
After=network-online.target
Wants=network-online.target

[Service]
Type=forking
Restart=no
RemainAfterExit=no
TimeoutSec=30sec
IgnoreSIGPIPE=no
KillMode=none
GuessMainPID=no
ExecStart=/opt/zapret/init.d/sysv/zapret start
ExecStop=/opt/zapret/init.d/sysv/zapret stop

[Install]
WantedBy=multi-user.target
EOF
        systemctl daemon-reload
        systemctl enable --now zapret.service
    else
        info "systemd bulunamadi, sysv init betigi ile baslatiliyor..."
        "${ZAPRET_DIR}/init.d/sysv/zapret" start
    fi

    info "Linux Zapret kurulumu tamamlandi (ISP: ${ISP_PROFILE})."
    if [[ "${ISP_PROFILE}" == "tt" ]]; then
        warn "Turk Telekom DNS zehirlemesi yapiyorsa sistem/tarayici DNS ayarini 1.1.1.1 / 8.8.8.8 veya DoH (Secure DNS) yapin."
    fi
}

linux_uninstall() {
    require_root "uninstall"

    info "Linux Zapret kaldiriliyor..."
    if command -v systemctl >/dev/null 2>&1; then
        systemctl stop zapret.service 2>/dev/null || true
        systemctl disable zapret.service 2>/dev/null || true
        rm -f /etc/systemd/system/zapret.service
        systemctl daemon-reload 2>/dev/null || true
    fi
    if [[ -x "${ZAPRET_DIR}/init.d/sysv/zapret" ]]; then
        "${ZAPRET_DIR}/init.d/sysv/zapret" stop 2>/dev/null || true
    fi
    pkill -x nfqws 2>/dev/null || true
    rm -rf "${ZAPRET_DIR}"

    info "Linux Zapret servisi durduruldu ve ${ZAPRET_DIR} kaldirildi."
}

linux_status() {
    info "Linux Zapret durum kontrolu:"
    if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]] && [[ -f /etc/systemd/system/zapret.service ]]; then
        systemctl status zapret.service --no-pager || true
    fi
    if pgrep -fl nfqws >/dev/null 2>&1; then
        pgrep -fl nfqws || true
    else
        info "Calisan nfqws sureci bulunamadi."
    fi
}

# ==============================================================================
# MACOS
# ==============================================================================

macos_install() {
    select_isp
    require_root "install" "${ISP_PROFILE}"

    info "Secilen ISP profili: ${ISP_PROFILE}"

    info "Eski macOS zapret servisi durduruluyor (varsa)..."
    launchctl bootout system/zapret 2>/dev/null || launchctl unload -w /Library/LaunchDaemons/zapret.plist 2>/dev/null || true
    if [[ -x "${ZAPRET_DIR}/init.d/macos/zapret" ]]; then
        "${ZAPRET_DIR}/init.d/macos/zapret" stop 2>/dev/null || true
    fi
    killall tpws 2>/dev/null || true

    download_and_extract

    local arch
    arch="$(uname -m)"
    if [[ "${arch}" == "arm64" ]] && xcode-select -p >/dev/null 2>&1 && command -v clang >/dev/null 2>&1 && command -v make >/dev/null 2>&1; then
        info "arm64 + Xcode CLT + clang + make algilandi, kaynak koddan derleniyor..."
        make -C "${ZAPRET_DIR}" mac
    else
        info "Hazir mac64 binary dosyalari kopyalaniyor..."
        local src_bin_dir="${ZAPRET_DIR}/binaries/mac64"
        if [[ ! -d "${src_bin_dir}" ]]; then
            err "Binary dizini bulunamadi: ${src_bin_dir}"
            exit 1
        fi
        if [[ ! -f "${src_bin_dir}/tpws" ]]; then
            err "Gerekli binary bulunamadi: ${src_bin_dir}/tpws"
            exit 1
        fi
        mkdir -p "${ZAPRET_DIR}/tpws" "${ZAPRET_DIR}/ip2net" "${ZAPRET_DIR}/mdig"
        rm -f "${ZAPRET_DIR}/tpws/tpws" "${ZAPRET_DIR}/ip2net/ip2net" "${ZAPRET_DIR}/mdig/mdig"
        install -m 755 "${src_bin_dir}/tpws" "${ZAPRET_DIR}/tpws/tpws"
        if [[ -f "${src_bin_dir}/ip2net" ]]; then
            install -m 755 "${src_bin_dir}/ip2net" "${ZAPRET_DIR}/ip2net/ip2net"
        fi
        if [[ -f "${src_bin_dir}/mdig" ]]; then
            install -m 755 "${src_bin_dir}/mdig" "${ZAPRET_DIR}/mdig/mdig"
        fi
    fi

    info "Gatekeeper karantina ozelligi temizleniyor..."
    xattr -dr com.apple.quarantine "${ZAPRET_DIR}" 2>/dev/null || true

    local tpws_opt
    if [[ "${ISP_PROFILE}" == "tt" ]]; then
        tpws_opt='--filter-tcp=80 --methodeol <HOSTLIST> --new --filter-tcp=443 --tlsrec=sniext+1 --split-pos=midsld --disorder <HOSTLIST>'
    else
        tpws_opt='--filter-tcp=80 --methodeol <HOSTLIST> --new --filter-tcp=443 --split-pos=1,midsld --disorder <HOSTLIST>'
    fi

    info "${ZAPRET_DIR}/config olusturuluyor (${ISP_PROFILE})..."
    cat <<'EOF' > "${ZAPRET_DIR}/config"
FWTYPE=pf
GZIP_LISTS=0
TPWS_ENABLE=1
TPWS_PORTS=80,443
EOF
    printf 'TPWS_OPT="%s"\n' "${tpws_opt}" >> "${ZAPRET_DIR}/config"
    cat <<'EOF' >> "${ZAPRET_DIR}/config"
TPWS_SOCKS_ENABLE=0
NFQWS_ENABLE=0
MODE_FILTER=hostlist
FLOWOFFLOAD=none
INIT_APPLY_FW=1
DISABLE_IPV6=1
WS_USER=root
EOF

    write_hostlists
    chmod +x "${ZAPRET_DIR}/init.d/macos/zapret" 2>/dev/null || true

    info "/etc/pf.conf duzenleniyor..."
    touch /etc/pf.conf
    if [[ ! -f /etc/pf.conf.zapret.bak ]]; then
        cp -p /etc/pf.conf /etc/pf.conf.zapret.bak
    fi

    local tmp_pf
    tmp_pf="$(mktemp "${TMPDIR:-/tmp}/zapret-pf.conf.XXXXXX")"
    TMP_FILES+=("${tmp_pf}")

    awk '
        BEGIN {
            added_limit = 0
            added_rdr = 0
            added_anchor = 0
            n = 0
        }
        {
            line = $0
            # Onceki veya bozuk zapret satirlarini temizle (satir birlesmesi varsa orijinali kurtar)
            if (line == "set limit table-entries 5000000" || line == "rdr-anchor \"zapret\"" || line == "anchor \"zapret\"") {
                next
            }
            gsub(/set limit table-entries 5000000/, "", line)
            gsub(/rdr-anchor "zapret"/, "", line)
            gsub(/anchor "zapret"/, "", line)
            if (line == "" && $0 != "") {
                next
            }
            lines[++n] = line
        }
        END {
            has_scrub = 0
            has_rdr_apple = 0
            has_anchor_apple = 0
            for (i = 1; i <= n; i++) {
                if (lines[i] ~ /^scrub-anchor "com\.apple\/\*"/) has_scrub = 1
                if (lines[i] ~ /^rdr-anchor "com\.apple\/\*"/) has_rdr_apple = 1
                if (lines[i] ~ /^anchor "com\.apple\/\*"/) has_anchor_apple = 1
            }

            if (!has_scrub) {
                print "set limit table-entries 5000000"
                added_limit = 1
            }

            for (i = 1; i <= n; i++) {
                if (!added_limit && lines[i] ~ /^scrub-anchor "com\.apple\/\*"/) {
                    print "set limit table-entries 5000000"
                    added_limit = 1
                }
                if (!added_rdr && lines[i] ~ /^rdr-anchor "com\.apple\/\*"/) {
                    print "rdr-anchor \"zapret\""
                    added_rdr = 1
                }
                if (!added_anchor && lines[i] ~ /^anchor "com\.apple\/\*"/) {
                    if (!added_rdr && !has_rdr_apple) {
                        print "rdr-anchor \"zapret\""
                        added_rdr = 1
                    }
                    print "anchor \"zapret\""
                    added_anchor = 1
                }
                print lines[i]
            }

            if (!added_rdr) {
                print "rdr-anchor \"zapret\""
            }
            if (!added_anchor) {
                print "anchor \"zapret\""
            }
        }
    ' /etc/pf.conf > "${tmp_pf}"

    info "/etc/pf.conf dogrulaniyor ve yukleniyor..."
    if ! pfctl -nf "${tmp_pf}"; then
        err "Olusturulan pf.conf gecersiz! /etc/pf.conf degistirilmedi."
        err "Mevcut /etc/pf.conf dosyanizda onceden kalma bir syntax hatasi olabilir (kontrol: sudo pfctl -nf /etc/pf.conf)."
        exit 1
    fi
    cat "${tmp_pf}" > /etc/pf.conf
    pfctl -qf /etc/pf.conf

    info "/Library/LaunchDaemons/zapret.plist olusturuluyor..."
    cat <<'EOF' > /Library/LaunchDaemons/zapret.plist
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>zapret</string>
    <key>ProgramArguments</key>
    <array>
        <string>/opt/zapret/init.d/macos/zapret</string>
        <string>start</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
</dict>
</plist>
EOF
    chown root:wheel /Library/LaunchDaemons/zapret.plist
    chmod 644 /Library/LaunchDaemons/zapret.plist

    info "LaunchDaemon baslatiliyor..."
    launchctl bootout system/zapret 2>/dev/null || launchctl unload -w /Library/LaunchDaemons/zapret.plist 2>/dev/null || true
    launchctl bootstrap system /Library/LaunchDaemons/zapret.plist 2>/dev/null || launchctl load -w /Library/LaunchDaemons/zapret.plist

    info "macOS Zapret kurulumu tamamlandi (ISP: ${ISP_PROFILE})."
    if [[ "${ISP_PROFILE}" == "tt" ]]; then
        warn "Turk Telekom DNS zehirlemesi yapiyorsa Wi-Fi DNS ayarini 1.1.1.1 / 8.8.8.8 yapin:"
        warn "  sudo networksetup -setdnsservers Wi-Fi 1.1.1.1 8.8.8.8"
    fi
}

macos_uninstall() {
    require_root "uninstall"

    info "macOS Zapret kaldiriliyor..."
    launchctl bootout system/zapret 2>/dev/null || launchctl unload -w /Library/LaunchDaemons/zapret.plist 2>/dev/null || true
    rm -f /Library/LaunchDaemons/zapret.plist

    if [[ -x "${ZAPRET_DIR}/init.d/macos/zapret" ]]; then
        "${ZAPRET_DIR}/init.d/macos/zapret" stop 2>/dev/null || true
    fi

    if [[ -f /etc/pf.conf ]]; then
        local tmp_pf
        tmp_pf="$(mktemp "${TMPDIR:-/tmp}/zapret-pf-clean.XXXXXX")"
        TMP_FILES+=("${tmp_pf}")
        awk '
            $0 == "rdr-anchor \"zapret\"" || $0 == "anchor \"zapret\"" || $0 == "set limit table-entries 5000000" { next }
            { print }
        ' /etc/pf.conf > "${tmp_pf}"
        cat "${tmp_pf}" > /etc/pf.conf
    fi

    rm -f /etc/pf.anchors/zapret*
    pfctl -qf /etc/pf.conf 2>/dev/null || true
    killall tpws 2>/dev/null || true
    rm -rf "${ZAPRET_DIR}"

    info "macOS Zapret ve ${ZAPRET_DIR} kaldirildi."
}

macos_status() {
    info "macOS Zapret durum kontrolu:"
    if pgrep -fl tpws >/dev/null 2>&1; then
        pgrep -fl tpws || true
    else
        info "Calisan tpws sureci bulunamadi."
    fi
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        pfctl -s info 2>/dev/null || true
    else
        pfctl -s info 2>/dev/null || warn "pfctl -s info icin root yetkisi gerekebilir (sudo bash ${SCRIPT_PATH} status)."
    fi
}

# ==============================================================================
# DISPATCH & MENU
# ==============================================================================

run_action() {
    local action="$1"
    case "${OS_TYPE}:${action}" in
        linux:install)     linux_install ;;
        linux:uninstall)   linux_uninstall ;;
        linux:status)      linux_status ;;
        macos:install)     macos_install ;;
        macos:uninstall)   macos_uninstall ;;
        macos:status)      macos_status ;;
        *)
            err "Gecersiz islem: ${action} (OS: ${OS_TYPE})"
            exit 1
            ;;
    esac
}

show_menu() {
    local choice
    printf '\n=== Zapret Kurulum Yoneticisi (%s) ===\n' "${OS_TYPE}"
    printf '[1] Kur ve Baslat\n'
    printf '[2] Kaldir (Uninstall)\n'
    printf '[3] Durum Kontrolu (Status)\n'
    printf '[4] Cikis\n'
    printf 'Seciminiz [1-4]: '
    read -r choice || { printf '\n'; exit 0; }
    case "${choice}" in
        1) run_action "install" ;;
        2) run_action "uninstall" ;;
        3) run_action "status" ;;
        4) info "Cikis yapiliyor."; exit 0 ;;
        *) err "Gecersiz secim: ${choice}"; exit 1 ;;
    esac
}

usage() {
    printf 'Kullanim: %s [install [superonline|tt|vodafone]|uninstall|status]\n' "$0"
}

main() {
    detect_os

    if [[ $# -eq 0 ]]; then
        show_menu
    elif [[ $# -eq 1 ]]; then
        case "$1" in
            install|uninstall|status)
                run_action "$1"
                ;;
            -h|--help)
                usage
                ;;
            *)
                err "Bilinmeyen arguman: $1"
                usage >&2
                exit 1
                ;;
        esac
    elif [[ $# -eq 2 && "$1" == "install" ]]; then
        ISP_PROFILE="$2"
        run_action "install"
    else
        err "Gecersiz veya cok fazla arguman verildi."
        usage >&2
        exit 1
    fi
}

main "$@"
