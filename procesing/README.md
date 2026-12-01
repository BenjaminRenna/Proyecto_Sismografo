# Interfaz Gráfica y Registro Histórico — Processing

Aplicación de escritorio encargada de recibir la telemetría del Arduino, analizar la intensidad del movimiento, graficar la señal en tiempo real y gestionar el historial de sismos registrados.

## Componentes Principales (`sketch_proyecto_final.pde`)

* **Clase `Sismografo`:** Encapsula las componentes `x`, `y`, `z` del acelerómetro y calcula la aceleración dinámica neta descontando la aceleración gravitatoria en reposo ($9.81\text{ m/s}^2$):
  $$a_{\text{dinámica}} = \left| \sqrt{x^2 + y^2 + z^2} - 9.81 \right|$$
  Cuando el valor supera el umbral configurado (`2.0 m/s²`), activa el estado de alerta y envía la señal `'S'` al microcontrolador.
* **Ventana temporal de 10 segundos:** Captura el valor pico de cada segundo mediante bloques sincronizados (`synchronized`) entre el hilo de recepción serie (`serialEvent`) y el ciclo gráfico (`draw`). Al completar 10 segundos, guarda el bloque únicamente si existió actividad sísmica, descartando los periodos de reposo.
* **Lista enlazada y archivo binario:** Implementa una lista simplemente enlazada (`Nodo`, `Medicion`) que se serializa en `registro_sismo.dat` mediante `DataOutputStream` / `DataInputStream`, conservando el total de mediciones y cada par `(fechaHora, aceleracion)` entre ejecuciones.
* **Interfaz dual:**
  * **Datos Actuales:** Osciloscopio en vivo sobre grilla calibrada, indicador de estado (`REPOSO` / `MOVIMIENTO`), lectura numérica instantánea y contador del ciclo de 10 segundos.
  * **Historial:** Navegador por bloques de 10 segundos (`< Anterior` / `Siguiente >`) con fecha y hora del evento, tabla segundo a segundo y curva reconstruida.

## Configuración del Puerto Serie

En `setup()` se define el puerto de conexión a `115200` baudios:
* **Simulación con Wokwi:** `String nombrePuerto = "/dev/ttyUSB10";`
* **Hardware físico en Linux:** Cambiar por `/dev/ttyACM0` o `/dev/ttyUSB0` según el conversor USB-Serie de la placa.
