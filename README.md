# Ubuntu 26.04+ Post-Install & Workstation Scripts

Conjunto modular e idempotente de scripts en Bash para automatizar la post-instalación, el entorno de desarrollo, la virtualización, el flujo multimedia y la personalización de escritorio en **Ubuntu 26.04 LTS y versiones posteriores**.

> **Aviso de preferencia personal y uso libre:** Estos scripts reflejan **preferencias personales, flujos de trabajo y decisiones de configuración propias** (incluyendo paquetes, repositorios de terceros, perfiles de audio/video y ajustes de escritorio). Cualquier persona puede bifurcarlos, revisarlos, recortarlos o adaptarlos libremente a su hardware, distribución derivada o política de seguridad.

## Compatibilidad de versiones

| Versión / Base | Estado | Notas |
| :--- | :--- | :--- |
| **Ubuntu 26.04 LTS** | Objetivo principal | Base validada para fuentes DEB822, `libfuse2t64`, PipeWire-JACK y paquetes APT/Flatpak. |
| **Ubuntu 26.10+ (interinas / futuras)** | Compatible con revisión | Algunos paquetes específicos o nombres de extensiones GNOME pueden cambiar entre ciclos; los scripts filtran disponibilidad con `apt-cache show` cuando aplica. |
| **Derivadas DEB (Kubuntu, Pop!\_OS, etc.)** | Parcial / adaptable | Los scripts de GNOME Shell/Extensiones o lanzadores `.desktop` pueden requerir ajustes según el entorno de escritorio. |

## Requisitos previos

* Equipo con arquitectura `x86_64` (`amd64`) para los repositorios propietarios/externos incluidos en los bloques tardíos.
* Usuario normal con privilegios `sudo` (no ejecutes los scripts directamente como `root`).
* Conexión a internet para repositorios APT, Flathub y releases de GitHub.
* Si usas **Secure Boot** y cargas módulos DKMS como `msi_ec`, considera la inscripción de claves MOK.

## Cómo usar los scripts

### 1. Clonar y validar sintaxis

```bash
git clone https://github.com/samcalderonaguirre/Ubuntu26.04-or-plus-post-instalation.git
cd Ubuntu26.04-or-plus-post-instalation
chmod +x *.sh
bash -n *.sh
```

### 2. Ejecutar un script individual

```bash
./14-msi-ec-driver-ubuntu.sh
```

### 3. Ejecutar en secuencia o por rango

```bash
for script in 00-*.sh 01-*.sh 02-*.sh; do
  echo "=== Ejecutando $script ==="
  bash "$script"
done
```

### 4. Variables útiles en scripts concretos

* `USE_RUSTUP=1 ./26-cargo-rust-setup-ubuntu.sh` — Instala el toolchain de Rust mediante `rustup` en lugar de limitarse a los paquetes APT.
* `INSTALL_FFMPEG=0 ./27-scripts-conversion-multimedia-ubuntu.sh` — Genera los wrappers en `~/.local/bin` sin intentar instalar `ffmpeg` vía APT.

## Qué hace cada script (00–27)

Los bloques `00`–`08` corresponden a la fase base documentada del framework y los bloques `09`–`27` consolidan herramientas, contenedores, hardware, audio, aplicaciones y utilidades:

