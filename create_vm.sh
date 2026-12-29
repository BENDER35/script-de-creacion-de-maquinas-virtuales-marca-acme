#!/bin/bash

# --- creador de maquinas virtuales marca acme ---
# Version: 2.0.0
# Features: debootstrap, chroot, Multi-Hypervisor, Guest Tools, Optional Packages, Wallpapers (Multi-Query), Host Safety

set -e
set -o pipefail

# --- Logging Setup ---
FECHA_HOY=$(date +%d-%m-%Y)
LOG_FILE="informe_imp_maqvirt(${FECHA_HOY}).log"

# Asegurar que el log sea un archivo nuevo en cada ejecución (si ya existe el del día, podemos rotarlo o añadir timestamp)
# Para cumplir estrictamente con "cree un nuevo archivo log", si ya existe uno del mismo día, le añadiremos un sufijo de tiempo para no sobrescribir sesiones previas
if [[ -f "$LOG_FILE" ]]; then
    mv -f -- "$LOG_FILE" "${LOG_FILE%.log}_$(date +%H%M%S).log" 2>/dev/null || true
fi

# Redirigir TODA la salida (stdout y stderr) al log y a la consola
exec > >(tee -a "$LOG_FILE") 2>&1

# --- Colores (solo en terminal) ---
if [[ -t 1 ]]; then
    C_RED=$'[0;31m'; C_YELLOW=$'[1;33m'; C_GREEN=$'[0;32m'; C_CYAN=$'[0;36m'; C_RESET=$'[0m'
else
    C_RED=""; C_YELLOW=""; C_GREEN=""; C_CYAN=""; C_RESET=""
fi

log() {
    local level="${2:-INFO}"
    local message="$1"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local color="$C_RESET"
    case "$level" in
        ERROR) color="$C_RED" ;;
        WARNING) color="$C_YELLOW" ;;
        INFO) color="$C_GREEN" ;;
        DEBUG) color="$C_CYAN" ;;
    esac
    echo "${color}[${timestamp}] [${level}] ${message}${C_RESET}" >&2
}

# --- Cleanup Trap ---
MOUNT_DIR=""
LOOP_DEV=""
CLEANUP_DONE=0
cleanup() {
    local exit_code=$?
    if [ $CLEANUP_DONE -eq 1 ]; then return; fi
    CLEANUP_DONE=1
    
    { set +x; } 2>/dev/null
    if [ $exit_code -ne 0 ] && [ $exit_code -ne 130 ]; then
        log "ERROR DETECTADO (Código: $exit_code). Iniciando limpieza de seguridad..." "ERROR"
    else
        log "Limpieza final de montajes y dispositivos..." "DEBUG"
    fi

    if [[ -n "$MOUNT_DIR" && -d "$MOUNT_DIR" && "$MOUNT_DIR" == /tmp/vm_mount.* ]]; then
        log "Desmontando sistemas de archivos en $MOUNT_DIR..." "DEBUG"
        for d in run sys proc dev/pts dev tmp/wallpapers; do
            if mountpoint -q "$MOUNT_DIR/$d"; then
                sudo umount -l "$MOUNT_DIR/$d" 2>/dev/null || true
            fi
        done
        if mountpoint -q "$MOUNT_DIR"; then
            sudo umount -l "$MOUNT_DIR" 2>/dev/null || true
        fi
        rm -rf -- "$MOUNT_DIR"
    fi
    if [[ -n "$LOOP_DEV" && "$LOOP_DEV" == /dev/loop* ]]; then
        log "Liberando dispositivo loop $LOOP_DEV..." "DEBUG"
        sudo losetup -d "$LOOP_DEV" 2>/dev/null || true
    fi
    if [[ -n "$KEYRING_DIR" && -d "$KEYRING_DIR" && "$KEYRING_DIR" == /tmp/vm_keyring.* ]]; then
        rm -rf -- "$KEYRING_DIR" 2>/dev/null || true
    fi
    log "Proceso terminado." "DEBUG"
}
trap cleanup ERR EXIT INT TERM

# --- Help Function ---
show_help() {
    cat <<EOF
Uso: sudo $0 [OPCIONES]

Creador de Máquinas Virtuales Marca Acme v2.0.0 - Automatización para Sistemas y Programación.

Opciones principales:
  --help                Muestra esta ayuda.
  --name NOMBRE         Nombre de la VM (defecto: acme_vm_[timestamp]). Solo [a-zA-Z0-9._-].
  --os SO               Sistema: ubuntu, debian, kali, parrot, mx, mint, lmde (defecto: ubuntu).
                        mint = Linux Mint (base Ubuntu). lmde = Linux Mint Debian Edition (base Debian).
  --codename CODENAME   Codename de la release (ej: noble, bookworm, trixie). Permite versiones antiguas/EOL.
  --edition EDICION     Kali: default, large, everything, headless, core, purple.
                        Parrot: security, home, core, htb. MX: xfce, kde, fluxbox, ahs.
  --hyp HYPERVISOR      vbox, vmware, qemu, raw, rootfs, vagrant, hyperv (defecto: vbox).
  --ram MB              RAM en MB (defecto: 2048).
  --disk SIZE           Tamaño de disco (ej: 20G, 51200M) (defecto: 50G).
  --cpucores NUM        Núcleos de CPU (defecto: 2).
  --user USER           Usuario del sistema (defecto: arbol).
  --pass PASS           Contraseña (NO recomendado en CLI; usar --pass-file o prompt).
  --pass-file RUTA      Leer contraseña desde archivo (primera línea).
  --sudo-nopasswd       Concede NOPASSWD:ALL al usuario (por defecto: sí, por compatibilidad).
  --no-sudo-nopasswd    No concede NOPASSWD:ALL; el usuario queda en grupo sudo con contraseña.
  --flatpak PKGS        Flatpaks separados por comas (ej: org.videolan.VLC).
  --snap PKGS           Snaps separados por comas.
  --apt PKGS            Paquetes APT extra separados por comas.
  --desktop DESKTOP     gnome,kde,xfce,lxde,lxqt,budgie,cinnamon,mate,unity,kylin,edubuntu,
                        ubuntustudio,server,minimal,skolelinux,none y prefijos kali-/parrot-/mx-/mint-/lmde-.
  --mirror URL          Mirror personalizado.
  --locale LOCALE       Locale (defecto: detectado o es_ES.UTF-8).
  --keymap KEYMAP       Teclado (defecto: es).
  --timezone TZ         Zona horaria (defecto: detectada o Europe/Madrid).
  --non-interactive     No hace preguntas; falla si faltan datos obligatorios.
  --dry-run             Muestra la configuración resuelta y sale sin crear la VM.
  --yes                 Acepta confirmaciones por defecto.
  --force               Permite sobrescribir artefactos existentes.
  --verbose             Activa modo de depuración (set -x).

Ejemplos:
  sudo $0 --name lab --os parrot --edition security --desktop xfce --ram 4096
  sudo $0 --name mint --os mint --desktop mint-cinnamon --ram 3072 --hyp qemu
  sudo $0 --name old --os ubuntu --codename focal --desktop xfce --dry-run

Notas:
  - Requiere privilegios de root (o sudo) para montar discos y ejecutar debootstrap.
  - Las versiones marcadas "sin soporte" pueden construirse, pero no reciben actualizaciones oficiales.
  - Kali/Parrot son rolling; MX/Mint/LMDE siguen la base Debian/Ubuntu indicada.
EOF
    exit 0
}

# --- Default Configurations ---
VM_RAM=2048
VM_CPUS=2
VM_DISK_SIZE="50G"
VM_DIR="./vms"
CONFIG_DIR="./configs"
OPT_APT=""
OPT_FLATPAK=""
OPT_SNAP=""
DESKTOP=""
COMPRESS_FORMAT=""
LOCALE=$(echo "${LANG:-}" | cut -d. -f1)
[[ -n "$LOCALE" ]] && LOCALE="${LOCALE}.UTF-8" || LOCALE="es_ES.UTF-8"
[[ "$LOCALE" == ".UTF-8" ]] && LOCALE="es_ES.UTF-8"
KEYMAP="es"
TIMEZONE=$(cat /etc/timezone 2>/dev/null || echo "Europe/Madrid")
VM_USER=""
VM_PASS=""
PASS_FILE=""
SELECTED_MIRROR=""
MX_MIRROR="http://mxrepo.com/mx/repo/"
LM_MIRROR="http://packages.linuxmint.com/"
LM_SUITE=""
WALLHAVEN_QUERY=""
LOCAL_WP_DIR=""
EXTREPOS=""
OS=""
OS_CODENAME=""
DISTRO_EDITION=""
HYPERVISOR=""
KEYRING_DIR=""
BOOTSTRAP_KEYRING=""
GUEST_KEYRING_NAME=""
MX_GUEST_KEYRING=""
LM_GUEST_KEYRING=""
VERBOSE_MODE="n"
NON_INTERACTIVE="n"
DRY_RUN="n"
FORCE_OVERWRITE="n"
ASSUME_YES="n"
SUDO_NOPASSWD="y"   # compatibilidad por defecto; usar --no-sudo-nopasswd para endurecer
SCRIPT_VERSION="2.0.0"

# --- Argument Parsing ---
while [[ "$#" -gt 0 ]]; do
    case $1 in
        --help|-h) show_help ;;
        --name) NAME="${2:-}"; shift ;;
        --os) OS="${2:-}"; shift ;;
        --codename) OS_CODENAME="${2:-}"; shift ;;
        --edition) DISTRO_EDITION="${2:-}"; shift ;;
        --hyp) HYPERVISOR="${2:-}"; shift ;;
        --ram) VM_RAM="${2:-}"; shift ;;
        --disk) VM_DISK_SIZE="${2:-}"; shift ;;
        --cpucores) VM_CPUS="${2:-}"; shift ;;
        --user) VM_USER="${2:-}"; shift ;;
        --pass) VM_PASS="${2:-}"; shift ;;
        --pass-file) PASS_FILE="${2:-}"; shift ;;
        --sudo-nopasswd) SUDO_NOPASSWD="y" ;;
        --no-sudo-nopasswd) SUDO_NOPASSWD="n" ;;
        --apt) OPT_APT="${2:-}"; shift ;;
        --flatpak) OPT_FLATPAK="${2:-}"; shift ;;
        --snap) OPT_SNAP="${2:-}"; shift ;;
        --desktop) DESKTOP="${2:-}"; shift ;;
        --mirror) SELECTED_MIRROR="${2:-}"; shift ;;
        --locale) LOCALE="${2:-}"; shift ;;
        --keymap) KEYMAP="${2:-}"; shift ;;
        --timezone) TIMEZONE="${2:-}"; shift ;;
        --non-interactive) NON_INTERACTIVE="y" ;;
        --dry-run) DRY_RUN="y" ;;
        --yes|-y) ASSUME_YES="y" ;;
        --force) FORCE_OVERWRITE="y" ;;
        --verbose) VERBOSE_MODE="s" ;;
        *) log "Opción desconocida: $1" "ERROR"; show_help ;;
    esac
    shift
done

# --- Utilidades de validación ---
is_supported_os() { case "$1" in ubuntu|debian|kali|parrot|mx|mint|lmde) return 0 ;; *) return 1 ;; esac; }
is_supported_hyp() { case "$1" in vbox|vmware|qemu|raw|rootfs|vagrant|hyperv) return 0 ;; *) return 1 ;; esac; }
validate_name() { [[ "$1" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}$ ]]; }
validate_uint() { [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -gt 0 ]; }
validate_disk() { [[ "$1" =~ ^[0-9]+([.][0-9]+)?[MGTP]?$ ]]; }

require_root_or_sudo() {
    if [[ $EUID -eq 0 ]]; then return 0; fi
    if ! command -v sudo &>/dev/null; then
        log "Este script requiere root o sudo. Instala sudo o ejecútalo como root." "ERROR"; exit 1
    fi
    # Verificar acceso sudo (no interactivo en --non-interactive)
    if ! sudo -n true 2>/dev/null; then
        if [[ "$NON_INTERACTIVE" == "y" ]]; then
            log "Se requiere sudo sin contraseña en modo --non-interactive, o ejecuta como root." "ERROR"; exit 1
        fi
        log "Se solicitarán privilegios sudo para operaciones de montaje/debootstrap..." "INFO"
        sudo -v || { log "No se pudo obtener sudo." "ERROR"; exit 1; }
    fi
}

# --- Validación de argumentos ---
if [[ -n "$OS" ]] && ! is_supported_os "$OS"; then
    log "Sistema operativo no soportado: '$OS'. Use: ubuntu, debian, kali, parrot, mx, mint o lmde." "ERROR"; exit 1
