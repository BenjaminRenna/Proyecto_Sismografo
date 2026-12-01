# Módulo de Adquisición — Arduino + MPU6050

Firmware desarrollado para **Arduino Uno** utilizando el framework Arduino sobre **PlatformIO** y simulado en **Wokwi**.

## Diagrama de Conexiones

![Conexiones del circuito](./circuito.png)

| Componente | Pin del Componente | Pin Arduino Uno | Función |
| :--- | :--- | :--- | :--- |
| **MPU6050** | `VCC` | `5V` | Alimentación |
| **MPU6050** | `GND` | `GND` | Referencia a tierra |
| **MPU6050** | `SDA` | `A4` | Datos I2C |
| **MPU6050** | `SCL` | `A5` | Reloj I2C |
| **LED Rojo + R 220 $\Omega$** | Ánodo (`+`) | `D8` | Alerta visual de sismo |
| **Buzzer** | Positivo (`+`) | `D9` | Alerta sonora (`1000 Hz`) |

## Funcionamiento del Código (`src/main.cpp`)

* **Comunicación I2C directa (`Wire.h`):** Inicializa el registro de energía `0x6B` del MPU6050 y lee periódicamente los 6 bytes correspondientes a los registros `0x3B`–`0x40` (`ACCEL_XOUT`, `ACCEL_YOUT`, `ACCEL_ZOUT`).
* **Conversión de unidades:** Transforma las lecturas crudas (escala $\pm 2g$, sensibilidad $16384\text{ LSB}/g$) a $\text{m/s}^2$ y las envía por puerto serie a `115200` baudios en formato CSV:
  ```text
  ax,ay,az
  ```
* **Alarma no bloqueante:** Monitorea el puerto serie sin detener el muestreo. Al recibir el carácter `'S'` desde Processing, enciende el LED en el pin `8` y activa el tono en el pin `9` durante `300 ms` utilizando `millis()`.

## Ejecución en Wokwi (Linux)

1. Compilar el proyecto con PlatformIO (`Build` o `pio run`) para generar `.pio/build/uno/firmware.hex`.
2. Iniciar la simulación abriendo `diagram.json` en VS Code (**Wokwi: Start Simulator**).
3. Enlazar el servidor serie TCP de Wokwi (`localhost:4000`) a un puerto virtual:
   ```bash
   sudo socat pty,link=/dev/ttyUSB10,raw,echo=0,mode=666 tcp:localhost:4000
   ```
