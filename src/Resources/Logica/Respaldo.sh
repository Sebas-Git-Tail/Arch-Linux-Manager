#!/bin/bash
# Lógica sin interfaz de los respaldos y la restauración con rsync al servidor (antes:
# Respaldo-Linux.sh, Restauración-Linux.sh, Respaldo-trabajo-Carina.sh y
# Minecraft/Respaldo.sh, con Ping.sh, Contraseña.sh, Rsync_Progreso.sh y Contador_Respaldos.sh).
#
# Uso: Respaldo.sh TIPO [opciones]  < contraseña
#   TIPO      linux        tu carpeta personal → RAID de la PC y servidor (según la PC)
#             restauracion servidor → tu carpeta personal (no borra nada que no esté en el respaldo)
#             carina       trabajo de Carina (partición de Windows) → RAID de la PC y servidor
#             minecraft    servidores de Minecraft → RAID de la PC y servidor
#             (lo del RAID, en la sección «RAID de la PC principal», más abajo)
#             anteriores   lista las copias anteriores del respaldo de esta PC (eventos ANTERIOR)
#             webdav       dirección para ver el respaldo desde Dolphin, solo lectura (evento WEBDAV)
#   --forzar        (minecraft) respalda aunque haya servidores encendidos
#   --ruta RUTA     (restauracion) trae solo esa carpeta o archivo, relativa a tu carpeta personal
#                   (ej.: Documentos/Facturas). Sin --ruta se trae todo.
#   --desde FECHA   (restauracion) trae desde la copia anterior AAAA-MM-DD_HH-MM (las de
#                   «anteriores») en vez de la copia actual. «actual» es lo mismo que no ponerla.
#
# Copias anteriores (desde la 4.17.0): el respaldo sigue siendo una copia espejo (así la
# restauración y las versiones viejas siguen andando), pero lo que se borra o se pisa en el
# servidor no se pierde: rsync lo mueve a una carpeta HERMANA del destino,
# <destino>.anteriores/AAAA-MM-DD_HH-MM/ (por ejemplo sebastian/Linux.anteriores/2026-11-26_18-30/),
# que --delete no toca porque está afuera del destino. Al terminar se borran las de más de 30 días.
# La restauración nunca borra nada en esta PC: sin --delete, y lo que reemplaza queda guardado en
# ~/.local/share/Arch-Linux-Manager/antes-de-restaurar/<fecha>/.
#
# Clave de este equipo (desde la 4.22.0, ver Common/Claves.sh): cada equipo entra al servidor con su propia
# clave, que solo sirve para SUS respaldos. La contraseña de la cuenta queda como plan B: hace falta una sola
# vez si el alta automática queda pendiente (equipo que ya respaldaba, o reinstalado), o si la clave no se puede
# usar. La contraseña (puede ir vacía) se lee de la primera línea de la entrada estándar: así nunca aparece en
# la lista de procesos ni en el historial.
# Con la clave, el servidor encierra cada rsync en la carpeta madre del respaldo (rrsync): los destinos van
# relativos a ella («servidor:/Linux/») y --backup-dir también («Linux.anteriores/<fecha>»).
#
# Eventos (stdout, uno por línea):
#   AVISO <texto>         información para mostrar
#   DESTINO <texto>       de dónde a dónde se copia
#   ETAPA <texto>         empieza una copia (Carina tiene dos)
#   ARCHIVO <ruta>        archivo que se está copiando
#   PROGRESO <0-100>      avance de la copia actual (solo cuando cambia)
#   ENCENDIDOS <lista>    (minecraft) servidores encendidos; termina con código 4
#   CONTADOR <n>          cantidad de respaldos hechos (después de uno exitoso)
#   ANTERIORES <n>        archivos que este respaldo borró o reemplazó en el servidor y quedaron
#                         en «anteriores» (después de uno exitoso)
#   ANTERIOR <fecha> <n>  (anteriores) una copia anterior y cuántos archivos tiene
#   GUARDADOS <n> <ruta>  (restauracion) archivos de esta PC que se reemplazaron y dónde quedaron
#   WEBDAV <url>          (webdav) webdav://equipo:contraseña@servidor:8090/ para abrir con Dolphin
#   LISTO <texto>         terminó bien
#   ERROR <texto>         no se pudo (termina)
#
# Código de salida: 0 bien, 1 rsync falló, 2 error (uso, servidor, montaje),
# 3 contraseña incorrecta, 4 hay servidores de Minecraft encendidos (usar --forzar),
# 6 la huella del servidor no coincide (otro equipo contestó en su lugar),
# 7 el servidor tiene otra carpeta para este equipo (cambió el usuario o el equipo: avisarle a Sebastián),
# 8 el alta del equipo espera que Sebastián la apruebe (con la contraseña se aprueba en el momento),
# 9 hace falta la contraseña (no se pudo usar la clave del equipo).
#
# Historial: cada intento (bien, con error o cancelado) se anota en
# ~/.local/share/Arch-Linux-Manager/historial-respaldos.tsv, una línea por respaldo:
#   fecha (ISO)  tipo  resultado (ok|error|cancelado)  segundos  transferido  mensaje  copias  avisos
# copias (4.25.0): una por destino, separadas con «|», con sus datos: etapa=…;segundos=…;codigo=…;transferido=…;
# archivos=…;nuevos=…;cambiados=…;borrados=…;tamano=… (los que rsync informó). avisos: los de rsync, separados con «|».
# La ventana los muestra en «Últimos respaldos…» (gui/HistorialRespaldos).

set -uo pipefail

emitir() { printf '%s\n' "$*"; }
error() { ultimo_mensaje="$1"; emitir "ERROR $1"; exit "${2:-2}"; }

