// El semáforo de la portada: una tarjeta chica por cada cosa que importa (respaldo, lugar libre, actualizaciones y
// discos) con su luz verde, amarilla o roja, y arriba una frase que dice si hay algo para mirar.
// Qué color le toca a cada una lo decide Logica/Salud.sh; al tocar una, la ventana cuenta el detalle y ofrece qué hacer.

#pragma once

#include "ProcesoLogica.h"
#include "Tema.h"

#include <QElapsedTimer>
#include <QFrame>
#include <QList>
#include <QString>
#include <QWidget>

class QHBoxLayout;
class QLabel;

struct Luz
{
    QString id;                                     // respaldo, lugar, actualizaciones, discos
    tema::Estado estado = tema::Estado::Neutro;     // Ok, Aviso, Error o Neutro (no se pudo averiguar)
    QString corto;                                  // «Hace 3 días»
    QString detalle;                                // la explicación completa

    QString titulo() const;
    bool hayQueMirar() const { return estado == tema::Estado::Aviso || estado == tema::Estado::Error; }
};

class TarjetaLuz : public QFrame
{
    Q_OBJECT

public:
    explicit TarjetaLuz(const Luz &luz, QWidget *parent = nullptr);
    const Luz &luz() const { return datos; }

signals:
    void tocada();

protected:
    void mouseReleaseEvent(QMouseEvent *evento) override;
    void keyPressEvent(QKeyEvent *evento) override;

private:
    void pintar();

    Luz datos;
    QLabel *icono;
};

class Semaforo : public QWidget
{
    Q_OBJECT

public:
    explicit Semaforo(const QString &logica, QWidget *parent = nullptr);

    void comprobar();                   // vuelve a mirar todo (si ya está mirando, no hace nada)
    void comprobarSiPasaron(int segundos);
    bool hayLuces() const { return !tarjetas.isEmpty(); }

signals:
    void tocada(const Luz &luz);

private:
    void mostrar();

    QString script;
    ProcesoLogica proceso;
    QElapsedTimer ultima;
    QList<Luz> nuevas;                  // las que van llegando; se muestran todas juntas al terminar
    QList<TarjetaLuz *> tarjetas;
    QLabel *resumen;
    QHBoxLayout *fila;
};
