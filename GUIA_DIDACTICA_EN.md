# Didactic guide: VM-Acme: Generador de Laboratorios Virtuales para FP y Universidad

[Español](README.md) · [English](README_EN.md) · [Bable/Asturianu](README_AST.md) · [Guía ES](GUIA_DIDACTICA.md) · [Guía EN](GUIA_DIDACTICA_EN.md) · [Guía AST](GUIA_DIDACTICA_AST.md)

## Goal

Learn how to use `create_vm.sh` step by step, understand each option and verify the result.

## Before you start

Esta herramienta permite crear imágenes de máquinas virtuales (Debian/Ubuntu/Kali/Parrot/MX Linux/Linux Mint/LMDE) personalizadas de forma totalmente automatizada. Es un recurso pedagógico y profesional diseñado para democratizar el acceso a la tecnología, ideal para quienes buscan una alternativa potente y gratuita a los sistemas propietarios.

## Step 1. Prepare the environment

```bash
git clone https://github.com/BENDER35/script-de-creacion-de-maquinas-virtuales-marca-acme.git
cd script-de-creacion-de-maquinas-virtuales-marca-acme
chmod +x create_vm.sh
```

## Step 2. Test safely

Run the help or dry-run mode first (if available) and read the output:

```bash
./create_vm.sh --help
```

## Step 3. Run a real case

```bash
sudo ./create_vm.sh --name lab_redes --os debian --ram 1024 --desktop none --apt nmap,tcpdump
sudo ./create_vm.sh --name estudio_arte --os ubuntu --desktop xfce --apt krita,gimp,inkscape
sudo ./create_vm.sh --name lab_pentest --os parrot --edition security --desktop kde --ram 4096
sudo ./create_vm.sh --name escritorio_mx --os mx --edition xfce --desktop mx-xfce --ram 2048
sudo ./create_vm.sh --name escritorio_mint --os mint --desktop mint-cinnamon --ram 3072
sudo ./create_vm.sh --name escritorio_lmde --os lmde --desktop lmde-cinnamon --ram 3072
```

## Step 4. Verify

- Check the generated files and terminal output.
- Run `git status` to confirm no unexpected changes.
- If something fails, rerun with `--help` and review the requirements.

## Exercises

1. Run the script with each main option and note the differences.
2. Change one parameter and explain how the result changes.
3. Restore the initial state with `git checkout -- .`.

## Troubleshooting

| Symptom | Action |
|---|---|
| `Permission denied` | `chmod +x create_vm.sh` |
| Missing Python module | `python3 -m pip install <module>` |
| Mirror not syncing | Check `GITLAB_TOKEN` / `GH_TOKEN` secrets |

## Glossary

- **script**: file with instructions to automate a task.
- **mirror**: identical copy of the repository on another platform.
- **dry-run**: simulation that changes nothing.

For more context: Esta herramienta permite crear imágenes de máquinas virtuales (Debian/Ubuntu/Kali/Parrot/MX Linux/Linux Mint/LMDE) personalizadas de forma totalmente automatizada. Es un recurso pedagógico y profesional diseñado para democratizar el acceso a la tecnología, ideal para quienes buscan una alternativa potente y gratuita a los sistemas propietarios..

## Appendix: Windows

1. Install WSL2 with `wsl --install` and work from the Ubuntu distribution.
2. To sync mirrors from PowerShell, set `GITLAB_TOKEN` or `GH_TOKEN` and run the corresponding `.ps1` in `scripts/`.
3. Verify with `git status` and `git ls-remote` on both platforms.


## Appendix: Android

1. Install Termux from F-Droid (not Google Play) and run `pkg update && pkg install git openssh`.
2. Clone the repository: `git clone <url> && cd <repo>`.
3. To sync mirrors from your phone, set `GITLAB_TOKEN` or `GH_TOKEN` and run `scripts/mirror-to-gitlab.termux.sh` or `scripts/mirror-to-github.termux.sh`.
4. Verify with `git status`, `git ls-remote` and by checking the changes on the other platform.


## Appendix: Windows (.NET) version

1. Install the .NET 10 SDK and open PowerShell in `dotnet/MirrorNet`.
2. Publish with `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Set `GITLAB_TOKEN` or `GH_TOKEN` and run `MirrorNet.exe --to=gitlab` or `--to=github`.
4. The program checks every `git` exit code and reports failures.