fi
if [[ -n "$HYPERVISOR" ]] && ! is_supported_hyp "$HYPERVISOR"; then
    log "Hypervisor no soportado: '$HYPERVISOR'. Use: vbox, vmware, qemu, raw, rootfs, vagrant o hyperv." "ERROR"; exit 1
fi
if [[ -n "$NAME" ]] && ! validate_name "$NAME"; then
    log "Nombre inválido '$NAME'. Use solo letras, números, '.', '_' o '-' (máx 64, sin espacios ni rutas)." "ERROR"; exit 1
fi
if ! validate_uint "$VM_RAM"; then log "RAM inválida: '$VM_RAM' (debe ser entero positivo en MB)." "ERROR"; exit 1; fi
if ! validate_uint "$VM_CPUS"; then log "CPU cores inválido: '$VM_CPUS'." "ERROR"; exit 1; fi
if ! validate_disk "$VM_DISK_SIZE"; then log "Tamaño de disco inválido: '$VM_DISK_SIZE' (ej: 20G, 51200M)." "ERROR"; exit 1; fi
if [[ -n "$PASS_FILE" ]]; then
    if [[ ! -r "$PASS_FILE" ]]; then log "No se puede leer --pass-file: $PASS_FILE" "ERROR"; exit 1; fi
    VM_PASS=$(head -n 1 -- "$PASS_FILE")
fi
if [[ -n "$VM_PASS" && "$NON_INTERACTIVE" != "y" ]]; then
    log "Aviso: --pass expone la contraseña en historial/procesos. Prefiere --pass-file o el prompt interactivo." "WARNING"
fi

# --- Mirror Selection Logic ---
find_fastest_mirror() {
    local os=$1
    local mirrors=()
    log "Analizando mirrors para encontrar el más rápido..."
    case "$os" in
        kali) echo "http://http.kali.org/kali/"; return ;;
        parrot) echo "https://deb.parrot.sh/parrot/"; return ;;
    esac
    if [[ "$os" == "ubuntu" || "$os" == "mint" ]]; then
        mirrors=($(curl -s http://mirrors.ubuntu.com/mirrors.txt | head -n 10))
        [[ ${#mirrors[@]} -eq 0 ]] && mirrors=("http://archive.ubuntu.com/ubuntu/" "http://es.archive.ubuntu.com/ubuntu/")
    else
        mirrors=("http://deb.debian.org/debian/" "http://ftp.es.debian.org/debian/" "http://mirror.hetzner.com/debian/")
    fi
    
    local fastest=""
    local min_time=999
    for m in "${mirrors[@]}"; do
        [[ "${m: -1}" != "/" ]] && m="${m}/"
        # Usar curl de forma silenciosa y capturar solo el tiempo total. Forzar punto decimal.
        local time=$(curl -o /dev/null -s -I -w '%{time_total}' --connect-timeout 2 --max-time 3 "$m" | tr ',' '.' || echo 999)
        # Validar que time sea un número antes de pasarlo a bc
        if [[ ! "$time" =~ ^[0-9.]+$ ]]; then time=999; fi
        
        if (( $(echo "$time < $min_time" | bc -l) )); then
            min_time=$time; fastest=$m
        fi
    done
    [[ -n "$fastest" ]] || fastest=$([[ "$os" == "ubuntu" || "$os" == "mint" ]] && echo "http://archive.ubuntu.com/ubuntu/" || echo "http://deb.debian.org/debian/")
    echo "$fastest"
}

find_mirror_by_country() {
    local os=$1
    case "$os" in
        kali) echo "http://http.kali.org/kali/"; return ;;
        parrot) echo "https://deb.parrot.sh/parrot/"; return ;;
    esac
    log "Detectando país por geolocalización IP..."
    local country=$(curl -s --connect-timeout 2 https://ipapi.co/country/ | tr '[:upper:]' '[:lower:]' || true)
    
    if [[ -z "$country" || ${#country} -ne 2 ]]; then
        log "No se pudo detectar el país, usando mirror global." "WARNING"
        [[ "$os" == "ubuntu" || "$os" == "mint" ]] && echo "http://archive.ubuntu.com/ubuntu/" || echo "http://deb.debian.org/debian/"
        return
    fi
    
    log "País detectado: $country"
    if [[ "$os" == "ubuntu" || "$os" == "mint" ]]; then
        echo "http://${country}.archive.ubuntu.com/ubuntu/"
    else
        echo "http://ftp.${country}.debian.org/debian/"
    fi
}

find_fastest_mirror_parallel() {
    local os=$1
    local mirrors=()
    log "Iniciando testeo de red paralelo para encontrar el mejor mirror..."
    case "$os" in
        kali) echo "http://http.kali.org/kali/"; return ;;
        parrot) echo "https://deb.parrot.sh/parrot/"; return ;;
    esac

    if [[ "$os" == "ubuntu" || "$os" == "mint" ]]; then
        mirrors=($(curl -s --connect-timeout 2 http://mirrors.ubuntu.com/mirrors.txt))
    else
        # Para Debian, usamos una lista de mirrors conocidos de alta velocidad
        mirrors=("http://deb.debian.org/debian/" "http://ftp.de.debian.org/debian/" "http://ftp.us.debian.org/debian/" "http://ftp.fr.debian.org/debian/" "http://ftp.es.debian.org/debian/" "http://mirror.hetzner.com/debian/")
    fi
    
    [[ ${#mirrors[@]} -eq 0 ]] && mirrors=($([[ "$os" == "ubuntu" || "$os" == "mint" ]] && echo "http://archive.ubuntu.com/ubuntu/" || echo "http://deb.debian.org/debian/"))

    local tmp_results=$(mktemp)
    
    # Lanzar pruebas en paralelo
    for m in "${mirrors[@]}"; do
        (
            [[ "${m: -1}" != "/" ]] && m="${m}/"
            local time=$(curl -o /dev/null -s -I -w '%{time_total}' --connect-timeout 2 --max-time 3 "$m" | tr ',' '.' || echo 999)
            if [[ ! "$time" =~ ^[0-9.]+$ ]]; then time=999; fi
            echo "$time $m" >> "$tmp_results"
        ) &
    done
    wait # Esperar a que terminen todos los procesos de fondo
    
    local fastest=$(sort -n "$tmp_results" | head -n 1 | awk '{print $2}')
    rm -f "$tmp_results"
    
    [[ -n "$fastest" ]] || fastest=$([[ "$os" == "ubuntu" || "$os" == "mint" ]] && echo "http://archive.ubuntu.com/ubuntu/" || echo "http://deb.debian.org/debian/")
    log "Mirror más rápido detectado: $fastest"
    echo "$fastest"
}

fetch_latest_versions() {
    log "Detectando codename del sistema..." "DEBUG"
    # Respetar un codename ya seleccionado por el usuario (--os o menú)
    if [[ -n "$OS_CODENAME" ]]; then
        log "Usando codename seleccionado: $OS ($OS_CODENAME)" "INFO"
    else
        case "$OS" in
            ubuntu)
                OS_CODENAME=$(curl -fsSL --connect-timeout 5 https://changelogs.ubuntu.com/meta-release 2>/dev/null | grep "Dist: " | tail -1 | awk '{print $2}' || true)
                [[ -z "$OS_CODENAME" ]] && OS_CODENAME="noble"
                ;;
            kali)
                OS_CODENAME="kali-rolling"
                ;;
            parrot)
                OS_CODENAME="parrot"
                ;;
            mx)
                # MX Linux se basa en Debian Stable (trixie = Debian 13)
                OS_CODENAME="trixie"
                ;;
            mint)
                # Linux Mint 22.x se basa en Ubuntu 24.04 (noble)
                OS_CODENAME="noble"
                ;;
            lmde)
                # LMDE 7 "Gigi" se basa en Debian 13 (trixie)
                OS_CODENAME="trixie"
                ;;
            *)
                # Debian: codename de la rama estable actual
                OS_CODENAME=$(curl -fsSL --connect-timeout 5 http://ftp.debian.org/debian/dists/stable/Release 2>/dev/null | grep "^Codename:" | awk '{print $2}' || true)
                [[ -z "$OS_CODENAME" ]] && OS_CODENAME="trixie"
                ;;
        esac
    fi

    # Ajuste automático de mirrors para releases antiguas/sin soporte
    if [[ "$OS" == "ubuntu" ]]; then
        case "$OS_CODENAME" in
            trusty|xenial|bionic|cosmic|disco|eoan|groovy|hirsute|impish|kinetic|lunar|mantic)
                OS_SUPPORT_STATUS="${OS_SUPPORT_STATUS:-no}"
                [[ -z "$SELECTED_MIRROR" || "$SELECTED_MIRROR" == "http://archive.ubuntu.com/ubuntu/" ]] && SELECTED_MIRROR="http://old-releases.ubuntu.com/ubuntu/"
                log "Ubuntu '$OS_CODENAME' es una release antigua/sin soporte; usando mirror old-releases.ubuntu.com." "WARNING"
                ;;
        esac
    elif [[ "$OS" == "debian" ]]; then
        case "$OS_CODENAME" in
            jessie|stretch|buster)
                OS_SUPPORT_STATUS="${OS_SUPPORT_STATUS:-no}"
                [[ -z "$SELECTED_MIRROR" || "$SELECTED_MIRROR" == "http://deb.debian.org/debian/" ]] && SELECTED_MIRROR="http://archive.debian.org/debian/"
                log "Debian '$OS_CODENAME' es una release antigua/sin soporte; usando mirror archive.debian.org." "WARNING"
                ;;
        esac
    fi

    if [[ -z "$OS_CODENAME" ]]; then
        log "Error al detectar codename, usando valores por defecto." "WARNING"
        [[ "$OS" == "ubuntu" ]] && OS_CODENAME="noble" || OS_CODENAME="trixie"
    fi
    log "Objetivo detectado: $OS ($OS_CODENAME)${OS_SUPPORT_STATUS:+ [soporte=$OS_SUPPORT_STATUS]}" "INFO"
}

analyze_snaps() {
    local snaps=$1
    [[ -z "$snaps" ]] && return
    if ! command -v snap &> /dev/null; then
        log "Comando 'snap' no encontrado en el host. Se delegará toda la detección a la VM." "WARNING"
        SNAP_DATA_HOST=""
        return
    fi
    log "Analizando snaps seleccionados en el host ($snaps)..." "INFO"
    SNAP_DATA_HOST=""
    for s in ${snaps//,/ }; do
        log "Consultando info de: $s..." "DEBUG"
        local info=$(snap info "$s" 2>/dev/null || echo "")
        local flags=""
        if echo "$info" | grep -q "classic"; then
            flags="--classic"
        fi
        # Si no hay versión estable pero sí otras, marcamos para que la VM pruebe canales
        SNAP_DATA_HOST+="${s}:${flags} "
    done
    SNAP_DATA_HOST=$(echo "$SNAP_DATA_HOST" | xargs)
}

check_dependencies() {
    log "Verificando dependencias en el host para $HYPERVISOR..." "INFO"
    local deps=("curl" "qemu-img" "zip" "7z" "rar" "openssl" "bc" "jq" "debootstrap" "parted" "kpartx" "binfmt-support" "qemu-user-static" "tar" "gzip")
    [[ "$HYPERVISOR" == "vbox" ]] && deps+=("VBoxManage")
    
    local missing=()
    for dep in "${deps[@]}"; do
        local found=0
        log "Comprobando: $dep" "DEBUG"
        if command -v "$dep" &> /dev/null; then
            found=1
        elif dpkg-query -W -f='${Status}' "$dep" 2>/dev/null | grep -q "ok installed"; then
            found=1
        elif [[ "$dep" == "binfmt-support" ]] && [[ -f /usr/sbin/update-binfmts ]]; then
            found=1
        elif [[ "$dep" == "qemu-user-static" ]] && (ls /usr/bin/qemu-*-static &>/dev/null || ls /usr/bin/qemu-*-binfmt &>/dev/null); then
            found=1
        fi
        
        if [[ $found -eq 0 ]]; then
            # Special case for 7z and rar which might have different package names
            if [[ "$dep" == "7z" ]] && (command -v 7z &> /dev/null || command -v 7zr &> /dev/null); then continue; fi
            if [[ "$dep" == "rar" ]] && (command -v rar &> /dev/null || command -v unrar &> /dev/null); then continue; fi
            log "Falta dependencia: $dep" "WARNING"
            missing+=("$dep")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        log "Instalando dependencias faltantes: ${missing[*]}" "INFO"
        sudo apt-get update || log "No se pudo actualizar la lista de paquetes del host." "WARNING"
        # Use a more robust install that handles potential package name variations.
        # Los fallos no son fatales: se avisa y se continúa (p.ej. qemu-user no es necesario en builds amd64).
        for m in "${missing[@]}"; do
            case $m in
                7z) sudo apt-get install -y p7zip-full || sudo apt-get install -y p7zip || log "No se pudo instalar 7z (p7zip)." "WARNING" ;;
                rar) sudo apt-get install -y unrar-free || sudo apt-get install -y rar || log "No se pudo instalar rar/unrar." "WARNING" ;;
                qemu-user-static) sudo apt-get install -y qemu-user-static || sudo apt-get install -y qemu-user-binfmt || sudo apt-get install -y qemu-user-binfmt-hwe || log "No se pudo instalar emulación qemu-user (no necesaria para builds amd64)." "WARNING" ;;
                VBoxManage) log "VBoxManage no encontrado. Instala VirtualBox para exportar en formato VDI." "WARNING" ;;
                *) sudo apt-get install -y "$m" || log "No se pudo instalar $m." "WARNING" ;;
            esac
        done
    else
        log "Todas las dependencias están presentes." "INFO"
    fi
}

