# Historial de Cambios - Creador de Máquinas Virtuales Marca Acme

Este documento detalla la evolución del script `create_vm.sh` y las tareas realizadas en el proyecto.

## [2.0.0] - 2026-12-29
### Añadido
- **Modo no interactivo y automatizable**: `--non-interactive`, `--dry-run`, `--yes`, `--force`, `--codename`, `--pass-file`, `--no-sudo-nopasswd`, `--locale`, `--keymap`, `--timezone`, `--apt`, `--snap`.
- **Catálogo de releases Ubuntu/Debian**: selección de versiones soportadas y antiguas. Las antiguas se muestran como **[SIN SOPORTE]** pero se pueden crear bajo demanda.
- **Soporte de Ubuntu EOL (ejemplos)**: `trusty/xenial/bionic/...` usando `old-releases.ubuntu.com` automáticamente cuando aplica.
- **Soporte de Debian antiguo (EOL)**: `buster/stretch/jessie` usando `archive.debian.org` automáticamente cuando aplica; además selección de `bookworm/trixie/forky/sid/bullseye`.
- **Resumen de configuración** antes de construir y modo `--dry-run` sin efectos.
- **Comprobaciones de colisión**: evita sobrescribir artefactos existentes salvo `--force`.
- **Instaladores multiplataforma**: `install.sh`, `install.ps1`, `install.cmd` y paquete `.deb`.
- **Espejo bidireccional GitHub<->GitLab** reforzado (workflows/scripts y documentación).

### Modificado
- **Validación de entradas**: nombre de VM, RAM/CPU/disco, OS/hypervisor/usuario con errores claros.
- **Seguridad**: contraseña por prompt con confirmación o archivo; advertencia al pasar `--pass` por CLI; `NOPASSWD` opcional (`--no-sudo-nopasswd`).
- **Limpieza defensiva**: `rm -rf` y desmontajes solo sobre rutas esperadas (`/tmp/vm_mount.*`, `/tmp/vm_keyring.*`, rutas del proyecto).
- **Robustez**: errores fatales en `debootstrap`/`chroot`/particionado; espera de aparición de partición; `mkfs.ext4 -F`; defaults de codename actualizados.
- **Logging**: colores por nivel (cuando hay TTY) y versión visible en banner.
- **UX CLI**: ayuda ampliada, ejemplos y flags coherentes.

### Corregido
- Lecturas `read` sin `-r` y manejo de modo no interactivo en menús.
- Creación de log cuando no existe el archivo previo del día.
- Riesgo de borrado con rutas vacías en limpieza final.


## [1.9.0] - 2026-10-15
### Añadido
- **Soporte Linux Mint (`--os mint`)**: Nuevo sistema operativo basado en Ubuntu 24.04 (_noble_). Se hace `debootstrap` del sistema base desde un mirror de Ubuntu y se superpone el repositorio oficial de Linux Mint (`packages.linuxmint.com`, suite `zena`).
  - **Ediciones**: **Cinnamon** (predeterminada), **MATE** y **XFCE**, mediante los metapaquetes `mint-meta-cinnamon`, `mint-meta-mate` y `mint-meta-xfce`.
  - **Paquetes base de Mint**: `mint-meta-core` y `mint-meta-codecs`.
