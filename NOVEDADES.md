# Novedades de Arch-Linux-Manager

Lo que cambió en cada versión. El Manager lo muestra la primera vez que se abre una versión nueva y siempre
desde el botón del regalito. Los cambios marcados [Sebastián] solo aparecen en sus equipos.

## 4.27.0 (02/01/2027)
- Nuevo: «Instalar programas», en lugar de «Apps del AUR». Navegadores, oficina, impresoras, fuentes y más, en pestañas
  por tema. Se instalan con un clic y se ve cuáles ya tenés.
- Claude está ahora en la pestaña «Otros».
- Al instalar Impresoras o Escáneres también queda lista la búsqueda en la red de la casa.
- Si un programa no se puede instalar porque falta actualizar la computadora, ofrece hacer las dos cosas juntas.
- [Sebastián] Los mismos programas que ofrece la ISO, en Common/Catalogo.sh (categoría, origen y quién ve cada uno). Mamá
  y la tía ven Navegadores, Oficina, Impresoras, Fuentes y Claude. Los de Arch se instalan con General/Programas-instalar.sh
  (pacman -S; nunca un -Sy suelto) y los del AUR, como siempre. Steam suma los drivers de 32 bits de la placa.
- [Sebastián] ElyPrismLauncher se discontinuó: en su lugar va el que recomienda, Freesm Launcher (freesmlauncher-bin).
- [Sebastián] LibreWolf se instala de fábrica: la configuración de la ISO (extensiones, Brave) solo la pone la ISO.

## 4.26.0 (27/12/2026)
- Nuevo: un semáforo en la portada. Muestra en verde, amarillo o rojo cuándo fue el último respaldo, cuánto lugar queda
  en el disco, cuándo se actualizó la computadora y si los discos están sanos. Si está todo verde, no hay nada que mirar.
- Tocando una luz se ve qué significa y, si hace falta, el botón para resolverlo.
- Si una actualización se cortó por la mitad, por ejemplo porque se fue la luz, ahora avisa.
- Arreglado: en pantallas chicas la ventana quedaba más alta que la pantalla.
- [Sebastián] Logica/Salud.sh, solo lectura y sin contraseña ni red. Respaldo y actualizaciones: amarillo a los 16 días y
  rojo a los 46. Lugar: amarillo con menos del 15 % y de 50 GB, rojo con menos del 10 % y de 5 GB. Discos: SMART por
  udisks2, sin los USB. El respaldo sale del historial y las actualizaciones, de pacman.log.
- [Sebastián] El alto mínimo de la ventana es el de la página que se ve: antes contaba también la de Minecraft.

## 4.25.0 (24/12/2026)
- En pantallas chicas ya no se encima nada: las páginas tienen un deslizador cuando no entran enteras.
- Los «Últimos respaldos» se abren en su propia ventana, con todos los que se hicieron y el detalle de cada uno: cuándo
  empezó y terminó, cuántos archivos nuevos, cambiados y borrados hubo, el tamaño y los avisos completos. Los
  respaldos que hiciste antes de esta versión muestran menos datos.
- «Restaurar archivos…» también se abre en su ventana, así la página del respaldo queda más simple.
- [Sebastián] historial-respaldos.tsv suma dos campos (copias y avisos); las versiones anteriores los ignoran. rsync
  corre con stats2. Deslizador: gui/Desplazable (alto mínimo real, contando los textos que bajan de renglón).

## 4.24.1 (15/12/2026)
- Arreglado: si la PC de Sebastián estaba apagada, el respaldo esperaba varios minutos antes de empezar. Ahora
  empieza enseguida en el servidor y la segunda copia se hace después, cuando la PC se prende.
- Cuando tu respaldo ya está guardado en el servidor, te lo avisa. Si no querés esperar la segunda copia, podés
  cancelar sin perder nada: queda anotado como hecho.
- En «Enviar informe de fallas», el texto baja de renglón solo y se lee completo.
- [Sebastián] Respaldo.sh: pc-prender corre de fondo; si no contesta en 12 s, va servidor → RAID (con la PC
  prendida sigue RAID → servidor). Si se cancela mientras la PC se prende, queda un proceso esperando que la apaga
  cuando aparece (solo si estaba apagada).

