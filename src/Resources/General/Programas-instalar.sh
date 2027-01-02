#!/bin/bash
# Instala programas de la página «Instalar programas», que lo abre en una terminal. Los de los repositorios de Arch van
# con pacman, todos juntos, y después los del AUR con AUR-instalar.sh. Deja andando lo mismo que la ISO de Sebastián
# (Scripts/Common/Apps.sh del servidor): los drivers de 32 bits de Steam, el contenedor de Waydroid y la búsqueda de
# impresoras y escáneres en la red.
#
# Uso: Programas-instalar.sh paquete...
# Solo acepta los programas de este equipo (Common/Catalogo.sh). Código de salida: 0 todos bien, 1 alguno falló, 2 error
# de uso.

set -uo pipefail

AQUI="$(dirname "$(realpath "$0")")"
COMMON="${COMMON:-$AQUI/../Common}"
source "$COMMON/Equipo.sh"
source "$COMMON/Catalogo.sh"

terminar() {
    echo
    echo "$1"
    read -rp "Presioná Enter para cerrar..."
    exit "$2"
}

# sudo pide la contraseña en la terminal; si no está, pkexec
como_root() {
    if command -v sudo &>/dev/null; then sudo "$@"; else pkexec "$@"; fi
}

(( EUID != 0 )) || terminar "No se puede usar como root." 2
(( $# )) || terminar "No se eligió ningún programa." 2
repo=() aur=() nombres=()
for p; do
    linea=$(programa_del_equipo "$p") || terminar "«$p» no es uno de los programas de esta computadora." 2
    IFS='|' read -r _ _ nombre _ origen _ <<< "$linea"
    case "$origen" in
        repo) repo+=("$p"); nombres+=("$nombre") ;;
        aur)  aur+=("$p") ;;
        *)    terminar "$nombre se instala desde su propia página." 2 ;;
    esac
done

# Steam necesita drivers de 32 bits de la placa de video. Si no hay ninguno, pacman elegiría el primero de la lista (uno
# de otra placa) y Steam no arrancaría: se suma el que corresponde a cada driver de 64 bits que ya está instalado.
drivers_steam() {
    local driver viejo drivers=()
    pacman -T lib32-vulkan-driver lib32-opengl-driver > /dev/null && return
    for driver in nvidia-utils vulkan-radeon vulkan-intel vulkan-nouveau; do
        pacman -Qq "$driver" &>/dev/null && drivers+=("lib32-$driver")
    done
    # Las NVIDIA viejas usan un driver del AUR (nvidia-580xx-utils…): el suyo de 32 bits no está en los repositorios
    viejo=$(pacman -Qq 2>/dev/null | grep -m1 -E '^nvidia-[0-9]+xx-utils$')
    if [[ -n "$viejo" ]]; then
        echo "Aviso: para los juegos de 32 bits en tu placa NVIDIA hace falta también lib32-$viejo, del AUR." >&2
    fi
    # Sin ninguno conocido (una máquina virtual, por ejemplo): el que anda con cualquier placa, por software
    (( ${#drivers[@]} )) || drivers=(lib32-vulkan-swrast)
    printf '%s\n' lib32-mesa "${drivers[@]}"
}

# Discover, como en la ISO: sirve para instalar y quitar, pero no para actualizar el sistema (PackageKit no avisa de lo
# que Arch pide hacer a mano). Esa regla de polkit le niega solo eso.
REGLA_DISCOVER="${REGLA_DISCOVER:-/etc/polkit-1/rules.d/49-actualizar-sin-discover.rules}"
discover_sin_actualizar() {
    local aviso="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/org.kde.discover.notifier.desktop"
    # La carpeta de las reglas solo la puede leer root
    como_root test -e "$REGLA_DISCOVER" || como_root install -Dm 644 /dev/stdin "$REGLA_DISCOVER" <<'JS' || return 1
// Las actualizaciones del sistema van por Arch-Linux-Manager o pacman -Syu, no por Discover (PackageKit): en Arch no
// avisa de los .pacnew ni de lo que hay que hacer a mano. Instalar y quitar programas desde Discover sigue andando.
polkit.addRule(function (action, subject) {
    if (["org.freedesktop.packagekit.system-update", "org.freedesktop.packagekit.upgrade-system",
         "org.freedesktop.packagekit.trigger-offline-update",
         "org.freedesktop.packagekit.trigger-offline-upgrade"].indexOf(action.id) >= 0) {
        return polkit.Result.NO;
    }
});
JS
    [[ -e "$aviso" ]] || { mkdir -p "$(dirname "$aviso")" && printf '[Desktop Entry]\nHidden=true\n' > "$aviso"; }
}

# Avahi encuentra las impresoras y los escáneres de la red; mdns_minimal deja abrir sus direcciones «.local» (va antes de
# resolve, como pide la wiki de Arch)
NSSWITCH="${NSSWITCH:-/etc/nsswitch.conf}"
buscar_en_la_red() {
    como_root systemctl enable --now avahi-daemon.service || return 1
    if pacman -Qq nss-mdns &>/dev/null && ! grep -q '^hosts:.*mdns' "$NSSWITCH"; then
        como_root sed -i '/^hosts:/ s/ resolve/ mdns_minimal [NOTFOUND=return] resolve/' "$NSSWITCH"
    fi
}

# Lo que hace falta después de instalar cada uno, además de pacman
ajustes() {
    case "$1" in
        waydroid)      como_root systemctl enable --now waydroid-container.service ;;
        print-manager) como_root systemctl enable --now cups.socket && buscar_en_la_red ;;
        skanlite)      buscar_en_la_red ;;
        discover)      discover_sin_actualizar ;;
    esac
}

