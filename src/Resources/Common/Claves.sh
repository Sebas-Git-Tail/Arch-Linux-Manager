# shellcheck shell=bash
# Se incluye con source (después de Servidor.sh, Equipo.sh y elegir_destino). Clave de respaldo de este equipo
# (desde la 4.22.0): en lugar de la contraseña de la cuenta del servidor, cada equipo tiene su propia clave SSH que
# en el servidor solo puede respaldar y restaurar SUS carpetas (~/Repo/Scripts/respaldo-equipos.py «puerta»).
#
#  - La clave vive en ~/.config/Manager/respaldo/clave (sin frase: la usa el programa solo). Si no existe se crea;
#    el instalador de la ISO ya la deja creada.
#  - La primera vez el equipo se da de alta solo (POST a /respaldo-alta/ del servidor, solo en casa o por
#    Tailscale). Si su carpeta ya existe en el servidor (equipo que respaldaba con contraseña, o reinstalado),
#    el alta queda pendiente hasta que Sebastián la apruebe… o hasta que alguien escriba la contraseña una vez:
#    con la contraseña el alta se aprueba en el momento (plan B, decidido el 13/12/2026).
#  - Si el servidor dice que la carpeta de este equipo es otra (cambió el usuario o el nombre del equipo), no se
#    respalda ni se restaura: hay que avisarle a Sebastián para que cambie la carpeta en el servidor.
#  - Si no hay forma de usar la clave (servidor viejo, alta caída), se sigue con la contraseña como antes.
#
# preparar_acceso TIPO CARPETA deja MODO=clave o MODO=contrasena (o termina con error), y con MODO=clave:
#   ssh_clave ACCIÓN…    corre una acción en la puerta del equipo
#   SSH_CLAVE            el comando ssh para «rsync -e»
#
# Códigos de salida nuevos (los maneja la ventana): 7 la carpeta del servidor no es la de este equipo,
# 8 el alta espera la aprobación de Sebastián, 9 hace falta la contraseña (no se pudo usar la clave).

CLAVE_DIR="${MANAGER_CLAVE_DIR:-$HOME/.config/Manager/respaldo}"
CLAVE="$CLAVE_DIR/clave"
SERVIDOR_ALTA_PUERTO="${SERVIDOR_ALTA_PUERTO:-8080}"
SERVIDOR_PUERTA="${SERVIDOR_PUERTA:-/home/sebastian/Repo/Scripts/respaldo-equipos.py}"

# Huellas para reconocer este equipo si se reinstala: las MAC de las placas de red físicas (la de fábrica, no la
# aleatoria del Wi-Fi) y el machine-id de esta instalación. Una por línea.
huellas_equipo() {
    local placa mac
    if [[ -n "${MANAGER_MAC_PRUEBA:-}" ]]; then
        printf 'mac:%s\n' "${MANAGER_MAC_PRUEBA,,}"
        return
    fi
    for placa in /sys/class/net/*; do
        [[ -e "$placa/device" ]] || continue    # solo placas físicas (no lo, docker, tailscale…)
        mac=$(ip -o link show "${placa##*/}" 2>/dev/null | grep -oE 'permaddr [0-9a-fA-F:]{17}' | cut -d' ' -f2)
        [[ -n "$mac" ]] || mac=$(cat "$placa/address" 2>/dev/null)
        [[ "$mac" =~ ^[0-9a-fA-F:]{17}$ ]] && printf 'mac:%s\n' "${mac,,}"
    done
    [[ -s /etc/machine-id ]] && grep -qxE '[0-9a-f]{32}' /etc/machine-id && printf 'maquina:%s\n' "$(cat /etc/machine-id)"
    return 0
}

generar_clave() {
    [[ -s "$CLAVE" && -s "$CLAVE.pub" ]] && return 0
    mkdir -p "$CLAVE_DIR" && chmod 700 "$CLAVE_DIR" || return 1
    rm -f "$CLAVE" "$CLAVE.pub"
    ssh-keygen -q -t ed25519 -N '' -C "respaldo@$(cat /etc/hostname 2>/dev/null || hostname)" -f "$CLAVE" </dev/null >/dev/null 2>&1
}

ssh_clave_opciones() {
    printf '%s' "-i $CLAVE -o IdentitiesOnly=yes -o IdentityAgent=none -o BatchMode=yes -o PreferredAuthentications=publickey -o PasswordAuthentication=no $SSH_HUELLAS_SERVIDOR -o ConnectTimeout=10"
}

# Corre una acción en la puerta de este equipo (con su clave)
ssh_clave() {
    # shellcheck disable=SC2046
    ssh $(ssh_clave_opciones) "$SERVIDOR_USUARIO@$DESTINO" "$*"
}

# Lee la respuesta de la puerta o del alta (ESTADO, EQUIPO, CARPETA tipo ruta, MOTIVO) a variables
leer_respuesta() {
    local linea tipo
    EQ_ESTADO="" EQ_ID="" EQ_MOTIVO=""
    declare -gA EQ_CARPETAS=()
    while IFS= read -r linea; do
        case "$linea" in
            "ESTADO "*)  EQ_ESTADO="${linea#ESTADO }" ;;
            "EQUIPO "*)  EQ_ID="${linea#EQUIPO }" ;;
            "MOTIVO "*)  EQ_MOTIVO="${linea#MOTIVO }" ;;
            "ERROR "*)   EQ_MOTIVO="${linea#ERROR }" ;;
            "CARPETA "*) linea="${linea#CARPETA }"; tipo="${linea%% *}"; EQ_CARPETAS[$tipo]="${linea#* }" ;;
        esac
    done <<< "$1"
}