tipo="${1:-}"
shift || true
forzar=no ruta="" desde=actual
while (( $# )); do
    case "$1" in
        --forzar) forzar=si ;;
        --ruta)   [[ $# -ge 2 ]] || error "Falta la carpeta o el archivo después de --ruta"; ruta=$2; shift ;;
        --desde)  [[ $# -ge 2 ]] || error "Falta la fecha después de --desde"; desde=$2; shift ;;
        *)        error "Opción desconocida: $1" ;;
    esac
    shift
done
case "$tipo" in
    linux|restauracion|carina|minecraft|anteriores|webdav) ;;
    *) error "Uso: Respaldo.sh linux|restauracion|carina|minecraft|anteriores|webdav [--forzar] [--ruta RUTA] [--desde FECHA]" ;;
esac
# La fecha de una copia anterior tiene un formato fijo (es el nombre de su carpeta en el servidor)
[[ "$desde" == actual || "$desde" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}$ ]] \
    || error "Fecha inválida: «$desde» (tiene que ser AAAA-MM-DD_HH-MM o «actual»)."
# La ruta a restaurar: relativa a tu carpeta personal, sin «..» (nunca sale de ahí)
if [[ -n "$ruta" ]]; then
    [[ "$tipo" == restauracion ]] || error "--ruta es solo para la restauración."
    ruta="${ruta#./}"
    while [[ "$ruta" == */ ]]; do ruta="${ruta%/}"; done
    if [[ -z "$ruta" || "$ruta" == /* || "$ruta" == *$'\n'* || "/$ruta/" == */../* || "/$ruta/" == */./* ]]; then
        error "Ruta inválida: «$ruta» (tiene que ser una carpeta o un archivo dentro de tu carpeta personal, sin «..»)."
    fi
fi

# --- Historial -----------------------------------------------------------------------------
HISTORIAL="${XDG_DATA_HOME:-$HOME/.local/share}/Arch-Linux-Manager/historial-respaldos.tsv"
inicio=$(date +%s)
ultimo_mensaje=""
transferido=""
copias=""
avisos=()
cancelado=no
anotar_historial() {
    local codigo=$1 resultado
    # Minecraft con servidores encendidos (4) no es un intento: la ventana pregunta y repite.
    # Listar las copias anteriores tampoco es un respaldo.
    (( codigo == 4 )) && return
    [[ "$tipo" == anteriores || "$tipo" == webdav ]] && return
    if [[ "$cancelado" == si ]]; then resultado=cancelado
    elif (( codigo == 0 )); then resultado=ok
    else resultado=error
    fi
    mkdir -p "$(dirname "$HISTORIAL")" 2>/dev/null || return
    # Sin tabuladores ni saltos de línea dentro de los campos
    local textos=""
    (( ${#avisos[@]} )) && textos=$(printf '%s|' "${avisos[@]//|/ }")
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -Iseconds)" "$tipo" "$resultado" \
        "$(( $(date +%s) - inicio ))" "${transferido//[$'\t\n']/ }" "${ultimo_mensaje//[$'\t\n']/ }" \
        "${copias//[$'\t\n']/ }" "${textos//[$'\t\n']/ }" >> "$HISTORIAL"
    # Solo los últimos 200
    if (( $(wc -l < "$HISTORIAL") > 200 )); then
        tail -n 200 "$HISTORIAL" > "$HISTORIAL.tmp" && mv -f "$HISTORIAL.tmp" "$HISTORIAL"
    fi
}
trap 'anotar_historial $?' EXIT
# Cancelar desde la ventana manda SIGTERM a todo el grupo
trap 'cancelado=si; ultimo_mensaje="Cancelado"; exit 130' TERM INT

# Si no viene de la ventana, Common está al lado de esta carpeta (para usarlo desde la terminal)
COMMON="${COMMON:-$(dirname "$(realpath "$0")")/../Common}"
source "$COMMON/Servidor.sh"   # usuario, carpeta de respaldos, IPs, SSH_HUELLAS_SERVIDOR y responde()
source "$COMMON/Equipo.sh"     # es_maquina_... (elegido a mano o por la MAC)

source "$COMMON/Claves.sh"     # clave de este equipo: preparar_acceso, ssh_clave…

# Contraseña de la cuenta del servidor: plan B (puede venir vacía si el equipo ya tiene su clave). No se
# guarda en ningún lado, ni siquiera como hash. Si hace falta, la comprueba el propio servidor más abajo.
IFS= read -r password || password=""

# Servidor: por la red de casa o, si no responde, por Tailscale
elegir_destino || error "No se encontró el servidor de Respaldos/Restauración (ni en la red de casa ni por Tailscale)."
[[ "$DESTINO" == "$SERVIDOR_IP_TAILSCALE" ]] && emitir "AVISO Conectando por Tailscale ($DESTINO)."

SERVIDOR="$SERVIDOR_USUARIO@$DESTINO"

# Solo contraseña: PubkeyAuthentication=no evita que ssh pruebe claves (si una tiene frase,
# sshpass se queda esperando para siempre). Un solo intento: si el servidor vuelve a pedir
# la contraseña, sshpass corta y devuelve 5.
# SSH_HUELLAS_SERVIDOR (Common/Servidor.sh): solo acepta al servidor si su huella coincide con
# Common/known_hosts. Antes se aceptaba cualquiera la primera vez, y desde una red
# ajena otro equipo podía hacerse pasar por el servidor y quedarse con la contraseña.
SSH_OPCIONES="-o PubkeyAuthentication=no -o PreferredAuthentications=password $SSH_HUELLAS_SERVIDOR -o ConnectTimeout=10"

# Carpeta del respaldo de esta PC en el servidor (la misma para respaldar y restaurar)
carpeta_linux() {
    local usuario
    usuario=$(whoami)
    if es_maquina_krocante; then
        carpeta="Krocante";            emitir "AVISO MAC Krocante detectada"
    elif es_maquina_instituto; then
        carpeta="$usuario/Instituto";  emitir "AVISO MAC Instituto detectada"
    else
        carpeta="$usuario/Linux";      emitir "AVISO Ninguna MAC detectada"
    fi
}

# Qué tipo de respaldo es (para la clave del equipo) y a qué carpeta de Respaldos va
case "$tipo" in
    linux|restauracion|anteriores|webdav) carpeta_linux; TIPO_ACCESO=linux; CARPETA_ACCESO="$carpeta" ;;
    carina)    TIPO_ACCESO=carina;    CARPETA_ACCESO="carina/Windows/Trabajo de Carina" ;;
    minecraft) TIPO_ACCESO=minecraft; CARPETA_ACCESO="sebastian/Minecraft" ;;
esac
preparar_acceso "$TIPO_ACCESO" "$CARPETA_ACCESO"     # MODO=clave o MODO=contrasena

if [[ "$MODO" == contrasena ]]; then
    # Se prueba la contraseña contra el servidor (sshpass devuelve 5 si es incorrecta)
    # shellcheck disable=SC2086
    salida_ssh=$(SSHPASS="$password" sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" true 2>&1)
    case $? in
        0) ;;
        5) error "Contraseña incorrecta." 3 ;;
        *) if [[ "$salida_ssh" == *"Host key verification failed"* || "$salida_ssh" == *"REMOTE HOST IDENTIFICATION HAS CHANGED"* ]]; then
               error "La huella del servidor ($DESTINO) no es la esperada: no se mandó la contraseña. Si reinstalaste el servidor, hay que actualizar Common/known_hosts (Scripts/actualizar-huellas-ssh.sh) y publicar una versión nueva." 6
           fi
           error "No se pudo conectar con el servidor ($DESTINO). Revisá la conexión y volvé a intentarlo." 1 ;;
    esac
fi

# Dónde queda la carpeta del respaldo vista desde cada destino. Con la clave, el servidor encierra rsync en la
# carpeta madre (para «sebastian/Linux», «sebastian/»): se escribe «servidor:/Linux». Con la contraseña, la ruta
# completa. MADRE_ACCESO es la carpeta madre relativa a Respaldos («sebastian», o vacía para «Krocante»).
NOMBRE_ACCESO="${CARPETA_ACCESO##*/}"
MADRE_ACCESO=""
[[ "$CARPETA_ACCESO" == */* ]] && MADRE_ACCESO="${CARPETA_ACCESO%/*}"
if [[ "$MODO" == clave ]]; then
    BASE_SERVIDOR="$SERVIDOR:"
else
    BASE_SERVIDOR="$SERVIDOR:$SERVIDOR_RESPALDOS${MADRE_ACCESO:+/$MADRE_ACCESO}"
fi

# Copia con rsync emitiendo ETAPA/ARCHIVO/PROGRESO. Devuelve el código de rsync.
# Uso: copiar "Etapa" [opciones de rsync...] ORIGEN DESTINO
copiar() {
    local etapa="$1"; shift
    local linea ultimo="" archivo="" resumen=no codigo desde_copia nuevos=0 n
    local datos="etapa=${etapa//[|;]/ }"
    desde_copia=$(date +%s)
    emitir "ETAPA $etapa"

    # SSH_OPCIONES: solo contraseña y, la primera vez, acepta la huella del servidor (ver arriba).
    # --info=progress2: el porcentaje es de la copia completa; name1: nombre de cada archivo.
    # stats2: al terminar, cuántos archivos hay, nuevos, borrados y copiados (para el historial).
    # stdbuf -o0: sin esto tr junta la salida en bloques y el avance llega a saltos.
    while IFS= read -r linea; do
        if [[ "$linea" =~ ([0-9]+)%\  ]]; then
            if [[ "${BASH_REMATCH[1]}" != "$ultimo" ]]; then
                ultimo="${BASH_REMATCH[1]}"
                emitir "PROGRESO $ultimo"
            fi
        elif [[ "$linea" == rsync:* || "$linea" == "rsync error"* || "$linea" == *"Permission denied"* ]]; then
            # Archivos que no se pudieron copiar y errores de conexión
            emitir "AVISO $linea"
            (( ${#avisos[@]} < 20 )) && avisos+=("$linea")
        elif [[ "$linea" =~ ^sent\ ([^ ]+)\ bytes\ +received\ ([^ ]+)\ bytes ]]; then
            # Resumen de rsync: para el historial
            if [[ "$tipo" == restauracion ]]; then
                transferido="${BASH_REMATCH[2]} recibidos"
            else
                transferido="${BASH_REMATCH[1]} enviados"
            fi
            datos+=";transferido=$transferido"
        elif [[ "$linea" =~ ^Number\ of\ files:\ [0-9.,]+(\ \(reg:\ ([0-9.,]+))? ]]; then
            resumen=si
            datos+=";archivos=$(solo_numeros "${BASH_REMATCH[2]:-0}")"
        elif [[ "$resumen" == si ]]; then
            # (de los nuevos, solo los archivos: rsync cuenta también las carpetas)
            if [[ "$linea" =~ ^Number\ of\ created\ files:.*reg:\ ([0-9.,]+) ]]; then
                nuevos=$(solo_numeros "${BASH_REMATCH[1]}")
            elif [[ "$linea" =~ ^Number\ of\ deleted\ files:\ ([0-9.,]+) ]]; then
                datos+=";borrados=$(solo_numeros "${BASH_REMATCH[1]}")"
            elif [[ "$linea" =~ ^Number\ of\ regular\ files\ transferred:\ ([0-9.,]+) ]]; then
                n=$(( $(solo_numeros "${BASH_REMATCH[1]}") - nuevos ))
                datos+=";nuevos=$nuevos;cambiados=$(( n > 0 ? n : 0 ))"
            elif [[ "$linea" =~ ^Total\ file\ size:\ ([^ ]+)\ bytes ]]; then
                datos+=";tamano=${BASH_REMATCH[1]}"
            fi
        elif [[ -n "$linea" && "$linea" != "sending incremental file list" \
                && "$linea" != "receiving incremental file list" \
                && "$linea" != "created directory "* \
                && "$linea" != "sent "* && "$linea" != "total size"* \
                && "$linea" != "./" && "$linea" != "$archivo" ]]; then
            archivo="$linea"
            emitir "ARCHIVO $archivo"
        fi
    # pipefail: el código que importa es el de rsync, no el de tr
    # VIA: cómo llega rsync al destino (al servidor, al RAID por el servidor o nada si es local)
    done < <(set -o pipefail
             SSHPASS="$password" rsync -ah --info=progress2,name1,stats2 \
                 "${VIA[@]}" \
                 "$@" 2>&1 | stdbuf -o0 tr '\r' '\n')
    wait $!
    codigo=$?
    copias+="${copias:+|}$datos;segundos=$(( $(date +%s) - desde_copia ));codigo=$codigo"
    return "$codigo"
}
solo_numeros() { printf '%s' "${1//[!0-9]/}"; }      # «10.590» → 10590

# Suma uno al contador de respaldos y marca que esta PC ya tiene uno (con Respaldos.conf
# no vacío, la ventana deja de ofrecer «Restauración-Linux»)
contar() {
    local archivo="$1" contador
    mkdir -p "$HOME/.config/Manager"
    echo "first-run=no" > "$HOME/.config/Manager/Respaldos.conf"
    contador=$(cat "$archivo" 2>/dev/null)
    [[ "$contador" =~ ^[0-9]+$ ]] || contador=0
    contador=$(( contador + 1 ))
    echo "$contador" > "$archivo"
    emitir "CONTADOR $contador"
}

# --- Copias anteriores ------------------------------------------------------------------------
# Una carpeta por respaldo, con la fecha y hora en que empezó (si hay dos en el mismo minuto, comparten)
FECHA_ANTERIORES=$(date +%Y-%m-%d_%H-%M)

# Opciones de rsync para que lo que se borra o se pisa en el destino vaya a la carpeta hermana
# <destino>.anteriores/<fecha>/. En rsync un --backup-dir relativo es relativo al destino.
# Deja las opciones en el arreglo ANTERIORES_RSYNC. Uso: anteriores_rsync NOMBRE_DESTINO [SUBCARPETA]
# NOMBRE_DESTINO es la última carpeta del destino; con SUBCARPETA el destino es NOMBRE/SUBCARPETA
# (S.I.Ap va adentro del trabajo de Carina) y sus copias van a NOMBRE.anteriores/<fecha>/SUBCARPETA.
# ESTILO_ANTERIORES=rrsync (copias con la clave del equipo): el servidor toma --backup-dir desde la carpeta
# madre, no desde el destino, y no acepta «..»: va «NOMBRE.anteriores/<fecha>[/SUBCARPETA]».
ESTILO_ANTERIORES=relativo
anteriores_rsync() {
    if [[ "$ESTILO_ANTERIORES" == rrsync ]]; then
        ANTERIORES_RSYNC=(--backup "--backup-dir=$1.anteriores/$FECHA_ANTERIORES${2:+/$2}")
    elif [[ -n "${2:-}" ]]; then
        ANTERIORES_RSYNC=(--backup "--backup-dir=../../$1.anteriores/$FECHA_ANTERIORES/$2")
    else
        ANTERIORES_RSYNC=(--backup "--backup-dir=../$1.anteriores/$FECHA_ANTERIORES")
    fi
}

# Después de un respaldo: cuenta lo que quedó en la copia anterior de hoy y borra las de más de
# 30 días. Corre en el servidor con la misma contraseña (sin permisos nuevos). Solo borra carpetas
# con nombre de fecha dentro de <destino>.anteriores. El guion va por la entrada estándar de
# «bash -s» (el usuario del servidor usa fish) y las rutas van con printf %q (las lee bash).
# Con la clave del equipo lo hace la puerta del servidor (acción revisar-anteriores).
revisar_anteriores() {
    local carpeta="$SERVIDOR_RESPALDOS/$CARPETA_ACCESO.anteriores" salida n
    if [[ "$MODO" == clave ]]; then
        salida=$(ssh_clave revisar-anteriores "$TIPO_ACCESO" "$FECHA_ANTERIORES" 2>/dev/null)
    else
    # shellcheck disable=SC2086
    salida=$(SSHPASS="$password" sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" bash -s 2>/dev/null <<EOF
carpeta=$(printf '%q' "$carpeta")
fecha=$(printf '%q' "$FECHA_ANTERIORES")
n=0
[[ -d "\$carpeta/\$fecha" ]] && n=\$(find "\$carpeta/\$fecha" \( -type f -o -type l \) | wc -l)
limite=\$(date -d '30 days ago' +%Y-%m-%d_%H-%M)
for vieja in "\$carpeta"/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9]-[0-9][0-9]; do
    [[ -d "\$vieja" && "\${vieja##*/}" < "\$limite" ]] && rm -rf -- "\$vieja"
done
echo "ANTERIORES \$n"
EOF
)
    fi
    n=$(sed -n 's/^ANTERIORES \([0-9]\+\)$/\1/p' <<< "$salida" | tail -n1)
    if [[ -z "$n" ]]; then
        emitir "AVISO No se pudo revisar la carpeta de copias anteriores en el servidor."
        return
    fi
    emitir "ANTERIORES $n"
    if (( n > 0 )); then
        emitir "AVISO $n archivo(s) que este respaldo borró o reemplazó en el servidor quedaron en $carpeta/$FECHA_ANTERIORES (se guardan 30 días)."
        anteriores_mensaje=" $n archivo(s) borrados o cambiados quedaron en «anteriores»."
    else
        emitir "AVISO No se borró ni se reemplazó nada en el servidor."
    fi
}
anteriores_mensaje=""

