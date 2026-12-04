# 🎱 8 Ball Pool 2D

Juego de billar **8-ball** para dos jugadores locales, escrito en **GDScript** con **Godot 4.7** y exportado a **Web** y **Windows**. Todo el arte (mesa, bolas, taco, interfaz) y los efectos se generan por código: el proyecto no usa imágenes, fuentes ni audios externos.

**[▶ Jugar en el navegador](https://brandon161-arch.github.io/juego-2-d-8-ball-pool/)** ·
**[⬇ Descargar para Windows](descargar/8-ball-pool-2d-windows.zip)** ·
**[⬇ Descargar versión web](descargar/8-ball-pool-2d-web.zip)** ·
**[💻 Código fuente](https://github.com/Brandon161-arch/juego-2-d-8-ball-pool)**

![Captura del juego](captura.jpg)

---

## Índice

- [Cómo jugar](#cómo-jugar)
- [Reglas](#reglas)
- [Física y efecto](#física-y-efecto)
- [Gráficos y rendimiento](#gráficos-y-rendimiento)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Desarrollo](#desarrollo)
- [Exportar a Web](#exportar-a-web)
- [Publicar en GitHub Pages](#publicar-en-github-pages)
- [Descarga](#descarga)

---

## Cómo jugar

| Acción | Ratón / teclado | Táctil |
| --- | --- | --- |
| Apuntar | Mueve el mouse hacia donde quieres tirar | Arrastra el dedo |
| Cargar fuerza | Mantén el clic izquierdo y arrastra **hacia atrás** | Mantén y arrastra hacia atrás |
| Tirar | Suelta el clic | Levanta el dedo |
| Barra de fuerza | Haz clic y arrastra sobre la barra lateral | Toca la barra lateral |
| Efecto | Arrastra el punto dentro del selector circular | Igual |
| Ajuste fino | Mantén **Shift** mientras apuntas | Mantén un segundo dedo en pantalla |
| Cancelar el tiro | Clic derecho o **Esc** | — |
| Colocar la bola blanca (tras falta) | Clic en una zona libre | Toca una zona libre |
| Nueva partida | **R** o el botón «Nueva partida» | Botón «Nueva partida» |

La guía de apuntado muestra la línea de tiro, el círculo fantasma donde chocará la blanca y una flecha con la dirección de la bola objetivo. La guía desaparece al disparar.

---

## Reglas

Partida de **dos jugadores en el mismo dispositivo**, por turnos.

- La mesa empieza **abierta**: el primer grupo que se emboca (lisas 1–7 o rayadas 9–15) se asigna a quien lo mete; el rival recibe el otro.
- Si embocas una bola de tu grupo, **repites turno**.
- **Faltas**: meter la bola blanca, no tocar ninguna bola o golpear primero una bola del grupo rival. Tras una falta, el rival coloca la blanca donde quiera.
- **Ganas** si metes la 8 negra después de limpiar todo tu grupo.
- **Pierdes** si metes la 8 antes de tiempo o junto con la bola blanca.
- Si la 8 entra en el saque, se vuelve a colocar la mesa y repite el mismo jugador.

---

## Física y efecto

La simulación es propia (sin `RigidBody2D`), a **120 Hz** con **6 subpasos** por frame y delta limitado para evitar saltos.

- Cada bola tiene velocidad lineal `v` y velocidad angular `w`.
- Al golpear, la bola **desliza** con fricción cinética alta hasta que `v = w · r`; después entra en **rodadura pura** con una resistencia muy baja, por lo que rueda largo y se detiene suavemente.
- Restitución bola-bola ≈ **0.96** con transferencia leve de spin y fricción tangencial.
- Restitución contra banda ≈ **0.82** con pérdida tangencial y cambio de spin.
- El **efecto** aplicado en el selector modifica el spin inicial: arriba topspin (sigue de largo), abajo backspin (retrocede tras el impacto), lados efecto lateral (curva). El spin se transfiere en los choques y se disipa con el tiempo.
- Las bolas se **duermen** por debajo de un umbral de velocidad.

La rotación visual es coherente: el shader de esfera rota la textura con la matriz de spin acumulada, así que el número y la franja giran como una bola real.

---

## Gráficos y rendimiento

- Renderer **Compatibility** (GL Compatibility), **sin threads** en la exportación Web.
- Resolución **1280×720**, estiramiento `canvas_items` y aspecto `keep`.
- **VSync** activado y física a 120 Hz.
- Mesa completa y bolas **pre-renderizadas una sola vez** en `_ready()` (texturas generadas con `Image`), con mipmaps y filtro lineal.
- Las bolas son `Sprite2D` con un shader `canvas_item` que mapea la textura sobre una esfera, con luz difusa y brillo especular.
- `queue_redraw()` se usa solo al cambiar la guía, el taco, la barra de fuerza o la interfaz; nada se redibuja cada frame por defecto.
- Efectos ligeros: partículas al embocar, pulso al impactar y animación de caída en la tronera.
- Sonido generado por código (`AudioStreamWAV`) para golpes, bandas y troneras.

---

## Estructura del proyecto

```text
.
├── main.tscn                 Escena principal (un Node2D)
├── main.gd                   Juego completo: física, reglas, render y UI
├── project.godot             Configuración de Godot (Compatibility, 120 Hz)
├── export_presets.cfg        Preset «Web» sin threads
├── build/                    Exportación web jugable (index.html + wasm + pck)
├── dist/windows/             Exportación de Windows (no versionada)
├── descargar/                ZIP de Windows y de la versión web
├── index.html                Página de presentación con Jugar / Descargar
├── captura.jpg               Captura usada solo en la documentación
└── README.md                 Este documento
```

---

## Desarrollo

Probado con **Godot 4.7.2**.

```bash
# Abrir el editor
godot --path .

# Ejecutar directamente
godot --path . --quit-after 0
```

Con la ruta de Windows del entorno de desarrollo:

```powershell
& "C:\Users\duart\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe" --path .
```

El proyecto no tiene assets externos, así que no hace falta importar nada: basta con abrir `main.tscn` y pulsar **F5**.

---

## Exportar a Web y Windows

### Web

```powershell
# Crear la carpeta de salida si no existe
New-Item -ItemType Directory -Force build | Out-Null

# Exportación headless
& "C:\Users\duart\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe" `
  --headless --path . --export-release "Web" "build/index.html"
```

El preset `Web` está configurado con `variant/thread_support=false`, por lo que funciona en itch.io y GitHub Pages sin cabeceras especiales.

### Windows

```powershell
New-Item -ItemType Directory -Force dist\windows | Out-Null

& "C:\Users\duart\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe" `
  --headless --path . --export-release "Windows Desktop" "dist/windows/8BallPool2D.exe"
```

El preset `Windows Desktop` usa `binary_format/embed_pck=true`, así que genera un **único `.exe` autónomo** para Windows 10/11 de 64 bits. Después se comprime junto al `LEEME.txt` en `descargar/8-ball-pool-2d-windows.zip`.

> El ejecutable no está firmado digitalmente. Windows puede mostrar SmartScreen la primera vez: **Más información → Ejecutar de todas formas**.

### Probar localmente

```powershell
python -m http.server 8000 --directory build
```

Abre <http://localhost:8000>. No abras `index.html` con doble clic: los navegadores bloquean WebAssembly y `.pck` sobre `file://`.

---

## Publicar en GitHub Pages

El sitio ya está preparado en la **raíz del repositorio**:

- `index.html` → página de documentación con los botones **Jugar** y **Descargar**.
- `build/index.html` → juego web.
- `descargar/8-ball-pool-2d-web.zip` → versión descargable.

Para activarlo:

1. Entra en **Settings → Pages** del repositorio.
2. En *Build and deployment*, elige **Deploy from a branch**.
3. Branch: **`main`** · Folder: **`/ (root)`** · **Save**.
4. Espera 1–2 minutos. El sitio quedará en:

   **https://brandon161-arch.github.io/juego-2-d-8-ball-pool/**

La página de inicio usa rutas relativas (`build/` y `descargar/`), así que funciona igual en Pages y en un servidor local.

---

## Descarga

| Versión | Archivo | Tamaño | Cómo se usa |
| --- | --- | --- | --- |
| **Windows 10/11 · 64 bits** | [8-ball-pool-2d-windows.zip](descargar/8-ball-pool-2d-windows.zip) | ~36 MB | Descomprimir y ejecutar `8BallPool2D.exe`. |
| **Web** | [8-ball-pool-2d-web.zip](descargar/8-ball-pool-2d-web.zip) | ~10 MB | Descomprimir y servir con un servidor estático. |

### Windows

1. Descomprime el ZIP.
2. Ejecuta `8BallPool2D.exe`.
3. Si aparece SmartScreen: **Más información → Ejecutar de todas formas**.

No requiere instalación ni dependencias.

### Web

1. Descomprime el ZIP.
2. Abre una terminal dentro de la carpeta.
3. Ejecuta:

   ```bash
   python -m http.server 8000
   ```

4. Abre <http://localhost:8000>.

No abras `index.html` con doble clic: los navegadores bloquean WebAssembly y `.pck` sobre `file://`.

También puedes descargar el **proyecto completo** desde GitHub con **Code → Download ZIP** y abrirlo con Godot 4.7.

---

Hecho con **Godot 4.7** y GDScript. Sin assets externos.