# --- Catálogos de releases (estado de soporte orientativo) ---
# Formato: codename|etiqueta|soporte(yes/no/rolling)
UBUNTU_RELEASES=(
  "noble|24.04 LTS Noble Numbat|yes"
  "jammy|22.04 LTS Jammy Jellyfish|yes"
  "focal|20.04 LTS Focal Fossa|no"
  "bionic|18.04 LTS Bionic Beaver|no"
  "xenial|16.04 LTS Xenial Xerus|no"
  "trusty|14.04 LTS Trusty Tahr|no"
  "oracular|24.10 Oracular Oriole|no"
  "mantic|23.10 Mantic Minotaur|no"
  "lunar|23.04 Lunar Lobster|no"
  "kinetic|22.10 Kinetic Kudu|no"
  "impish|21.10 Impish Indri|no"
  "hirsute|21.04 Hirsute Hippo|no"
  "groovy|20.10 Groovy Gorilla|no"
  "eoan|19.10 Eoan Ermine|no"
  "disco|19.04 Disco Dingo|no"
  "cosmic|18.10 Cosmic Cuttlefish|no"
  "plucky|25.04 Plucky Puffin|no"
  "questing|25.10 Questing Quokka|yes"
  "resolute|26.04 Resolute Raccoon (development)|yes"
)
DEBIAN_RELEASES=(
  "bookworm|12 Bookworm (oldstable)|yes"
  "trixie|13 Trixie (stable)|yes"
  "forky|14 Forky (testing)|yes"
  "sid|Sid (unstable/rolling)|rolling"
  "bullseye|11 Bullseye (oldoldstable LTS)|yes"
  "buster|10 Buster (ELTS, sin soporte estándar)|no"
  "stretch|9 Stretch (ELTS, sin soporte estándar)|no"
  "jessie|8 Jessie (ELTS, sin soporte estándar)|no"
)

print_release_catalog() {
    local os="$1"
    local i=1
    if [[ "$os" == "ubuntu" ]]; then
        for entry in "${UBUNTU_RELEASES[@]}"; do
            IFS='|' read -r code label support <<< "$entry"
            local mark=""; [[ "$support" == "no" ]] && mark=" [SIN SOPORTE]"
            echo "  $i) $label ($code)$mark"
            ((i++))
        done
    else
        for entry in "${DEBIAN_RELEASES[@]}"; do
            IFS='|' read -r code label support <<< "$entry"
            local mark=""; [[ "$support" == "no" ]] && mark=" [SIN SOPORTE]"
            echo "  $i) $label ($code)$mark"
            ((i++))
        done
    fi
    echo "  $i) Otro codename (manual)"
}

resolve_release_choice() {
    local os="$1" choice="$2"
    local arr_name="UBUNTU_RELEASES[@]"
    [[ "$os" == "debian" ]] && arr_name="DEBIAN_RELEASES[@]"
    local i=1
    for entry in "${!arr_name}"; do
        IFS='|' read -r code label support <<< "$entry"
        if [[ "$choice" == "$i" ]]; then
            OS_CODENAME="$code"
            OS_SUPPORT_STATUS="$support"
            OS_RELEASE_LABEL="$label"
            return 0
        fi
        ((i++))
    done
    # manual
    return 1
}

OS_SUPPORT_STATUS=""
OS_RELEASE_LABEL=""

# --- Menu ---
echo "--- CONFIGURACIÓN: creador de maquinas virtuales marca acme v${SCRIPT_VERSION} ---"

if [[ -z "$NAME" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        NAME="acme_vm_$(date +%s)"
        log "Modo no interactivo: usando nombre por defecto $NAME" "INFO"
    else
        read -r -p "Nombre de la VM: " NAME
        [[ -z "$NAME" ]] && NAME="acme_vm_$(date +%s)"
    fi
fi
if ! validate_name "$NAME"; then
    log "Nombre inválido '$NAME'. Use solo letras, números, '.', '_' o '-' (máx 64)." "ERROR"; exit 1
fi

if [[ -z "$HYPERVISOR" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        HYPERVISOR="vbox"
    else
        echo "Formato/Hypervisor: 1) VirtualBox 2) VMware 3) QEMU 4) RAW 5) RootFS 6) Vagrant 7) Hyper-V"
        read -r -p "Opción [1]: " hyp_opt
        case $hyp_opt in
            2) HYPERVISOR="vmware" ;;
            3) HYPERVISOR="qemu" ;;
            4) HYPERVISOR="raw" ;;
            5) HYPERVISOR="rootfs" ;;
            6) HYPERVISOR="vagrant" ;;
            7) HYPERVISOR="hyperv" ;;
            *) HYPERVISOR="vbox" ;;
        esac
    fi
fi

if [[ "$DRY_RUN" != "y" ]]; then
    require_root_or_sudo
    check_dependencies
else
    log "Dry-run: se omite instalación de dependencias del host y no se requieren privilegios." "INFO"
fi

if [[ -z "$OS" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        OS="ubuntu"
    else
        echo "Sistema: 1) Ubuntu 2) Debian 3) Kali Linux 4) Parrot Security 5) MX Linux 6) Linux Mint 7) LMDE (Linux Mint Debian Edition)"
        read -r -p "Opción [1]: " os_opt
        case $os_opt in
            2) OS="debian" ;;
            3) OS="kali" ;;
            4) OS="parrot" ;;
            5) OS="mx" ;;
            6) OS="mint" ;;
            7) OS="lmde" ;;
            *) OS="ubuntu" ;;
        esac
    fi
fi

# Suite del repositorio de Linux Mint (Mint basado en Ubuntu / LMDE basado en Debian)
if [[ "$OS" == "mint" ]]; then
    LM_SUITE="zena"      # Linux Mint 22.3 (base Ubuntu Noble)
elif [[ "$OS" == "lmde" ]]; then
    LM_SUITE="gigi"      # LMDE 7 (base Debian Trixie)
fi

# --- Selección de versión / edición según el sistema ---
if [[ "$OS" == "ubuntu" && -z "$OS_CODENAME" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        OS_CODENAME="noble"; OS_SUPPORT_STATUS="yes"; OS_RELEASE_LABEL="24.04 LTS Noble Numbat"
    else
        echo "Versión Ubuntu (soportadas y antiguas; las antiguas se marcan [SIN SOPORTE]):"
        print_release_catalog ubuntu
        read -r -p "Opción [1]: " ubuntu_opt
        ubuntu_opt=${ubuntu_opt:-1}
        if ! resolve_release_choice ubuntu "$ubuntu_opt"; then
            read -r -p "Codename Ubuntu (ej: focal, bionic, xenial, trusty): " ubuntu_ver
            OS_CODENAME="${ubuntu_ver:-noble}"
            OS_SUPPORT_STATUS="unknown"; OS_RELEASE_LABEL="Codename manual"
        fi
        # Verificar soporte vía meta-release cuando sea posible
        if [[ "$OS_SUPPORT_STATUS" == "unknown" ]] && command -v curl >/dev/null 2>&1; then
            if curl -fsSL --connect-timeout 3 https://changelogs.ubuntu.com/meta-release 2>/dev/null | grep -q "^Dist: ${OS_CODENAME}$"; then
                OS_SUPPORT_STATUS="yes"
            else
                OS_SUPPORT_STATUS="no"
            fi
        fi
    fi
    if [[ "$OS_SUPPORT_STATUS" == "no" ]]; then
        log "ADVERTENCIA: Ubuntu '$OS_CODENAME' está SIN SOPORTE oficial. Se intentará crear la VM igualmente (solo bajo demanda/compatibilidad)." "WARNING"
        if [[ "$NON_INTERACTIVE" != "y" && "$ASSUME_YES" != "y" ]]; then
            read -r -p "Continuar con Ubuntu '$OS_CODENAME' sin soporte? (s/N): " _cont
            [[ "$_cont" == "s" || "$_cont" == "S" ]] || { log "Operación cancelada por el usuario." "ERROR"; exit 1; }
        fi
    fi
elif [[ "$OS" == "debian" && -z "$OS_CODENAME" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        OS_CODENAME="" # autodetectar stable
    else
        echo "Versión Debian (incluye antiguas y ramas especiales; las antiguas se marcan [SIN SOPORTE]):"
        print_release_catalog debian
        read -r -p "Opción [1]: " deb_opt
        deb_opt=${deb_opt:-1}
        if ! resolve_release_choice debian "$deb_opt"; then
            read -r -p "Codename Debian (ej: buster, stretch, jessie): " deb_ver
            OS_CODENAME="${deb_ver:-}"
            OS_SUPPORT_STATUS="unknown"; OS_RELEASE_LABEL="Codename manual"
        fi
        if [[ "$OS_SUPPORT_STATUS" == "no" ]]; then
            log "ADVERTENCIA: Debian '$OS_CODENAME' está SIN SOPORTE estándar (puede requerir archive.debian.org)." "WARNING"
            if [[ "$NON_INTERACTIVE" != "y" && "$ASSUME_YES" != "y" ]]; then
                read -r -p "Continuar con Debian '$OS_CODENAME' sin soporte? (s/N): " _cont
                [[ "$_cont" == "s" || "$_cont" == "S" ]] || { log "Operación cancelada por el usuario." "ERROR"; exit 1; }
            fi
        fi
    fi
fi

if [[ "$OS" == "kali" && -z "$DISTRO_EDITION" ]]; then
  if [[ "$NON_INTERACTIVE" == "y" ]]; then DISTRO_EDITION="default"; else
    echo "Tipo de instalación Kali: 1) Default (recomendado) 2) Large 3) Everything 4) Headless 5) Core 6) Purple (defensivo)"
    read -r -p "Opción [1]: " kali_ed
    case $kali_ed in
        2) DISTRO_EDITION="large" ;;
        3) DISTRO_EDITION="everything" ;;
        4) DISTRO_EDITION="headless" ;;
        5) DISTRO_EDITION="core" ;;
        6) DISTRO_EDITION="purple" ;;
        *) DISTRO_EDITION="default" ;;
    esac
  fi
fi

if [[ "$OS" == "parrot" && -z "$DISTRO_EDITION" ]]; then
  if [[ "$NON_INTERACTIVE" == "y" ]]; then DISTRO_EDITION="security"; else
    echo "Edición Parrot: 1) Security (suite de seguridad, recomendado) 2) Home 3) Core 4) Hack The Box"
    read -r -p "Opción [1]: " parrot_ed
    case $parrot_ed in
        2) DISTRO_EDITION="home" ;;
        3) DISTRO_EDITION="core" ;;
        4) DISTRO_EDITION="htb" ;;
        *) DISTRO_EDITION="security" ;;
    esac
  fi
fi

if [[ "$OS" == "mx" && -z "$DISTRO_EDITION" ]]; then
  if [[ "$NON_INTERACTIVE" == "y" ]]; then DISTRO_EDITION="xfce"; else
    echo "Edición MX Linux: 1) XFCE (predeterminada, recomendada) 2) KDE Plasma 3) Fluxbox 4) AHS (kernel más reciente)"
    read -r -p "Opción [1]: " mx_ed
    case $mx_ed in
        2) DISTRO_EDITION="kde" ;;
        3) DISTRO_EDITION="fluxbox" ;;
        4) DISTRO_EDITION="ahs" ;;
        *) DISTRO_EDITION="xfce" ;;
    esac
  fi
fi

