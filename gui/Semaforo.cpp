#include "Semaforo.h"

#include <QBoxLayout>
#include <QDir>
#include <QKeyEvent>
#include <QLabel>
#include <QMouseEvent>

#include <algorithm>

QString Luz::titulo() const
{
    if (id == u"respaldo")
        return Semaforo::tr("Respaldo");
    if (id == u"lugar")
        return Semaforo::tr("Lugar libre");
    if (id == u"actualizaciones")
        return Semaforo::tr("Actualizaciones");
    if (id == u"discos")
        return Semaforo::tr("Discos");
    return id;
}

// ─── TarjetaLuz ─────────────────────────────────────────────────────────────

TarjetaLuz::TarjetaLuz(const Luz &luz, QWidget *parent)
    : QFrame(parent), datos(luz)
{
    setProperty("tarjetaAccion", true);     // el mismo recuadro que las demás tarjetas (comun/ui)
    setAttribute(Qt::WA_Hover);
    setFocusPolicy(Qt::StrongFocus);
    setCursor(Qt::PointingHandCursor);
    setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Fixed);

    icono = new QLabel(this);
    icono->setFixedSize(28, 28);
    icono->setAlignment(Qt::AlignCenter);

    auto *titulo = new QLabel(luz.titulo(), this);
    titulo->setProperty("secundario", true);
    auto *corto = new QLabel(luz.corto, this);
    QFont negrita = corto->font();
    negrita.setBold(true);
    corto->setFont(negrita);

    auto *textos = new QVBoxLayout;
    textos->setSpacing(0);
    textos->addWidget(titulo);
    textos->addWidget(corto);

    auto *fila = new QHBoxLayout(this);
    fila->setContentsMargins(10, 8, 10, 8);
    fila->setSpacing(10);
    fila->addWidget(icono, 0, Qt::AlignVCenter);
    fila->addLayout(textos, 1);

    setToolTip(luz.detalle);
    setAccessibleName(luz.titulo() + QStringLiteral(": ") + luz.corto);
    setAccessibleDescription(luz.detalle);
    pintar();
    tema::alCambiarModo(this, [this] { pintar(); });
}

// La luz es un círculo del color, con un dibujo distinto para cada una: así se entiende también sin distinguir colores
void TarjetaLuz::pintar()
{
    const QColor c = tema::color(datos.estado);
    const QString dibujo = datos.estado == tema::Estado::Ok      ? QStringLiteral("listo")
                         : datos.estado == tema::Estado::Aviso   ? QStringLiteral("aviso")
                         : datos.estado == tema::Estado::Error   ? QStringLiteral("error")
                                                                 : QStringLiteral("info");
    icono->setPixmap(tema::pixmap(dibujo, 18, c, devicePixelRatioF()));
    icono->setStyleSheet(QStringLiteral("background: rgba(%1, %2, %3, 0.18); border-radius: 14px;")
                             .arg(c.red()).arg(c.green()).arg(c.blue()));
}

void TarjetaLuz::mouseReleaseEvent(QMouseEvent *evento)
{
    QFrame::mouseReleaseEvent(evento);
    if (evento->button() == Qt::LeftButton && rect().contains(evento->position().toPoint()))
        emit tocada();
}

void TarjetaLuz::keyPressEvent(QKeyEvent *evento)
{
    if (evento->key() == Qt::Key_Return || evento->key() == Qt::Key_Enter || evento->key() == Qt::Key_Space) {
        emit tocada();
        return;
    }
    QFrame::keyPressEvent(evento);
}

// ─── Semaforo ───────────────────────────────────────────────────────────────

Semaforo::Semaforo(const QString &logica, QWidget *parent)
    : QWidget(parent), script(QDir(logica).filePath(QStringLiteral("Salud.sh")))
{
    resumen = new QLabel(this);
    resumen->setObjectName(QStringLiteral("resumenSemaforo"));
    fila = new QHBoxLayout;
    fila->setSpacing(10);
    auto *columna = new QVBoxLayout(this);
    columna->setContentsMargins(0, 0, 0, 4);
    columna->setSpacing(6);
    columna->addWidget(resumen);
    columna->addLayout(fila);

    connect(&proceso, &ProcesoLogica::evento, this, [this](const QString &palabra, const QString &resto) {
        const QStringList partes = resto.split(u'\t');
        if (palabra != u"LUZ" || partes.size() < 4)
            return;
        Luz luz;
        luz.id = partes.at(0);
        luz.estado = partes.at(1) == u"verde"      ? tema::Estado::Ok
                   : partes.at(1) == u"amarillo"   ? tema::Estado::Aviso
                   : partes.at(1) == u"rojo"       ? tema::Estado::Error
                                                   : tema::Estado::Neutro;
        luz.corto = partes.at(2);
        luz.detalle = partes.at(3);
        nuevas << luz;
    });
    connect(&proceso, &ProcesoLogica::terminado, this, [this] { mostrar(); });
}

void Semaforo::comprobar()
{
    if (proceso.ocupado())
        return;
    nuevas.clear();
    ultima.start();
    proceso.iniciar(script, {});
}

void Semaforo::comprobarSiPasaron(int segundos)
{
    if (ultima.isValid() && ultima.elapsed() >= segundos * 1000)
        comprobar();
}

void Semaforo::mostrar()
{
    // Si estaba elegida con el teclado, la nueva del mismo tema se queda con el foco
    QString elegida;
    for (TarjetaLuz *tarjeta : std::as_const(tarjetas)) {
        if (tarjeta->hasFocus())
            elegida = tarjeta->luz().id;
        fila->removeWidget(tarjeta);
        tarjeta->hide();
        tarjeta->deleteLater();
    }
    tarjetas.clear();
    for (const Luz &luz : std::as_const(nuevas)) {
        auto *tarjeta = new TarjetaLuz(luz, this);
        connect(tarjeta, &TarjetaLuz::tocada, this, [this, luz] { emit tocada(luz); });
        fila->addWidget(tarjeta, 1);
        tarjetas << tarjeta;
        if (luz.id == elegida)
            tarjeta->setFocus();
    }

    const auto cuantas = std::count_if(nuevas.cbegin(), nuevas.cend(), [](const Luz &l) { return l.hayQueMirar(); });
    const bool roja = std::any_of(nuevas.cbegin(), nuevas.cend(), [](const Luz &l) { return l.estado == tema::Estado::Error; });
    const bool sinDatos = std::any_of(nuevas.cbegin(), nuevas.cend(), [](const Luz &l) { return l.estado == tema::Estado::Neutro; });
    if (cuantas == 0 && sinDatos)
        tema::mostrarEstado(resumen, tr("No hay nada para mirar, pero algo no se pudo averiguar."));
    else if (cuantas == 0)
        tema::mostrarEstado(resumen, tr("Todo en orden: no hay nada que mirar."), tema::Estado::Ok);
    else
        tema::mostrarEstado(resumen, cuantas == 1 ? tr("Hay una cosa para mirar.") : tr("Hay %1 cosas para mirar.").arg(cuantas),
                            roja ? tema::Estado::Error : tema::Estado::Aviso);
    // En la portada (suelto, todavía no se muestra)
    setVisible(hayLuces() && parentWidget() != window());
}
