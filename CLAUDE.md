# Arch-Linux-Manager

Panel para las PC con Arch de la familia: actualizar, respaldos, descargas (yt-dlp), apps del AUR, Steam/Proton,
Android por adb, Minecraft, notificaciones y tutoriales. Se instala como paquete de pacman. Tiene dos partes:
- **Ventana:** C++ / Qt 6 Widgets, en `gui/`. Una `Pagina*.cpp/.ui` por sección.
- **Lógica:** scripts de bash en `src/Resources/` que la ventana llama:
  - `Logica/`: lo que hace cada sección, sin interfaz. `Entorno.sh` averigua qué equipo es y si el servidor responde.
  - `Common/`: piezas compartidas (Equipo, Servidor, AUR, Terminal).
  - `General/`: lo que corre aparte (Actualizar, notificaciones, Android).

`Arch-Linux-Manager.sh` exporta las rutas (`BASE`, `COMMON`, `LOGICA`, `GENERAL`) y abre la ventana. Con
`BASE=$PWD/src/Resources` se prueba sin instalar.

## Compilar y probar
```bash
cmake -S gui -B build -G Ninja && cmake --build build
tests/correr.sh
```
`tests/correr.sh` hace `bash -n` y shellcheck, y prueba cada script con comandos falsos (ssh, adb, yt-dlp, pacman,
AUR, Java, APIs) en una carpeta temporal. Así no toca la red, el servidor ni tu carpeta personal. Todo script nuevo
o cambiado lleva su prueba ahí, con el mismo estilo.

## Reglas
- **No correr la lógica de verdad para probar.** Los scripts actualizan el sistema, usan sudo/pkexec, hacen respaldos
  por SSH y desinstalan apps del celular. Se prueban con falsos en `tests/correr.sh`. Si hay que abrir la ventana
  para una captura, va sin `DISPLAY`/`WAYLAND_DISPLAY`/D-Bus reales, con `pkexec`/`sudo`/`konsole`/`xdg-open`
  falsos en el `PATH`, y capturando antes de cada clic.
- Corre en varias PC (la de Sebastián, la de la mamá, la de la tía Carina, la laptop). Qué equipo es se decide en
  `Common/Equipo.sh` (`Equipo.conf` o la MAC), y lo que solo es para Sebastián se condiciona ahí.
- `src/Resources/Common/Notificaciones.conf` es secreto y está en `.gitignore`: nunca va al repo ni al paquete de GitHub.
- `comun/` (comun-qt) viene por `git subtree`: **no se edita acá**. Se cambia en `../comun-qt` y se trae con `git subtree pull`.
- Los `.ui` son de Qt Designer: se editan respetando su XML. Si renombrás un widget, cambialo también en el `.cpp`.
- La versión es solo `pkgver`/`pkgrel` del `PKGBUILD`, que se la pasa a la ventana (`-DVERSION_PROGRAMA`).

## Versiones y publicación
- `NOVEDADES.md`: una sección por versión, escrita para la familia y sin jerga. Lo técnico va con `[Sebastián]`,
  que solo aparece en sus equipos.
- Commits en español, con la versión adelante (`4.18.2: …`).
- Publicar se hace siempre con la skill `publicar`, y solo con el OK de Sebastián. Desde la PC: commit y
  `git push` a `origin` (el servidor). Nunca push a GitHub desde acá.
