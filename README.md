# own-zapret

**Linux**, **macOS** ve **Windows** icin [zapret](https://github.com/bol-van/zapret) DPI bypass kurulum, kaldirma ve durum kontrol araclari.

## Hizli Kurulum

### Linux / macOS
```bash
curl -fsSL https://raw.githubusercontent.com/CeroWalker/own-zapret/main/install.sh -o install.sh && bash install.sh
```

### Windows (PowerShell)
Yonetici olarak acilmasa bile betik otomatik UAC izni ister:
```powershell
irm https://raw.githubusercontent.com/CeroWalker/own-zapret/main/install.bat -OutFile install.bat; .\install.bat
```

## Komut Satiri Kullanimi

Argumansiz calistirildiginda interaktif menu acilir (`[1] Kur ve Baslat`, `[2] Kaldir`, `[3] Durum Kontrolu`, `[4] Cikis`). Dogrudan komutla da kullanilabilir:

```bash
# Linux / macOS
bash install.sh install
bash install.sh status
bash install.sh uninstall
```

```bat
:: Windows
install.bat install
install.bat status
install.bat uninstall
```

> **Ozel Host Listesi (Linux / macOS):** `install.sh` ile ayni dizinde `hosts.txt` dosyasi bulunursa varsayilan 29 domainlik gomulu liste yerine bu dosya kullanilir.

## Desteklenen Platformlar ve Strateji Ozeti

| Platform | Betik | Bilesenler | Strateji |
| :--- | :--- | :--- | :--- |
| **Linux** (`x86_64`, `arm64`, `x86`, `armv7`) | `install.sh` | `nfqws` + `nftables` / `iptables` + `systemd` (veya SysV) | TCP 80/443 `fake` + `badseq` (`increment=0`); UDP 443 ve 50000-65535 (`discord,stun`) `fake` (`repeats=3`) |
| **macOS** (Apple Silicon & Intel) | `install.sh` | `tpws` + `pf` + `LaunchDaemon` | TCP 80 `methodeol`; TCP 443 `split-pos=1,midsld` + `disorder` |
| **Windows** (x64) | `install.bat` | `winws.exe` + `WinDivert64` Windows servisi | TCP 80/443 `fake` + `badseq` (`increment=0`); UDP 443 ve 50000-65535 (`discord,stun`) `fake` (`repeats=3`) |

- `uninstall` islemi servisleri ve guvenlik duvari kurallarini temizler; ek olarak Linux/macOS'ta `/opt/zapret`, Windows'ta `C:\zapret` dizinini siler.

## Onemli Notlar

- **macOS UDP / Discord Ses Siniri:** macOS'ta `nfqws` / paket seviyesinde UDP desync bulunmadigi icin `tpws` (yalnizca TCP 80/443) kullanilir. Bu nedenle macOS kurulumu web/TCP baglantilarini kapsar; Discord ses kanallari (UDP 50000-65535) ve QUIC/UDP trafigi icin destek sinirlidir.
- **Windows Defender Uyarisi:** `WinDivert64.sys` ve `winws.exe` paket manipulasyonu yaptigi icin Windows Defender veya ucuncu parti antivirusler tarafindan yanlis pozitif (false positive) olarak engellenebilir. Indirme veya servis baslatma sirasinda sorun yasarsaniz **Windows Guvenligi > Virus ve tehdit korumasi > Dislamalar** altindan `C:\zapret` klasorunu dislama (exclusion) olarak ekleyin.

## Lisans

Bu proje [MIT Lisansi](LICENSE) altinda dagitilmaktadir.