if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "RAM (MB) [$VM_RAM]: " input_ram; [[ -n "${input_ram:-}" ]] && VM_RAM="$input_ram"; fi
if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "Disco (ej: 50G) [$VM_DISK_SIZE]: " input_disk; [[ -n "${input_disk:-}" ]] && VM_DISK_SIZE="$input_disk"; fi
# Normalizar: quitar espacios y cambiar coma por punto decimal para herramientas (qemu-img, etc)
VM_DISK_SIZE=${VM_DISK_SIZE// /}
VM_DISK_SIZE=${VM_DISK_SIZE//,/.}
# Validación de tamaño de disco: si es numérico (entero o decimal), añadir 'G' por defecto
if [[ "$VM_DISK_SIZE" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    log "No se detectó unidad en el tamaño del disco, asumiendo Gigabytes (G)." "WARNING"
    VM_DISK_SIZE="${VM_DISK_SIZE}G"
fi

if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "Núcleos de CPU [$VM_CPUS]: " input_cpus; [[ -n "${input_cpus:-}" ]] && VM_CPUS="$input_cpus"; fi

if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "Idioma [$LOCALE]: " input_locale; [[ -n "${input_locale:-}" ]] && LOCALE="$input_locale"; fi
if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "Teclado [$KEYMAP]: " input_keymap; [[ -n "${input_keymap:-}" ]] && KEYMAP="$input_keymap"; fi
if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "Zona Horaria [$TIMEZONE]: " input_tz; [[ -n "${input_tz:-}" ]] && TIMEZONE="$input_tz"; fi

if [[ -z "$VM_USER" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        VM_USER="arbol"
    else
        read -r -p "¿Desea un usuario y una contraseña personalizada? (s/n) [n]: " set_auth
        if [[ "$set_auth" == "s" || "$set_auth" == "S" ]]; then
            read -r -p "Usuario: " VM_USER
            while [[ -z "$VM_PASS" ]]; do
                read -r -s -p "Contraseña: " VM_PASS; echo ""
                read -r -s -p "Repite la contraseña: " _vm_pass2; echo ""
                if [[ "$VM_PASS" != "$_vm_pass2" ]]; then
                    log "Las contraseñas no coinciden." "WARNING"
                    VM_PASS=""
                fi
            done
            unset _vm_pass2
        else
            VM_USER="arbol"
            VM_PASS="tronco"
        fi
    fi
fi
[[ -z "$VM_USER" ]] && VM_USER="arbol"
[[ -z "$VM_PASS" ]] && VM_PASS="tronco"
if ! [[ "$VM_USER" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    log "Nombre de usuario inválido '$VM_USER' (usa minúsculas/números/_/- y empieza por letra o _)." "ERROR"; exit 1
fi

if [[ "$NON_INTERACTIVE" != "y" ]]; then
  echo "Software Opcional (presiona Enter para saltar):"
  read -r -p "Paquetes APT (ej: htop,ncdu) [$OPT_APT]: " input_apt; [[ -n "${input_apt:-}" ]] && OPT_APT="$input_apt"
  read -r -p "Paquetes Flatpak (ej: vlc,spotify) [$OPT_FLATPAK]: " input_flatpak; [[ -n "${input_flatpak:-}" ]] && OPT_FLATPAK="$input_flatpak"
  read -r -p "Paquetes Snap (ej: slack,discord) [$OPT_SNAP]: " input_snap; [[ -n "${input_snap:-}" ]] && OPT_SNAP="$input_snap"
fi

if [[ -z "$SELECTED_MIRROR" ]]; then
    if [[ "$NON_INTERACTIVE" == "y" ]]; then
        case "$OS" in
            ubuntu|mint) SELECTED_MIRROR="http://archive.ubuntu.com/ubuntu/" ;;
            kali) SELECTED_MIRROR="http://http.kali.org/kali/" ;;
            parrot) SELECTED_MIRROR="https://deb.parrot.sh/parrot/" ;;
            mx|lmde|debian) SELECTED_MIRROR="http://deb.debian.org/debian/" ;;
            *) SELECTED_MIRROR="http://deb.debian.org/debian/" ;;
        esac
    else
        echo "Mirrors: t) Default y) Manual l) busqueda del mirror mas rapido (por pais) b) busqueda de los mirrors mas rapidos (testeo de red)"
        read -r -n 1 -p "Opción [l]: " mirror_choice; echo ""
        case $mirror_choice in
            t|T)
                case "$OS" in
                    ubuntu|mint) SELECTED_MIRROR="http://archive.ubuntu.com/ubuntu/" ;;
                    kali) SELECTED_MIRROR="http://http.kali.org/kali/" ;;
                    parrot) SELECTED_MIRROR="https://deb.parrot.sh/parrot/" ;;
                    mx|lmde|debian) SELECTED_MIRROR="http://deb.debian.org/debian/" ;;
                    *) SELECTED_MIRROR="http://deb.debian.org/debian/" ;;
                esac
                ;;
            y|Y) read -r -p "URL del Mirror: " SELECTED_MIRROR ;;
            b|B) SELECTED_MIRROR=$(find_fastest_mirror_parallel "$OS") ;;
            *) SELECTED_MIRROR=$(find_mirror_by_country "$OS") ;;
        esac
    fi
fi
[[ "${SELECTED_MIRROR: -1}" != "/" ]] && SELECTED_MIRROR="${SELECTED_MIRROR}/"

if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "¿Repositorio extrepo? (ej: vscode,signal) [ninguno]: " EXTREPOS; fi

if [[ -z "$DESKTOP" ]]; then
  if [[ "$NON_INTERACTIVE" == "y" ]]; then
    case "$OS" in
      kali) DESKTOP="kali-xfce" ;;
      parrot) DESKTOP="parrot-kde" ;;
      mx) DESKTOP="mx-xfce" ;;
      mint) DESKTOP="mint-cinnamon" ;;
      lmde) DESKTOP="lmde-cinnamon" ;;
      *) DESKTOP="none" ;;
    esac
  else
    case "$OS" in
        ubuntu)
            while true; do
                echo "Escritorio Ubuntu: 1) GNOME 2) KDE 3) XFCE 4) LXDE 5) LXQt 6) Budgie 7) Edubuntu 8) Cinnamon 9) Kylin 10) MATE [aviso] 11) Unity [aviso] 12) Ubuntu Studio 13) Ninguno"
                read -r -p "Selecciona escritorio [13]: " desk_opt
                case $desk_opt in
                    1) DESKTOP="gnome"; break ;;
                    2) DESKTOP="kde"; break ;;
                    3) DESKTOP="xfce"; break ;;
                    4) DESKTOP="lxde"; break ;;
                    5) DESKTOP="lxqt"; break ;;
                    6) DESKTOP="budgie"; break ;;
                    7) DESKTOP="edubuntu"; break ;;
                    8) DESKTOP="cinnamon"; break ;;
                    9) DESKTOP="kylin"; break ;;
                    10)
                        echo "AVISO: Ubuntu MATE llega hasta 25.10 y esta en proceso de reestructuracion; es posible que Canonical elimine este sabor en el futuro. ¿Deseas continuar? (S/N)"
                        read -n 1 -p "Opción: " confirm_mate; echo ""
                        if [[ "$confirm_mate" == "s" || "$confirm_mate" == "S" ]]; then
                            DESKTOP="mate"; break
                        else
                            echo "Regresando a la selección de escritorios..."
                            continue
                        fi
                        ;;
                    11)
                        echo "AVISO: Unity no tiene soporte oficial reciente y puede fallar. ¿Deseas continuar? (S/N)"
                        read -n 1 -p "Opción: " confirm_unity; echo ""
                        if [[ "$confirm_unity" == "s" || "$confirm_unity" == "S" ]]; then
                            DESKTOP="unity"; break
                        else
                            echo "Regresando a la selección de escritorios..."
                            continue
                        fi
                        ;;
                    12) DESKTOP="ubuntustudio"; break ;;
                    *) DESKTOP="none"; break ;;
                esac
            done
            ;;
        debian)
            echo "Escritorio Debian: 1) GNOME 2) KDE 3) XFCE 4) LXDE 5) LXQt 6) Budgie 7) Cinnamon 8) MATE 9) Debian Edu (Skolelinux) 10) Ninguno"
            read -r -p "Selecciona escritorio [10]: " desk_opt
            case $desk_opt in
                1) DESKTOP="gnome" ;;
                2) DESKTOP="kde" ;;
                3) DESKTOP="xfce" ;;
                4) DESKTOP="lxde" ;;
                5) DESKTOP="lxqt" ;;
                6) DESKTOP="budgie" ;;
                7) DESKTOP="cinnamon" ;;
                8) DESKTOP="mate" ;;
                9) DESKTOP="skolelinux" ;;
                *) DESKTOP="none" ;;
            esac
            ;;
        kali)
            echo "Escritorio Kali: 1) XFCE 2) GNOME 3) KDE 4) MATE 5) LXDE 6) i3 7) Enlightenment 8) Ninguno (headless)"
            read -r -p "Selecciona escritorio [1]: " desk_opt
            case $desk_opt in
                2) DESKTOP="kali-gnome" ;;
                3) DESKTOP="kali-kde" ;;
                4) DESKTOP="kali-mate" ;;
                5) DESKTOP="kali-lxde" ;;
                6) DESKTOP="kali-i3" ;;
                7) DESKTOP="kali-e17" ;;
                8) DESKTOP="none" ;;
                *) DESKTOP="kali-xfce" ;;
            esac
            ;;
        parrot)
            echo "Escritorio Parrot: 1) KDE 2) MATE 3) XFCE 4) GNOME 5) i3 6) Ninguno (headless)"
            read -r -p "Selecciona escritorio [1]: " desk_opt
            case $desk_opt in
                2) DESKTOP="parrot-mate" ;;
                3) DESKTOP="parrot-xfce" ;;
                4) DESKTOP="parrot-gnome" ;;
                5) DESKTOP="parrot-i3" ;;
                6) DESKTOP="none" ;;
                *) DESKTOP="parrot-kde" ;;
            esac
            ;;
        mx)
            echo "Escritorio MX Linux: 1) XFCE (predeterminado) 2) KDE 3) Fluxbox 4) MATE 5) GNOME 6) Cinnamon 7) LXQt 8) Ninguno (headless)"
            read -r -p "Selecciona escritorio [1]: " desk_opt
            case $desk_opt in
                2) DESKTOP="mx-kde" ;;
                3) DESKTOP="mx-fluxbox" ;;
                4) DESKTOP="mx-mate" ;;
                5) DESKTOP="mx-gnome" ;;
                6) DESKTOP="mx-cinnamon" ;;
                7) DESKTOP="mx-lxqt" ;;
                8) DESKTOP="none" ;;
                *) DESKTOP="mx-xfce" ;;
            esac
            ;;
        mint)
            echo "Escritorio Linux Mint: 1) Cinnamon (predeterminado) 2) MATE 3) XFCE 4) Ninguno (headless)"
            read -r -p "Selecciona escritorio [1]: " desk_opt
            case $desk_opt in
                2) DESKTOP="mint-mate" ;;
                3) DESKTOP="mint-xfce" ;;
                4) DESKTOP="none" ;;
                *) DESKTOP="mint-cinnamon" ;;
            esac
            ;;
        lmde)
            echo "Escritorio LMDE: 1) Cinnamon (predeterminado) 2) XFCE 3) MATE 4) Ninguno (headless)"
            read -r -p "Selecciona escritorio [1]: " desk_opt
            case $desk_opt in
                2) DESKTOP="lmde-xfce" ;;
                3) DESKTOP="lmde-mate" ;;
                4) DESKTOP="none" ;;
                *) DESKTOP="lmde-cinnamon" ;;
            esac
            ;;
    esac
  fi
fi

# Normalizar nombres de escritorio para Kali/Parrot/MX/Mint/LMDE (permite --desktop kde ademas de kali-kde/parrot-kde/mx-kde/mint-kde/lmde-kde)
if [[ "$OS" == "kali" && "$DESKTOP" != "none" && "$DESKTOP" != kali-* ]]; then
    DESKTOP="kali-$DESKTOP"
elif [[ "$OS" == "parrot" && "$DESKTOP" != "none" && "$DESKTOP" != parrot-* ]]; then
    DESKTOP="parrot-$DESKTOP"
elif [[ "$OS" == "mx" && "$DESKTOP" != "none" && "$DESKTOP" != mx-* ]]; then
    DESKTOP="mx-$DESKTOP"
elif [[ "$OS" == "mint" && "$DESKTOP" != "none" && "$DESKTOP" != mint-* ]]; then
    DESKTOP="mint-$DESKTOP"