# --- RAID de la PC principal (desde la 4.20.0) ------------------------------------------------
# Los respaldos (Linux, trabajo de Carina y Minecraft) se copian primero al RAID de la PC de
# Sebastián ($RAID_RESPALDOS, el mismo árbol de carpetas que el servidor) y, cuando termina, al
# servidor. Desde los otros equipos se llega por el servidor, con la misma contraseña:
#  - prender-pc.sh --estado prende la PC por WOL si estaba apagada o la despierta si estaba en reposo;
#  - rsync-al-raid.sh (como --rsync-path) lleva la copia hasta el rsync de la PC. Con
#    --secluded-args los nombres y las opciones viajan por el protocolo, no por los dos shells;
#  - apagar-pc.sh --esperar-respaldos la apaga al final, SOLO si este respaldo la prendió estando
#    apagada del todo (si estaba prendida o en reposo, queda como estaba). Ese script además no la
#    apaga si alguien la usa, y si otro equipo sigue respaldando espera a que termine.
# Si la PC no contesta enseguida ($ESPERA_PC segundos: está apagada o en reposo), se cambia el orden: primero el
# servidor y, mientras tanto, la PC se va prendiendo. Así nadie espera varios minutos para tener su respaldo, y
# si se cancela esperando a la PC, lo del servidor ya está hecho y cuenta como respaldo.
# Si la PC no aparece o la copia al RAID falla, se respalda igual en el servidor: la PC copia los
# respaldos del servidor a su RAID todos los días (sincronizar-respaldos), así que se pone al día sola.
# En la PC misma el RAID es una carpeta local y no se prende ni se apaga nada.
# Con la clave del equipo, todo eso lo hace la puerta del servidor (pc-prender, «raid TIPO» como
# --rsync-path, pc-apagar) y la copia al RAID queda encerrada en la misma carpeta que en el servidor.
RAID=no
APAGAR_PC=no
RAID_DESTINO=""
RAID_ESTILO=relativo
if [[ "$MODO" == clave ]]; then
    VIA_SERVIDOR=(-e "ssh $(ssh_clave_opciones)" "--rsync-path=respaldo $TIPO_ACCESO")
    SERVIDOR_ESTILO=rrsync