# El pedido de alta en JSON (lo arma python para no pelear con las comillas)
pedido_alta() {
    local tipo="$1" carpeta="$2"
    python3 - "$CLAVE.pub" "$tipo" "$carpeta" "$(cat /etc/hostname 2>/dev/null || hostname)" "$(huellas_equipo)" <<'PY'
import json, sys
clave = open(sys.argv[1]).read().split()
print(json.dumps({"clave": " ".join(clave[:2]), "plataforma": "linux", "nombre": sys.argv[4],
                  "huellas": [h for h in sys.argv[5].splitlines() if h], "carpetas": {sys.argv[2]: sys.argv[3]}},
                 ensure_ascii=False))
PY
}

# Alta automática por la web del servidor. Deja la respuesta en las variables EQ_*; falso si no contestó.
alta_automatica() {
    local respuesta
    respuesta=$(pedido_alta "$1" "$2" | curl -sS -m 30 -H 'Content-Type: application/json' --data-binary @- \
                    "http://$DESTINO:$SERVIDOR_ALTA_PUERTO/respaldo-alta/" 2>/dev/null) || return 1
    leer_respuesta "$respuesta"
    [[ -n "$EQ_ESTADO" ]]
}

# Alta con la contraseña de la cuenta (plan B): queda aprobada en el momento. Falso si no se pudo.
alta_con_contrasena() {
    local respuesta
    # shellcheck disable=SC2086
    respuesta=$(pedido_alta "$1" "$2" | SSHPASS="$password" sshpass -e ssh $SSH_OPCIONES "$SERVIDOR" \
                    "$SERVIDOR_PUERTA alta --contrasena" 2>/dev/null)
    case $? in
        0) ;;
        5) error "Contraseña incorrecta." 3 ;;
        *) [[ "$respuesta" == ERROR* ]] || return 1 ;;
    esac
    leer_respuesta "$respuesta"
    [[ -n "$EQ_ESTADO" ]]
}

# Estado de este equipo según su clave. EQ_ESTADO queda vacío si la clave no está dada de alta.
consultar_estado() {
    local salida
    EQ_ESTADO="" EQ_MOTIVO=""
    declare -gA EQ_CARPETAS=()
    [[ -s "$CLAVE" ]] || return 1
    salida=$(ssh_clave estado 2>&1)
    [[ $? -eq 0 ]] || { [[ "$salida" == *"Host key verification failed"* || "$salida" == *"IDENTIFICATION HAS CHANGED"* ]] && error "La huella del servidor ($DESTINO) no es la esperada: no se usó la clave. Si reinstalaste el servidor, hay que actualizar Common/known_hosts y publicar una versión nueva." 6; return 1; }
    leer_respuesta "$salida"
    [[ -n "$EQ_ESTADO" ]]
}

# Elige cómo entrar al servidor para un respaldo de TIPO que va a CARPETA (relativa a Respaldos).
preparar_acceso() {
    local tipo="$1" carpeta="$2" actual
    MODO=contrasena
    [[ "${MANAGER_SIN_CLAVE:-}" == 1 ]] && { [[ -n "$password" ]] || error "Escribí la contraseña del servidor." 9; return; }
    if command -v ssh-keygen &>/dev/null && generar_clave; then
        consultar_estado
        # Sin alta, o dada de alta pero sin este tipo de respaldo: se pide (el alta suma tipos con carpeta libre)
        if [[ -z "$EQ_ESTADO" || ( "$EQ_ESTADO" == activo && -z "${EQ_CARPETAS[$tipo]:-}" ) ]]; then
            emitir "AVISO Dando de alta este equipo en el servidor (clave propia para los respaldos)..."
            alta_automatica "$tipo" "$carpeta" || EQ_ESTADO=""
        fi
        # Pendiente o sin la carpeta: con la contraseña se aprueba en el momento
        if [[ -n "$password" && ( "$EQ_ESTADO" == pendiente || ( -n "$EQ_ESTADO" && -z "${EQ_CARPETAS[$tipo]:-}" ) || -z "$EQ_ESTADO" ) ]]; then
            if alta_con_contrasena "$tipo" "$carpeta"; then
                emitir "AVISO Este equipo quedó dado de alta con su propia clave: desde ahora no hace falta la contraseña."
            fi
        fi
        actual="${EQ_CARPETAS[$tipo]:-}"
        if [[ "$EQ_ESTADO" == activo && -n "$actual" ]]; then
            if [[ "$actual" != "$carpeta" ]]; then
                error "Este equipo respalda en «$actual», pero ahora pide «$carpeta» (¿cambió el usuario o el nombre del equipo?). Avisale a Sebastián para que cambie la carpeta en el servidor (equipo $EQ_ID)." 7
            fi
            MODO=clave
            return
        fi
        if [[ "$EQ_ESTADO" == pendiente && -z "$password" ]]; then
            error "Este equipo espera que Sebastián lo apruebe en el servidor (${EQ_MOTIVO:-equipo $EQ_ID}). Si sabés la contraseña del servidor, escribila y se aprueba en el momento." 8
        fi
        [[ -n "$EQ_MOTIVO" ]] && emitir "AVISO El servidor dice: $EQ_MOTIVO"
    fi
    # Plan B: la contraseña de siempre
    [[ -n "$password" ]] || error "No se pudo usar la clave de este equipo: escribí la contraseña del servidor." 9
    MODO=contrasena
}

# Escapa los comodines para rrsync, que los expande del lado del servidor: «foto [1].jpg» → «foto [[]1[]].jpg»
escapar_comodines() {
    printf '%s' "$1" | sed 's/[][*?]/[&]/g'
}
