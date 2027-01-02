# PKGBUILD de Arch-Linux-Manager: le dice a makepkg cómo armar el paquete (.pkg.tar.zst)
# que después se instala con pacman. Se construye con: makepkg -si
# Maintainer: Sebas-Git-Tail

# Datos del paquete: nombre, versión del programa (pkgver) y número de compilación
# de esa misma versión (pkgrel)
pkgname=Arch-Linux-Manager
pkgver=4.27.0
pkgrel=1
pkgdesc="A useful set of GUI scripts for Arch Linux"
# Ya no es «any»: la ventana Qt (gui/) se compila para cada procesador
arch=('x86_64' 'aarch64')
# Página del proyecto (tu servidor, por Tailscale) y licencia
url="https://archlinux.tail0dedb3.ts.net"
license=('GPL-3.0-only')

# Programas que pacman instala sí o sí junto con el paquete
depends=(
    'bash'
    # ventana Qt del Manager (Arch-Linux-Manager-Qt)
    'qt6-base'
    # descarga de música y videos
    'yt-dlp'
    # lee la lista de subtítulos y pistas de audio que informa yt-dlp (Logica/Descargar.sh)
    'python'
    # respaldos y restauraciones
    'rsync'
    # le pasa la contraseña a ssh cuando el equipo todavía no tiene su clave de respaldo (plan B; no se guarda)
    'sshpass'
    # lo usa yt-dlp para incrustar la carátula y los datos en el audio
    'python-mutagen'
    # reproducir videos (tutoriales y descargas)
    'mpv'
    # consola compartida de los servidores de Minecraft (siguen prendidos aunque se cierre la terminal)
    'tmux'
    # descargas
    'curl'
    'wget'
    # comprobar que los .jar de Paper y plugins no estén dañados
    'unzip'
    # ping, xdg-open, carpetas del usuario (Música, Vídeos...), ssh y pkexec
    'iputils'
    'xdg-utils'
    'xdg-user-dirs'
    'openssh'
    'polkit'
)

# Solo para compilar la ventana Qt (no hacen falta para usar el programa)
makedepends=('cmake' 'ninja')

# Opcional: sin Tailscale los respaldos solo funcionan dentro de la red de casa
optdepends=(
    'tailscale: Para los respaldos fuera de la red local'
    # viene con KDE; sin él, el semáforo de la portada no sabe cómo están los discos (Logica/Salud.sh)
    'udisks2: Salud de los discos en la portada'
    'filelight: Ver qué ocupa lugar en el disco'
    # Actualizar Arch, Instalar programas, Playit y las consolas de Minecraft se abren en una terminal: konsole
    # si está; si no, $TERMINAL, xdg-terminal-exec, kgx, gnome-terminal, alacritty, kitty o xterm (Common/Terminal.sh)
    'konsole: Terminal preferida (sin ella se usa otra que esté instalada)'
    'android-tools: Sección Android (Celular: Apps FOSS y Debloat)'
    'waydroid: Opción Cerrar-Waydroid'
    'steam: Opción Steam Proton'
    'prismlauncher: Menú de Minecraft'
    'playit-bin: Opción Playit (túnel para jugar desde afuera)'
    'zstd: Reiniciar mundo (lo guarda comprimido antes de borrarlo)'
    'fakeroot: Programas del AUR (General/AUR-instalar.sh lo instala si falta)'
    'debugedit: Programas del AUR (General/AUR-instalar.sh lo instala si falta)'
)

# Nombre que este paquete «provee» para pacman
provides=(Arch-Linux-Manager)

# Lo que corre pacman al instalar o actualizar: agrega al llavero la clave con la que se firma el repo propio
install=Arch-Linux-Manager.install

# Archivos que makepkg copia a src/ antes de empaquetar (nombre::ruta de origen)
source=(
    "Arch-Linux-Manager.sh::$startdir/Arch-Linux-Manager.sh"
    "Arch-Linux-Manager.desktop::$startdir/Arch-Linux-Manager.desktop"
    "repo-clave.pgp::$startdir/repo-clave.pgp"
)

# SKIP = no se verifica la suma de comprobación (son archivos locales)
sha256sums=('SKIP' 'SKIP' 'SKIP')

# Compila la ventana Qt (los .ui de Qt Designer los convierte CMake solo).
# La compilación queda en src/build-gui, que «makepkg -c» también borra.
build() {
    cmake -B "$srcdir/build-gui" -S "$startdir/gui" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DVERSION_PROGRAMA="$pkgver-$pkgrel"
    cmake --build "$srcdir/build-gui"
}

# Arma, dentro de $pkgdir (una raíz falsa), las carpetas y archivos que van a quedar
# instalados en el sistema
package() {
    # Ventana Qt: /usr/bin/Arch-Linux-Manager-Qt (la abre Arch-Linux-Manager.sh)
    DESTDIR="$pkgdir" cmake --install "$srcdir/build-gui"

    # Carpeta de la app: /usr/share/Arch-Linux-Manager
    local appdir="$pkgdir/usr/share/Arch-Linux-Manager"

    # Directorios
    install -dm755 "$pkgdir/usr/bin"
    install -dm755 "$appdir"
    install -dm755 "$pkgdir/usr/share/applications"

    # Programa principal
    install -Dm755 "$srcdir/Arch-Linux-Manager.sh" \
        "$appdir/Arch-Linux-Manager.sh"

    # Todos los scripts, librerías y recursos locales
    # Ojo: Resources se toma de src/, que es la carpeta de trabajo de makepkg.
    # «makepkg -c» y «makepkg -C» borran src/, y con ella Resources.
    cp -a "$startdir/src/Resources" "$appdir/"

    # La clave de notificaciones se lee como el usuario que abre el Manager: tiene que ser legible
    # (ssh no se queja de los permisos porque el archivo es de root). Solo sirve para mostrar una
    # notificación en la PC de Sebastián (ver Scripts/generar-clave-notificaciones.sh).
    if [[ -f "$appdir/Resources/Common/Notificaciones.key" ]]; then
        chmod 644 "$appdir/Resources/Common/Notificaciones.key"
    fi
    # Por las dudas: una configuración vieja con la contraseña ofuscada (NOTIF_CLAVE) nunca va en el paquete
    if [[ -f "$appdir/Resources/Common/Notificaciones.conf" ]]; then
        sed -i '/^NOTIF_CLAVE=/d' "$appdir/Resources/Common/Notificaciones.conf"
    fi

    # Acceso al programa
    # Crea el comando /usr/bin/Arch-Linux-Manager: un mini script que ejecuta el programa principal
    cat > "$pkgdir/usr/bin/Arch-Linux-Manager" <<'EOF'
#!/bin/bash
exec /usr/share/Arch-Linux-Manager/Arch-Linux-Manager.sh "$@"
EOF

    # Le da permiso de ejecución al comando
    chmod 755 "$pkgdir/usr/bin/Arch-Linux-Manager"

    # Clave pública del repo propio (la agrega Arch-Linux-Manager.install al llavero de pacman)
    install -Dm644 "$srcdir/repo-clave.pgp" "$appdir/repo-clave.pgp"

    # Menú de KDE Plasma
    # El .desktop es lo que hace que aparezca en el menú de aplicaciones
    install -Dm644 "$srcdir/Arch-Linux-Manager.desktop" \
        "$pkgdir/usr/share/applications/Arch-Linux-Manager.desktop"
}