| \# | Script (referencia) | Función principal |
| :--- | :--- | :--- |
| **00–08** | Base del sistema | Preparación inicial del SO, sincronización RTC, códecs, aceleración VA-API/NVIDIA, configuración base de shell y soporte Flatpak/Flathub. |
| **09** | `09-editors-ghostty-ubuntu.sh` | Editores y terminal moderna (Ghostty, Sublime, VSCodium, Kate, Geany, etc.). |
| **10** | `10-virtualization-kvm-libvirt-ubuntu.sh` | Virtualización con KVM/Libvirt y `virt-manager`. |
| **11** | `11-homebrew-ubuntu.sh` | Instalación y configuración de Homebrew en Linux. |
| **12** | `12-containers-podman-distrobox-docker-ubuntu.sh` | Contenedores con Podman, Distrobox y Docker Engine (con respaldo para Ubuntu 26.04 LTS). |
| **13** | `13-nvidia-cuda-container-toolkit-ubuntu.sh` | Soporte NVIDIA CUDA / Container Toolkit y configuración CDI. |
| **14** | `14-msi-ec-driver-ubuntu.sh` | Compilación e instalación DKMS del controlador `msi-ec`, carga de `msi_ec` y verificación con reinicio controlado. |
| **15** | `15-mcontrolcenter-ubuntu.sh` | Instalación de `MControlCenter` (con `libqt6widgets6` y respaldo a release `.deb`). |
| **16** | `16-onlyoffice-ubuntu.sh` | Repositorio GPG idempotente e instalación de ONLYOFFICE Desktop Editors. |
| **17** | `17-ardour-pipewire-jack-ubuntu.sh` | Ardour, capa `pipewire-jack`, `qpwgraph`, grupo `audio` y lanzador `.desktop` para el menú de GNOME. |
| **18** | `18-audio-apps-k3b-ubuntu.sh` | Apps de audio en Flathub (Carla, Hydrogen, LMMS) y grabación óptica nativa en APT (K3b, `cdrdao`, `dvd+rw-tools`). |
| **19** | `19-apps-suite-ubuntu.sh` | Despliegue deduplicado y tolerante a fallos de suites APT y Flatpak (diseño, oficina, utilidades, seguridad). |
| **20** | `20-firefox-devedition-deb-ubuntu.sh` | Repo DEB822 de Mozilla con verificación GPG, pinning APT, retiro de Firefox Snap e instalación de Firefox Developer Edition. |
| **21** | `21-gnome-extensions-cli-tools-ubuntu.sh` | Extension Manager, Tweaks, extensiones GNOME Shell disponibles y utilidades CLI (`eza`, `bat`). |
| **22** | `22-aliases-eza-bat-ubuntu.sh` | Generación de `~/.bash_aliases` adaptado a APT (`update`, `install`, `remove`, `purge`, `search`), `eza`, `bat`/`batcat`, `update-grub` y carga en Bash/Zsh. |
| **23** | `23-browsers-editors-flatpak-ubuntu.sh` | Repositorios y paquetes de Google Chrome, Brave, Microsoft Edge, VS Code y VSCodium, más Spotify y Telegram en Flathub. |
| **24** | `24-appimage-support-ubuntu.sh` | Compatibilidad AppImage (`libfuse2t64` con respaldo a `libfuse2`), `~/Applications` y diagnóstico de AppArmor/Gear Lever. |
| **25** | `25-vm-curator-ubuntu.sh` | Dependencias QEMU/KVM y despliegue de `vm-curator` desde GitHub Releases (`.deb`, AppImage o respaldo `cargo`). |
| **26** | `26-cargo-rust-setup-ubuntu.sh` | Instalación de Cargo y Rust (APT o modo `rustup`) y configuración idempotente de `PATH` en Bash y Zsh. |
| **27** | `27-scripts-conversion-multimedia-ubuntu.sh` | Wrappers FFmpeg en `~/.local/bin` (`to_dnxhr`, `to_prores`, `to_h264`, `to_h265`, `to_vp9_yt`, `to_av1_yt`, `to_whatsapp`, `to_social`) y `PATH` multi-shell. |

## Buenas prácticas antes de ejecutar en producción

* Revisa los scripts `12`–`25` si tu entorno corporativo o personal restringe repositorios externos o snaps.
* Tras cambios en grupos (`audio`, `kvm`, `docker`, `libvirt`) o módulos del kernel (`msi_ec`), cierra sesión o reinicia.
* Si vas a publicar el repositorio, añade una licencia explícita (por ejemplo MIT o GPL-3.0) acorde con tus preferencias.