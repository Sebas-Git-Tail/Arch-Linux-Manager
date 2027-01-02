#include "PaginaProgramas.h"
#include "Tema.h"
#include "Terminal.h"

#include <QDir>
#include <QFrame>
#include <QHash>
#include <QHBoxLayout>
#include <QLabel>
#include <QProcess>
#include <QPushButton>
#include <QScrollArea>
#include <QScrollBar>
#include <QTabBar>
#include <QTabWidget>
#include <QVBoxLayout>

#include <csignal>

namespace {

QLabel *nuevoIcono(QWidget *padre)
{
    auto *icono = new QLabel(padre);
    icono->setFixedSize(40, 40);
    icono->setAlignment(Qt::AlignCenter);
    const QColor a = tema::colores().acento;
    icono->setStyleSheet(QStringLiteral("background: rgba(%1, %2, %3, 0.16); border-radius: 8px;")
                             .arg(a.red()).arg(a.green()).arg(a.blue()));
    icono->setPixmap(tema::pixmap(QStringLiteral("paquete"), 22, a, padre->devicePixelRatioF()));
    return icono;
}

} // namespace

PaginaProgramas::PaginaProgramas(const QString &base, QWidget *parent)
    : QWidget(parent), base(base)
{
    setWindowTitle(tr("Instalar programas"));

    auto *principal = new QVBoxLayout(this);
    principal->setSpacing(10);

    auto *descripcion = new QLabel(tr("Se instalan en una terminal, que pide la contraseña. «Actualizar Arch» actualiza "
                                      "también los que ya están instalados."), this);
    descripcion->setWordWrap(true);
    principal->addWidget(descripcion);

    pestanas = new QTabWidget(this);
    pestanas->setDocumentMode(true);
    pestanas->setUsesScrollButtons(true);       // si no entran todas, flechitas en vez de agrandar la ventana
    pestanas->tabBar()->setElideMode(Qt::ElideNone);
    pestanas->tabBar()->setExpanding(false);
    pestanas->tabBar()->setDrawBase(false);
    principal->addWidget(pestanas, 1);

    auto *botones = new QHBoxLayout;
    botonTodas = new QPushButton(tema::icono(QStringLiteral("actualizar")), tr("Actualizar todas"), this);
    tema::marcarPrimario(botonTodas);
    botonBuscar = new QPushButton(tema::icono(QStringLiteral("buscar")), tr("Buscar de nuevo"), this);
    botones->addWidget(botonTodas);
    botones->addWidget(botonBuscar);
    botones->addStretch();
    principal->addLayout(botones);

    etiquetaEstado = new QLabel(this);
    etiquetaEstado->setWordWrap(true);
    principal->addWidget(etiquetaEstado);

    connect(botonBuscar, &QPushButton::clicked, this, &PaginaProgramas::consultar);
    connect(botonTodas, &QPushButton::clicked, this, [this] {
        QStringList paquetes;
        for (const Programa &programa : std::as_const(lista))
            if (programa.esDelAur() && programa.estado == Programa::Estado::Nueva)
                paquetes << programa.paquete;
        instalar(paquetes);
    });
    connect(&proceso, &ProcesoLogica::evento, this, &PaginaProgramas::procesarEvento);
    connect(&proceso, &ProcesoLogica::terminado, this, &PaginaProgramas::terminoConsulta);
    relojTerminal.setInterval(1000);
    connect(&relojTerminal, &QTimer::timeout, this, &PaginaProgramas::vigilarTerminal);
    actualizarBotones();
}

// La primera vez que se abre la página se consultan las versiones (no al abrir el programa)
void PaginaProgramas::showEvent(QShowEvent *evento)
{
    QWidget::showEvent(evento);
    if (!consultado) {
        consultado = true;
        consultar();
    }
}

void PaginaProgramas::consultar()
{
    if (proceso.ocupado() || terminalAbierta())
        return;
    // Las pestañas quedan como están hasta que llega la lista nueva (evento LISTA)
    categoriasNuevas.clear();
    listaNueva.clear();
    error.clear();
    tema::mostrarEstado(etiquetaEstado, tr("Consultando las versiones…"));
    proceso.iniciar(QDir(base).filePath(QStringLiteral("Logica/Programas.sh")), {QStringLiteral("estado")});
    actualizarBotones();
}