else
    VIA_SERVIDOR=(-e "sshpass -e ssh $SSH_OPCIONES")
    SERVIDOR_ESTILO=relativo
fi
VIA_RAID=()
VIA=("${VIA_SERVIDOR[@]}")
ESPERA_PC="${RESPALDO_ESPERA_PC:-12}"
PRENDER_PID="" PRENDER_SALIDA=""

# El pedido de prender la PC corre de fondo. ¿Sigue esperando a la PC?
esperando_pc() { [[ -n "$PRENDER_PID" ]] && kill -0 "$PRENDER_PID" 2>/dev/null; }

# Deja RAID=si si la PC ya está lista, RAID=esperando si todavía no contestó, o RAID=no
preparar_raid() {
    local limite
    if es_maquina_pc; then
        if [[ -d "$RAID_RESPALDOS" ]]; then
            RAID=si RAID_DESTINO="$RAID_RESPALDOS${MADRE_ACCESO:+/$MADRE_ACCESO}" VIA_RAID=() RAID_ESTILO=relativo
        else
            emitir "AVISO El RAID no está montado ($RAID_RESPALDOS): este respaldo va solo al servidor."
        fi
        return
    fi
    emitir "AVISO Buscando la PC de Sebastián para respaldar también en su RAID..."
    PRENDER_SALIDA=$(mktemp) || { emitir "AVISO No se pudo crear un archivo temporal: este respaldo va solo al servidor."; return; }
    # setsid: fuera del grupo que corta «Cancelar», para poder apagar la PC si se prende después (apagar_pc_tarde)
    if [[ "$MODO" == clave ]]; then
        # shellcheck disable=SC2046
        setsid ssh $(ssh_clave_opciones) "$SERVIDOR" pc-prender < /dev/null > "$PRENDER_SALIDA" 2>/dev/null &
    else
        # shellcheck disable=SC2086
        SSHPASS="$password" setsid sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" "$SERVIDOR_PC_PRENDER --estado" < /dev/null > "$PRENDER_SALIDA" 2>/dev/null &
    fi
    PRENDER_PID=$!
    limite=$(( SECONDS + ESPERA_PC ))
    while esperando_pc && (( SECONDS < limite )); do sleep 0.2; done
    if esperando_pc; then
        RAID=esperando
        emitir "AVISO La PC está apagada o en reposo: se está prendiendo. Mientras tanto se respalda en el servidor."
    else
        revisar_pc
    fi
}

