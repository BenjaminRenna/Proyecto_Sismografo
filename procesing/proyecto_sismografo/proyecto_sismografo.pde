import processing.serial.*;
import java.io.DataOutputStream;
import java.io.DataInputStream;
import java.io.FileOutputStream;
import java.io.FileInputStream;
import java.io.File;
import java.io.IOException;

// =========================================================================
// 1. CLASE SISMOGRAFO (variables x, y, z privadas y ecuaciones publicas)
// =========================================================================
class Sismografo {
  private float x, y, z;
  private float umbral;

  public Sismografo(float umbralMovimiento) {
    umbral = umbralMovimiento;
  }

  public void actualizarEjes(float nuevoX, float nuevoY, float nuevoZ) {
    x = nuevoX;
    y = nuevoY;
    z = nuevoZ;
  }

  // Magnitud de aceleracion dinamica (descontando gravedad en reposo ~ 9.81 m/s^2)
  public float calcularAceleracion() {
    float magnitudTotal = sqrt(x * x + y * y + z * z);
    return abs(magnitudTotal - 9.81);
  }

  public boolean hayMovimiento() {
    return calcularAceleracion() >= umbral;
  }
}

// =========================================================================
// 2. ESTRUCTURAS DE DATOS (Formato del parcial en C)
// =========================================================================
class Medicion {
  String fechaHora;  // Ej: "29/11/2026 03:20:15"
  float aceleracion;

  Medicion(String f, float a) {
    fechaHora = f;
    aceleracion = a;
  }
}

class Nodo {
  Medicion dato;
  Nodo sig;
}

// =========================================================================
// 3. VARIABLES GLOBALES
// =========================================================================
Serial puerto;
Sismografo sismo;

// Lista enlazada (mismo formato que el parcial en C)
Nodo inicio = null;
Nodo fin = null;
int mediciones_totales = 0;
final String NOMBRE_ARCHIVO = "registro_sismo.dat";

// Control de ventana automatica de 10 segundos (10 datos)
final Object lockVentana = new Object();
float[] ventana10 = new float[10];
int indiceSegundo = 0;
int ultimoSegundo = 0;
float maxEnEsteSegundo = 0;
boolean huboMovimientoEn10s = false;
int ultimoEnvioAlerta = 0;

// Estado en vivo
float aceleracionActual = 0;
boolean alertaActiva = false;
boolean hayDatoNuevo = false;

// Interfaz y navegacion de historial
boolean modoVivo = true; // true = Datos Actuales | false = Historial
int bloqueActual = 0;
float xPos = 250;
float lastX = 250;
float lastY = 560;
String mensajeEstado = "Esperando sensor...";

// =========================================================================
// 4. SETUP Y DRAW
// =========================================================================
void setup() {
  size(1100, 600);
  frameRate(100);

  sismo = new Sismografo(2.0);

  // Cargar registros antiguos del archivo binario
  cargar_mediciones();
  if (mediciones_totales >= 10) {
    bloqueActual = (mediciones_totales / 10) - 1;
  }

  // Conectar al Arduino (puerto virtual creado con socat para Wokwi)
  String nombrePuerto = "/dev/ttyUSB10";
  try {
    puerto = new Serial(this, nombrePuerto, 115200);
    puerto.bufferUntil('\n');
    mensajeEstado = "Conectado: " + nombrePuerto;
  } catch (Exception e) {
    mensajeEstado = "Error al abrir " + nombrePuerto;
    println(e.getMessage());
  }

  ultimoSegundo = millis();
  background(15);
  dibujarCuadricula();
  dibujarPanelIzquierdo();
}

void draw() {
  controlarVentana10Segundos();

  if (modoVivo && hayDatoNuevo) {
    trazarOsciloscopio(aceleracionActual);
    hayDatoNuevo = false;
  }

  dibujarPanelIzquierdo();
}

// =========================================================================
// 5. RECEPCION SERIE Y GUARDADO AUTOMATICO CADA 10 SEGUNDOS
// =========================================================================
void serialEvent(Serial p) {
  String linea = p.readStringUntil('\n');
  if (linea == null) return;

  String[] partes = split(trim(linea), ',');
  if (partes.length == 3) {
    try {
      float rx = float(partes[0]);
      float ry = float(partes[1]);
      float rz = float(partes[2]);

      sismo.actualizarEjes(rx, ry, rz);
      aceleracionActual = sismo.calcularAceleracion();
      alertaActiva = sismo.hayMovimiento();

      synchronized (lockVentana) {
        if (aceleracionActual > maxEnEsteSegundo) {
          maxEnEsteSegundo = aceleracionActual;
        }
        if (alertaActiva) {
          huboMovimientoEn10s = true;
        }
      }

      // Enviar 'S' como maximo cada 250 ms para no saturar el buffer serie
      if (alertaActiva && puerto != null && (millis() - ultimoEnvioAlerta >= 250)) {
        puerto.write('S');
        ultimoEnvioAlerta = millis();
      }

      hayDatoNuevo = true;
    } catch (Exception e) {}
  }
}

