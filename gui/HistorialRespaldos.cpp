#include "HistorialRespaldos.h"
#include "Tema.h"

#include <QDateTime>
#include <QDialogButtonBox>
#include <QFile>
#include <QHeaderView>
#include <QLabel>
#include <QLocale>
#include <QPushButton>
#include <QSplitter>
#include <QStandardPaths>
#include <QTextBrowser>
#include <QTreeWidget>
#include <QVBoxLayout>

namespace historial {

QString archivo()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
           + QStringLiteral("/Arch-Linux-Manager/historial-respaldos.tsv");
}

QList<Respaldo> leer(const QString &ruta, const QString &tipo)
{
    QList<Respaldo> lista;
    QFile archivo(ruta);
    if (!archivo.open(QIODevice::ReadOnly | QIODevice::Text))
        return lista;
    while (!archivo.atEnd()) {
        QString linea = QString::fromUtf8(archivo.readLine());
        if (linea.endsWith(u'\n'))
            linea.chop(1);
        const QStringList campos = linea.split(u'\t');
        if (campos.size() < 6 || !(campos.at(1) == tipo || (tipo == u"linux" && campos.at(1) == u"restauracion")))
            continue;
        Respaldo r;
        r.fecha = campos.at(0);
        r.tipo = campos.at(1);
        r.resultado = campos.at(2);
        r.segundos = campos.at(3).toInt();
        r.transferido = campos.at(4);
        r.mensaje = campos.at(5);
        for (const QString &copia : campos.value(6).split(u'|', Qt::SkipEmptyParts)) {
            QMap<QString, QString> datos;
            for (const QString &dato : copia.split(u';', Qt::SkipEmptyParts))
                datos.insert(dato.section(u'=', 0, 0), dato.section(u'=', 1));
            r.copias << datos;
        }
        r.avisos = campos.value(7).split(u'|', Qt::SkipEmptyParts);
        lista.prepend(r);
    }
    return lista;
}

QString duracion(int segundos)
{
    return segundos >= 3600 ? HistorialRespaldos::tr("%1 h %2 min").arg(segundos / 3600).arg(segundos % 3600 / 60)
         : segundos >= 60   ? HistorialRespaldos::tr("%1 min %2 s").arg(segundos / 60).arg(segundos % 60)
                            : HistorialRespaldos::tr("%1 s").arg(segundos);
}

QString resultado(const Respaldo &r)
{
    static const QMap<QString, QString> textos{
        {QStringLiteral("ok"), QStringLiteral("✓ Bien")},
        {QStringLiteral("error"), QStringLiteral("✗ Error")},
        {QStringLiteral("cancelado"), QStringLiteral("– Cancelado")},
    };
    return textos.value(r.resultado, r.resultado)
           + (r.tipo == u"restauracion" ? HistorialRespaldos::tr(" (restauración)") : QString());
}

QString detalle(const Respaldo &r)
{
    const auto tr = [](const char *t) { return HistorialRespaldos::tr(t); };
    QString html;
    const auto fila = [&html](const QString &nombre, const QString &valor) {
        if (!valor.isEmpty())
            html += QStringLiteral("<tr><td style='padding-right:16px'>%1</td><td><b>%2</b></td></tr>")
                        .arg(nombre.toHtmlEscaped(), valor.toHtmlEscaped());
    };
    const auto cantidad = [](const QMap<QString, QString> &datos, const char *clave) {
        const QString valor = datos.value(QLatin1String(clave));
        return valor.isEmpty() ? QString() : QLocale().toString(valor.toLongLong());
    };

    // Respaldo.sh anota al terminar
    const QDateTime fin = QDateTime::fromString(r.fecha, Qt::ISODate).toLocalTime();
    html += QStringLiteral("<p>%1</p><table>").arg(r.mensaje.toHtmlEscaped());
    if (fin.isValid()) {
        const QString formato = QStringLiteral("dddd d 'de' MMMM 'de' yyyy, HH:mm:ss");
        fila(tr("Empezó:"), QLocale().toString(fin.addSecs(-r.segundos), formato));
        fila(tr("Terminó:"), QLocale().toString(fin, formato));
    }
    fila(tr("Duración:"), duracion(r.segundos));
    if (r.copias.isEmpty())
        fila(tr("Transferido:"), r.transferido);
    html += QStringLiteral("</table>");

    for (const QMap<QString, QString> &c : r.copias) {
        const int codigo = c.value(QStringLiteral("codigo")).toInt();
        html += QStringLiteral("<p><b>%1</b> — %2</p><table>")
                    .arg(c.value(QStringLiteral("etapa")).toHtmlEscaped(),
                         (codigo == 0 ? tr("✓ Bien") : tr("✗ rsync terminó con el código %1").arg(codigo)).toHtmlEscaped());
        fila(tr("Archivos nuevos:"), cantidad(c, "nuevos"));
        fila(tr("Archivos cambiados:"), cantidad(c, "cambiados"));
        if (r.tipo != u"restauracion")      // al restaurar no se borra nada
            fila(tr("Archivos borrados:"), cantidad(c, "borrados"));
        fila(tr("Archivos en total:"), cantidad(c, "archivos"));
        fila(tr("Tamaño total:"), c.value(QStringLiteral("tamano")));
        fila(tr("Transferido:"), c.value(QStringLiteral("transferido")));
        fila(tr("Tardó:"), duracion(c.value(QStringLiteral("segundos")).toInt()));
        html += QStringLiteral("</table>");
    }
    if (r.copias.isEmpty() && r.resultado == u"ok")
        html += QStringLiteral("<p>%1</p>").arg(tr("Los respaldos nuevos guardan más datos: cuántos archivos se copiaron, "
                                                   "cambiaron o borraron en cada lugar.").toHtmlEscaped());
    if (!r.avisos.isEmpty()) {
        html += QStringLiteral("<p><b>%1</b></p><ul>").arg(tr("Avisos").toHtmlEscaped());
        for (const QString &aviso : r.avisos)
            html += QStringLiteral("<li>%1</li>").arg(aviso.toHtmlEscaped());
        html += QStringLiteral("</ul>");
    }
    return html;
}

} // namespace historial

