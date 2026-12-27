#!/bin/bash
# Lógica sin interfaz: el semáforo de la portada (gui/Semaforo). Mira cómo están el último respaldo, el lugar en
# el disco, las actualizaciones y la salud de los discos. Solo lee: no pide contraseña, no usa la red y no cambia nada.
#
# Uso: Salud.sh
#
# Eventos (stdout, uno por línea, los campos separados por tabuladores):
#   LUZ respaldo|lugar|actualizaciones|discos  verde|amarillo|rojo|gris  texto corto  explicación
# gris = no se pudo averiguar. La de respaldo no sale en una computadora ajena que nunca hizo uno.
#
# Cuándo cambia de color:
#   respaldo         amarillo a los 16 días (o si el último intento falló), rojo a los 46 o si nunca se hizo uno
#   lugar            amarillo con menos del 15 % y de 50 GB libres, rojo con menos del 10 % y de 5 GB
#   actualizaciones  amarillo a los 16 días (o si la última se cortó), rojo a los 46
#   discos           lo que informa cada disco (SMART, por udisks2): rojo si avisa que está fallando

set -uo pipefail

COMMON="${COMMON:-$(dirname "$(realpath "$0")")/../Common}"
source "$COMMON/Equipo.sh"     # equipo_actual

DIAS_AMARILLO=16
DIAS_ROJO=46

luz() { printf 'LUZ %s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4"; }

# Días de calendario desde una fecha (ayer a la noche = 1). Una fecha futura (reloj mal puesto) cuenta como hoy
dias_desde() {
    local dia hoy
    dia=$(date -d "$1" +%F 2>/dev/null) || return 1
    dia=$(date -d "$dia" +%s)
    hoy=$(date -d "$(date +%F)" +%s)
    # medio día de más: por los cambios de hora no todos los días duran 24 h
    local dias=$(( (hoy - dia + 43200) / 86400 ))
    echo $(( dias < 0 ? 0 : dias ))
}
hace() {
    case "$1" in
        0) echo "Hoy" ;;
        1) echo "Ayer" ;;
        *) if (( $1 < 60 )); then echo "Hace $1 días"; else echo "Hace $(( $1 / 30 )) meses"; fi ;;
    esac
}
fecha() { date -d "$1" +%d/%m/%Y; }
por_dias() {
    if (( $1 >= DIAS_ROJO )); then echo rojo
    elif (( $1 >= DIAS_AMARILLO )); then echo amarillo
    else echo verde
    fi
}
gravedad() { case "$1" in rojo) echo 3 ;; amarillo) echo 2 ;; verde) echo 1 ;; *) echo 0 ;; esac; }

# ── Respaldo ──────────────────────────────────────────────────────────────────────────────
HISTORIAL="${XDG_DATA_HOME:-$HOME/.local/share}/Arch-Linux-Manager/historial-respaldos.tsv"
CONFIG="$HOME/.config/Manager"

