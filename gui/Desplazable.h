// Deslizador para las páginas de las herramientas. En una pantalla baja, el contenido se queda en el alto que necesita
// y la página se desliza. (Un QScrollArea común con setWidgetResizable pide el alto «ideal», no el mínimo: mostraría la
// barra aunque todo entre achicando las listas y los avisos.)

#pragma once

#include <QScrollArea>

class Desplazable : public QScrollArea
{
    Q_OBJECT

public:
    explicit Desplazable(QWidget *pagina, QWidget *parent = nullptr);

protected:
    void resizeEvent(QResizeEvent *evento) override;
    bool eventFilter(QObject *objeto, QEvent *evento) override;

private:
    void acomodar();
};