HistorialRespaldos::HistorialRespaldos(const QString &titulo, const QList<historial::Respaldo> &respaldos, QWidget *parent)
    : QDialog(parent), lista(respaldos), arbol(new QTreeWidget), texto(new QTextBrowser)
{
    setWindowTitle(tr("Últimos respaldos — %1").arg(titulo));
    resize(760, 560);       // entra en una pantalla de 1366x768
    auto *principal = new QVBoxLayout(this);

    int bien = 0;
    for (const historial::Respaldo &r : std::as_const(lista))
        bien += r.resultado == u"ok" ? 1 : 0;
    auto *resumen = new QLabel(tr("%1 en total, %2 terminaron bien. Tocá uno para ver el detalle.").arg(lista.size()).arg(bien));
    resumen->setWordWrap(true);
    principal->addWidget(resumen);

    arbol->setObjectName(QStringLiteral("listaRespaldos"));
    arbol->setHeaderLabels({tr("Fecha"), tr("Resultado"), tr("Duración"), tr("Transferido")});
    arbol->setRootIsDecorated(false);
    arbol->setUniformRowHeights(true);
    arbol->setAlternatingRowColors(true);
    arbol->header()->setSectionResizeMode(QHeaderView::ResizeToContents);
    arbol->header()->setStretchLastSection(true);
    for (const historial::Respaldo &r : std::as_const(lista)) {
        const QDateTime fecha = QDateTime::fromString(r.fecha, Qt::ISODate).toLocalTime();
        auto *item = new QTreeWidgetItem(arbol, {
            fecha.isValid() ? QLocale().toString(fecha, QStringLiteral("ddd dd/MM/yyyy HH:mm")) : r.fecha,
            historial::resultado(r), historial::duracion(r.segundos), r.transferido});
        if (r.resultado == u"error")
            item->setForeground(1, tema::color(tema::Estado::Error));
    }
    texto->setObjectName(QStringLiteral("detalleRespaldo"));
    texto->setOpenLinks(false);

    auto *divisor = new QSplitter(Qt::Vertical);
    divisor->addWidget(arbol);
    divisor->addWidget(texto);
    divisor->setChildrenCollapsible(false);
    divisor->setSizes({220, 280});
    principal->addWidget(divisor, 1);

    auto *botones = new QDialogButtonBox(QDialogButtonBox::Close);
    botones->button(QDialogButtonBox::Close)->setText(tr("Cerrar"));
    connect(botones, &QDialogButtonBox::rejected, this, &QDialog::reject);
    principal->addWidget(botones);

    connect(arbol, &QTreeWidget::currentItemChanged, this, [this](QTreeWidgetItem *item) {
        texto->setHtml(item ? historial::detalle(lista.at(arbol->indexOfTopLevelItem(item))) : QString());
    });
    if (arbol->topLevelItemCount() > 0)
        arbol->setCurrentItem(arbol->topLevelItem(0));
}