# Uso: mirar_respaldo TIPO CONTADOR NOMBRE. Deja el resultado en r_color, r_corto y r_texto; falla si nunca se hizo uno
mirar_respaldo() {
    local tipo=$1 contador=$2 nombre=$3 bueno="" falla="" dias
    if [[ -r "$HISTORIAL" ]]; then
        # El último que salió bien y, si después hubo otro que falló, cuándo. Los cancelados no cuentan: fue a propósito
        IFS='|' read -r bueno falla < <(awk -F'\t' -v tipo="$tipo" '
            $2 != tipo { next }
            $3 == "ok" { bueno = $1; falla = "" }
            $3 == "error" { falla = $1 }
            END { print bueno "|" falla }' "$HISTORIAL")
    fi
    # Un respaldo de antes de que existiera el historial: la fecha del contador, que se escribe al terminar cada uno
    [[ -z "$bueno" && -s "$CONFIG/$contador" ]] && bueno=$(date -r "$CONFIG/$contador" -Iseconds)
    dias=$(dias_desde "${bueno:-nunca}") || return 1
    r_color=$(por_dias "$dias")
    r_corto=$(hace "$dias")
    r_texto="$nombre: el último fue el $(fecha "$bueno")."
    if [[ -n "$falla" ]] && dias_desde "$falla" >/dev/null; then
        [[ "$r_color" == verde ]] && r_color=amarillo && r_corto="Falló el último"
        r_texto+=" Después hubo otro que no se pudo completar, el $(fecha "$falla")."
    fi
    if [[ "$r_color" != verde ]]; then
        r_texto+=" Conviene hacer uno cuanto antes: si se rompe el disco, lo nuevo se pierde."
    fi
}

equipo=$(equipo_actual)
if mirar_respaldo linux Contador_Respaldos.conf "Respaldo de tu carpeta personal"; then
    color=$r_color corto=$r_corto texto=$r_texto
    hay=si
else
    color=rojo corto="Nunca" texto="Esta computadora todavía no tiene ningún respaldo: si se rompe el disco, se pierde todo."
    hay=no
fi
# En la PC de mamá cuenta también el del trabajo, si alguna vez se hizo: la luz muestra el que esté peor
if [[ "$equipo" == mama ]] && mirar_respaldo carina Contador_Respaldos_Carina.conf "Respaldo del trabajo"; then
    if (( $(gravedad "$r_color") > $(gravedad "$color") )); then
        color=$r_color corto=$r_corto
    fi
    texto+=" $r_texto"
    hay=si
fi
[[ "$equipo" == otra && "$hay" == no ]] || luz respaldo "$color" "$corto" "$texto"

# ── Lugar en el disco ─────────────────────────────────────────────────────────────────────
GIB=$((1024 * 1024 * 1024))
gigas() {
    if (( $1 >= 10 * GIB )); then echo "$(( $1 / GIB )) GB"
    else LC_ALL=C awk -v b="$1" -v g="$GIB" 'BEGIN { printf "%.1f GB\n", b / g }' | tr . ,
    fi
}
# La del sistema y la de tu carpeta personal (muchas veces son la misma: «df» la repite y se cuenta una vez)
peor=0 color=gris corto="Sin datos" texto=""
declare -A vistos=()
while read -r dispositivo total libre montaje; do
    [[ "$total" =~ ^[1-9][0-9]*$ && "$libre" =~ ^[0-9]+$ ]] || continue
    [[ -n "${vistos[$dispositivo]:-}" ]] && continue
    vistos[$dispositivo]=si
    porciento=$(( libre * 100 / total ))
    if (( porciento < 10 && libre < 5 * GIB )); then este=rojo
    elif (( porciento < 15 && libre < 50 * GIB )); then este=amarillo
    else este=verde
    fi
    if [[ "$montaje" == / ]]; then nombre="el disco del sistema"; else nombre="el disco de tus archivos"; fi
    texto+="Quedan $(gigas "$libre") libres de $(gigas "$total") en $nombre ($porciento %). "
    # Se muestra la que esté peor y, si están igual, la que tenga menos lugar
    puntos=$(( $(gravedad "$este") * 1000 - porciento ))
    if (( puntos > peor )); then
        peor=$puntos color=$este corto="$(gigas "$libre") libres"
    fi
done < <(LC_ALL=C df -B1 --output=source,size,avail,target / "$HOME" 2>/dev/null | tail -n +2)
case "$color" in
    amarillo) texto+="Se está llenando: borrá lo que no uses o pasalo a otro lado. Mirá también la Papelera." ;;
    rojo)     texto+="Casi no queda lugar: las actualizaciones pueden fallar y los programas pueden perder lo que guardes. Vaciá la Papelera y borrá lo que no uses." ;;
    gris)     texto="No se pudo averiguar cuánto lugar queda." ;;
esac
luz lugar "$color" "$corto" "${texto% }"