String obtenerFechaHora() {
  return nf(day(), 2) + "/" + nf(month(), 2) + "/" + year() + " " +
         nf(hour(), 2) + ":" + nf(minute(), 2) + ":" + nf(second(), 2);
}

void controlarVentana10Segundos() {
  if (puerto == null) return;

  if (millis() - ultimoSegundo >= 1000) {
    ultimoSegundo = millis();

    float picoSegundo;
    synchronized (lockVentana) {
      picoSegundo = maxEnEsteSegundo;
      maxEnEsteSegundo = 0;
    }

    ventana10[indiceSegundo] = picoSegundo;
    indiceSegundo++;

    if (indiceSegundo == 10) {
      boolean guardarBloque;
      synchronized (lockVentana) {
        guardarBloque = huboMovimientoEn10s;
        huboMovimientoEn10s = false;
      }

      if (guardarBloque) {
        String fechaSismo = obtenerFechaHora();
        for (int i = 0; i < 10; i++) {
          Medicion m = new Medicion(fechaSismo, ventana10[i]);
          insertar_final(m);
        }
        subir_mediciones();
        bloqueActual = (mediciones_totales / 10) - 1;
        mensajeEstado = "Sismo guardado (10 datos)";
      } else {
        mensajeEstado = "10s en reposo (no guardado)";
      }

      indiceSegundo = 0;
    }
  }
}

// =========================================================================
// 6. LISTA ENLAZADA Y ARCHIVO BINARIO (Formato del parcial en C)
// =========================================================================
Nodo crear_nodo(Medicion m) {
  Nodo nuevo = new Nodo();
  nuevo.dato = m;
  nuevo.sig = null;
  return nuevo;
}

synchronized void insertar_final(Medicion m) {
  Nodo nuevo = crear_nodo(m);
  if (inicio == null) {
    inicio = nuevo;
    fin = nuevo;
  } else {
    fin.sig = nuevo;
    fin = nuevo;
  }
  mediciones_totales++;
}

synchronized void subir_mediciones() {
  if (inicio == null) return;

  DataOutputStream dos = null;
  try {
    dos = new DataOutputStream(new FileOutputStream(sketchPath(NOMBRE_ARCHIVO)));
    dos.writeInt(mediciones_totales); // Primero guardo la cantidad total

    Nodo aux = inicio;
    while (aux != null) {
      dos.writeUTF(aux.dato.fechaHora);
      dos.writeFloat(aux.dato.aceleracion);
      aux = aux.sig;
    }
  } catch (IOException e) {
    mensajeEstado = "Error al guardar";
  } finally {
    try { if (dos != null) dos.close(); } catch (IOException e) {}
  }
}

synchronized void cargar_mediciones() {
  File archivo = new File(sketchPath(NOMBRE_ARCHIVO));
  if (!archivo.exists()) return;

  liberar_lista();
  DataInputStream dis = null;
  try {
    dis = new DataInputStream(new FileInputStream(archivo));
    int total = dis.readInt(); // Leo la cantidad total escrita al principio

    for (int i = 0; i < total; i++) {
      String f = dis.readUTF();
      float a = dis.readFloat();
      insertar_final(new Medicion(f, a));
    }
  } catch (IOException e) {
    mensajeEstado = "Error al leer archivo";
  } finally {
    try { if (dis != null) dis.close(); } catch (IOException e) {}
  }
}

synchronized void liberar_lista() {
  inicio = null;
  fin = null;
  mediciones_totales = 0;
}

synchronized Medicion[] obtenerBloque(int numBloque) {
  Medicion[] bloque = new Medicion[10];
  Nodo aux = inicio;
  int saltar = numBloque * 10;

  for (int i = 0; i < saltar && aux != null; i++) {
    aux = aux.sig;
  }
  for (int j = 0; j < 10 && aux != null; j++) {
    bloque[j] = aux.dato;
    aux = aux.sig;
  }
  return bloque;
}

// =========================================================================
// 7. INTERFAZ GRAFICA (Grilla 5x5 y Panel Izquierdo)
// =========================================================================
void dibujarCuadricula() {
  noStroke();
  fill(15);
  rect(250, 0, width - 250, height);

  stroke(32);
  strokeWeight(1);
  for (int x = 250; x <= width; x += 10) line(x, 0, x, height);
  for (int y = 0; y <= height; y += 10) line(250, y, width, y);

  stroke(60);
  strokeWeight(1.5);
  for (int x = 250; x <= width; x += 50) line(x, 0, x, height);
  for (int y = 0; y <= height; y += 50) line(250, y, width, y);
}

void trazarOsciloscopio(float valor) {
  float yActual = map(constrain(valor, 0, 35), 0, 35, height - 40, 40);

  stroke(0, 255, 100);
  strokeWeight(2);
  if (xPos > 250) {
    line(lastX, lastY, xPos, yActual);
  }

  lastX = xPos;
  lastY = yActual;
  xPos += 2;

  if (xPos >= width) {
    xPos = 250;
    lastX = 250;
    dibujarCuadricula();
  }
}

