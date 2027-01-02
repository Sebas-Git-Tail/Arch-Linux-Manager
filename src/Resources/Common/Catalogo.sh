# shellcheck shell=bash
# Se incluye con source (después de Equipo.sh). Los programas de la página «Instalar programas», por categoría: los
# mismos que ofrece la ISO de Arch de Sebastián al instalar (pedido suyo, 02/01/2027), más los que el Manager ya tenía.
# Si se suma uno en la ISO (servidor: BootStraps/instalar.sh y Scripts/Common/Apps.sh), sumarlo también acá.
#
# Quién ve cada uno (lo decidió Sebastián):
#   pc, instituto    todos (PSeInt solo el instituto; Playit solo estos dos)
#   mama, krocante   Navegadores, Oficina, Impresoras, Fuentes y Claude
#   otra             todos menos Claude, Playit y PSeInt

# id|título de la pestaña, en orden
CATEGORIAS=(
    "navegadores|Navegadores"
    "oficina|Oficina"
    "discord|Discord"
    "juegos|Juegos"
    "video|Video"
    "diseno|Diseño"
    "celular|Celular"
    "impresoras|Impresoras"
    "fuentes|Fuentes"
    "otros|Otros"
)

TODOS="pc,instituto,mama,krocante,otra"
MENOS_FAMILIA="pc,instituto,otra"
PROPIOS="pc,instituto"

# categoría|paquete|nombre|descripción|origen|equipos|otros paquetes
#   origen   repo (pacman), aur (se arma con makepkg, General/AUR-instalar.sh) o steam (GE-Proton: su propia página)
#   otros    se instalan junto con el principal; los que llevan «?» adelante son un agregado, y si faltan el programa
#            cuenta igual como instalado
PROGRAMAS=(
    "navegadores|librewolf|LibreWolf|Firefox sin telemetría y con bloqueador de anuncios. Netflix y Spotify piden activar DRM.|repo|$TODOS|"
    "navegadores|firefox|Firefox|El original de Mozilla, en español.|repo|$TODOS|?firefox-i18n-es-ar"
    "navegadores|brave-bin|Brave|Chromium con bloqueador de anuncios propio.|aur|$TODOS|"
    "navegadores|brave-origin-bin|Brave Origin|Brave sin criptomonedas, IA ni VPN.|aur|$TODOS|"
    "navegadores|chromium|Chromium|La base libre de Chrome. No sincroniza con la cuenta de Google.|repo|$TODOS|"
    "navegadores|google-chrome|Google Chrome|El de Google: sincroniza con tu cuenta.|aur|$TODOS|"
    "navegadores|microsoft-edge-stable-bin|Microsoft Edge|El mismo de Windows: sincroniza con la cuenta de Microsoft.|aur|$TODOS|"

    "oficina|libreoffice-fresh|LibreOffice|Textos, planillas y presentaciones. Abre y guarda los de Word, Excel y PowerPoint.|repo|$TODOS|?libreoffice-fresh-es ?hunspell-es_any"
    "oficina|okular|Okular|Lector de PDF, ePub y cómics. Subraya, anota y firma PDF.|repo|$TODOS|"
    "oficina|obsidian|Obsidian|Notas enlazadas entre sí, que quedan como archivos tuyos.|repo|$TODOS|"

    "discord|discord|Discord|La app oficial. En Wayland puede fallar al compartir pantalla con sonido.|repo|$MENOS_FAMILIA|"
    "discord|vesktop-bin|Vesktop|Discord con Vencord (temas y complementos); comparte pantalla con sonido.|aur|$MENOS_FAMILIA|"
    "discord|equibop-bin|Equibop|Discord con Equicord (temas y complementos).|aur|$MENOS_FAMILIA|"

    "juegos|steam|Steam|La tienda de juegos de Valve. Con Proton corre muchos juegos de Windows.|repo|$MENOS_FAMILIA|"
    "juegos|geproton|GE-Proton|Proton con más arreglos, para usar en Steam. Ocupa 1,6 GB.|steam|$MENOS_FAMILIA|"
    "juegos|heroic-games-launcher-bin|Heroic Games Launcher|Juegos de Epic, GOG y Amazon.|aur|$MENOS_FAMILIA|"
    "juegos|prismlauncher|Prism Launcher|Minecraft Java con mods y varias versiones. Entra con la cuenta de Microsoft.|repo|$MENOS_FAMILIA|"
    "juegos|freesmlauncher-bin|Freesm Launcher|Prism Launcher con cuentas de Ely.by. Reemplaza a ElyPrismLauncher, que no se actualiza más.|aur|$MENOS_FAMILIA|"
    "juegos|pcsx2-latest-bin|PCSX2|Emulador de PlayStation 2.|aur|$MENOS_FAMILIA|"
    "juegos|playit-bin|Playit|Túnel para que se pueda entrar desde afuera a tus servidores de Minecraft.|aur|$PROPIOS|"

    "video|kdenlive|Kdenlive|Editor de video: cortes, transiciones, títulos y efectos.|repo|$MENOS_FAMILIA|"
    "video|obs-studio|OBS Studio|Graba la pantalla, la cámara o juegos, y transmite en vivo.|repo|$MENOS_FAMILIA|"

    "diseno|blender|Blender|Modelado, animación y render 3D. Anda mejor con placa de video.|repo|$MENOS_FAMILIA|"
    "diseno|krita|Krita|Dibujo y pintura digital, con pinceles, capas y tableta gráfica.|repo|$MENOS_FAMILIA|"
    "diseno|gimp|GIMP|Retoque de fotos e imágenes, del estilo de Photoshop.|repo|$MENOS_FAMILIA|"

    "celular|kdeconnect|KDE Connect|Notificaciones, archivos y portapapeles del celular en la PC.|repo|$MENOS_FAMILIA|"
    "celular|scrcpy|scrcpy|Ver y manejar el celular Android desde la PC, por cable o Wi-Fi.|repo|$MENOS_FAMILIA|"
    "celular|waydroid|Waydroid|Apps de Android en la PC. Al abrirlo por primera vez baja cerca de 1 GB. No anda con NVIDIA.|repo|$MENOS_FAMILIA|"

    "impresoras|print-manager|Impresoras|Imprimir por USB, Wi-Fi o la red. Se agregan en Preferencias → Impresoras.|repo|$TODOS|cups ?system-config-printer ?nss-mdns"
    "impresoras|skanlite|Escáneres|Escanear con Skanlite, también con los de red y los multifunción.|repo|$TODOS|sane ?sane-airscan ?ipp-usb"

    "fuentes|noto-fonts-emoji|Emojis|Los de colores, en todos los programas.|repo|$TODOS|"
    "fuentes|ttf-carlito|Fuentes de Office|Iguales en tamaño a Arial, Times, Calibri y Cambria: los archivos de Word no se corren.|repo|$TODOS|ttf-liberation ttf-caladea"
    "fuentes|noto-fonts-cjk|Chino, japonés y coreano|Para leer esos idiomas. Ocupa unos 300 MB.|repo|$TODOS|"

    "otros|claude-desktop|Claude|App de escritorio de Claude: chat, Cowork y Claude Code.|aur|pc,instituto,mama,krocante|"
    "otros|discover|Discover|La tienda de programas de KDE: instalar y quitar con clics. El sistema se sigue actualizando desde acá.|repo|$MENOS_FAMILIA|packagekit-qt6"
    "otros|lcl-gui-bin|Linux Command Library|Referencia de comandos de Linux y machetes.|aur|$MENOS_FAMILIA|"
    "otros|pseint-bin|PSeInt|Pseudocódigo y diagramas de flujo para aprender a programar, con las opciones del lenguaje ya configuradas.|aur|instituto|"
)