void PaginaProgramas::procesarEvento(const QString &palabra, const QString &resto)
{
    const QStringList campos = resto.split(u'\t');
    if (palabra == u"CATEGORIA" && campos.size() == 2) {
        categoriasNuevas << Categoria{campos.at(0), campos.at(1)};
    } else if (palabra == u"APP" && campos.size() >= 5) {
        // Si no está instalado, el último campo (la versión) va vacío, y ProcesoLogica recorta la línea (trimmed) y se
        // lleva ese tabulador final: por eso alcanza con 5 campos de los 6.
        Programa programa;
        programa.paquete = campos.at(0);
        programa.categoria = campos.at(1);
        programa.origen = campos.at(2);
        programa.nombre = campos.at(3);
        programa.descripcion = campos.at(4);
        programa.instalada = campos.value(5);
        listaNueva << programa;
    } else if (palabra == u"LISTA") {
        categorias = categoriasNuevas;
        lista = listaNueva;
        armarPestanas();
    } else if ((palabra == u"REPO" || palabra == u"AUR") && campos.size() >= 3) {
        for (Programa &programa : lista) {
            if (programa.paquete != campos.at(0))
                continue;
            programa.ultima = campos.at(1);
            const QString &estado = campos.at(2);
            programa.estado = estado == u"NUEVA"     ? Programa::Estado::Nueva
                            : estado == u"AL_DIA"  ? Programa::Estado::AlDia
                            : estado == u"NO_ESTA" ? Programa::Estado::NoEsta
                                                   : Programa::Estado::NoInstalada;
            actualizarFila(programa);
        }
    } else if (palabra == u"STEAM") {
        for (Programa &programa : lista) {
            if (programa.paquete != resto)
                continue;
            programa.estado = programa.instalada.isEmpty() ? Programa::Estado::NoInstalada : Programa::Estado::AlDia;
            actualizarFila(programa);
        }
    } else if (palabra == u"ERROR") {
        error = resto;
    }
}

void PaginaProgramas::terminoConsulta(int codigo, bool)
{
    // Los que el AUR no devolvió (o si no hubo conexión)
    int nuevas = 0, conArch = 0;    // las del AUR se actualizan acá; las de Arch, con «Actualizar Arch»
    for (Programa &programa : lista) {
        if (programa.estado == Programa::Estado::Consultando) {
            programa.estado = Programa::Estado::SinDatos;
            actualizarFila(programa);
        }
        if (programa.estado == Programa::Estado::Nueva)
            ++(programa.esDelAur() ? nuevas : conArch);
    }
    if (codigo != 0)
        tema::mostrarEstado(etiquetaEstado, error.isEmpty() ? tr("No se pudieron consultar las versiones.") : error,
                            tema::Estado::Error);
    else if (nuevas > 0)
        tema::mostrarEstado(etiquetaEstado, nuevas == 1 ? tr("Hay 1 programa con versión nueva.")
                                                        : tr("Hay %1 programas con versión nueva.").arg(nuevas));
    else if (conArch > 0)
        tema::mostrarEstado(etiquetaEstado, tr("Hay versiones nuevas que llegan con «Actualizar Arch»."));
    else
        tema::mostrarEstado(etiquetaEstado, tr("Lo instalado está al día."), tema::Estado::Ok);
    actualizarBotones();
}

