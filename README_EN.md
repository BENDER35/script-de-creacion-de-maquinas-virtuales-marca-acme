# VM-Acme: Generador de Laboratorios Virtuales para FP y Universidad

[Español](README.md) · [English](README_EN.md) · [Bable/Asturianu](README_AST.md) · [Guía ES](GUIA_DIDACTICA.md) · [Guía EN](GUIA_DIDACTICA_EN.md) · [Guía AST](GUIA_DIDACTICA_AST.md)

> Documentation available in Spanish, English and Asturian (bable).

## Description

Esta herramienta permite crear imágenes de máquinas virtuales (Debian/Ubuntu/Kali/Parrot/MX Linux/Linux Mint/LMDE) personalizadas de forma totalmente automatizada. Es un recurso pedagógico y profesional diseñado para democratizar el acceso a la tecnología, ideal para quienes buscan una alternativa potente y gratuita a los sistemas propietarios.

## Main files

- `create_vm.sh`


## Requirements

- Git and a Bash terminal (Linux, macOS or WSL).
- Python 3 or PowerShell depending on the script.
- Execute permission: `chmod +x *.sh`.

## Installation

```bash
git clone https://github.com/BENDER35/script-de-creacion-de-maquinas-virtuales-marca-acme.git
cd script-de-creacion-de-maquinas-virtuales-marca-acme
chmod +x *.sh scripts/*.sh 2>/dev/null || true
```

## Usage

```bash
sudo ./create_vm.sh --name lab_redes --os debian --ram 1024 --desktop none --apt nmap,tcpdump
sudo ./create_vm.sh --name estudio_arte --os ubuntu --desktop xfce --apt krita,gimp,inkscape
sudo ./create_vm.sh --name lab_pentest --os parrot --edition security --desktop kde --ram 4096
sudo ./create_vm.sh --name escritorio_mx --os mx --edition xfce --desktop mx-xfce --ram 2048
sudo ./create_vm.sh --name escritorio_mint --os mint --desktop mint-cinnamon --ram 3072
sudo ./create_vm.sh --name escritorio_lmde --os lmde --desktop lmde-cinnamon --ram 3072
```

Run `--help` to see the actual options.

## Automatic mirror

Bidirectional synchronization GitHub ↔ GitLab using GitHub Actions and GitLab CI. Tokens are stored as secrets (`GITLAB_TOKEN` on GitHub, `GH_TOKEN` on GitLab).

- GitHub: `BENDER35/script-de-creacion-de-maquinas-virtuales-marca-acme`
- GitLab: `BENDER_5000/script-de-creacion-de-maquinas-virtuales-marca-acme`

To force a manual sync, run `scripts/mirror-to-gitlab.sh` or `scripts/mirror-to-github.sh`.

## License

See the `LICENSE` file in the repository.

## Windows usage

- **WSL2 (recommended):** run `wsl --install`, open Ubuntu and use the `.sh` scripts as on Linux.
- **Native PowerShell:** the mirror scripts have `.ps1` versions in `scripts/`:

```powershell
$env:GITLAB_TOKEN = "your-gitlab-token"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "your-github-token"
.\scripts\mirror-to-github.ps1
```

- If the main script is Bash-only, run it from WSL or Git Bash.


## Android usage

- **Termux (recommended):** install Termux from F-Droid, run `pkg update && pkg install git openssh`, then clone the repository with `git clone <url>`.
- **Termux mirror scripts:** available in `scripts/` with the `.termux.sh` suffix:

```bash
export GITLAB_TOKEN="your-gitlab-token"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="your-github-token"
./scripts/mirror-to-github.termux.sh
```

- The original `.sh` scripts also work in Termux. If a tool needs a desktop environment, use `proot-distro install ubuntu`.


## Windows (.NET) version

The mirror is also implemented in C#/.NET 10 under `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "your-gitlab-token"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "your-github-token"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Target repositories are preconfigured in `mirror.json`; you can also pass `--repo=owner/name.git`.