# Imprime las líneas de PROGRAMAS que corresponden a este equipo. Con un origen (repo, aur, steam), solo esas.
programas_del_equipo() {
    local equipo linea origen equipos
    equipo=$(equipo_actual)
    for linea in "${PROGRAMAS[@]}"; do
        IFS='|' read -r _ _ _ _ origen equipos _ <<< "$linea"
        [[ -z "${1:-}" || "$origen" == "$1" ]] || continue
        [[ ",$equipos," == *",$equipo,"* ]] && printf '%s\n' "$linea"
    done
    return 0
}

# Línea de PROGRAMAS de un paquete, si es uno de los de este equipo (solo esos se pueden instalar)
programa_del_equipo() {
    local linea paquete
    while IFS= read -r linea; do
        IFS='|' read -r _ paquete _ <<< "$linea"
        [[ "$paquete" == "$1" ]] && { printf '%s\n' "$linea"; return 0; }
    done < <(programas_del_equipo)
    return 1
}

# Todos los paquetes que se instalan con un programa: el principal y los otros, uno por línea
programa_paquetes() {
    local linea paquete otros otro
    linea=$(programa_del_equipo "$1") || return 1
    IFS='|' read -r _ paquete _ _ _ _ otros <<< "$linea"
    printf '%s\n' "$paquete"
    for otro in $otros; do
        otro=${otro#\?}
        # Firefox viene en el español de cada país, como en la ISO; los que no tienen el suyo usan el de México
        if [[ "$otro" == firefox-i18n-es-ar ]]; then
            case "${LANG:-}" in
                es_AR*) ;;
                es_CL*) otro=firefox-i18n-es-cl ;;
                es_ES*) otro=firefox-i18n-es-es ;;
                *)      otro=firefox-i18n-es-mx ;;
            esac
        fi
        printf '%s\n' "$otro"
    done
}