- **Soporte Linux Mint Debian Edition (`--os lmde`)**: Nuevo sistema operativo basado en Debian 13 (_trixie_). `debootstrap` del sistema base desde un mirror de Debian y repositorio de Mint (suite `gigi`).
  - **Ediciones**: **Cinnamon** (predeterminada) y opciones **XFCE**/**MATE** apoyadas en los `task-*-desktop` de Debian.
- **Keyring oficial de Linux Mint**: Descarga el paquete `linuxmint-keyring`, extrae `/usr/share/keyrings/linuxmint-keyring.gpg` y lo integra en el invitado (`/etc/apt/trusted.gpg.d` y `/usr/share/keyrings`) para validar `packages.linuxmint.com`. Si la descarga falla, el repo se marca como `[trusted=yes]` como respaldo.
- **Soporte de red para Mint/LMDE**: Instalan y habilitan **NetworkManager** (con applet GNOME), gestionando las interfaces desde el primer arranque.
- **Kali Linux Purple**: Confirmado y documentado el soporte de la edición **Purple** (variante defensiva) de Kali Linux, con su conjunto de metapaquetes (`kali-tools-identify`, `-protect`, `-detect`, `-respond`, `-recover` y `kali-themes-purple`).
- **Carpeta `zips/`**: Todos los paquetes ZIP del proyecto se centralizan en la nueva carpeta `zips/`.

### Modificado
- **Menú principal**: Añadidas las opciones **6) Linux Mint** y **7) LMDE (Linux Mint Debian Edition)** al selector de sistema operativo.
- **Selección de escritorio**: Añadidos los menús de escritorio específicos para Mint y LMDE y la normalización `mint-<de>` / `lmde-<de>`.
- **Validación de argumentos**: `--os` acepta `mint` y `lmde`; `--desktop` documenta los prefijos `mint-<de>` y `lmde-<de>`.
- **Selección de mirror**: Para Mint se usan mirrors de Ubuntu (base) y para LMDE mirrors de Debian (base), dejando el repositorio de Mint separado mediante `LM_MIRROR`/`LM_SUITE`.
- **Herramientas de invitado (VirtualBox)**: El módulo DKMS se reserva a Kali, Parrot y Debian; Ubuntu y Mint usan el kernel del sistema y MX/LMDE el kernel de Debian (que ya incluye `vboxguest`/`vboxsf`).

## [1.8.0] - 2026-10-15
### Añadido
- **Soporte MX Linux**: El script ahora puede crear máquinas virtuales de **MX Linux**, la distribución basada en Debian Stable (actualmente `trixie`) más popular por su ligereza y estabilidad. Se implementa el bootstrap desde el mirror de Debian y se superpone el repositorio de la comunidad de MX (`mxrepo.com`).
  - **Ediciones**: **XFCE** (predeterminada), **KDE Plasma**, **Fluxbox** y **AHS** (Advanced Hardware Support).
  - **Entornos de escritorio**: XFCE, KDE, Fluxbox, MATE, GNOME, Cinnamon y LXQt (además de la opción sin escritorio).
  - **Paquetes propios de MX**: Instala automáticamente `mx-system`, `mx-tools`, `mx-welcome`, `mx-welcome-data`, `mx25-artwork` y `mx-apps` (o `mx-apps-kde` / `mx-apps-fluxbox` según el escritorio).
- **Keyring oficial de MX Linux**: Descarga el paquete `mx25-archive-keyring`, extrae `/usr/share/keyrings/mx-25-archive-keyring.gpg` e integra la clave en el invitado (`/etc/apt/trusted.gpg.d` y `/usr/share/keyrings`) para validar el repositorio MX. Si la descarga falla, el repo se marca como `[trusted=yes]` como respaldo.
- **Soporte de red para MX**: Instala y configura **NetworkManager** (con su applet GNOME), marcando las interfaces para que las gestione NM en lugar de `ifupdown`.

### Modificado
- **Menú principal**: Añadida la opción **5) MX Linux** al selector de sistema operativo.
- **Validación de argumentos**: `--os` ahora acepta `mx` y `--edition` documenta las ediciones de MX.
- **Herramientas de invitado (VirtualBox)**: Para MX se usan las utilidades de usuario de mxrepo (`virtualbox-guest-x11`, `virtualbox-guest-utils`) sin `virtualbox-guest-dkms`, ya que el kernel de Debian incluye los módulos `vboxguest`/`vboxsf` y MX no empaqueta el módulo DKMS.
- **Selección de mirror**: Para MX se usan mirrors de Debian (base del sistema), dejando el repositorio MX separado mediante `MX_MIRROR` (por defecto `http://mxrepo.com/mx/repo/`).

## [1.7.3] - 2026-10-14
### Añadido
- **Soporte Parrot Security**: El script ahora puede crear máquinas virtuales de la suite de seguridad **Parrot OS**. Ediciones: **Security** (kit ofensivo completo, por defecto), **Home**, **Core** y **Hack The Box**. Entornos de escritorio: KDE, MATE, XFCE, GNOME, LXQt e i3.
- **Keyrings oficiales para derivados de Debian**: Descarga e instalación automática de las claves de APT oficiales de Kali y Parrot (`debootstrap --keyring` y `/etc/apt/trusted.gpg.d` del invitado).
- **Manejo de la suite rolling de Parrot**: Usa la suite rolling `parrot` (actualmente "Echo") más los componentes `-updates`, `-security` y `-backports`, con `main contrib non-free non-free-firmware`.
- **Selección de versión Debian**: Permite elegir entre la rama estable actual (autodetectada), bookworm, bullseye, buster, testing o sid.

### Modificado
- **Ediciones de Kali**: Añadido el selector de tipo de instalación (Default, Large, Everything, Headless, Core y Purple) y completada la lista de escritorios de Kali (XFCE, GNOME, KDE, MATE, LXDE, i3, Enlightenment).
- **Menú de selección de escritorio**: Rehecho limpiamente por distribución (Ubuntu/Debian/Kali/Parrot), corrigiendo opciones duplicadas y mal numeradas.
- **Validación de argumentos**: Añadida validación para `--os` (ubuntu/debian/kali/parrot) y `--hyp`; añadida la opción `--edition`.
- **Instalación de dependencias**: Los fallos al instalar dependencias del host ya no son fatales (avisa y continúa).
- **Manejo del codename**: `fetch_latest_versions` ya no sobrescribe el codename elegido por el usuario.
- **Mirrors según distribución**: Las funciones de mirror devuelven el mirror oficial para Kali y Parrot.

### Corregido
- **Error de sintaxis crítico**: Al bloque de selección de escritorio le faltaba un `fi`, lo que provocaba un error de "unexpected end of file" e impedía que el script arrancara.
- **Variable `$SKOLA` sin definir**: Eliminadas las referencias sueltas; Debian Edu (Skolelinux) se selecciona ahora de forma explícita.
- **Menú de hypervisor**: Ya no vuelve a preguntar cuando se pasa `--hyp vbox`.

## [1.7.2] - 2026-10-13
### Añadido
- **Soporte Kali Linux**: Creación de máquinas virtuales Kali Rolling con selección de entornos de escritorio.
- **Soporte de Ubuntu Legacy**: Posibilidad de indicar un codename de Ubuntu sin soporte oficial, con aviso.
- **Escritorios adicionales**: MATE y Cinnamon en Debian.

### Modificado
- **Vagrant y QEMU**: Soporte existente documentado (sin cambios funcionales).

## [1.7.1] - 2026-10-13
### Añadido
- **Sistema de caché de mirrors**: Implementación de una caché local para almacenar el mirror más rápido encontrado, evitando testees redundantes en ejecuciones posteriores.
- **Pruebas paralelas de mirrors**: Optimización del testeo de mirrors reduciendo el número de candidatos de 20 a 10, reduciendo el tiempo de selección en un 70% aproximadamente.
- **Mejoras en la descarga de Wallhaven**: Añadida lógica de reintentos (retries) y filtrado de formatos de imagen (.jpg, .png, .gif, .webp) para evitar descargas fallidas y asegurar que solo se guarden imágenes válidas.
- **Validación de entrada en el parseo de argumentos**: Validación en tiempo real para --ram, --cpucores y --disk justo después de la entrada del usuario.
- **Corrección de expansión de variables en GRUB**: Solucionado el problema por el que `$1` dentro del script de chroot no expandía correctamente el parámetro del dispositivo. Ahora incluye un comentario explicativo en el código.
- **Mejora en la detección de IDs de Flatpak**: Lógica mejorada para distinguir correctamente entre IDs completos de Flatpak y nombres de paquete, evitando búsquedas descriptivas incorrectas.
- **Manejo de errores mejorado**: Mejor manejo de errores en la selección de mirror, la instalación de Flatpak y la descarga de fondos.

### Modificado
- **Estructura de argumentos**: Añadida validación de hypervisores, sistemas operativos y valores numéricos positivos en el parseo de --name, --os, --hyp, --ram, --cpucores y --disk.
- **Limpieza de contraseñas**: Mejora de la gestión de contraseñas usando `read -s` y validación de robustez.
- **Refactorización de funciones**: Las funciones de selección de mirror (`find_fastest_mirror`, `find_fastest_mirror_parallel`) ahora usan caché y tienen mejor manejo de errores de `curl`.

### Corrección
- **Error de expansión de `$1` en GRUB**: Solucionado el problema por el que `$1` en la línea `grub-install` expandía al escribir el script en lugar de ejecutarse en el chroot. Se añadió un comentario explicativo.
- **Manejo de variables en heredocs**: Ajustadas las variables `$p` y `$initial_flags` en las secciones de Flatpak y Snaps para asegurar una expansión correcta al ejecutarse en la VM.

## [1.7.0] - 2026-05-18
### Añadido
- **Sistema Anti-Bloqueo de Servicios (Propuesta 1)**: Implementación de `policy-rc.d` para garantizar estabilidad absoluta durante la fase de construcción (`chroot`).
  - **Prevención de cuelgues**: Evita que servicios como `ModemManager`, `MySQL` o `Apache` intenten arrancar dentro del entorno enjaulado, lo que causaba bloqueos infinitos en Hyper-V y otros entornos.
  - **Aislamiento de la instalación**: Asegura que el proceso `apt-get install` se centre únicamente en desempaquetar y configurar archivos, delegando el arranque de servicios al primer arranque real de la VM.
- **Documentación Multidisciplinar (v2)**: Renovación total del README y la Documentación Técnica centrada en la inclusión socioprofesional.
  - **Iniciación técnica**: Guías específicas para estudiantes de Sistemas, Programación, Ciberseguridad y Microinformática (SMR/ASIR/DAM/DAW).
  - **Resistencia creativa**: Sección dedicada a ilustradores, diseñadores y editores de vídeo que migran a Linux por ahorro de costes y hardware antiguo.
  - **Puente Windows-Linux**: Manual de aterrizaje suave para usuarios que abandonan ecosistemas propietarios.
  - **Bibliografía académica y profesional**: Inclusión de fuentes de consulta técnica y manuales de software creativo (Krita, Blender, OBS) en todos los documentos.

### Modificado
- **Lógica de dependencias**: Mejora en la detección de paquetes virtuales y proveedores de fallback.

## [1.6.1] - 2026-05-17
### Corregido
- **Fallo de paquetes virtuales**: Se ha resuelto el error crítico que impedía la instalación de `qemu-user-static` en distribuciones modernas (como Ubuntu 26.04 "Resolute").
  - **Lógica de fallback**: El script ahora detecta si `qemu-user-static` es un paquete virtual e intenta automáticamente la instalación de sus proveedores (`qemu-user-binfmt` o `qemu-user-binfmt-hwe`).
  - **Detección de binarios**: Verificación de dependencias mejorada para comprobar la existencia real de binarios en `/usr/bin/` antes de intentar una instalación redundante.

## [1.6.0] - 2026-05-17
### Añadido
- **Expansión Multi-Hypervisor (7 formatos)**: Soporte nativo para **RAW**, **RootFS**, **Vagrant** (Libvirt) y **Hyper-V** (VHDX), además de los originales.
- **Soporte avanzado de Netplan**: Implementación de renderizadores dinámicos (`networkd` para servidores, `NetworkManager` para escritorios) en Ubuntu.
- **Cajas Vagrant**: Generación automática de los archivos `metadata.json` y `Vagrantfile` para un despliegue inmediato del laboratorio.

## [1.5.1] - 2026-05-13
### Corregido
- **Estabilidad de red en Debian**: Mejora de la configuración de `/etc/network/interfaces` para evitar bloqueos durante el arranque.
- **Gestión de dispositivos loop**: Refactorización del sistema `cleanup trap` para garantizar la liberación del dispositivo en caso de error.

## [1.5.0] - 2026-05-08
### Añadido
- **Snap Inteligente (Primer Arranque)**: Creación de un servicio `systemd` temporal que instala Snaps en el primer arranque, resolviendo la limitación del `chroot`.
- **Integración de extrepo**: Soporte para habilitar repositorios externos de forma segura (ej.: VSCode, Signal).
- **Descargas multi-consulta de Wallhaven**: Capacidad de buscar y descargar fondos de varias categorías simultáneamente.

## [1.4.0] - 2026-05-07
### Añadido
- **Motor de Construcción por Bootstrap**: Transición de un sistema basado en ISO a la inyección directa de paquetes, permitiendo una personalización total desde cero.
- **Selector de Escritorio**: Soporte para GNOME, KDE, XFCE, LXDE, LXQt, Budgie, MATE, Unity y sabores educativos/multimedia.
- **Gestión de Compresión**: Opciones para empaquetar los resultados en ZIP, RAR y 7z con verificación de integridad.

## [1.3.0] - 2026-05-07
### Añadido
- **API de Wallhaven**: Integración inicial para la descarga automatizada de recursos visuales por etiquetas.
- **Gestión de fondos locales**: Capacidad de inyectar fondos desde una ruta del host a la VM.
- **Modo Verbose**: Implementación de depuración detallada (`set -x`) para la resolución de problemas técnicos.

## [1.2.0] - 2026-05-07
### Añadido
- **Arquitectura Multi-Hypervisor inicial**: Soporte para **VirtualBox**, **VMware** y **QEMU**.
- **Conversión automática de disco**: Uso de `qemu-img` y `VBoxManage` para exportar formatos VDI, VMDK y QCOW2.

## [1.1.0] - 2026-05-06
### Añadido
- **Optimización de mirrors**: Algoritmos para detectar mirrors cercanos por geolocalización y testeo de latencia en paralelo.
- **Personalización de usuario**: Inclusión de preguntas para definir usuarios y contraseñas personalizadas (SUDO por defecto).

## [1.0.0] - 2026-05-06
### Añadido
- **MVP (Producto Mínimo Viable)**: Script base automatizado para la creación de máquinas virtuales Ubuntu/Debian mediante generación de ISOs de autoinstalación.
- **Estructura de directorios**: Definición de las carpetas `vms`, `configs` e `isos`.