# Lee qué contestó el pedido de prender la PC y, si está lista, deja todo listo para copiar al RAID
revisar_pc() {
    local estado
    wait "$PRENDER_PID" 2>/dev/null
    PRENDER_PID=""
    RAID=no
    estado=$(sed -n 's/^ESTADO //p' "$PRENDER_SALIDA" | tail -n1)
    case "$estado" in
        prendida)
            APAGAR_PC=si
            emitir "AVISO La PC estaba apagada: se prendió y se apaga cuando termine el respaldo." ;;
        ya-prendida|prendida-por-wol)
            emitir "AVISO La PC ya estaba prendida: queda prendida." ;;
        despertada)
            emitir "AVISO La PC estaba en reposo: se despertó y queda prendida." ;;
        *)
            emitir "AVISO No se pudo prender la PC de Sebastián: esta vez el respaldo queda solo en el servidor (el RAID se pone al día solo, más tarde)."
            return ;;
    esac
    RAID=si
    if [[ "$MODO" == clave ]]; then
        RAID_DESTINO="$SERVIDOR:" RAID_ESTILO=rrsync
        VIA_RAID=(-e "ssh $(ssh_clave_opciones)" "--rsync-path=raid $TIPO_ACCESO")
    else
        RAID_DESTINO="$SERVIDOR:$RAID_RESPALDOS${MADRE_ACCESO:+/$MADRE_ACCESO}" RAID_ESTILO=relativo
        VIA_RAID=(-e "sshpass -e ssh $SSH_OPCIONES" "--rsync-path=$SERVIDOR_RSYNC_RAID" --secluded-args)
    fi
}

