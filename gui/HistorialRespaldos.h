// Ventana «Últimos respaldos»: todos los respaldos de este tipo que anotó Respaldo.sh en
// ~/.local/share/Arch-Linux-Manager/historial-respaldos.tsv (hasta 200) y, abajo, el detalle del elegido: cuándo empezó
// y terminó, qué se copió a cada lugar, el mensaje completo y los avisos.

#pragma once

#include <QDialog>
#include <QList>
#include <QMap>
#include <QString>
#include <QStringList>

class QLabel;
class QTextBrowser;
class QTreeWidget;

namespace historial {

struct Respaldo {
    QString fecha, tipo, resultado, transferido, mensaje;
    int segundos = 0;
    QList<QMap<QString, QString>> copias;   // desde la 4.25.0: una por destino (ver Respaldo.sh)
    QStringList avisos;
};

QString archivo();                          // la ruta del historial
// Del más nuevo al más viejo. Con «linux» se ven también las restauraciones (se hacen desde esa página)
QList<Respaldo> leer(const QString &ruta, const QString &tipo);
QString duracion(int segundos);
QString resultado(const Respaldo &r);       // «✓ Bien», «✗ Error (restauración)»...
QString detalle(const Respaldo &r);         // HTML

} // namespace historial

class HistorialRespaldos : public QDialog
{
    Q_OBJECT

public:
    HistorialRespaldos(const QString &titulo, const QList<historial::Respaldo> &lista, QWidget *parent = nullptr);

private:
    QList<historial::Respaldo> lista;
    QTreeWidget *arbol;
    QTextBrowser *texto;
};