## 4.24.0 (15/12/2026)
- Nueva app en «Apps del AUR»: **PCSX2**, para jugar juegos de PlayStation 2 en la computadora. Se instala y
  se actualiza con un clic, como Heroic. Para jugar hace falta la BIOS de una PlayStation 2 propia.
- [Sebastián] `pcsx2-latest-bin` (no `pcsx2`: depende de `rapidyaml`, que está solo en el AUR, y se compila)
  para pc, instituto y otra, como Heroic. La caché de shaders (`~/.config/PCSX2/cache/`) queda fuera del respaldo;
  memorias y partidas guardadas, no.

## 4.23.0 (15/12/2026)
- Nueva app en «Apps del AUR»: **Vesktop**, Discord con Vencord (temas y complementos), que además comparte
  pantalla con sonido. Se instala y se actualiza con un clic, como Equibop.
- [Sebastián] `vesktop-bin` (lo mantiene Vendicated) para pc, instituto y otra, igual que Equibop.
  `~/.config/vesktop/` queda fuera del respaldo (`Rsync_Filtro.conf`), como Equibop y Discord.

## 4.22.0 (13/12/2026)
- Los respaldos ya no piden la contraseña del servidor: cada computadora tiene su propia llave, que solo sirve
  para guardar y traer SUS respaldos (no puede ver ni tocar nada más del servidor). La llave se crea sola la
  primera vez que respaldás.
- Si esta computadora ya hacía respaldos, la primera vez te va a pedir la contraseña una sola vez más, para
  confirmar que es la misma. Después, nunca más.
- Si cambiás el nombre de usuario o la computadora, los respaldos se frenan hasta que le avises a Sebastián: así
  nunca se mezclan los respaldos de dos equipos.
- Botón nuevo «Ver en Dolphin» en Respaldo-Linux: abre tu respaldo para mirarlo y copiar archivos sueltos, sin
  poder cambiar ni borrar nada del servidor.
- [Sebastián] Clave ed25519 en `~/.config/Manager/respaldo/clave` (`Common/Claves.sh`). Alta automática por
  `POST /respaldo-alta/` (solo casa y Tailscale) → `respaldo-equipos.py procesar-altas`; carpeta ocupada o misma
  MAC queda pendiente (`respaldo-equipos.py aprobar ID`, o la contraseña del usuario la aprueba en el momento).
  En el servidor la clave solo corre `respaldo-equipos.py puerta ID`: rrsync encerrado en la carpeta madre, solo
  la carpeta del equipo y su `.anteriores` (que solo se lee), `--backup-dir` obligatorio con fecha de hoy. El RAID
  va por la puerta (`raid TIPO` → `~/.local/bin/rrsync-raid` en la PC). Códigos nuevos: 7 carpeta distinta, 8
  pendiente, 9 hace falta la contraseña. Dolphin: `respaldo-webdav.py` en el 8090, solo lectura.

## 4.21.0 (12/12/2026)
- Preparación para que las actualizaciones de las apps de Sebastián vengan firmadas: así la computadora puede
  comprobar que lo que instala es realmente de él y nadie lo cambió en el camino. No cambia nada de cómo se usa.
- [Sebastián] El paquete trae la clave del repo (`repo-clave.pgp`, huella A73E…F786) y `Arch-Linux-Manager.install`
  la agrega al llavero de pacman (`pacman-key --add` + `--lsign-key`). Cuando pacman ya bajó la firma de la base
  (`/var/lib/pacman/sync/Arch-Linux-Manager.db.sig`), pasa el `SigLevel` del repo a `Required`. La firma se activa en el
  servidor con `Repo/Scripts/firmar-repo.sh activar`, cuando todos los equipos tengan esta versión.

## 4.20.1 (12/12/2026)
- En los respaldos, la lista de destinos sigue el orden en que se copia: primero el RAID de la PC de Sebastián
  y después el servidor. Antes aparecía primero el servidor.
- [Sebastián] Desde otro equipo la copia al RAID entra igual por la IP del servidor (192.168.100.14), que la pasa
  a la PC con rsync-al-raid.sh: por eso esa IP sigue apareciendo en la conexión.