# Corre una función de copias contra el RAID y contra el servidor: primero el RAID si la PC ya está lista, y si
# no, primero el servidor (ver arriba). La función recibe la carpeta madre del respaldo en ese destino (con
# «servidor:» adelante si es remota; con la clave, solo «servidor:», porque el servidor ya encierra la copia en
# esa carpeta) y un texto para las etapas; el destino de la copia es «$1/$NOMBRE_ACCESO/». Si el RAID falla, se
# avisa y se sigue; si falla el servidor, es un error.
# Antes de copiar muestra los destinos en el orden en que se copian (DESTINO).
# Desde otro equipo la copia al RAID también entra por la IP del servidor, que la pasa a la PC (por eso no se muestra).
# Al terminar la del servidor el respaldo ya está hecho: suma uno al contador (si se le pasa) y revisa las anteriores.
# Uso: en_los_dos FUNCIÓN "ORIGEN PARA MOSTRAR" CARPETA_RELATIVA [ARCHIVO_CONTADOR]
SERVIDOR_LISTO=no
en_los_dos() {
    local funcion="$1" origen="$2" relativa="$3" contador="${4:-}"
    local al_raid="$origen → RAID de la PC: $RAID_RESPALDOS/$relativa"
    local al_servidor="$origen → servidor: $SERVIDOR_RESPALDOS/$relativa"
    preparar_raid
    case "$RAID" in
        si)
            emitir "DESTINO 1.º $al_raid"
            emitir "DESTINO 2.º $al_servidor"
            copia_al_raid "$funcion"
            copia_al_servidor "$funcion" " en el servidor" "$contador" ;;
        esperando)
            emitir "DESTINO 1.º $al_servidor"
            copia_al_servidor "$funcion" " en el servidor" "$contador"
            if esperando_pc; then
                emitir "ETAPA Tu respaldo ya está guardado en el servidor. Esperando a la PC para la segunda copia"
                emitir "AVISO Tu respaldo ya está guardado en el servidor. Si no querés esperar la segunda copia (en la PC de Sebastián), podés cancelar sin perder nada."
                while esperando_pc; do sleep 0.2; done
            fi
            revisar_pc
            if [[ "$RAID" == si ]]; then
                emitir "DESTINO 2.º $al_raid"
                copia_al_raid "$funcion"
            fi ;;
        *)
            emitir "DESTINO $origen → $DESTINO:$SERVIDOR_RESPALDOS/$relativa"
            copia_al_servidor "$funcion" "" "$contador" ;;
    esac
}

copia_al_raid() {
    VIA=("${VIA_RAID[@]}") ESTILO_ANTERIORES="$RAID_ESTILO"
    "$1" "$RAID_DESTINO" " en el RAID" \
        || emitir "AVISO No se pudo copiar todo al RAID de la PC. El respaldo del servidor no depende de eso, y el RAID se pone al día solo, más tarde."
}

copia_al_servidor() {
    VIA=("${VIA_SERVIDOR[@]}") ESTILO_ANTERIORES="$SERVIDOR_ESTILO"
    "$1" "$BASE_SERVIDOR" "$2" \
        || error "rsync terminó con errores. Revisá la conexión con el servidor y volvé a intentarlo." 1
    SERVIDOR_LISTO=si
    [[ -n "$3" ]] && contar "$3"
    revisar_anteriores
}

# Apaga la PC si este respaldo la prendió estando apagada (lo decide y lo comprueba el servidor).
# Se llama al terminar y, si el respaldo se corta (error o cancelado), desde la trampa de salida.
apagar_pc_si_corresponde() {
    [[ "$APAGAR_PC" == si ]] || return 0
    APAGAR_PC=no
    local salida linea codigo
    if [[ "$MODO" == clave ]]; then
        salida=$(timeout 60 ssh $(ssh_clave_opciones) "$SERVIDOR" pc-apagar 2>&1)
    else
        # shellcheck disable=SC2086
        salida=$(SSHPASS="$password" timeout 60 sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" "$SERVIDOR_PC_APAGAR --esperar-respaldos" 2>&1)
    fi
    codigo=$?
    case $codigo in
        0) while IFS= read -r linea; do
               [[ "$linea" == "PC apagándose." ]] && linea="La PC de Sebastián se apagó (estaba apagada antes del respaldo)."
               [[ -n "$linea" ]] && emitir "AVISO $linea"
           done <<< "$salida" ;;
        *) emitir "AVISO La PC de Sebastián queda prendida:"
           while IFS= read -r linea; do [[ -n "$linea" ]] && emitir "AVISO $linea"; done <<< "$salida" ;;
    esac
}
# Si el respaldo termina (cancelado o con error) mientras la PC se está prendiendo, queda esperando de fondo y la
# apaga cuando aparece, solo si estaba apagada. Si no, quedaría prendida sin que nadie la use.
apagar_pc_tarde() {
    local pedir
    if [[ "$MODO" == clave ]]; then
        # shellcheck disable=SC2207
        pedir=(ssh $(ssh_clave_opciones) "$SERVIDOR" pc-apagar)
    else
        # shellcheck disable=SC2206
        pedir=(sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" "$SERVIDOR_PC_APAGAR --esperar-respaldos")
    fi
    # shellcheck disable=SC2016
    SSHPASS="$password" setsid -f bash -c '
        pid=$1 salida=$2; shift 2
        for (( i = 0; i < 600; i++ )); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
        grep -qx "ESTADO prendida" "$salida" && timeout 60 "$@"
        rm -f "$salida"' _ "$PRENDER_PID" "$PRENDER_SALIDA" "${pedir[@]}" < /dev/null > /dev/null 2>&1
}
al_salir() {
    local codigo=$?
    if esperando_pc; then
        apagar_pc_tarde
    elif [[ -n "$PRENDER_SALIDA" ]]; then
        rm -f "$PRENDER_SALIDA"
    fi
    apagar_pc_si_corresponde
    anotar_historial "$codigo"
}
trap al_salir EXIT
# Cancelar cuando la copia del servidor ya terminó (esperando a la PC o copiando al RAID): el respaldo está hecho
cancelar() {
    if [[ "$SERVIDOR_LISTO" == si ]]; then
        ultimo_mensaje="Respaldo completado en el servidor (no se esperó la segunda copia, en la PC).$anteriores_mensaje"
        emitir "LISTO $ultimo_mensaje"
        exit 0
    fi
    cancelado=si ultimo_mensaje="Cancelado"
    exit 130
}
trap cancelar TERM INT

case "$tipo" in
linux)
    # (carpeta_linux ya se corrió arriba: $carpeta es la carpeta de esta PC)
    # Caché del perfil de LibreWolf: no se respalda
    excluir_navegador=()
    if source "$COMMON/Detectar-perfil-del-navegador.sh" >/dev/null 2>&1 && [[ -n "${PERFIL_LIBREWOLF:-}" ]]; then
        excluir_navegador=(--exclude=".config/librewolf/librewolf/$PERFIL_LIBREWOLF/storage/")
    fi
    # --delete borra en el destino lo que ya no está acá (lo borrado y lo pisado va a
    # <carpeta>.anteriores/<fecha>); el filtro dice qué no copiar. --mkpath: en el RAID puede
    # faltar la carpeta del usuario (en el servidor ya existe).
    copias_linux() {
        anteriores_rsync "$NOMBRE_ACCESO"
        copiar "Respaldando$2" --delete --mkpath "${ANTERIORES_RSYNC[@]}" \
            --filter="merge $COMMON/Rsync_Filtro.conf" \
            "${excluir_navegador[@]}" \
            "$HOME/" "$1/$NOMBRE_ACCESO/"
    }
    en_los_dos copias_linux "$HOME" "$carpeta" "$HOME/.config/Manager/Contador_Respaldos.conf"
    apagar_pc_si_corresponde
    ultimo_mensaje="Respaldo completado.$anteriores_mensaje"
    emitir "LISTO $ultimo_mensaje"
    ;;

