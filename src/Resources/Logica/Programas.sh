#!/bin/bash
# Lógica sin interfaz de «Instalar programas»: qué programas corresponden a este equipo, por categoría, cuáles están
# instalados y qué versión hay. Instalarlos lo hace General/Programas-instalar.sh en una terminal (pide la contraseña
# de sudo). La lista y quién ve cada uno: Common/Catalogo.sh.
#
# Uso: Programas.sh estado
#
# Eventos (stdout, uno por línea; los campos van separados por tabulaciones):
#   CATEGORIA <id> <título>                                         (solo las que tienen algún programa)
#   APP <paquete> <categoría> <origen> <nombre> <descripción> <instalada o vacío>
#   LISTA                                    ya salieron todos; lo que sigue es la versión de cada uno
#   REPO <paquete> <versión> AL_DIA|NUEVA|NO_INSTALADA              (pacman, sin red)
#   REPO <paquete> - NO_ESTA                 ningún repositorio de este equipo lo tiene (Steam sin multilib)
#   STEAM <paquete>                          GE-Proton: se instala desde su página
#   AUR <paquete> <versión> AL_DIA|NUEVA|NO_INSTALADA               (después de consultar el AUR)
#   ERROR <texto>
#
# Código de salida: 0 bien, 1 no se pudo consultar el AUR, 2 error de uso.

set -uo pipefail

emitir() { printf '%s\n' "$*"; }

COMMON="${COMMON:-$(dirname "$(realpath "$0")")/../Common}"
source "$COMMON/Equipo.sh"
source "$COMMON/Catalogo.sh"

[[ "${1:-}" == estado && $# -eq 1 ]] || { emitir "ERROR Uso: Programas.sh estado"; exit 2; }

# Lo instalado, de una sola vez: paquete → versión
declare -A version=()
while read -r paquete v; do version[$paquete]=$v; done < <(pacman -Q 2>/dev/null)

# Versión instalada, o nada. Los programas de varios paquetes cuentan si están todos (menos los que llevan «?»)
instalada() {
    local paquete=$1 otros=$2 origen=$3 otro carpeta
    if [[ "$origen" == steam ]]; then
        for carpeta in "$HOME"/.local/share/Steam/compatibilitytools.d/GE-Proton*/; do
            [[ -d "$carpeta" ]] && { basename "$carpeta"; return; }
        done
        return
    fi
    # LibreOffice tiene dos ediciones que no pueden estar juntas: si está la otra, también vale
    [[ "$paquete" == libreoffice-fresh && -n "${version[libreoffice-still]:-}" ]] && { printf '%s\n' "${version[libreoffice-still]}"; return; }
    for otro in $otros; do
        [[ "$otro" == \?* || -n "${version[$otro]:-}" ]] || return
    done
    printf '%s\n' "${version[$paquete]:-}"
}

mapfile -t programas < <(programas_del_equipo)
for categoria in "${CATEGORIAS[@]}"; do
    id=${categoria%%|*}
    for linea in "${programas[@]}"; do
        [[ "${linea%%|*}" == "$id" ]] && { printf 'CATEGORIA %s\t%s\n' "$id" "${categoria#*|}"; break; }
    done
done

declare -A esta=()
repo=() steam=()
for linea in "${programas[@]}"; do
    IFS='|' read -r id paquete nombre descripcion origen _ otros <<< "$linea"
    esta[$paquete]=$(instalada "$paquete" "$otros" "$origen")
    printf 'APP %s\t%s\t%s\t%s\t%s\t%s\n' "$paquete" "$id" "$origen" "$nombre" "$descripcion" "${esta[$paquete]}"
    case "$origen" in
        repo)  repo+=("$paquete") ;;
        steam) steam+=("$paquete") ;;
    esac
done
emitir LISTA

for paquete in "${steam[@]}"; do emitir "STEAM $paquete"; done

# Las de los repositorios: la versión que pacman ya conoce (la de la última actualización). Si un paquete está en dos
# repositorios, vale el primero, que es el que usa pacman.
declare -A ultima=()
if (( ${#repo[@]} )); then
    while read -r paquete v; do
        [[ -n "${ultima[$paquete]:-}" ]] || ultima[$paquete]=$v
    done < <(LC_ALL=C pacman -Si "${repo[@]}" 2>/dev/null \
                 | awk -F' : ' '/^Name /{n=$2} /^Version /{print n, $2}')
fi
for paquete in "${repo[@]}"; do
    v=${ultima[$paquete]:-}
    if [[ -n "${esta[$paquete]}" ]]; then
        estado=AL_DIA
        # LibreOffice «still» no se compara: la versión del catálogo es la de «fresh»
        if [[ -n "$v" && "${version[$paquete]:-}" == "${esta[$paquete]}" ]] && (( $(vercmp "$v" "${esta[$paquete]}") > 0 )); then
            estado=NUEVA
        fi
    elif [[ -n "$v" ]]; then
        estado=NO_INSTALADA
    else
        estado=NO_ESTA
    fi
    printf 'REPO %s\t%s\t%s\n' "$paquete" "${v:--}" "$estado"
done

# Las del AUR: Logica/AUR.sh ya sabe consultarlo y comparar
bash "$(dirname "$(realpath "$0")")/AUR.sh" estado | grep -v '^APP '
exit "${PIPESTATUS[0]}"