## 4.20.0 (12/12/2026)
- Los respaldos (Respaldo-Linux, el trabajo de Carina y Minecraft) se guardan ahora en dos lugares: primero
  en el RAID de la PC de Sebastián y después en el servidor, como siempre. Si la PC está apagada o en reposo,
  el servidor la prende sola. Al terminar se vuelve a apagar, pero solo si estaba apagada: si estaba prendida
  o en reposo, queda como estaba. Si la PC no aparece, el respaldo se hace igual en el servidor.
- [Sebastián] RAID en `/mnt/raid/Respaldos/Servidor` (mismo árbol que el servidor). Desde los otros equipos
  va por el servidor con la misma contraseña: `prender-pc.sh --estado`, `rsync-al-raid.sh` como
  `--rsync-path` con `--secluded-args`, y `apagar-pc.sh --esperar-respaldos`, que no la apaga si alguien
  la usa y, si otro equipo sigue respaldando, espera a que termine. En la PC misma la copia es local.

## 4.19.0 (08/12/2026)
- En Vídeos, «Elegir formato, calidad, audio y subtítulos» deja elegir el formato del archivo con tres
  tarjetas que muestran lo bueno y lo malo de cada uno: MKV (el de siempre, sigue siendo el de entrada), MP4
  y WebM. En MP4 los videos se ven directo en Discord y WhatsApp, sin que los demás tengan que descargarlos.
- Esa casilla ahora se recuerda: si siempre querés elegir, la tildás una sola vez.
- [Sebastián] MP4 prefiere H.264 y AAC (`-S vcodec:h264,acodec:aac`); WebM solo VP9/AV1/VP8 con Opus/Vorbis,
  sin carátula y con subtítulos WebVTT. `Descargar.sh --contenedor mkv|mp4|webm`.

## 4.18.2 (02/12/2026)
- Respaldo-Linux ya no copia lo que las apps vuelven a armar solas: las cachés de las apps (como Discord o
  Claude) y, en Minecraft, el mapa de JourneyMap y la caché de lejanía de Voxy. Los mundos, las capturas y
  los waypoints del mapa se siguen respaldando. Los respaldos son más chicos y terminan antes.
- [Sebastián] Tampoco copia Compilar, el SDK de Android, Qt, la caché de Gradle y Bun, ni el emulador de
  Android (.android/avd). Las claves de firma de los APK que están en .android sí se respaldan.

## 4.18.1 (28/11/2026)
- Apps del AUR muestra también las apps que todavía no están instaladas, con su botón «Instalar». Desde que
  existe la sección solo aparecían las que ya tenías instaladas.

## 4.18.0 (28/11/2026)
- [Sebastián] En la computadora del instituto, Apps del AUR suma PSeInt, para escribir pseudocódigo y
  diagramas de flujo. Al instalarlo ya queda con las opciones del lenguaje configuradas (por ejemplo: obliga
  a definir e inicializar las variables, permite sintaxis flexible, acentos y asignar con =), así no pregunta
  qué perfil usar la primera vez. Si ya lo tenías configurado, no se cambia nada.
- [Sebastián] PSeInt aparece bien en el menú de aplicaciones, con su ícono: el acceso directo del paquete del
  AUR no abría.

## 4.17.0 (26/11/2026)
- Respaldos con copias anteriores: lo que un respaldo borra o cambia en el servidor ya no se pierde. Queda
  guardado 30 días en una copia aparte, con la fecha, y al terminar el respaldo dice cuántos archivos fueron
  ahí. Vale para Respaldo-Linux, el trabajo de Carina y Minecraft.
- Restaurar desde la página de Respaldo-Linux, cuando quieras (antes solo se podía en una PC que nunca había
  hecho un respaldo): todo o solo una carpeta o un archivo, y desde el último respaldo o desde una copia
  anterior. Siempre pregunta antes y nunca borra nada de la computadora: si reemplaza un archivo, el que
  tenías queda guardado en ~/.local/share/Arch-Linux-Manager/antes-de-restaurar.
- Celular: «Apps quitadas» muestra las apps que sacó el debloat y las vuelve a instalar con un clic (sin
  descargar nada).
