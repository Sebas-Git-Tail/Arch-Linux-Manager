#include "Desplazable.h"

#include <QEvent>
#include <QLayout>

Desplazable::Desplazable(QWidget *pagina, QWidget *parent) : QScrollArea(parent)
{
    setFrameShape(QFrame::NoFrame);
    setHorizontalScrollBarPolicy(Qt::ScrollBarAsNeeded);
    pagina->setObjectName(pagina->objectName().isEmpty() ? QStringLiteral("paginaDesplazable") : pagina->objectName());
    setStyleSheet(QStringLiteral("Desplazable, #%1 { background: transparent; }").arg(pagina->objectName()));
    setWindowTitle(pagina->windowTitle());
    setWidget(pagina);
    pagina->installEventFilter(this);
    acomodar();
}

// El ancho de la ventana y, de alto, el de la ventana o el mínimo con el que nada se encima (los textos que bajan de
// renglón necesitan más alto cuanto más angosta es la página)
void Desplazable::acomodar()
{
    QWidget *pagina = widget();
    if (!pagina || !pagina->layout())
        return;
    const int ancho = qMax(viewport()->width(), pagina->minimumSizeHint().width());
    const QLayout *disposicion = pagina->layout();
    const int minimo = qMax(pagina->minimumSizeHint().height(),
                            disposicion->hasHeightForWidth() ? disposicion->minimumHeightForWidth(ancho) : 0);
    pagina->resize(ancho, qMax(viewport()->height(), minimo));
}

void Desplazable::resizeEvent(QResizeEvent *evento)
{
    QScrollArea::resizeEvent(evento);
    acomodar();
}

bool Desplazable::eventFilter(QObject *objeto, QEvent *evento)
{
    // Cambió algo adentro (un texto más largo, una barra que aparece): puede necesitar otro alto
    if (objeto == widget() && evento->type() == QEvent::LayoutRequest)
        acomodar();
    return QScrollArea::eventFilter(objeto, evento);
}