# ── Actualizaciones ───────────────────────────────────────────────────────────────────────
REGISTRO="${PACMAN_LOG:-/var/log/pacman.log}"
# Del registro de pacman: la última actualización completa que terminó, la última que se empezó (aunque no hubiera nada
# nuevo o se haya dicho que no) y si la última se cortó por la mitad. Sin ninguna, vale la fecha en que se instaló Arch.
instalado="" hecha="" empezada="" cortada=""
if [[ -r "$REGISTRO" ]]; then
    IFS='|' read -r instalado hecha empezada cortada < <(LC_ALL=C awk '
        function cuando() { return substr($0, 2, index($0, "]") - 2) }
        !instalado && /^\[[0-9]/ { instalado = cuando() }
        /^\[[^]]*\] \[PACMAN\] Running / { completa = 0 }
        /^\[[^]]*\] \[PACMAN\] starting full system upgrade/ { completa = 1; empezada = cuando() }
        completa && /^\[[^]]*\] \[ALPM\] transaction started/ { cortada = cuando() }
        completa && /^\[[^]]*\] \[ALPM\] transaction completed/ { hecha = cuando(); cortada = "" }
        END { print instalado "|" hecha "|" empezada "|" cortada }' "$REGISTRO")
fi
# Si no quedó nada pendiente de lo que pacman ya conoce, la última vez que se buscó también vale: no había nada nuevo
if [[ -n "$empezada" && -z "$cortada" && -z "$(LC_ALL=C pacman -Qu 2>/dev/null | grep -v '\[ignored\]$')" ]]; then
    hecha=$empezada
fi
# Si se corta la luz, el candado de pacman queda puesto. Es lo único que avisa de un corte en los pasos finales (los
# «hooks», como el que rearma el arranque): para entonces el registro ya dice que la transacción terminó
CANDADO="${PACMAN_CANDADO:-/var/lib/pacman/db.lck}"
trabado=no
if [[ -e "$CANDADO" ]]; then
    trabado=si
    [[ -z "$cortada" ]] && cortada=$(date -r "$CANDADO" -Iseconds 2>/dev/null)
fi
# Con pacman (o la tienda de KDE, o pamac) trabajando ahora mismo, no hay nada cortado: es lo que está haciendo
if [[ -n "$cortada" ]] && pgrep -x 'pacman|packagekitd|pamac-daemon' >/dev/null 2>&1; then
    cortada="" trabado=no
fi
# Y si terminó recién, mientras se miraba, el candado ya no está
[[ "$trabado" == si && ! -e "$CANDADO" ]] && cortada="" trabado=no
if dias=$(dias_desde "${hecha:-${instalado:-nunca}}"); then
    color=$(por_dias "$dias")
    corto=$(hace "$dias")
    if [[ -n "$hecha" ]]; then texto="La última actualización completa fue el $(fecha "$hecha")."
    else texto="Todavía no se actualizó desde que se instaló Arch, el $(fecha "$instalado")."
    fi
    if [[ -n "$cortada" ]] && dias_desde "$cortada" >/dev/null; then
        [[ "$color" == verde ]] && color=amarillo
        corto="Quedó a medias"
        texto+=" La del $(fecha "$cortada") se cortó antes de terminar: volvé a actualizar antes de apagar o reiniciar."
        [[ "$trabado" == si ]] && texto+=" Si dice que no puede bloquear la base de datos, avisale a Sebastián: hay que borrar $CANDADO."
    elif [[ "$color" != verde ]]; then
        texto+=" Conviene hacerlo cada dos semanas: cuanto más se junta, más fácil es que algo falle."
    fi
    luz actualizaciones "$color" "$corto" "$texto"
else
    luz actualizaciones gris "Sin datos" "No se pudo leer el registro de pacman."
fi

# ── Salud de los discos ───────────────────────────────────────────────────────────────────
# udisks2 (viene con KDE) le pregunta a cada disco cada tanto y lo cuenta sin contraseña. Los de USB no se miran.
python3 -I - <<'PY' || luz discos gris "Sin datos" "No se pudo leer la salud de los discos."
import json, subprocess

SERVICIO = "org.freedesktop.UDisks2"

def llamar(*argumentos):
    r = subprocess.run(["busctl", "--json=short", "--timeout=10", "call", SERVICIO, *argumentos],
                       capture_output=True, text=True, timeout=15)
    return json.loads(r.stdout)["data"][0] if r.returncode == 0 else {}