- Descargas en masa: si ya hay un archivo con el mismo nombre, el nuevo se guarda como «nombre (2)» en vez de
  pisarlo, y si una descarga falla no se borra nada que ya estuviera.
- Steam Proton: si una versión de GE-Proton no trae su suma de verificación, no se instala sin que lo
  aceptes.
- Tutoriales: si no hay conexión con el servidor lo dice claro, en vez de «se cayó el sistema».
- Actualizar Arch, Apps del AUR, Playit y las consolas de Minecraft se abren en konsole o, si no está, en
  otra terminal que haya (konsole ya no es obligatorio).
- Si tocás algo mientras otra tarea de la misma página sigue en curso, ahora avisa en vez de no hacer nada.
- [Sebastián] Cancelar o cerrar ya no deja procesos colgados: si a los 3 s siguen vivos, se cortan con
  SIGKILL (todo el grupo). Al borrar una página con algo corriendo ya no se cierra con una falla.
- [Sebastián] Respaldo.sh: `--ruta`, `--desde` y el tipo `anteriores`; Android.sh: `quitadas` y `reinstalar`;
  Common/Terminal.sh; se sacó la variable SEBASTIAN (la carpeta ya no existe). 114 pruebas nuevas (321).

## 4.16.0 (24/11/2026)
- [Sebastián] Panel de Minecraft con el estilo de Prism Launcher: los servidores como mosaicos con su ícono
  (el server-icon.png, o uno pixel-art según sea Vanilla, Paper, Fabric o Forge, con un punto verde si está
  prendido), agrupados con encabezados plegables, y a la derecha el elegido con su columna de acciones.
- [Sebastián] Doble clic (o «Administrar») abre el servidor como el «Editar» de Prism: páginas a la izquierda
  (Consola, Plugins/Mods, Jugadores, Opciones, Respaldos) e Iniciar/Detener/Reiniciar abajo.
- [Sebastián] Con Ctrl o Shift se eligen varios servidores para actualizar Paper o instalarles un plugin o mod.
- [Sebastián] «Jugar» abre las instancias de Prism desde la barra de arriba; «Carpetas» abre la de los
  servidores o la de los respaldos; los avisos quedan detrás del botón «Avisos».

## 4.15.0 (24/11/2026)
- [Sebastián] Panel de Minecraft: apagado automático. Un servidor sin jugadores se apaga solo a los 10 minutos
  (se cambia o se desactiva en Opciones) y, si la PC se prendió por WOL y nadie la está usando, después se apaga
  la PC. La lista muestra en cuánto se va a apagar.
- [Sebastián] Pestaña «Jugadores»: todos los que entraron alguna vez, quién está conectado, y botones para op,
  lista blanca, banear, perdonar y expulsar (con el servidor prendido usa sus comandos; apagado, sus archivos).
- [Sebastián] Pestaña «Opciones»: server.properties como formulario, con una explicación de cada opción; el
  mensaje de la lista (MOTD) con colores, dos líneas y vista previa; ícono del servidor; y con un clic Geyser +
  Floodgate (amigos con Bedrock) o BlueMap (mapa web).
- [Sebastián] Pestaña «Respaldos»: los mundos guardados y los jars, plugins y mods reemplazados, con «Restaurar»
  (guarda antes lo que hay) y «Guardar el mundo ahora» (también con el servidor prendido).
- [Sebastián] «Cambiar versión…»: otro software o versión para un servidor que ya existe, o actualizar el
  cargador de Fabric/Forge. Guarda el mundo antes, pasa los plugins/mods a la versión que sirve (de plugin a mod
  si el proyecto tiene las dos), agrega las dependencias que falten, y no deja bajar por debajo de la versión del
  mundo. La carpeta pasa a la de la versión nueva.
- [Sebastián] «Pack para jugadores…» (servidores Fabric/Forge): un .mrpack con los mods que necesitan los que
  entran, para abrir con Prism Launcher o la app de Modrinth.
- [Sebastián] Arreglado: un mundo de Paper ahora abre al pasarlo a Vanilla, Fabric o Forge (al crear o cambiar).

