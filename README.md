# Proyecto Final: Sismógrafo Digital con Arduino y Processing

Sistema de adquisición, procesamiento y registro de actividad sísmica desarrollado en **C++ (Arduino/PlatformIO)** y **Java (Processing)**. El sistema captura aceleraciones en tres ejes mediante un sensor **MPU6050**, visualiza la señal en tiempo real estilo osciloscopio, dispara alarmas físicas ante movimientos bruscos y almacena los eventos relevantes en un archivo binario mediante listas enlazadas.

## Video de Funcionamiento

[Ver demostración del sismógrafo en funcionamiento](ENLACE_AL_VIDEO)

## Arquitectura del Sistema

1. **Adquisición y Alerta (Arduino):** Lee por bus I2C los tres ejes de aceleración del sensor MPU6050, convierte los valores a $\text{m/s}^2$ y los transmite por puerto serie a `115200` baudios. Ante la recepción del comando `'S'`, activa una alerta sonora (buzzer) y visual (LED).
2. **Procesamiento y Visualización (Processing):** Calcula la magnitud dinámica de la aceleración descontando la gravedad terrestre, grafica la onda en vivo y evalúa ventanas de 10 segundos. Si detecta actividad sísmica por encima del umbral configurado, persiste el bloque completo de 10 mediciones junto con su marca temporal en `registro_sismo.dat`.

## Estructura del Repositorio

* [`arduino/`](./arduino): Código fuente del microcontrolador, configuración de PlatformIO y diagrama de simulación en Wokwi.
* [`processing/`](./processing): Interfaz gráfica, lógica de detección, estructuras dinámicas (lista enlazada) y persistencia binaria.