def plano(propiedades):
    return {clave: valor.get("data") for clave, valor in (propiedades or {}).items()}

def numero(valor):
    return valor if isinstance(valor, (int, float)) and not isinstance(valor, bool) else 0

rojos, amarillos, sanos, mudos = [], [], [], []
try:
    objetos = llamar("/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")
except (OSError, ValueError, KeyError, IndexError, subprocess.SubprocessError):
    objetos = {}

for ruta, interfaces in sorted(objetos.items()):
    unidad = plano(interfaces.get(SERVICIO + ".Drive"))
    if not unidad or unidad.get("Removable") or unidad.get("ConnectionBus") == "usb":
        continue
    ata = plano(interfaces.get(SERVICIO + ".Drive.Ata"))
    nvme = plano(interfaces.get(SERVICIO + ".NVMe.Controller"))
    if not ata and not nvme:
        continue                                    # un lector de CD, una tarjeta, un disco virtual
    solido = unidad.get("RotationRate") == 0
    modelo = " ".join(str(unidad.get("Model") or "").split())
    nombre = ("el SSD" if solido else "el disco") + (" " + modelo if modelo else "")
    if not numero((nvme or ata).get("SmartUpdated")):
        mudos.append(nombre)                        # no informa su salud, o todavía no se le preguntó
        continue

    graves, leves = [], []
    if nvme:
        avisos = set(nvme.get("SmartCriticalWarning") or [])
        if avisos & {"spare", "degraded", "readonly"}:
            graves.append("avisa que está fallando")
        if "temperature" in avisos:
            leves.append("está demasiado caliente")
        try:
            datos = plano(llamar(ruta, SERVICIO + ".NVMe.Controller", "SmartGetAttributes", "a{sv}", "0"))
        except (OSError, ValueError, KeyError, IndexError, subprocess.SubprocessError):
            datos = {}
        if numero(datos.get("percent_used")) >= 90:
            leves.append(f"ya usó el {datos['percent_used']} % de la vida que promete el fabricante")
        if numero(datos.get("media_errors")) > 0:
            leves.append("tuvo errores al leer o guardar datos")
    else:
        # (SmartNumAttributesFailedInThePast no se mira: queda para siempre por un día de calor)
        if ata.get("SmartFailing") or numero(ata.get("SmartNumAttributesFailing")) > 0:
            graves.append("avisa que está fallando")
        malos = numero(ata.get("SmartNumBadSectors"))
        if malos > 0:
            leves.append(f"tiene {malos} " + ("sector dañado" if malos == 1 else "sectores dañados"))
    if graves:
        rojos.append(f"{nombre} {' y '.join(graves + leves)}")
    elif leves:
        amarillos.append(f"{nombre} {' y '.join(leves)}")
    else:
        sanos.append(nombre)

def frase(lista):
    texto = "; ".join(lista)
    return texto[:1].upper() + texto[1:] + "."

def luz(color, corto, texto):
    print("LUZ discos", color, corto, " ".join(texto.split()), sep="\t")

con_datos = len(rojos) + len(amarillos) + len(sanos)
otros = f" No informa su salud: {', '.join(mudos)}." if mudos else ""
if rojos:
    luz("rojo", "En riesgo", frase(rojos + amarillos) + " Hacé un respaldo hoy y pensá en cambiarlo: puede dejar de andar en cualquier momento." + otros)
elif amarillos:
    luz("amarillo", "Para vigilar", frase(amarillos) + " Todavía anda, pero tené siempre un respaldo al día." + otros)
elif sanos:
    if con_datos == 1:
        luz("verde", "Sano", frase(sanos)[:-1] + " no informa ningún problema." + otros)
    else:
        luz("verde", "Sanos", f"Ninguno de los {con_datos} discos informa problemas." + otros)
elif mudos:
    luz("gris", "Sin datos", "El disco no informa su salud." if len(mudos) == 1 else "Los discos no informan su salud.")
else:
    luz("gris", "Sin datos", "No se pudo preguntar por la salud de los discos (hace falta el paquete udisks2).")
PY
exit 0