## 4.14.0 (23/11/2026)
- [Sebastián] Panel de Minecraft: «Crear servidor…» arma un servidor nuevo paso a paso: grupo y nombre,
  Vanilla, Paper, Fabric o Forge y la versión (solo las que existen para ese software), o un modpack de
  Modrinth; un mundo que ya tengas (carpeta, .zip o el de otro servidor), plugins (Paper) o mods
  (Fabric/Forge) de Modrinth con sus dependencias, y la configuración (memoria, modo, dificultad, jugadores…).
  Aparece solo en la lista y se administra como los demás.
- [Sebastián] Solo deja combinar lo que es compatible: plugins solo en Paper, mods del mismo cargador,
  nada de mods solo para el juego, modpacks de la misma versión y cargador, y no abre un mundo de una
  versión más nueva. Si algo falla o se cancela, no queda nada a medias.
- [Sebastián] Cada servidor nuevo usa el Java que pide su versión (si falta, dice cuál instalar).
- [Sebastián] En los servidores Fabric y Forge, la pestaña de plugins pasa a ser de mods (con actualización
  desde Modrinth), e «Instalar» le pone a cada servidor marcado la versión que le sirve.
- Las consultas a Modrinth, Fabric y Forge son más rápidas (antes podían tardar varios segundos por pedido).

## 4.13.1 (23/11/2026)
- [Sebastián] Panel de Minecraft: los grupos de servidores se despliegan al tocarlos (arrancan cerrados, salvo
  el que tenga uno encendido) y muestran cuántos servidores tienen y cuántos están encendidos.

## 4.13.0 (23/11/2026)
- [Sebastián] Panel de Minecraft: lee la carpeta nueva de servidores, ordenada por grupo
  (Servidores/<grupo>/<versión>/<servidor>), y la lista los muestra agrupados por esa carpeta.
  Puede haber dos servidores con el mismo nombre en grupos distintos; marcar un grupo marca todos los suyos.
- [Sebastián] Los jars, plugins y mundos reemplazados se guardan con la misma forma: Respaldos/<grupo>/<versión>/<servidor>.
- La lista de servidores del panel es más alta.

## 4.12.1 (23/11/2026)
- [Sebastián] Los servidores de Minecraft también se manejan desde la sección Minecraft de Android-Manager
  (por el servidor de casa), que además prende y apaga la PC.

## 4.12.0 (23/11/2026)
- Panel de Minecraft: pestaña «Consola» con lo que va pasando en el servidor elegido, quién está conectado
  y una caja para mandarle comandos (con las flechas volvés a los anteriores). Los plugins pasaron a su pestaña.
- Los servidores siguen prendidos aunque cierres su terminal o el Manager. Para apagarlos: Detener (o «stop»).
  «Abrir en una terminal» vuelve a mostrar la consola.
- Si hay gente conectada, Detener y Reiniciar ofrecen avisar en el chat y esperar un minuto (se puede cancelar).

## 4.11.0 (21/11/2026)
- Novedades: la primera vez que abrís una versión nueva te cuenta qué cambió. Siempre están en el botón del
  regalito, arriba a la derecha.
- Si el Manager se cierra por una falla, manda un informe al servidor (sin tus datos) para que se pueda arreglar.
  También lo podés mandar a mano desde Novedades, con un comentario.
- [Sebastián] Los informes de fallas de todas las apps se ven en http://100.101.213.44:8080/fallas/ (solo por
  Tailscale o en casa).
- [Sebastián] En la PC y en la del instituto, el Manager marca el equipo como tuyo: todas las apps muestran
  también las novedades «solo vos».

## 4.10.0 (19/11/2026)
- Apps del AUR: instala y actualiza las apps del AUR de cada equipo (Claude, Heroic y otras), sin yay ni paru.
  «Actualizar Arch» también las pone al día.

## 4.9.0 (19/11/2026)
- [Sebastián] Sección Servidor: genera las miniaturas de Bodrio y las páginas del sitio en el servidor, con una
  clave limitada. Se sacó «App».

## 4.8.0 (18/11/2026)
- Modo claro y oscuro con un botón (se recuerda).

## 4.7.0 (18/11/2026)
- La ventana se vuelve a abrir del mismo tamaño, y maximizada o en pantalla completa si lo estaba.

## 4.6.0 (17/11/2026)
- Interfaz nueva, igual en todas las apps.