elif [[ "$OS" == "lmde" && "$DESKTOP" != "none" && "$DESKTOP" != lmde-* ]]; then
    DESKTOP="lmde-$DESKTOP"
fi

if [[ -z "$COMPRESS_FORMAT" ]]; then
  if [[ "$NON_INTERACTIVE" == "y" ]]; then
    COMPRESS_FORMAT="none"
  else
    echo "Compresión: 1) zip 2) rar 3) 7z 4) Ninguna"
    read -r -p "Selecciona compresión [4]: " comp_opt
    case $comp_opt in 1) COMPRESS_FORMAT="zip" ;; 2) COMPRESS_FORMAT="rar" ;; 3) COMPRESS_FORMAT="7z" ;; *) COMPRESS_FORMAT="none" ;; esac
  fi
fi

if [[ "$NON_INTERACTIVE" != "y" ]]; then read -r -p "¿Fondos de Wallhaven? (ej: pokemon,digimon): " WALLHAVEN_QUERY; read -r -p "¿Fondos locales? (Ruta): " LOCAL_WP_DIR; read -r -p "¿Modo Verbose? (s/n) [n]: " VERBOSE_MODE; fi

# Normalizar/validar parámetros finales
[[ "${SELECTED_MIRROR: -1}" != "/" ]] && SELECTED_MIRROR="${SELECTED_MIRROR}/"
if ! validate_uint "$VM_RAM"; then log "RAM inválida: '$VM_RAM'." "ERROR"; exit 1; fi
if ! validate_uint "$VM_CPUS"; then log "CPU cores inválido: '$VM_CPUS'." "ERROR"; exit 1; fi
VM_DISK_SIZE=${VM_DISK_SIZE// /}
VM_DISK_SIZE=${VM_DISK_SIZE//,/.}
if [[ "$VM_DISK_SIZE" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    log "No se detectó unidad en el tamaño del disco, asumiendo Gigabytes (G)." "WARNING"
    VM_DISK_SIZE="${VM_DISK_SIZE}G"
fi
if ! validate_disk "$VM_DISK_SIZE"; then log "Tamaño de disco inválido: '$VM_DISK_SIZE'." "ERROR"; exit 1; fi

log "Configuración finalizada. Iniciando construcción..."
[[ "$VERBOSE_MODE" == "s" ]] && set -x

# --- CORE ---
mkdir -p "$VM_DIR" "$CONFIG_DIR/$NAME"
fetch_latest_versions
analyze_snaps "$OPT_SNAP"

# Resumen / dry-run
log "Resumen de configuración:" "INFO"
cat >&2 <<SUMMARY
  nombre:      $NAME
  os:          $OS
  codename:    ${OS_CODENAME:-auto}
  soporte:     ${OS_SUPPORT_STATUS:-desconocido}
  edición:     ${DISTRO_EDITION:-n/a}
  hypervisor:  $HYPERVISOR
  ram:         ${VM_RAM} MB
  cpu:         ${VM_CPUS}
  disco:       $VM_DISK_SIZE
  escritorio:  ${DESKTOP:-none}
  usuario:     $VM_USER
  mirror:      ${SELECTED_MIRROR:-auto}
  locale:      $LOCALE
  keymap:      $KEYMAP
  timezone:    $TIMEZONE
  apt extra:   ${OPT_APT:-ninguno}
  flatpak:     ${OPT_FLATPAK:-ninguno}
  snap:        ${OPT_SNAP:-ninguno}
  compresión:  ${COMPRESS_FORMAT:-none}
  dry-run:     $DRY_RUN
SUMMARY

if [[ "$DRY_RUN" == "y" ]]; then
    log "Dry-run solicitado: no se crearán discos ni se ejecutará debootstrap." "INFO"
    exit 0
fi

# Comprobaciones de seguridad antes de operar
VM_PATH="$VM_DIR/$NAME"
RAW_DISK="$VM_PATH/${NAME}.raw"
if [[ -e "$VM_PATH" || -e "$CONFIG_DIR/$NAME/setup.sh" ]]; then
    if [[ "$FORCE_OVERWRITE" == "y" ]]; then
        log "Se detectaron artefactos previos de '$NAME'; --force activo, se eliminarán de forma segura." "WARNING"
        [[ -d "$VM_PATH" && "$VM_PATH" == "$VM_DIR/"* ]] && rm -rf -- "$VM_PATH"
        [[ -d "$CONFIG_DIR/$NAME" && "$CONFIG_DIR/$NAME" == "$CONFIG_DIR/"* ]] && rm -rf -- "$CONFIG_DIR/$NAME"
        mkdir -p "$VM_DIR" "$CONFIG_DIR/$NAME"
    else
        log "Ya existen artefactos para '$NAME' en $VM_PATH o $CONFIG_DIR/$NAME. Usa --force para sobrescribir." "ERROR"
        exit 1
    fi
fi

if [[ -n "$WALLHAVEN_QUERY" ]]; then
    log "Descargando fondos de Wallhaven para las búsquedas: $WALLHAVEN_QUERY"
    mkdir -p "$CONFIG_DIR/$NAME/wallpapers"
    global_count=1
    IFS=',' read -ra QUERIES <<< "$WALLHAVEN_QUERY"
    for q in "${QUERIES[@]}"; do
        # Limpiar espacios en blanco
        q=$(echo "$q" | xargs)
        log "Buscando: $q..."
        QUERY_ENC=$(echo -n "$q" | jq -sRr @uri)
        API_URL="https://wallhaven.cc/api/v1/search?q=${QUERY_ENC}&sorting=random&atleast=1920x1080&per_page=10"
        WP_URLS=$(curl -s "$API_URL" | jq -r '.data[].path' | head -n 10)
        for u in $WP_URLS; do
            log "Bajando fondo $global_count..."
            curl -s -L -o "$CONFIG_DIR/$NAME/wallpapers/wp_$global_count.jpg" "$u"
            ((global_count++))
        done
    done
fi
if [[ -n "$LOCAL_WP_DIR" && -d "$LOCAL_WP_DIR" ]]; then
    mkdir -p "$CONFIG_DIR/$NAME/wallpapers"
    cp "$LOCAL_WP_DIR"/*.{jpg,png,jpeg} "$CONFIG_DIR/$NAME/wallpapers/" 2>/dev/null || true
fi

mkdir -p "$VM_PATH"
log "Iniciando creación de disco de tamaño $VM_DISK_SIZE..." "INFO"
qemu-img create -f raw "$RAW_DISK" "$VM_DISK_SIZE"

log "Particionando disco con tabla msdos..." "INFO"
sudo parted -s "$RAW_DISK" mklabel msdos mkpart primary ext4 1M 100% set 1 boot on
LOOP_DEV=$(sudo losetup -Pf --show "$RAW_DISK")
log "Disco asociado a $LOOP_DEV" "DEBUG"
sudo partprobe "$LOOP_DEV" 2>/dev/null || true
PART_DEV="${LOOP_DEV}p1"
# esperar a que aparezca la partición
for _i in 1 2 3 4 5; do [[ -b "$PART_DEV" ]] && break; sleep 1; sudo partprobe "$LOOP_DEV" 2>/dev/null || true; done
if [[ ! -b "$PART_DEV" ]]; then log "No se encontró la partición $PART_DEV" "ERROR"; exit 1; fi
log "Formateando partición $PART_DEV en EXT4..." "INFO"
sudo mkfs.ext4 -F "$PART_DEV"

MOUNT_DIR=$(mktemp -d /tmp/vm_mount.XXXXXX)
log "Montando sistema de archivos en $MOUNT_DIR..." "DEBUG"
sudo mount "$PART_DEV" "$MOUNT_DIR"

# --- Preparar keyring para derivados de Debian (Kali / Parrot) ---
prepare_distro_keyring() {
    BOOTSTRAP_KEYRING=""
    GUEST_KEYRING_NAME=""
    case "$OS" in
        kali)
            KEYRING_DIR=$(mktemp -d /tmp/vm_keyring.XXXXXX)
            local kr_file="$KEYRING_DIR/kali-archive-keyring.gpg"
            log "Descargando keyring oficial de Kali..." "INFO"
            if curl -fsSL "https://archive.kali.org/archive-keyring.gpg" -o "$kr_file"; then
                BOOTSTRAP_KEYRING="$kr_file"
                GUEST_KEYRING_NAME="kali-archive-keyring.gpg"
            else
                log "No se pudo descargar el keyring de Kali; se intentará sin verificación de firma." "WARNING"
            fi
            ;;
        parrot)
            KEYRING_DIR=$(mktemp -d /tmp/vm_keyring.XXXXXX)
            local kr_file="$KEYRING_DIR/parrot-archive-keyring.gpg"
            log "Descargando keyring oficial de Parrot..." "INFO"
            if ! command -v gpg &> /dev/null; then
                sudo apt-get install -y gnupg || true
            fi
            if curl -fsSL "https://deb.parrot.sh/parrot/misc/parrotsec.gpg" | gpg --dearmor > "$kr_file" 2>/dev/null; then
                BOOTSTRAP_KEYRING="$kr_file"
                GUEST_KEYRING_NAME="parrot-archive-keyring.gpg"
            else
                log "No se pudo descargar el keyring de Parrot; se intentará sin verificación de firma." "WARNING"
            fi
            ;;
        mx)
            # MX Linux se hace bootstrap desde el mirror de Debian (trixie), por lo que la
            # verificación de firma del bootstrap usa la keyring de Debian por defecto.
            # La keyring de MX sólo se necesita dentro del invitado para confiar en mxrepo.
            KEYRING_DIR=$(mktemp -d /tmp/vm_keyring.XXXXXX)
            local kr_deb="$KEYRING_DIR/mx-keyring.deb"
            local kr_file="$KEYRING_DIR/mx-archive-keyring.gpg"
            log "Descargando keyring oficial de MX Linux (mx25-archive-keyring)..." "INFO"
            if curl -fsSL "https://mxrepo.com/mx/repo/pool/main/m/mx25-archive-keyring/mx25-archive-keyring_2025.03_all.deb" -o "$kr_deb" \
               && dpkg-deb -x "$kr_deb" "$KEYRING_DIR/extract" \
               && cp "$KEYRING_DIR/extract/usr/share/keyrings/mx-25-archive-keyring.gpg" "$kr_file"; then
                BOOTSTRAP_KEYRING=""   # el bootstrap se verifica con la keyring de Debian
                GUEST_KEYRING_NAME="mx-25-archive-keyring.gpg"
                MX_GUEST_KEYRING="$kr_file"
            else
                log "No se pudo descargar el keyring de MX; el repo MX se marcará como [trusted=yes]." "WARNING"
                MX_GUEST_KEYRING=""
            fi
            ;;
        mint|lmde)
            # Linux Mint y LMDE se hacen bootstrap desde Ubuntu/Debian respectivamente, así que
            # el bootstrap se verifica con la keyring del sistema base. La keyring de Linux Mint
            # (linuxmint-keyring) sólo hace falta dentro del invitado para el repo de Mint.
            KEYRING_DIR=$(mktemp -d /tmp/vm_keyring.XXXXXX)
            local lm_deb="$KEYRING_DIR/linuxmint-keyring.deb"
            local lm_file="$KEYRING_DIR/linuxmint-keyring.gpg"
            log "Descargando keyring oficial de Linux Mint (linuxmint-keyring)..." "INFO"
            if curl -fsSL "${LM_MIRROR}pool/main/l/linuxmint-keyring/linuxmint-keyring_2022.06.21_all.deb" -o "$lm_deb" \
               && dpkg-deb -x "$lm_deb" "$KEYRING_DIR/extract" \
               && cp "$KEYRING_DIR/extract/usr/share/keyrings/linuxmint-keyring.gpg" "$lm_file"; then
                BOOTSTRAP_KEYRING=""   # el bootstrap se verifica con la keyring de Ubuntu/Debian
                GUEST_KEYRING_NAME="linuxmint-keyring.gpg"
                LM_GUEST_KEYRING="$lm_file"
            else
                log "No se pudo descargar el keyring de Linux Mint; el repo Mint se marcará como [trusted=yes]." "WARNING"
                LM_GUEST_KEYRING=""
            fi
            ;;
    esac
}

# Un script de debootstrap por suite. Para suites sin script propio (p.ej. parrot/echo/lory)
# usamos el de 'sid' (base Debian testing/unstable sobre la que se apoyan estos derivados).
if [[ ! -e "/usr/share/debootstrap/scripts/$OS_CODENAME" ]]; then
    if [[ -e /usr/share/debootstrap/scripts/sid ]]; then
        log "Creando script de debootstrap '$OS_CODENAME' -> 'sid'..." "WARNING"
        sudo ln -sf sid "/usr/share/debootstrap/scripts/$OS_CODENAME"
    else
        log "Ajustando script de debootstrap para $OS_CODENAME (fallback)..." "WARNING"
        LATEST_SCRIPT=$(ls -v /usr/share/debootstrap/scripts/ | grep -E '^[a-z]+$' | tail -n 1)
        log "Usando script base: $LATEST_SCRIPT" "DEBUG"
        sudo ln -sf "$LATEST_SCRIPT" "/usr/share/debootstrap/scripts/$OS_CODENAME"
    fi
fi

prepare_distro_keyring

DEBOOTSTRAP_ARGS=(--arch amd64)
[[ -n "$BOOTSTRAP_KEYRING" ]] && DEBOOTSTRAP_ARGS+=(--keyring="$BOOTSTRAP_KEYRING")
case "$OS" in
    kali|parrot) DEBOOTSTRAP_ARGS+=(--components="main,contrib,non-free,non-free-firmware") ;;
    mx) DEBOOTSTRAP_ARGS+=(--components="main,contrib,non-free,non-free-firmware") ;;
    lmde) DEBOOTSTRAP_ARGS+=(--components="main,contrib,non-free,non-free-firmware") ;;
    mint) DEBOOTSTRAP_ARGS+=(--components="main,restricted,universe,multiverse") ;;
esac

log "Ejecutando debootstrap (esto puede tardar varios minutos)..." "INFO"
log "Mirror: $SELECTED_MIRROR | Codename: $OS_CODENAME" "DEBUG"
if ! sudo debootstrap "${DEBOOTSTRAP_ARGS[@]}" "$OS_CODENAME" "$MOUNT_DIR" "$SELECTED_MIRROR"; then
    log "debootstrap falló. Comprueba el mirror/codename y la conectividad. Para releases antiguas se usan old-releases/archive automáticamente." "ERROR"
    exit 1
fi

# Copiar el keyring al interior de la VM para que APT confíe en los repositorios del derivado
if [[ -n "$BOOTSTRAP_KEYRING" && -n "$GUEST_KEYRING_NAME" ]]; then
    log "Instalando keyring en el sistema invitado..." "DEBUG"
    sudo mkdir -p "$MOUNT_DIR/etc/apt/trusted.gpg.d" "$MOUNT_DIR/usr/share/keyrings"
    sudo cp "$BOOTSTRAP_KEYRING" "$MOUNT_DIR/etc/apt/trusted.gpg.d/$GUEST_KEYRING_NAME"
    sudo cp "$BOOTSTRAP_KEYRING" "$MOUNT_DIR/usr/share/keyrings/$GUEST_KEYRING_NAME"
fi

# Para MX Linux la keyring de MX no se usa en el bootstrap (éste va contra Debian),
# pero hace falta dentro del invitado para validar el repo de mxrepo.com.
if [[ "$OS" == "mx" && -n "$MX_GUEST_KEYRING" ]]; then
    log "Instalando keyring de MX Linux en el sistema invitado..." "DEBUG"
    sudo mkdir -p "$MOUNT_DIR/etc/apt/trusted.gpg.d" "$MOUNT_DIR/usr/share/keyrings"
    sudo cp "$MX_GUEST_KEYRING" "$MOUNT_DIR/etc/apt/trusted.gpg.d/$GUEST_KEYRING_NAME"
    sudo cp "$MX_GUEST_KEYRING" "$MOUNT_DIR/usr/share/keyrings/$GUEST_KEYRING_NAME"
fi

# Para Linux Mint / LMDE la keyring de Mint no se usa en el bootstrap (éste va contra
# Ubuntu/Debian), pero hace falta dentro del invitado para validar packages.linuxmint.com.
if [[ ( "$OS" == "mint" || "$OS" == "lmde" ) && -n "$LM_GUEST_KEYRING" ]]; then
    log "Instalando keyring de Linux Mint en el sistema invitado..." "DEBUG"
    sudo mkdir -p "$MOUNT_DIR/etc/apt/trusted.gpg.d" "$MOUNT_DIR/usr/share/keyrings"
    sudo cp "$LM_GUEST_KEYRING" "$MOUNT_DIR/etc/apt/trusted.gpg.d/$GUEST_KEYRING_NAME"
    sudo cp "$LM_GUEST_KEYRING" "$MOUNT_DIR/usr/share/keyrings/$GUEST_KEYRING_NAME"
fi

# --- CHROOT CONFIG ---
log "Preparando fase CHROOT..." "INFO"

# Determinar paquetes de herramientas de invitado y kernel (Host Logic)
G_PKG=""
if [[ "$HYPERVISOR" == "vbox" || "$HYPERVISOR" == "vagrant" ]]; then
    G_PKG="virtualbox-guest-x11 virtualbox-guest-utils"
    # Kali, Parrot y Debian necesitan el módulo DKMS. Ubuntu/Mint lo traen en el kernel y
    # MX/LMDE usan el kernel de Debian (que ya incluye vboxguest/vboxsf) y no empaquetan
    # el módulo DKMS, por lo que sólo hacen falta las utilidades de usuario.
    if [[ "$OS" == "kali" || "$OS" == "parrot" || "$OS" == "debian" ]]; then
        G_PKG="$G_PKG virtualbox-guest-dkms"
    fi
elif [[ "$HYPERVISOR" == "vmware" ]]; then
    G_PKG="open-vm-tools-desktop"
elif [[ "$HYPERVISOR" == "qemu" ]]; then
    G_PKG="qemu-guest-agent"
elif [[ "$HYPERVISOR" == "hyperv" ]]; then
    G_PKG="hyperv-daemons"
fi

if [[ "$OS" == "ubuntu" || "$OS" == "mint" ]]; then
    KERNEL_PKGS="linux-image-generic grub-pc"
else
    KERNEL_PKGS="linux-image-amd64 grub-pc"
    [[ "$HYPERVISOR" == "vbox" || "$HYPERVISOR" == "vagrant" ]] && KERNEL_PKGS="$KERNEL_PKGS linux-headers-amd64 build-essential"
fi

# Metapaquetes propios de la distribución (Kali / Parrot) según edición y escritorio
DISTRO_META_PKGS=""
if [[ "$OS" == "kali" ]]; then
    case "$DISTRO_EDITION" in
        large) DISTRO_META_PKGS="kali-linux-large" ;;
        everything) DISTRO_META_PKGS="kali-linux-everything" ;;
        headless) DISTRO_META_PKGS="kali-linux-headless" ;;
        core) DISTRO_META_PKGS="kali-linux-core" ;;
        purple) DISTRO_META_PKGS="kali-linux-default kali-tools-identify kali-tools-protect kali-tools-detect kali-tools-respond kali-tools-recover kali-themes-purple" ;;
        *) DISTRO_META_PKGS="kali-linux-default" ;;
    esac
elif [[ "$OS" == "parrot" ]]; then
    PARROT_DE_PKG=""
    case "$DESKTOP" in
        parrot-kde) PARROT_DE_PKG="parrot-desktop-kde" ;;
        parrot-mate) PARROT_DE_PKG="parrot-desktop-mate" ;;
        parrot-xfce) PARROT_DE_PKG="parrot-desktop-xfce" ;;
        parrot-gnome) PARROT_DE_PKG="parrot-desktop-gnome" ;;
        parrot-i3) PARROT_DE_PKG="parrot-desktop-i3" ;;
    esac
    case "$DISTRO_EDITION" in
        core) DISTRO_META_PKGS="parrot-core" ;;
        home) DISTRO_META_PKGS="parrot-core parrot-interface parrot-interface-home $PARROT_DE_PKG" ;;
        htb) DISTRO_META_PKGS="parrot-core parrot-interface parrot-tools-full parrot-drivers $PARROT_DE_PKG" ;;
        *) DISTRO_META_PKGS="parrot-core parrot-interface parrot-interface-extra parrot-tools-full parrot-drivers $PARROT_DE_PKG" ;;
    esac
elif [[ "$OS" == "mx" ]]; then
    # Paquetes propios de MX Linux (herramientas, integración, arte y apps por escritorio)
    MX_APPS_PKG="mx-apps"
    case "$DESKTOP" in
        mx-kde) MX_APPS_PKG="mx-apps-kde" ;;
        mx-fluxbox) MX_APPS_PKG="mx-apps-fluxbox" ;;
    esac
    DISTRO_META_PKGS="mx-system mx-tools mx-welcome mx-welcome-data mx25-artwork $MX_APPS_PKG"
elif [[ "$OS" == "mint" ]]; then
    # Linux Mint: paquetes base de Mint (herramientas y códecs). El escritorio (Cinnamon/MATE/XFCE)
    # se instala más abajo mediante los metapaquetes mint-meta-<escritorio>.
    DISTRO_META_PKGS="mint-meta-core mint-meta-codecs"
elif [[ "$OS" == "lmde" ]]; then
    # LMDE: igual que Mint, apoyándose en los paquetes base de Mint sobre Debian.
    DISTRO_META_PKGS="mint-meta-core mint-meta-codecs"
fi

cat <<CHROOT_SCRIPT > "$CONFIG_DIR/$NAME/setup.sh"
#!/bin/bash
export DEBIAN_FRONTEND=noninteractive
# No set -e here to allow custom error handling for optional packages
set +e
[[ "$VERBOSE_MODE" == "s" ]] && set -x

# --- PREVENCIÓN DE BLOQUEO POR SERVICIOS ---
# Crear policy-rc.d para evitar que los servicios intenten arrancar en chroot
# Esto evita que paquetes como ModemManager bloqueen la instalación
echo -e '#!/bin/sh\nexit 101' > /usr/sbin/policy-rc.d
chmod +x /usr/sbin/policy-rc.d

echo "Configurando sistema (chroot phase)..."

echo "$NAME" > /etc/hostname
echo "127.0.0.1 localhost $NAME" > /etc/hosts

echo "Configurando repositorios..."
case "$OS" in
    ubuntu)
        echo "deb $SELECTED_MIRROR $OS_CODENAME main restricted universe multiverse" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-updates main restricted universe multiverse" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-security main restricted universe multiverse" >> /etc/apt/sources.list
        ;;
    kali)
        # Kali Rolling: contrib/non-free/non-free-firmware obligatorios para las herramientas
        echo "deb $SELECTED_MIRROR kali-rolling main contrib non-free non-free-firmware" > /etc/apt/sources.list
        ;;
    parrot)
        # Parrot: suite base (parrot/echo/lory) + updates/security/backports
        echo "deb $SELECTED_MIRROR $OS_CODENAME main contrib non-free non-free-firmware" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR ${OS_CODENAME}-updates main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR ${OS_CODENAME}-security main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR ${OS_CODENAME}-backports main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        ;;
    mx)
        # MX Linux = Debian Stable (trixie) + repositorio de la comunidad MX (mxrepo.com)
        echo "deb $SELECTED_MIRROR $OS_CODENAME main contrib non-free non-free-firmware" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-updates main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-backports main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb http://security.debian.org/debian-security $OS_CODENAME-security main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        # Repositorio MX (signed-by la keyring instalada en /usr/share/keyrings)
        if [[ -f /usr/share/keyrings/${GUEST_KEYRING_NAME:-none} ]]; then
            echo "deb [signed-by=/usr/share/keyrings/$GUEST_KEYRING_NAME] ${MX_MIRROR:-http://mxrepo.com/mx/repo/} $OS_CODENAME main non-free" > /etc/apt/sources.list.d/mx.list
        else
            echo "deb [trusted=yes] ${MX_MIRROR:-http://mxrepo.com/mx/repo/} $OS_CODENAME main non-free" > /etc/apt/sources.list.d/mx.list
        fi
        ;;
    mint)
        # Linux Mint = Ubuntu (noble) + repositorio de Linux Mint (packages.linuxmint.com)
        echo "deb $SELECTED_MIRROR $OS_CODENAME main restricted universe multiverse" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-updates main restricted universe multiverse" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-backports main restricted universe multiverse" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-security main restricted universe multiverse" >> /etc/apt/sources.list
        # Repositorio de Linux Mint (signed-by la keyring linuxmint-keyring)
        if [[ -f /usr/share/keyrings/${GUEST_KEYRING_NAME:-none} ]]; then
            echo "deb [signed-by=/usr/share/keyrings/$GUEST_KEYRING_NAME] ${LM_MIRROR} ${LM_SUITE} main upstream import backport" > /etc/apt/sources.list.d/mint.list
        else
            echo "deb [trusted=yes] ${LM_MIRROR} ${LM_SUITE} main upstream import backport" > /etc/apt/sources.list.d/mint.list
        fi
        ;;
    lmde)
        # LMDE = Debian (trixie) + repositorio de Linux Mint (packages.linuxmint.com)
        echo "deb $SELECTED_MIRROR $OS_CODENAME main contrib non-free non-free-firmware" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-updates main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-backports main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb http://security.debian.org/debian-security $OS_CODENAME-security main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        # Repositorio de Linux Mint (signed-by la keyring linuxmint-keyring)
        if [[ -f /usr/share/keyrings/${GUEST_KEYRING_NAME:-none} ]]; then
            echo "deb [signed-by=/usr/share/keyrings/$GUEST_KEYRING_NAME] ${LM_MIRROR} ${LM_SUITE} main upstream import backport" > /etc/apt/sources.list.d/mint.list
        else
            echo "deb [trusted=yes] ${LM_MIRROR} ${LM_SUITE} main upstream import backport" > /etc/apt/sources.list.d/mint.list
        fi
        ;;
    *)
        # Debian: contrib, non-free y backports siempre presentes (requisito de Fast Track)
        echo "deb $SELECTED_MIRROR $OS_CODENAME main contrib non-free non-free-firmware" > /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-updates main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb $SELECTED_MIRROR $OS_CODENAME-backports main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        echo "deb http://security.debian.org/debian-security $OS_CODENAME-security main contrib non-free non-free-firmware" >> /etc/apt/sources.list
        ;;
esac

echo "Actualizando listas de paquetes..."
apt-get update

echo "Configurando red (Opción 1: Nativa)..."
if [[ "$OS" == "ubuntu" ]]; then
    echo "Instalando netplan.io..."
    apt-get install -y netplan.io
    RENDERER="networkd"
    if [[ "$DESKTOP" != "none" ]]; then
        echo "Detectado entorno gráfico, instalando NetworkManager..."
        apt-get install -y network-manager
        RENDERER="NetworkManager"
    fi
    mkdir -p /etc/netplan
    cat <<EOF_NET > /etc/netplan/01-netcfg.yaml
network:
  version: 2
  renderer: $RENDERER
  ethernets:
    all-interfaces:
      match:
        name: "e*"
      dhcp4: true
EOF_NET
    chmod 600 /etc/netplan/01-netcfg.yaml
else
    echo "Instalando ifupdown..."
    apt-get install -y ifupdown
    cat <<EOF_NET > /etc/network/interfaces
auto lo
iface lo inet loopback

# Configuración para interfaces comunes (enp0s3, eth0, etc.)
allow-hotplug enp0s3
iface enp0s3 inet dhcp

allow-hotplug eth0
iface eth0 inet dhcp

allow-hotplug enp0s8
iface enp0s8 inet dhcp
EOF_NET
    # MX Linux, Linux Mint y LMDE usan NetworkManager por defecto; se instala y habilita
    if [[ "$OS" == "mx" || "$OS" == "mint" || "$OS" == "lmde" ]]; then
        echo "Instalando y habilitando NetworkManager ($OS)..."
        apt-get install -y network-manager network-manager-gnome || \
            apt-get install -y network-manager || true
        # Evitar que ifupdown gestione las interfaces que debe manejar NetworkManager
        cat > /etc/NetworkManager/conf.d/10-acme-managed.conf <<'EOF_NM'
[main]
plugins=ifupdown,keyfile

[ifupdown]
managed=true
EOF_NM
        # Marcar eth0/enp0s3 como no gestionadas por ifupdown (lo hará NM)
        sed -i '/^allow-hotplug enp0s3/,+1d; /^allow-hotplug eth0/,+1d; /^allow-hotplug enp0s8/,+1d' /etc/network/interfaces 2>/dev/null || true
    fi
fi

# Pre-crear directorios que suelen causar fallos en scripts de post-instalación de paquetes (como plymouth)
mkdir -p /etc/initramfs-tools/conf.d

echo "Instalando paquetes base (locales, sudo)..."
apt-get install -y locales sudo tzdata console-setup

echo "Configurando locale y zona horaria..."
# Generamos el locale antes de intentar usarlo para evitar advertencias de Perl
sed -i "s/^# *$LOCALE/$LOCALE/" /etc/locale.gen || echo "$LOCALE UTF-8" >> /etc/locale.gen
locale-gen
update-locale LANG=$LOCALE
export LANG=$LOCALE
export LC_ALL=$LOCALE

ln -fs /usr/share/zoneinfo/$TIMEZONE /etc/localtime
dpkg-reconfigure -f noninteractive tzdata

if [[ "$OS" == "debian" && "$HYPERVISOR" == "vbox" ]]; then
    echo "Configurando soporte para VirtualBox en Debian (Fast Track)..."
    apt-get install -y wget gnupg
    # Importar llave desde servidor de llaves (ID de Fast Track: AD743EF7)
    # Fingerprint: B490 2862 8D3F B7C0 AB8F B014 C47F 8A8A AD74 3EF7
    echo "Obteniendo llave GPG de Fast Track desde keyserver..."
    gpg --keyserver keyserver.ubuntu.com --recv-keys AD743EF7 || \
    gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys AD743EF7 || \
    gpg --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys AD743EF7
    
    gpg --export AD743EF7 > /usr/share/keyrings/debian-fasttrack-archive-keyring.gpg
    
    echo "deb [signed-by=/usr/share/keyrings/debian-fasttrack-archive-keyring.gpg] http://fasttrack.debian.net/debian-fasttrack $OS_CODENAME-fasttrack main contrib" > /etc/apt/sources.list.d/fasttrack.list
    apt-get update
fi

if id "$VM_USER" &>/dev/null; then
    echo "El usuario $VM_USER ya existe, actualizando configuración..."
else
    echo "Creando usuario $VM_USER..."
    useradd -m -s /bin/bash "$VM_USER"
fi
echo "$VM_USER:$VM_PASS" | chpasswd
[[ "$VM_USER" != "root" ]] && echo "$VM_USER ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$VM_USER

echo "Instalando herramientas básicas..."
apt-get install -y openssh-server curl git wget

echo "Instalando Guest Tools ($HYPERVISOR)..."
# Install guest tools individually to prevent one missing package from failing the whole build
for pkg in $G_PKG; do
    echo "Intentando instalar \$pkg..."
    apt-get install -y \$pkg || echo "Advertencia: No se pudo instalar \$pkg"
done

# Reparar dependencias rotas si las hay antes de paquetes opcionales
dpkg --configure -a
apt-get install -f -y

if [[ -n "$OPT_APT" ]]; then 
    echo "Instalando paquetes APT opcionales..."
    for p in ${OPT_APT//,/ }; do
        apt-get install -y \$p || echo "Error instalando \$p"
    done
fi

if [[ -n "$OPT_FLATPAK" ]]; then
    echo "Configurando Flatpak..."
    # Flatpak requiere bubblewrap para el sandboxing
    apt-get install -y flatpak bubblewrap
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
    for p in ${OPT_FLATPAK//,/ }; do 
        echo "Instalando flatpak: \$p"
        # Si el nombre no parece un ID completo (necesita al menos 2 puntos), intentamos buscarlo
        if [[ "\$p" == *.*.* ]]; then
            flatpak install -y flathub "\$p" || echo "Error al instalar flatpak \$p"
        else
            echo "Buscando ID para \$p..."
            # Usar columnas específicas para evitar capturar descripciones como IDs
            ID=\$(flatpak search --columns=application "\$p" | head -n 1 | xargs)
            if [[ -n "\$ID" && "\$ID" != "Application ID" ]]; then
                echo "ID encontrado: \$ID. Instalando..."
                flatpak install -y flathub "\$ID" || echo "Error al instalar flatpak \$ID"
            else
                echo "No se encontró un ID unívoco para \$p, intentando instalación directa..."
                flatpak install -y flathub "\$p" || echo "Error al instalar flatpak \$p (puede requerir sesión de usuario)"
            fi
        fi
    done
fi

if [[ -n "$OPT_SNAP" ]]; then
    echo "Preparando instalación inteligente de Snaps para el primer arranque..."
    apt-get install -y snapd dbus-user-session squashfs-tools
    
    # 1. Escribimos la cabecera y la lista de snaps detectada (expandida por el host)
    cat <<EOF_FB_HEAD > /usr/local/bin/acme-first-boot.sh
#!/bin/bash
# Lista de snaps procesada por el host
SNAP_LIST="$SNAP_DATA_HOST"
# Si por alguna razón el host no pudo analizar, usamos la lista original
[[ -z "\$SNAP_LIST" ]] && SNAP_LIST="${OPT_SNAP//,/ }"
EOF_FB_HEAD

    # 2. Adjuntamos el resto de la lógica (literal, sin expansión hasta que se ejecute en la VM)
    cat <<'EOF_FB_BODY' >> /usr/local/bin/acme-first-boot.sh
log_fb() { echo "[$(date +'%Y-%m-%d %H:%M:%S')] [SNAP-INSTALL] $1"; }

log_fb "Esperando a que snapd esté listo..."
for i in {1..30}; do
    snap wait system seed.loaded 2>/dev/null && break
    sleep 2
done

smart_snap_install() {
    local name=$1
    local initial_flags=$2
    log_fb "Procesando snap: $name..."
    
    # 1. Intento inicial
    if snap install "$name" $initial_flags 2>/dev/null; then
        log_fb "Instalado con éxito: $name ($initial_flags)"
        return 0
    fi
    
    # 2. Detección de --classic
    local error_msg
    error_msg=$(snap install "$name" 2>&1)
    if echo "$error_msg" | grep -q "classic"; then
        log_fb "Detectado requerimiento de --classic para $name. Reintentando..."
        snap install "$name" --classic && return 0
    fi

    # 3. Canales alternativos
    for channel in edge beta candidate; do
        log_fb "Probando canal --$channel para $name..."
        if snap install "$name" --channel=$channel 2>/dev/null; then
            log_fb "Instalado desde canal $channel: $name"
            return 0
        fi
        if snap install "$name" --channel=$channel --classic 2>/dev/null; then
            log_fb "Instalado desde canal $channel con --classic: $name"
            return 0
        fi
    done
    return 1
}

for item in $SNAP_LIST; do
    if [[ "$item" == *:* ]]; then
        s_name=${item%%:*}
        s_flags=${item#*:}
    else
        s_name=$item
        s_flags=""
    fi
    smart_snap_install "$s_name" "$s_flags"
done

log_fb "Proceso completado. Deshabilitando servicio."
systemctl disable acme-first-boot.service
EOF_FB_BODY

    chmod +x /usr/local/bin/acme-first-boot.sh

    cat <<EOF_SVC > /etc/systemd/system/acme-first-boot.service
[Unit]
Description=Configuración inicial de Snaps Acme
After=network-online.target snapd.service
Wants=network-online.target snapd.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/acme-first-boot.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF_SVC

    systemctl enable acme-first-boot.service
fi

if [[ "$DESKTOP" != "none" ]]; then
    echo "Instalando entorno de escritorio: $DESKTOP..."
    case "$OS" in
        ubuntu)
            case "$DESKTOP" in
                gnome) apt-get install -y ubuntu-desktop ;;
                kde) apt-get install -y kubuntu-desktop ;;
                xfce) apt-get install -y xubuntu-desktop ;;
                lxde) apt-get install -y lubuntu-desktop ;;
                lxqt) apt-get install -y lubuntu-desktop ;;
                budgie) apt-get install -y ubuntu-budgie-desktop ;;
                edubuntu) apt-get install -y edubuntu-desktop ;;
                cinnamon) apt-get install -y ubuntucinnamon-desktop ;;
                kylin) apt-get install -y ubuntukylin-desktop ;;
                mate) apt-get install -y ubuntu-mate-desktop ;;
                unity) apt-get install -y ubuntu-unity-desktop ;;
                ubuntustudio) apt-get install -y ubuntustudio-desktop ubuntustudio-default-settings ;;
            esac
            ;;
        kali)
            case "$DESKTOP" in
                kali-gnome) apt-get install -y kali-desktop-gnome ;;
                kali-kde) apt-get install -y kali-desktop-kde ;;
                kali-xfce) apt-get install -y kali-desktop-xfce ;;
                kali-lxde) apt-get install -y kali-desktop-lxde ;;
                kali-mate) apt-get install -y kali-desktop-mate ;;
                kali-i3) apt-get install -y kali-desktop-i3 ;;
                kali-e17) apt-get install -y kali-desktop-e17 ;;
            esac
            ;;
        parrot)
            case "$DESKTOP" in
                parrot-kde) apt-get install -y parrot-desktop-kde ;;
                parrot-mate) apt-get install -y parrot-desktop-mate ;;
                parrot-xfce) apt-get install -y parrot-desktop-xfce ;;
                parrot-gnome) apt-get install -y parrot-desktop-gnome ;;
                parrot-i3) apt-get install -y parrot-desktop-i3 ;;
            esac
            ;;
        mx)
            # MX se apoya en los task de Debian para el escritorio y añade sus paquetes propios
            case "$DESKTOP" in
                mx-kde) apt-get install -y task-kde-desktop ;;
                mx-fluxbox) apt-get install -y fluxbox xfce4-terminal xfce4-panel xfce4-settings xfce4-session thunar ;;
                mx-mate) apt-get install -y task-mate-desktop ;;
                mx-gnome) apt-get install -y task-gnome-desktop ;;
                mx-cinnamon) apt-get install -y task-cinnamon-desktop ;;
                mx-lxqt) apt-get install -y task-lxqt-desktop ;;
                mx-xfce) apt-get install -y task-xfce-desktop ;;
            esac
            ;;
        mint)
            # Linux Mint: metapaquetes propios de cada edición (traen Cinnamon/MATE/XFCE + apps Mint)
            case "$DESKTOP" in
                mint-cinnamon) apt-get install -y mint-meta-cinnamon ;;
                mint-mate) apt-get install -y mint-meta-mate ;;
                mint-xfce) apt-get install -y mint-meta-xfce ;;
            esac
            ;;
        lmde)
            # LMDE 7 sólo distribuye Cinnamon; para XFCE/MATE se usan los task de Debian
            case "$DESKTOP" in
                lmde-cinnamon) apt-get install -y mint-meta-cinnamon ;;
                lmde-xfce) apt-get install -y task-xfce-desktop ;;
                lmde-mate) apt-get install -y task-mate-desktop ;;
            esac
            ;;
        *)
            if [[ "$DESKTOP" == "skolelinux" ]]; then
                apt-get install -y education-desktop-other education-standalone
            else
                apt-get install -y task-${DESKTOP}-desktop
            fi
            ;;
    esac
fi

# --- Metapaquetes de la distribución (Kali / Parrot) ---
if [[ -n "$DISTRO_META_PKGS" ]]; then
    echo "Instalando metapaquetes de la distribución ($DISTRO_EDITION)..."
    for mp in $DISTRO_META_PKGS; do
        echo "Instalando metapaquete: \$mp"
        apt-get install -y \$mp || echo "Advertencia: no se pudo instalar \$mp"
    done
fi

if [[ -n "$EXTREPOS" && "$EXTREPOS" != "n" && "$EXTREPOS" != "no" ]]; then
    echo "Habilitando repositorios extrepo..."
    apt-get install -y extrepo
    # extrepo enable puede fallar si el repo ya existe o no se encuentra, manejamos con || true
    IFS=',' read -ra ADDR <<< "$EXTREPOS"; for i in "\${ADDR[@]}"; do 
        echo "Habilitando extrepo: \$i"
        extrepo enable "\$i" || echo "No se pudo habilitar extrepo: \$i"
    done
    apt-get update
fi

echo "Instalando wallpapers..."
mkdir -p /usr/share/backgrounds/acme
cp /tmp/wallpapers/* /usr/share/backgrounds/acme/ 2>/dev/null || true

echo "Instalando kernel y grub..."
# Pre-configurar grub-pc
echo "grub-pc grub-pc/install_devices multiselect \$1" | debconf-set-selections
echo "grub-pc grub-pc/install_devices_empty boolean false" | debconf-set-selections
apt-get install -y $KERNEL_PKGS

echo "Configurando GRUB..."
apt-get purge -y os-prober
if grep -q "GRUB_DISABLE_OS_PROBER" /etc/default/grub; then
    sed -i 's/^#*GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=true/' /etc/default/grub
else
    echo "GRUB_DISABLE_OS_PROBER=true" >> /etc/default/grub
fi

# Opción 1: Añadir módulos críticos y recheck para evitar errores de carga
grub-install --target=i386-pc --force --recheck --modules="part_msdos ext2 biosdisk" "\$1"
update-grub

# --- LIMPIEZA DE PREVENCIÓN ---
# Restaurar la capacidad de arrancar servicios antes de salir del chroot
rm -f /usr/sbin/policy-rc.d

CHROOT_SCRIPT

UUID=$(sudo blkid -s UUID -o value "$PART_DEV")
log "UUID de la partición: $UUID" "DEBUG"
echo "UUID=$UUID / ext4 errors=remount-ro 0 1" | sudo tee "$MOUNT_DIR/etc/fstab"
sudo cp "$CONFIG_DIR/$NAME/setup.sh" "$MOUNT_DIR/setup.sh"
sudo chmod +x "$MOUNT_DIR/setup.sh"
sudo mkdir -p "$MOUNT_DIR/tmp/wallpapers"
[[ -d "$CONFIG_DIR/$NAME/wallpapers" ]] && sudo cp "$CONFIG_DIR/$NAME/wallpapers/"* "$MOUNT_DIR/tmp/wallpapers/" 2>/dev/null || true

log "Iniciando configuración interna en CHROOT..." "INFO"
for d in dev dev/pts proc sys run; do 
    log "Montando $d..." "DEBUG"
    sudo mount --bind /$d "$MOUNT_DIR/$d"
done
if ! sudo chroot "$MOUNT_DIR" /bin/bash /setup.sh "$LOOP_DEV"; then
    log "La configuración dentro del chroot falló." "ERROR"
    exit 1
fi

if [[ "$HYPERVISOR" == "rootfs" ]]; then
    log "Creando tarball del rootfs..." "INFO"
    sudo tar -czf "$VM_PATH/${NAME}_rootfs.tar.gz" --exclude=./proc --exclude=./sys --exclude=./dev --exclude=./run -C "$MOUNT_DIR" .
fi

log "Configuración CHROOT finalizada. Limpiando montajes..." "INFO"
for d in run sys proc dev/pts dev; do 
    log "Desmontando $d..." "DEBUG"
    sudo umount -l "$MOUNT_DIR/$d"
done
sudo umount -l "$MOUNT_DIR"
sudo losetup -d "$LOOP_DEV"
LOOP_DEV=""

# --- CONVERSION ---
log "Iniciando fase de conversión de disco para $HYPERVISOR..." "INFO"
if [[ "$HYPERVISOR" == "vbox" ]]; then
    if command -v VBoxManage &> /dev/null; then
        log "Convirtiendo RAW a VDI..." "DEBUG"
        VBoxManage convertfromraw "$RAW_DISK" "$VM_PATH/${NAME}.vdi" --format VDI
        log "Registrando máquina virtual en VirtualBox..." "DEBUG"
        VBoxManage createvm --name "$NAME" --register --basefolder "$(pwd)/$VM_DIR"
        log "Configurando hardware de la VM (RAM: $VM_RAM MB, CPUs: $VM_CPUS)..." "DEBUG"
        VBoxManage modifyvm "$NAME" --cpus "$VM_CPUS" --memory "$VM_RAM" --vram 128 --graphicscontroller vmsvga --boot1 disk --nic1 nat --mouse usbtablet
        log "Adjuntando disco duro..." "DEBUG"
        VBoxManage storagectl "$NAME" --name "SATA" --add sata
        VBoxManage storageattach "$NAME" --storagectl "SATA" --port 0 --device 0 --type hdd --medium "$VM_PATH/${NAME}.vdi"
        log "Adjuntando unidad óptica vacía..." "DEBUG"
        VBoxManage storageattach "$NAME" --storagectl "SATA" --port 1 --device 0 --type dvddrive --medium emptydrive
    else
        log "VBoxManage no encontrado, saltando registro de VM. El disco está en $RAW_DISK" "WARNING"
    fi
elif [[ "$HYPERVISOR" == "vmware" ]]; then
    log "Convirtiendo RAW a VMDK..." "DEBUG"
    qemu-img convert -f raw -O vmdk "$RAW_DISK" "$VM_PATH/${NAME}.vmdk"
    log "Generando archivo de configuración VMX..." "DEBUG"
    cat <<EOF > "$VM_PATH/${NAME}.vmx"
.encoding = "UTF-8"
config.version = "8"; virtualHW.version = "14"; memsize = "$VM_RAM"; numvcpus = "$VM_CPUS"; guestOS = "ubuntu-64"; displayname = "$NAME"
scsi0.present = "TRUE"; scsi0.virtualDev = "lsilogic"; scsi0:0.present = "TRUE"; scsi0:0.fileName = "${NAME}.vmdk"
ethernet0.present = "TRUE"; ethernet0.connectionType = "nat"; ethernet0.virtualDev = "e1000"
EOF
elif [[ "$HYPERVISOR" == "raw" ]]; then
    log "Manteniendo formato RAW..." "DEBUG"
    mv "$RAW_DISK" "$VM_PATH/${NAME}.raw"
    RAW_DISK="" # Evitar que se borre al final
elif [[ "$HYPERVISOR" == "rootfs" ]]; then
    log "RootFS ya creado. Eliminando disco RAW..." "DEBUG"
    mv "$VM_PATH/${NAME}_rootfs.tar.gz" "./${NAME}_rootfs.tar.gz"
    log "RootFS disponible en ./${NAME}_rootfs.tar.gz" "INFO"
elif [[ "$HYPERVISOR" == "hyperv" ]]; then
    log "Convirtiendo RAW a VHDX..." "DEBUG"
    qemu-img convert -f raw -O vhdx "$RAW_DISK" "$VM_PATH/${NAME}.vhdx"
elif [[ "$HYPERVISOR" == "vagrant" ]]; then
    log "Creando Vagrant Box (Libvirt)..." "DEBUG"
    qemu-img convert -f raw -O qcow2 "$RAW_DISK" "$VM_PATH/box.img"
    # Tamaño virtual en bytes -> GB
    V_SIZE=$(qemu-img info "$RAW_DISK" | grep "virtual size" | grep -oP '\(\K[0-9]+' || echo 21474836480)
    V_SIZE_GB=$(( V_SIZE / 1024 / 1024 / 1024 ))
    cat <<EOF_META > "$VM_PATH/metadata.json"
{
  "provider": "libvirt",
  "format": "qcow2",
  "virtual_size": $V_SIZE_GB
}
EOF_META
    cat <<EOF_VAGRANT > "$VM_PATH/Vagrantfile"
Vagrant.configure("2") do |config|
  config.vm.provider :libvirt do |libvirt|
    libvirt.driver = "kvm"
  end
end
EOF_VAGRANT
    tar -czf "./${NAME}.box" -C "$VM_PATH" metadata.json Vagrantfile box.img
    log "Vagrant box creada en ./${NAME}.box" "INFO"
else
    log "Convirtiendo RAW a QCOW2..." "DEBUG"
    qemu-img convert -f raw -O qcow2 "$RAW_DISK" "$VM_PATH/${NAME}.qcow2"
fi
[[ -n "$RAW_DISK" ]] && rm -f "$RAW_DISK"

# --- PACKAGING ---
if [[ "$COMPRESS_FORMAT" != "none" ]]; then
    if [[ "$HYPERVISOR" == "vagrant" || "$HYPERVISOR" == "rootfs" ]]; then
        log "El formato $HYPERVISOR ya está empaquetado. Saltando compresión adicional." "INFO"
    else
        log "Empaquetando máquina virtual en formato $COMPRESS_FORMAT..." "INFO"
        case $COMPRESS_FORMAT in
            zip) zip -r "${NAME}.zip" "$VM_PATH" ;;
            rar) rar a "${NAME}.rar" "$VM_PATH" ;;
            7z) 7z a "${NAME}.7z" "$VM_PATH" && 7z t "${NAME}.7z" || { log "Error en 7z, usando respaldo ZIP" "WARNING"; zip -r "${NAME}.zip" "$VM_PATH"; } ;;
        esac
    fi
    log "Limpiando archivos temporales de construcción..." "DEBUG"
    [[ -n "$VM_PATH" && -d "$VM_PATH" && "$VM_PATH" == "$VM_DIR/"* ]] && rm -rf -- "$VM_PATH"
    [[ -n "$CONFIG_DIR" && -n "${NAME:?}" && -d "$CONFIG_DIR/$NAME" && "$CONFIG_DIR/$NAME" == "$CONFIG_DIR/"* ]] && rm -rf -- "$CONFIG_DIR/$NAME"
fi

log "¡Proceso finalizado correctamente!" "INFO"
exit 0
