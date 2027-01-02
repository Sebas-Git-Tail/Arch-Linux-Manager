// Página «Instalar programas»: los mismos que ofrece la ISO de Arch de Sebastián, más los propios del Manager, en
// pestañas por categoría (cuáles ve cada equipo, en Common/Catalogo.sh), con la versión instalada y la que hay. Instalar
// y actualizar se hace en una terminal (konsole u otra, ver Terminal.h) con General/Programas-instalar.sh, que pide la
// contraseña; al cerrarse la terminal se vuelven a consultar las versiones. Los del AUR, sin yay ni paru.

#pragma once

#include "ProcesoLogica.h"

#include <QList>
#include <QTimer>
#include <QWidget>

class QLabel;
class QPushButton;
class QTabWidget;
class QVBoxLayout;

class PaginaProgramas : public QWidget
{
    Q_OBJECT

public:
    // base: carpeta Resources (Logica/Programas.sh y General/Programas-instalar.sh)
    PaginaProgramas(const QString &base, QWidget *parent = nullptr);

signals:
    // GE-Proton tiene su propia página: la abre la ventana
    void abrirHerramienta(const QString &cual);

protected:
    void showEvent(QShowEvent *evento) override;

private:
    struct Programa {
        QString paquete, categoria, origen, nombre, descripcion, instalada, ultima;
        enum class Estado { Consultando, NoInstalada, Nueva, AlDia, NoEsta, SinDatos } estado = Estado::Consultando;
        QLabel *etiquetaEstado = nullptr;
        QPushButton *boton = nullptr;
        bool esDelAur() const { return origen == u"aur"; }
        bool tienePagina() const { return origen == u"steam"; }
    };
    struct Categoria {
        QString id, titulo;
    };

    void consultar();
    void procesarEvento(const QString &palabra, const QString &resto);
    void terminoConsulta(int codigo, bool cancelado);
    void armarPestanas();
    QWidget *nuevaTarjeta(Programa &programa, QWidget *padre);
    void actualizarFila(Programa &programa);
    void actualizarBotones();
    void instalar(const QStringList &paquetes);
    bool terminalAbierta() const { return pidTerminal > 0; }
    void vigilarTerminal();

    QString base;
    ProcesoLogica proceso;
    // La terminal se abre aparte (startDetached): cerrar el Manager no corta una instalación.
    // Se mira cada segundo si sigue abierta.
    qint64 pidTerminal = 0;
    QTimer relojTerminal;
    QList<Categoria> categorias, categoriasNuevas;
    QList<Programa> lista, listaNueva;    // las nuevas se llenan durante la consulta y reemplazan a las otras en LISTA
    QString error;
    bool consultado = false;

    QTabWidget *pestanas;
    QLabel *etiquetaEstado;
    QPushButton *botonTodas;
    QPushButton *botonBuscar;
};