anteriores)
    # Copias anteriores del respaldo de esta PC (las carpetas con fecha de <carpeta>.anteriores),
    # de la más vieja a la más nueva, con cuántos archivos tiene cada una
    if [[ "$MODO" == clave ]]; then
        salida=$(ssh_clave anteriores linux 2>/dev/null)
    else
    # shellcheck disable=SC2086
    salida=$(SSHPASS="$password" sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" bash -s 2>/dev/null <<EOF
carpeta=$(printf '%q' "$SERVIDOR_RESPALDOS/$carpeta.anteriores")
for copia in "\$carpeta"/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9]-[0-9][0-9]; do
    [[ -d "\$copia" ]] && printf 'ANTERIOR %s %s\n' "\${copia##*/}" "\$(find "\$copia" \( -type f -o -type l \) | wc -l)"
done
echo FIN
EOF
)
    fi
    grep -q '^FIN$' <<< "$salida" || error "No se pudo consultar las copias anteriores en el servidor." 1
    cantidad=0
    while read -r palabra fecha archivos; do
        if [[ "$palabra" == ANTERIOR && "$fecha" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}$ && "$archivos" =~ ^[0-9]+$ ]]; then
            emitir "ANTERIOR $fecha $archivos"
            (( cantidad++ ))
        fi
    done <<< "$salida"
    if (( cantidad == 0 )); then
        emitir "LISTO Todavía no hay copias anteriores (aparecen cuando un respaldo borra o cambia algo en el servidor)."
    else
        emitir "LISTO $cantidad copia(s) anterior(es)."
    fi
    ;;

restauracion)
    # De dónde: la copia actual o una anterior (lo que un respaldo de esa fecha borró o reemplazó).
    # «origen» es lo que se muestra; «remoto», lo que se le pide a rsync (con la clave, desde la carpeta madre).
    if [[ "$desde" == actual ]]; then
        origen="$SERVIDOR_RESPALDOS/$carpeta" relativo="$NOMBRE_ACCESO"
    else
        origen="$SERVIDOR_RESPALDOS/$carpeta.anteriores/$desde" relativo="$NOMBRE_ACCESO.anteriores/$desde"
    fi
    remoto="$BASE_SERVIDOR/$relativo"
    # Lo que se reemplaza en esta PC no se pierde: queda en antes-de-restaurar/<fecha> (afuera de lo
    # que se trae, así una restauración no se trae las copias de otra)
    GUARDADO_REL=".local/share/Arch-Linux-Manager/antes-de-restaurar"
    guardado="$HOME/$GUARDADO_REL/$(date +%Y-%m-%d_%H-%M-%S)"
    proteger=(--backup "--backup-dir=$guardado" "--exclude=/$GUARDADO_REL/")
    # Sin --delete: no borra nada de esta PC, aunque no esté en el respaldo
    if [[ -z "$ruta" ]]; then
        emitir "DESTINO $DESTINO:$origen → $HOME"
        copiar "Restaurando" "${proteger[@]}" "$remoto/" "$HOME/"
    else
        emitir "DESTINO $DESTINO:$origen/$ruta → $HOME/$ruta"
        # --relative con «/./»: recrea la ruta desde ese punto (sirve igual para carpetas y archivos).
        # El rsync del servidor expande comodines: «foto [1].jpg» traería «foto 1.jpg». Se escapan
        # (con la clave los expande rrsync, que no entiende «\[»: ahí van entre corchetes, «[[]»).
        if [[ "$MODO" == clave ]]; then
            ruta_remota=$(escapar_comodines "$ruta")
        else
            ruta_remota=$(printf '%s' "$ruta" | sed 's/[][*?\\]/\\&/g')
        fi
        copiar "Restaurando $ruta" --relative "${proteger[@]}" "$remoto/./$ruta_remota" "$HOME/"
    fi
    codigo_rsync=$?
    # Lo que se reemplazó acá (si no se reemplazó nada, la carpeta ni se crea)
    if [[ -d "$guardado" ]]; then
        guardados=$(find "$guardado" \( -type f -o -type l \) | wc -l)
        emitir "GUARDADOS $guardados $guardado"
        emitir "AVISO $guardados archivo(s) de esta PC se reemplazaron: la versión que tenías quedó en $guardado"
    fi
    if (( codigo_rsync == 23 )) && [[ -n "$ruta" ]]; then
        error "No se encontró «$ruta» en esa copia del respaldo (revisá el nombre: mayúsculas, tildes y espacios cuentan)." 1
    fi
    (( codigo_rsync == 0 )) || error "rsync terminó con errores. Revisá la conexión con el servidor y volvé a intentarlo." 1
    ultimo_mensaje="Restauración completada."
    [[ -n "$ruta" ]] && ultimo_mensaje="Restauración de $ruta completada."
    if [[ "$desde" != actual ]]; then
        hora="${desde#*_}"
        ultimo_mensaje+=" Se trajo desde la copia anterior del ${desde%_*} a las ${hora/-/:}."
    fi
    emitir "LISTO $ultimo_mensaje"
    ;;

