# Windows — script de creacion de maquinas virtuales marca acme

Versión Windows de este repo.

- Sin binario Windows previo detectado: usa el lanzador genérico.

Uso:

```powershell
 powershell -ExecutionPolicy Bypass -File windows\script-de-creacion-de-maquinas-virtuales-marca-acme.ps1 --list
 windows\script-de-creacion-de-maquinas-virtuales-marca-acme.cmd
```

El lanzador detecta .exe publicado, proyecto .NET, lanzador PowerShell/CMD de la raíz, Python, Java o shell vía WSL (ver PLATAFORMAS.md).