// Vuelve a armar las pestañas a partir de «categorias» y «lista», y se queda en la que se estaba viendo
void PaginaProgramas::armarPestanas()
{
    QString anterior;
    int deslizado = 0;
    if (auto *actual = qobject_cast<QScrollArea *>(pestanas->currentWidget())) {
        anterior = actual->objectName();
        deslizado = actual->verticalScrollBar()->value();
    }
    while (pestanas->count() > 0) {
        QWidget *vieja = pestanas->widget(0);
        pestanas->removeTab(0);
        delete vieja;
    }

    for (const Categoria &categoria : std::as_const(categorias)) {
        auto *contenido = new QWidget;
        auto *columna = new QVBoxLayout(contenido);
        columna->setContentsMargins(0, 8, 4, 0);
        columna->setSpacing(8);
        for (Programa &programa : lista)
            if (programa.categoria == categoria.id)
                columna->addWidget(nuevaTarjeta(programa, contenido));
        columna->addStretch();

        auto *desplazable = new QScrollArea;
        desplazable->setObjectName(categoria.id);
        desplazable->setWidgetResizable(true);
        desplazable->setFrameShape(QFrame::NoFrame);
        desplazable->setStyleSheet(QStringLiteral("QScrollArea { background: transparent; } "
                                                  "QScrollArea > QWidget > QWidget { background: transparent; }"));
        desplazable->setWidget(contenido);
        pestanas->addTab(desplazable, categoria.titulo);
        if (categoria.id == anterior) {
            pestanas->setCurrentWidget(desplazable);
            // Cuando la pestaña ya tenga su alto: antes, el deslizador todavía no llega hasta ahí
            QTimer::singleShot(0, desplazable, [desplazable, deslizado] { desplazable->verticalScrollBar()->setValue(deslizado); });
        }
    }
}

QWidget *PaginaProgramas::nuevaTarjeta(Programa &programa, QWidget *padre)
{
    auto *caja = new QFrame(padre);
    caja->setProperty("tarjeta", true);
    auto *fila = new QHBoxLayout(caja);
    fila->setContentsMargins(14, 12, 14, 12);
    fila->setSpacing(12);
    fila->addWidget(nuevoIcono(caja), 0, Qt::AlignTop);
    auto *textos = new QVBoxLayout;
    textos->setSpacing(2);
    auto *nombre = new QLabel(QStringLiteral("<b>%1</b>").arg(programa.nombre.toHtmlEscaped()), caja);
    auto *descripcion = new QLabel(programa.descripcion, caja);
    descripcion->setWordWrap(true);
    descripcion->setProperty("secundario", true);
    programa.etiquetaEstado = new QLabel(caja);
    programa.etiquetaEstado->setWordWrap(true);
    programa.etiquetaEstado->setProperty("secundario", true);
    programa.etiquetaEstado->setTextInteractionFlags(Qt::TextSelectableByMouse);
    textos->addWidget(nombre);
    textos->addWidget(descripcion);
    textos->addSpacing(2);
    textos->addWidget(programa.etiquetaEstado);
    programa.boton = new QPushButton(caja);
    fila->addLayout(textos, 1);
    fila->addWidget(programa.boton, 0, Qt::AlignVCenter);
    const QString paquete = programa.paquete;
    if (programa.tienePagina())
        connect(programa.boton, &QPushButton::clicked, this, [this] { emit abrirHerramienta(QStringLiteral("steam")); });
    else
        connect(programa.boton, &QPushButton::clicked, this, [this, paquete] { instalar({paquete}); });
    actualizarFila(programa);
    return caja;
}

void PaginaProgramas::actualizarFila(Programa &programa)
{
    if (!programa.etiquetaEstado)
        return;
    const QString instalada = programa.instalada.isEmpty() ? tr("No instalado") : tr("Instalado %1").arg(programa.instalada);
    QString texto = instalada, accion;
    switch (programa.estado) {
    case Programa::Estado::Consultando:
        if (programa.esDelAur())
            texto = tr("%1 · consultando el AUR…").arg(instalada);
        break;
    case Programa::Estado::NoInstalada:
        // La versión solo si se sabe: GE-Proton la averigua su página
        if (!programa.ultima.isEmpty())
            texto = programa.esDelAur() ? tr("No instalado · en el AUR: %1").arg(programa.ultima)
                                        : tr("No instalado · versión %1").arg(programa.ultima);
        accion = tr("Instalar");
        break;
    case Programa::Estado::Nueva:
        // Los de Arch se actualizan todos juntos: de a uno puede dejar el sistema a medias
        if (programa.esDelAur()) {
            texto = tr("Instalado %1 · nueva: %2").arg(programa.instalada, programa.ultima);
            accion = tr("Actualizar");
        } else {
            texto = tr("Instalado %1 · la %2 llega con «Actualizar Arch»").arg(programa.instalada, programa.ultima);
        }
        break;
    case Programa::Estado::AlDia:
        texto = tr("Instalado %1 ✓").arg(programa.instalada);
        break;
    case Programa::Estado::NoEsta:
        texto = programa.paquete == u"steam" ? tr("No instalado · falta activar el repositorio «multilib» en /etc/pacman.conf")
                                             : tr("No instalado · no está en los repositorios de este equipo");
        break;
    case Programa::Estado::SinDatos:
        texto = tr("%1 · no se pudo ver la versión del AUR").arg(instalada);
        break;
    }
    if (programa.tienePagina())
        accion = tr("Abrir…");
    programa.etiquetaEstado->setText(texto);
    programa.boton->setText(!accion.isEmpty()                 ? accion
                            : programa.instalada.isEmpty() ? tr("Instalar")
                                                           : tr("Instalado"));
    programa.boton->setProperty("accion", !accion.isEmpty());
    tema::marcarPrimario(programa.boton, !accion.isEmpty() && !programa.tienePagina());
    actualizarBotones();
}