void dibujarHistorialBloque() {
  dibujarCuadricula();
  int totalBloques = mediciones_totales / 10;
  if (totalBloques == 0) return;

  Medicion[] datos = obtenerBloque(bloqueActual);

  // Encabezado con fecha y hora arriba de la grafica
  if (datos[0] != null) {
    fill(255, 220, 100);
    textAlign(LEFT, TOP);
    textSize(14);
    text("Sismo registrado el: " + datos[0].fechaHora, 270, 15);
  }

  stroke(0, 200, 255);
  strokeWeight(2);
  noFill();
  beginShape();
  for (int i = 0; i < 10; i++) {
    if (datos[i] != null) {
      float px = map(i, 0, 9, 290, width - 40);
      float py = map(constrain(datos[i].aceleracion, 0, 35), 0, 35, height - 40, 50);
      vertex(px, py);
    }
  }
  endShape();

  fill(0, 200, 255);
  for (int i = 0; i < 10; i++) {
    if (datos[i] != null) {
      float px = map(i, 0, 9, 290, width - 40);
      float py = map(constrain(datos[i].aceleracion, 0, 35), 0, 35, height - 40, 50);
      ellipse(px, py, 8, 8);
    }
  }
}

void dibujarPanelIzquierdo() {
  noStroke();
  fill(25);
  rect(0, 0, 250, height);
  stroke(70);
  line(250, 0, 250, height);

  fill(240);
  textAlign(LEFT, TOP);
  textSize(20);
  text("SISMOGRAFO", 20, 18);

  textSize(12);
  fill(160);
  text(modoVivo ? "MODO: DATOS ACTUALES" : "MODO: HISTORIAL", 20, 46);

  if (modoVivo) {
    fill(alertaActiva ? color(255, 70, 70) : color(0, 230, 120));
    textSize(16);
    text(alertaActiva ? "ESTADO: MOVIMIENTO" : "ESTADO: REPOSO", 20, 85);

    fill(230);
    textSize(14);
    text("Aceleracion (m/s2):", 20, 130);
    textSize(26);
    text(nf(aceleracionActual, 1, 2), 20, 155);

    fill(160);
    textSize(12);
    text("Ciclo de guardado: " + str(indiceSegundo) + " / 10 s", 20, 205);
  } else {
    int totalBloques = mediciones_totales / 10;

    if (totalBloques == 0) {
      fill(160);
      textSize(13);
      text("Aun no hay registros guardados.", 20, 95);
    } else {
      Medicion[] datos = obtenerBloque(bloqueActual);

      fill(0, 200, 255);
      textSize(14);
      text("Registro " + str(bloqueActual + 1) + " de " + str(totalBloques), 20, 74);

      // Fecha y hora del sismo seleccionado
      if (datos[0] != null) {
        fill(255, 220, 100);
        textSize(12);
        text(datos[0].fechaHora, 20, 96);
      }

      // 10 valores del bloque seleccionado
      fill(220);
      textSize(13);
      for (int i = 0; i < 10; i++) {
        if (datos[i] != null) {
          text("Seg " + str(i + 1) + ":   " + nf(datos[i].aceleracion, 1, 2), 25, 122 + i * 22);
        }
      }

      dibujarBoton(20, 365, 98, 34, "< Anterior", false);
      dibujarBoton(132, 365, 98, 34, "Siguiente >", false);
    }
  }

  dibujarBoton(20, 430, 210, 44, "Datos Actuales", modoVivo);
  dibujarBoton(20, 488, 210, 44, "Historial", !modoVivo);

  fill(160);
  textSize(11);
  textAlign(LEFT, TOP);
  text(mensajeEstado, 20, 555);
}

void dibujarBoton(int x, int y, int w, int h, String etiqueta, boolean activo) {
  stroke(110);
  strokeWeight(1);
  fill(activo ? color(40, 120, 180) : color(50));
  rect(x, y, w, h, 6);

  fill(255);
  textAlign(CENTER, CENTER);
  textSize(13);
  text(etiqueta, x + w / 2, y + h / 2);
}

void mousePressed() {
  if (mouseX >= 20 && mouseX <= 230 && mouseY >= 430 && mouseY <= 474) {
    modoVivo = true;
    xPos = 250;
    lastX = 250;
    dibujarCuadricula();
  }
  else if (mouseX >= 20 && mouseX <= 230 && mouseY >= 488 && mouseY <= 532) {
    modoVivo = false;
    int totalBloques = mediciones_totales / 10;
    if (totalBloques > 0) {
      bloqueActual = totalBloques - 1;
    }
    dibujarHistorialBloque();
  }
  else if (!modoVivo && mouseY >= 365 && mouseY <= 399) {
    int totalBloques = mediciones_totales / 10;
    if (mouseX >= 20 && mouseX <= 118 && bloqueActual > 0) {
      bloqueActual--;
      dibujarHistorialBloque();
    } else if (mouseX >= 132 && mouseX <= 230 && bloqueActual < totalBloques - 1) {
      bloqueActual++;
      dibujarHistorialBloque();
    }
  }
}