unir() { local IFS=,; printf '%s' "$*" | sed 's/,/, /g'; }

mal=()
if (( ${#repo[@]} )); then
    lista=$(unir "${nombres[@]}")
    paquetes=()
    for p in "${repo[@]}"; do
        [[ "$p" == steam ]] && mapfile -t -O "${#paquetes[@]}" paquetes < <(drivers_steam)
        mapfile -t -O "${#paquetes[@]}" paquetes < <(programa_paquetes "$p")
    done
    echo "════ $lista ════"
    # La contraseña, antes que nada: si no, una mal escrita se confundiría con un error de pacman. No es «sudo -v», que
    # la pide aunque el equipo esté configurado para no pedirla
    if command -v sudo &>/dev/null && ! sudo true; then
        terminar "Sin la contraseña no se puede instalar." 1
    fi
    bien=si
    if ! como_root pacman -S --needed --noconfirm "${paquetes[@]}"; then
        # Lo más común: la lista de paquetes es vieja y esa versión ya no está en los servidores. En Arch no se instala
        # algo nuevo sin actualizar lo demás, así que se ofrece hacer las dos cosas juntas.
        echo
        echo "No se pudo instalar. Lo más probable es que haya que actualizar Arch primero."
        respuesta=n
        read -rp "¿Actualizar Arch e instalarlo ahora? [S/n] " respuesta || respuesta=n
        [[ -z "$respuesta" || "$respuesta" =~ ^[sSyY] ]] && como_root pacman -Syu --needed "${paquetes[@]}" || bien=no
    fi
    if [[ "$bien" == si ]]; then
        for p in "${repo[@]}"; do
            ajustes "$p" || echo "(No se pudieron terminar los ajustes de $p.)"
        done
        echo "✓ Listo: $lista."
    else
        echo "✗ No se instaló $lista."
        mal+=("${nombres[@]}")
    fi
    echo
fi

if (( ${#aur[@]} )); then
    bash "$AQUI/AUR-instalar.sh" --sin-pausa "${aur[@]}" || mal+=("algo del AUR")
fi
if (( ${#mal[@]} )); then
    terminar "Fallaron: $(unir "${mal[@]}")." 1
fi
terminar "Terminado." 0
