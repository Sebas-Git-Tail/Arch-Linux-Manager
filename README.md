# Arch-Linux-Manager

**A Qt 6 control panel that lets non-technical people keep an Arch Linux PC updated, backed up and useful — installed as a pacman package.**

[English](#english) · [Español](#español)

![Main window](docs/captura.png)

## English

I keep Arch Linux running on several family PCs. This panel turns the things they need into buttons, so nobody has to open a terminal or remember commands.

### Features
- **Traffic light on the home page**: green, yellow or red for the last backup, free disk space, overdue updates and disk health, read without a password.
- **System updates** in a terminal window (pacman plus the AUR apps that are already installed).
- **Install programs**: a curated list in tabs (browsers, office, games, printers…), from the Arch repositories or the AUR, without an AUR helper.
- **Backups to a home server** over SSH and rsync, with previous versions, restoring a whole folder or a single file, and a read-only "browse my backup" view. Each PC gets its own restricted SSH key that can only reach its own backup.
- **Video and music downloads** with yt-dlp: format (MKV/MP4/WebM), quality, audio and subtitle tracks; music sorted by artist.
- **Steam**: installs the latest GE-Proton.
- **Android over adb**, **Minecraft servers** (tmux-based console, backups, auto shutdown), **notifications** and **video tutorials** from the home server.
- **Self-updating**, release notes on first launch, a bug-report button, light and dark themes.

### How it is built
| Part | Stack |
|---|---|
| Window | C++17, Qt 6 Widgets, one page per section designed in Qt Designer |
| Logic | Bash scripts with no UI, called by the window and testable on their own |
| Shared code | [comun-qt](https://github.com/Sebas-Git-Tail/comun-qt) (theme, download dialogs, self-update, release notes) via `git subtree` |
| Tests | `tests/correr.sh`: `bash -n`, shellcheck and every script run against fake `ssh`, `adb`, `pacman`, `yt-dlp` and APIs in a temp folder, so tests never touch the network or the real home |
| Packaging / CI | `PKGBUILD` for pacman; GitHub Actions builds and tests |

Some sections only make sense with my home server: backups and tutorials appear only when it is reachable, and Minecraft only on my own PCs. On any other PC the rest works normally.

### Install
Download `Arch-Linux-Manager-*.pkg.tar.zst` from [Releases](../../releases/latest) and run:
```bash
sudo pacman -U Arch-Linux-Manager-*.pkg.tar.zst
```
Or build it: `makepkg -si`.

### Develop
```bash
cmake -S gui -B build -G Ninja && cmake --build build
tests/correr.sh
PATH=$PWD/build:$PATH BASE=$PWD/src/Resources ./Arch-Linux-Manager.sh   # run without installing
```

### License
[GPL-3.0](LICENSE). You can use, study, change and share it; if you distribute a modified version, its source must be available under the same license. [Monocypher](comun/terceros/monocypher/LICENCE.md) keeps its own license (BSD-2-Clause or CC0).

---

## Español

**Un panel en Qt 6 para que cualquier persona tenga su PC con Arch Linux actualizada, respaldada y lista para usar. Se instala como paquete de pacman.**

Mantengo Arch Linux en varias computadoras de la familia. Este panel convierte lo que necesitan en botones, así nadie tiene que abrir una terminal ni acordarse de comandos.

### Qué hace
- **Semáforo en la portada**: verde, amarillo o rojo para el último respaldo, el lugar en el disco, las actualizaciones atrasadas y la salud de los discos, sin pedir contraseña.
- **Actualizar el sistema** en una terminal (pacman y las apps del AUR que ya están instaladas).
- **Instalar programas**: una lista elegida, en pestañas (navegadores, oficina, juegos, impresoras…), de los repositorios de Arch o del AUR, sin ayudante.
- **Respaldos a un servidor de la casa** por SSH y rsync, con versiones anteriores, restaurar todo, una carpeta o un archivo, y una vista de solo lectura del respaldo. Cada PC tiene su propia llave SSH limitada, que solo llega a su respaldo.
- **Descargar videos y música** con yt-dlp: formato (MKV/MP4/WebM), calidad, pistas de audio y subtítulos; la música queda ordenada por artista.
- **Steam**: instala la última versión de GE-Proton.
- **Android por adb**, **servidores de Minecraft** (consola con tmux, respaldos, apagado automático), **notificaciones** y **tutoriales en video** del servidor.
- **Se actualiza solo**, muestra las novedades de cada versión, tiene botón para informar fallas y modo claro y oscuro.

### Cómo está hecho
| Parte | Con qué |
|---|---|
| Ventana | C++17, Qt 6 Widgets, una página por sección diseñada en Qt Designer |
| Lógica | Scripts de bash sin interfaz, que llama la ventana y que se prueban solos |
| Código compartido | [comun-qt](https://github.com/Sebas-Git-Tail/comun-qt) (tema, diálogos de descarga, actualización, novedades) por `git subtree` |
| Pruebas | `tests/correr.sh`: `bash -n`, shellcheck y cada script contra `ssh`, `adb`, `pacman`, `yt-dlp` y APIs falsos en una carpeta temporal: nunca tocan la red ni la carpeta personal real |
| Paquete / CI | `PKGBUILD` para pacman; GitHub Actions compila y prueba |

Algunas secciones solo tienen sentido con mi servidor: respaldos y tutoriales aparecen solo si responde, y Minecraft solo en mis PC. En cualquier otra computadora, el resto funciona normal.

### Instalar
Bajá `Arch-Linux-Manager-*.pkg.tar.zst` de [Releases](../../releases/latest) y corré:
```bash
sudo pacman -U Arch-Linux-Manager-*.pkg.tar.zst
```
O compilalo: `makepkg -si`.

### Desarrollar
```bash
cmake -S gui -B build -G Ninja && cmake --build build
tests/correr.sh
PATH=$PWD/build:$PATH BASE=$PWD/src/Resources ./Arch-Linux-Manager.sh   # sin instalar
```

### Licencia
[GPL-3.0](LICENSE). Se puede usar, estudiar, cambiar y compartir; quien distribuya una versión modificada tiene que dar también su código, con la misma licencia. [Monocypher](comun/terceros/monocypher/LICENCE.md) conserva la suya (BSD-2-Clause o CC0).