void PaginaProgramas::actualizarBotones()
{
    const bool libre = !proceso.ocupado() && !terminalAbierta();
    int nuevas = 0;
    QHash<QString, int> porCategoria;
    for (const Programa &programa : std::as_const(lista)) {
        if (programa.esDelAur() && programa.estado == Programa::Estado::Nueva) {
            ++nuevas;
            ++porCategoria[programa.categoria];
        }
        if (programa.boton)
            programa.boton->setEnabled((libre || programa.tienePagina()) && programa.boton->property("accion").toBool());
    }
    // Cuántas versiones nuevas hay en cada pestaña, para no tener que recorrerlas
    for (int i = 0; i < pestanas->count(); ++i) {
        for (const Categoria &categoria : std::as_const(categorias)) {
            if (categoria.id != pestanas->widget(i)->objectName())
                continue;
            const int cuantas = porCategoria.value(categoria.id);
            pestanas->setTabText(i, cuantas ? QStringLiteral("%1 (%2)").arg(categoria.titulo).arg(cuantas) : categoria.titulo);
        }
    }
    botonTodas->setText(nuevas > 1 ? tr("Actualizar todas (%1)").arg(nuevas) : tr("Actualizar todas"));
    botonTodas->setVisible(nuevas > 1);
    botonTodas->setEnabled(libre);
    botonBuscar->setEnabled(libre);
}

void PaginaProgramas::instalar(const QStringList &paquetes)
{
    if (paquetes.isEmpty() || proceso.ocupado() || terminalAbierta())
        return;
    // En konsole o, si no está, en otra terminal (Common/Terminal.sh). --esperar (konsole --nofork):
    // el proceso es la ventana misma, así se sabe cuándo se cierra
    const QString cual = terminal::disponible(base);
    if (cual.isEmpty()) {
        tema::mostrarEstado(etiquetaEstado, terminal::sinTerminal(), tema::Estado::Error);
        return;
    }
    const QStringList comando = QStringList{QStringLiteral("bash"),
                                            QDir(base).filePath(QStringLiteral("General/Programas-instalar.sh"))}
                                + paquetes;
    if (!QProcess::startDetached(QStringLiteral("bash"), terminal::argumentos(base, comando, true), QDir::homePath(), &pidTerminal)
        || pidTerminal <= 0) {
        pidTerminal = 0;
        tema::mostrarEstado(etiquetaEstado, tr("No se pudo abrir la terminal (%1).").arg(cual), tema::Estado::Error);
        return;
    }
    relojTerminal.start();
    tema::mostrarEstado(etiquetaEstado, tr("Instalando en la terminal… Al cerrarla se vuelven a ver las versiones."));
    actualizarBotones();
}

void PaginaProgramas::vigilarTerminal()
{
    if (pidTerminal > 0 && ::kill(static_cast<pid_t>(pidTerminal), 0) == 0)
        return;
    relojTerminal.stop();
    pidTerminal = 0;
    actualizarBotones();
    consultar();
}