carina)
    # Partición de Windows de Carina: si no está montada, se monta (pkexec pide permiso
    # con su propia ventana; un solo pedido para crear la carpeta y montar)
    # (RESPALDO_CARINA_ORIGEN: solo para las pruebas, una carpeta común en vez de la partición)
    ORIGEN="${RESPALDO_CARINA_ORIGEN:-/run/media/carina/EC288BDE288BA5E4}"
    if [[ -z "${RESPALDO_CARINA_ORIGEN:-}" ]] && ! mountpoint -q "$ORIGEN"; then
        emitir "AVISO Montando la partición de Windows..."
        pkexec sh -c 'mkdir -p "$1" && mount -t ntfs /dev/sda5 "$1"' _ "$ORIGEN" \
            || error "No se pudo montar la partición de Windows."
    fi
    # 1) La carpeta de usuario de Carina en Windows  2) La carpeta del programa S.I.Ap
    # S.I.Ap va adentro de «Trabajo de Carina»: la primera copia no la toca (--exclude), si no su
    # --delete la borraba y la segunda la volvía a copiar entera (y ahora iría toda a «anteriores»).
    # Las dos dejan lo borrado o pisado en la misma copia anterior: Trabajo de Carina.anteriores/<fecha>/
    # ($1 es la carpeta madre, carina/Windows, y $NOMBRE_ACCESO es «Trabajo de Carina»)
    copias_carina() {
        anteriores_rsync "$NOMBRE_ACCESO"
        copiar "Respaldando el trabajo de Carina$2" --delete --mkpath "${ANTERIORES_RSYNC[@]}" --exclude=/S.I.Ap/ \
            "$ORIGEN/Usuarios/Carina/" "$1/$NOMBRE_ACCESO/" || return 1
        anteriores_rsync "$NOMBRE_ACCESO" S.I.Ap
        copiar "Respaldando S.I.Ap$2" --delete --mkpath "${ANTERIORES_RSYNC[@]}" \
            "$ORIGEN/Program Files (x86)/S.I.Ap/" "$1/$NOMBRE_ACCESO/S.I.Ap/"
    }
    en_los_dos copias_carina "Windows de Carina" carina/Windows "$HOME/.config/Manager/Contador_Respaldos_Carina.conf"
    apagar_pc_si_corresponde
    ultimo_mensaje="Listo, que tenga un lindo día.$anteriores_mensaje"
    emitir "LISTO $ultimo_mensaje"
    ;;

minecraft)
    source "$(dirname "$(realpath "$0")")/Minecraft-comun.sh"   # MINECRAFT_DIR, listar_servidores_paper, pid_servidor...
    # Con un servidor encendido el mundo puede quedar a medio guardar en la copia
    if [[ "$forzar" == no ]]; then
        encendidos=()
        while IFS= read -r servidor; do
            [[ -n "$(pid_servidor "$(carpeta_servidor "$servidor")")" ]] && encendidos+=("$(nombre_visible "$servidor")")
        done < <(listar_servidores_paper)
        if (( ${#encendidos[@]} > 0 )); then
            emitir "ENCENDIDOS ${encendidos[*]}"
            exit 4
        fi
    fi
    # No copia lo que Paper vuelve a descargar solo (cache, libraries, versions) ni los logs.
    # Lo borrado o pisado va a sebastian/Minecraft.anteriores/<fecha>
    copias_minecraft() {
        anteriores_rsync "$NOMBRE_ACCESO"
        copiar "Respaldando Minecraft$2" --delete --mkpath "${ANTERIORES_RSYNC[@]}" \
            --exclude="cache/" --exclude="libraries/" --exclude="versions/" --exclude="logs/" \
            "$MINECRAFT_DIR/" "$1/$NOMBRE_ACCESO/"
    }
    en_los_dos copias_minecraft "$MINECRAFT_DIR" sebastian/Minecraft
    apagar_pc_si_corresponde
    ultimo_mensaje="Respaldo de Minecraft completado.$anteriores_mensaje"
    emitir "LISTO $ultimo_mensaje"
    ;;

webdav)
    # Para ver el respaldo desde Dolphin, en solo lectura (respaldo-webdav en el puerto 8090 del servidor).
    # Usuario y contraseña los da la puerta del servidor a partir de la clave de este equipo.
    [[ "$MODO" == clave ]] || error "Para ver el respaldo desde Dolphin, este equipo necesita su propia clave (se da de alta con el próximo respaldo)." 9
    salida=$(ssh_clave webdav 2>/dev/null)
    read -r palabra usuario clave_webdav <<< "$(grep '^WEBDAV ' <<< "$salida" | tail -n1)"
    [[ "$palabra" == WEBDAV && "$usuario" =~ ^[a-z0-9-]+$ && "$clave_webdav" =~ ^[0-9a-f]{32}$ ]] \
        || error "El servidor no dio acceso para ver el respaldo." 1
    emitir "WEBDAV webdav://$usuario:$clave_webdav@$DESTINO:${SERVIDOR_WEBDAV_PUERTO:-8090}/"
    emitir "LISTO Abriendo el respaldo en Dolphin (solo lectura)."
    ;;
esac
