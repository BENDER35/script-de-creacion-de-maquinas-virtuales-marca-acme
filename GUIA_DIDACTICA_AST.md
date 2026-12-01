# Guía didáctica: VM-Acme: Generador de Laboratorios Virtuales para FP y Universidad

[Español](README.md) · [English](README_EN.md) · [Bable/Asturianu](README_AST.md) · [Guía ES](GUIA_DIDACTICA.md) · [Guía EN](GUIA_DIDACTICA_EN.md) · [Guía AST](GUIA_DIDACTICA_AST.md)

## Oxetivu

Aprender a usar `create_vm.sh` pasu a pasu, entender cada opción y comprobar el resultáu.

## Antes d’empezar

esta ferramienta permite crear imágenes de máquinas virtuales (Debian/Ubuntu/Kali/Parrot/MX Linux/Linux Mint/LMDE) personalizadas de forma totalmente automatizada. ye un recurso pedagógico y profesional diseñado pa democratizar l’ acceso a la tecnología, ideal pa quienes buscan una alternativa potente y gratuita a los sistemas propietarios.

## Pasu 1. Preparar l’entornu

```bash
git clone https://github.com/BENDER35/script-de-creacion-de-maquinas-virtuales-marca-acme.git
cd script-de-creacion-de-maquinas-virtuales-marca-acme
chmod +x create_vm.sh
```

## Pasu 2. Probar de forma segura

Executa primero l’ayuda o’l modo simulación (si esiste) y llee la salida:

```bash
./create_vm.sh --help
```

## Pasu 3. Executar un casu real

```bash
sudo ./create_vm.sh --name lab_redes --os debian --ram 1024 --desktop none --apt nmap,tcpdump
sudo ./create_vm.sh --name estudio_arte --os ubuntu --desktop xfce --apt krita,gimp,inkscape
sudo ./create_vm.sh --name lab_pentest --os parrot --edition security --desktop kde --ram 4096
sudo ./create_vm.sh --name escritorio_mx --os mx --edition xfce --desktop mx-xfce --ram 2048
sudo ./create_vm.sh --name escritorio_mint --os mint --desktop mint-cinnamon --ram 3072
sudo ./create_vm.sh --name escritorio_lmde --os lmde --desktop lmde-cinnamon --ram 3072
```

## Pasu 4. Comprobar

- Mira los ficheros xeneraos y la salida de terminal.
- Usa `git status` pa confirmar que nun hai cambeos inesperaos.
- Si da fallu, vuelve executar con `--help` y revisa los requisitos.

## Exercicios

1. Executa el script con cada opción principal y anota les diferencies.
2. Cambia un parámetru y esplica cómo cambia’l resultáu.
3. Restaura l’estáu inicial con `git checkout -- .`.

## Problemes habituales

| Síntoma | Aición |
|---|---|
| `Permission denied` | `chmod +x create_vm.sh` |
| Falta un módulu de Python | `python3 -m pip install <módulu>` |
| L’espeyu nun sincroniza | Comprueba los secretos `GITLAB_TOKEN` / `GH_TOKEN` |

## Glosariu

- **script**: ficheru con instrucciones pa automatizar una xera.
- **espeyu**: copia idéntica del repositoriu n’otra plataforma.
- **dry-run**: simulación que nun cambia nada.

Pa más contestu: Esta herramienta permite crear imágenes de máquinas virtuales (Debian/Ubuntu/Kali/Parrot/MX Linux/Linux Mint/LMDE) personalizadas de forma totalmente automatizada. Es un recurso pedagógico y profesional diseñado para democratizar el acceso a la tecnología, ideal para quienes buscan una alternativa potente y gratuita a los sistemas propietarios..

## Apéndiz: Windows

1. Instala WSL2 con `wsl --install` y trabaya dende la distro Ubuntu.
2. Pa sincronizar espeyos dende PowerShell, define `GITLAB_TOKEN` o `GH_TOKEN` y executa’l `.ps1` correspondiente en `scripts/`.
3. Comprueba’l resultáu con `git status` y `git ls-remote` en dambes plataformes.


## Apéndiz: Android

1. Instala Termux dende F-Droid (non de Google Play) y executa `pkg update && pkg install git openssh`.
2. Clona’l repositoriu: `git clone <url> && cd <repo>`.
3. Pa sincronizar espeyos dende’l móvil, define `GITLAB_TOKEN` o `GH_TOKEN` y executa `scripts/mirror-to-gitlab.termux.sh` o `scripts/mirror-to-github.termux.sh`.
4. Comprueba con `git status`, `git ls-remote` y viendo los cambios na otra plataforma.


## Apéndiz: versión de Windows (.NET)

1. Instala’l SDK de .NET 10 y abre PowerShell en `dotnet/MirrorNet`.
2. Compila con `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Define `GITLAB_TOKEN` o `GH_TOKEN` y executa `MirrorNet.exe --to=gitlab` o `--to=github`.
4. El programa comprueba cada códigu de salida de `git` y avisa si da fallu daqué.
