#include <Arduino.h>
#include <Wire.h>

const int MPU_ADDR = 0x68;
const int PIN_LED = 8;
const int PIN_BUZZER = 9;

const unsigned long INTERVALO_ENVIO_MS = 100; // 10 Hz: mejora la velocidad de simulacion en Wokwi
const unsigned long DURACION_ALARMA_MS = 300;

unsigned long ultimoEnvio = 0;
unsigned long tiempoAlarma = 0;

void setup() {
  Serial.begin(115200);
  pinMode(PIN_LED, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);

  // Inicializar I2C y despertar el MPU6050
  Wire.begin();
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(0x6B); // Registro PWR_MGMT_1
  Wire.write(0x00); // Despertar sensor
  Wire.endTransmission(true);
}

void loop() {
  unsigned long ahora = millis();

  // 1. Escuchar alerta 'S' enviada desde Processing
  while (Serial.available() > 0) {
    char comando = Serial.read();
    if (comando == 'S') {
      tiempoAlarma = ahora;
    }
  }

  // Control no bloqueante de LED y buzzer
  if (tiempoAlarma > 0 && (ahora - tiempoAlarma) < DURACION_ALARMA_MS) {
    digitalWrite(PIN_LED, HIGH);
    tone(PIN_BUZZER, 1000);
  } else {
    digitalWrite(PIN_LED, LOW);
    noTone(PIN_BUZZER);
  }

  // 2. Leer aceleracion y enviar trama CSV a Processing
  if (ahora - ultimoEnvio >= INTERVALO_ENVIO_MS) {
    ultimoEnvio = ahora;

    Wire.beginTransmission(MPU_ADDR);
    Wire.write(0x3B); // Registro inicial ACCEL_XOUT_H
    Wire.endTransmission(false);
    Wire.requestFrom(MPU_ADDR, 6, true);

    if (Wire.available() == 6) {
      int16_t rawX = (Wire.read() << 8) | Wire.read();
      int16_t rawY = (Wire.read() << 8) | Wire.read();
      int16_t rawZ = (Wire.read() << 8) | Wire.read();

      // Escala por defecto +-2g (16384 LSB/g) convertida a m/s^2
      float ax = (rawX / 16384.0) * 9.81;
      float ay = (rawY / 16384.0) * 9.81;
      float az = (rawZ / 16384.0) * 9.81;

      Serial.print(ax, 2);
      Serial.print(",");
      Serial.print(ay, 2);
      Serial.print(",");
      Serial.println(az, 2);
    }
  }
}