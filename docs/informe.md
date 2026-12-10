# Sistema de notas local y portable con Obsidian, un panel propio y escritura automática por agentes de IA

**Fecha:** 2026-12-10 · **Versión del informe:** 1.0 · **Autor:** Autor

## Resumen
Se describe un sistema de notas personal basado en Obsidian que cumple cuatro requisitos: los archivos están solo en local (sin nube), se puede abrir desde un USB en Linux, Windows y macOS sin instalar nada, tiene un panel de inicio propio (plugin "Cerebro") con un grafo 3D de las notas, y los agentes de IA de Claude Code escriben y ordenan las notas siguiendo unas reglas fijas. El método combina Obsidian 1.15.1 empaquetado en modo portable, unos lanzadores que sortean la falta de enlaces simbólicos en exFAT, un plugin en JavaScript de 1.576 líneas sin dependencias y un archivo de reglas (`CLAUDE.md`) que fija dónde y cómo se escribe cada nota. Además se aplicó un procedimiento para quitar del vault los datos privados. Resultado: el vault de 39 notas y 183 enlaces se abre desde el USB en Linux, el plugin carga sus 11 secciones sin errores y la búsqueda de datos privados da cero coincidencias. Limitaciones: la versión portable no se probó en Windows ni en macOS, la copia del USB no se sincroniza sola y el USB no está cifrado.

**Palabras clave:** Obsidian, gestión del conocimiento, aplicación portable, exFAT, plugin, Claude Code, privacidad.

## 1. Introducción
Un vault de Obsidian es una carpeta de archivos Markdown. Eso lo hace fácil de copiar y de leer con cualquier editor, pero deja abiertas tres cuestiones:

- **Dónde viven las notas.** Los servicios de sincronización (Obsidian Sync, iCloud, Syncthing, Nextcloud) resuelven el acceso desde varios equipos a cambio de depender de un tercero o de una configuración que falla en iPhone. Aquí se prefirió no sincronizar y llevar el vault en un USB.
- **Cómo usarlo en un ordenador ajeno.** Obsidian es una aplicación Electron (Chromium) que guarda su configuración en la carpeta del usuario. Para no dejar rastro hay que redirigir esa carpeta al USB, y exFAT, el único sistema de archivos que leen y escriben los tres sistemas operativos sin controladores, no admite enlaces simbólicos, que Chromium necesita.
- **Quién mantiene el orden.** Si un asistente de IA escribe notas (informes, resúmenes, pendientes), sin reglas acaba creando duplicados, carpetas sueltas o notas con datos sensibles.

**Objetivo.** Montar un vault local, portable en Linux, Windows y macOS, con un panel de inicio propio, que los agentes de IA mantengan con reglas explícitas y que no contenga datos privados, de forma que se pueda enseñar o copiar.

**Créditos de diseño.** El aspecto visual de la versión 4 del panel imita el de una aplicación mostrada en un vídeo de TikTok de @eight.aesthetics. El código se escribió desde cero; las ideas técnicas (universo 3D, correo IMAP de solo lectura, secretos en el llavero del sistema, lanzadores para exFAT) son propias.

## 2. Materiales

| Elemento | Versión / modelo | Uso |
|---|---|---|
| Equipo principal | PC con Debian GNU/Linux 13 (trixie), kernel 6.12 | Montaje y pruebas |
| Obsidian | 1.15.1 (AppImage, `.exe` NSIS y `.dmg` oficiales) | Editor del vault |
| Memoria USB | 64 GB, formateada en exFAT | Soporte portable |
| 7-Zip | 25.01 | Extraer la versión de Windows del instalador |
| rsync | 3.5.0 | Copiar la configuración entre el USB y una carpeta temporal |
| Node.js | 22.23 | Pruebas por el protocolo de depuración de Chromium |
| Claude Code | 2.1.332 | Agentes que escriben las notas |
| Open-Meteo | API pública sin clave | Tiempo en el panel |

Requisitos previos: manejo básico de la terminal, unos 1,5 GB libres en el USB (las tres versiones de Obsidian ocupan cerca de 900 MB) y, para la parte de agentes, una cuenta de Claude.

Sumas SHA-256 de los archivos descargados de la página oficial de versiones [1]:

| Archivo | SHA-256 |
|---|---|
| `Obsidian-1.15.1.AppImage` | `515ff49bb263d08841069adc46002dae94562e5041fb7762b3a1dcb7be10a51a` |
| `Obsidian-1.15.1.exe` | `218c7d30acc065355ce94719dd996d5e2a2347cde3811ea5dc29380583f02b58` |
| `Obsidian-1.15.1.dmg` | `e05c7e3e2262b14c965bb246dcb74a30fc9098bd669e42957c4d9f788d04fdf4` |

## 3. Métodos

### 3.1 Estructura y reglas del vault
Se crea una carpeta `Notas` con una subcarpeta por tema (`Homelab/`, `Proyectos/<nombre>/`, `Estudios/`, `AgenticOS/`, `Informes/`…) y una nota índice `Inicio.md` que enlaza a todas las demás con la sintaxis `[[Nombre de nota]]`. Se fija una sola nota por asunto: si ya existe, se actualiza.

Comprobación: en Obsidian, la vista de grafo muestra `Inicio` conectada con todas las carpetas y no hay notas sueltas.

### 3.2 Reglas para los agentes de IA
Claude Code lee al empezar cada sesión el archivo `~/.claude/CLAUDE.md`. Se añade este bloque (Material S3), cambiando la ruta del vault:

```markdown
# Notas en Obsidian
Todas las anotaciones van al vault de Obsidian `~/Notas` (Markdown, solo local; sin sincronización en la nube): informes, resúmenes, documentación, decisiones, guías y pendientes. No las dejes solo en el chat ni en carpetas temporales.
- Una carpeta por tema. Si la nota ya existe, actualízala en vez de duplicarla.
- Enlaza con `[[Nombre de nota]]` y añade la nota nueva a `Inicio.md`.
- Nunca guardes secretos (contraseñas, tokens, claves) en el vault.
- Tampoco datos privados: usa marcadores (`midominio.example`, `192.168.0.X`, `usuario`, `correo@ejemplo.com`).
- El código de un proyecto va en su repositorio; en el vault solo su documentación.
```

Se usa un archivo de reglas y no instrucciones en cada conversación porque así el comportamiento es el mismo en todas las sesiones y en todos los agentes.

Comprobación: se pide al asistente "documenta X" y se verifica que crea o actualiza la nota en la carpeta del tema y añade el enlace en `Inicio.md`.

### 3.3 Obsidian portable en el USB
Estructura final en el USB:

```text
Obsidian portable/
├── LEEME.txt
├── Notas/                      copia del vault
├── Linux/   Obsidian-1.15.1.AppImage, Obsidian.sh, datos/, Guía Linux.html
├── Windows/ Obsidian/ (app extraída), Obsidian.bat, datos/, Guía Windows.html
└── Mac/     Obsidian-1.15.1.dmg, Obsidian.command, datos/, Guía Mac.html
```

**Paso 1. Descargar y verificar.** Se descargan los tres archivos de [1] y se comprueba cada suma:

```bash
sha256sum Obsidian-1.15.1.AppImage Obsidian-1.15.1.exe Obsidian-1.15.1.dmg
```

Resultado esperado: las sumas de la tabla del apartado 2.

**Paso 2. Extraer la versión de Windows sin instalarla.** El `.exe` es un instalador NSIS que contiene la aplicación comprimida en `$PLUGINSDIR/app-64.7z`:

```bash
7z e Obsidian-1.15.1.exe '$PLUGINSDIR/app-64.7z' -o./tmp
7z x ./tmp/app-64.7z -o"Obsidian portable/Windows/Obsidian"
```

Resultado esperado: `Windows/Obsidian/Obsidian.exe` y unos 384 MB de archivos.

**Paso 3. Lanzador de Windows** (`Windows/Obsidian.bat`, Material S1). Windows no necesita enlaces simbólicos en la carpeta de datos, así que Obsidian puede trabajar directamente sobre el USB:

```bat
@echo off
start "" "%~dp0Obsidian\Obsidian.exe" --user-data-dir="%~dp0datos"
```

**Paso 4. Lanzadores de Linux y macOS.** En Linux y macOS, Chromium crea en su carpeta de datos un enlace simbólico `SingletonLock` para impedir dos instancias. En exFAT no se puede crear y Obsidian se cierra al arrancar. Solución: copiar `datos/` a una carpeta temporal del ordenador, arrancar Obsidian con ella y devolver los cambios al cerrar. Lanzador de Linux (`Linux/Obsidian.sh`, Material S1):

```bash
#!/usr/bin/env bash
D="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"
mkdir -p "$D/datos"
rsync -rt --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$D/datos/" "$T/"
"$D/Obsidian-1.15.1.AppImage" --user-data-dir="$T" "$@"
rsync -rt --delete --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$T/" "$D/datos/"
rm -rf "$T"
```

Las exclusiones evitan copiar cachés (cientos de MB que se regeneran solas) y el propio candado. El de macOS (`Mac/Obsidian.command`) es igual, pero antes monta el `.dmg` en solo lectura con `hdiutil attach -nobrowse -readonly` y arranca `Obsidian.app/Contents/MacOS/Obsidian`. Se usa el `.dmg` y no la `.app` porque una `.app` contiene enlaces simbólicos que exFAT tampoco admite.

```bash
chmod +x "Obsidian portable/Linux/Obsidian.sh" "Obsidian portable/Mac/Obsidian.command"
```

**Paso 5. Copiar el vault.**

```bash
rsync -rt --delete --checksum ~/Notas/ "/media/<usuario>/<USB>/Obsidian portable/Notas/"
```

Comprobación de los pasos 3-5: se ejecuta el lanzador, se elige "Abrir carpeta como vault" con `Notas` del USB y, al cerrar, `datos/` del USB contiene la configuración y el ordenador no conserva nada en `~/.config/obsidian`.

### 3.4 Plugin "Cerebro": panel de inicio propio
Cerebro es un plugin de comunidad de Obsidian escrito a mano (Material S2): `main.js` de 1.576 líneas en CommonJS, `styles.css` de 392 líneas y `manifest.json`. No usa dependencias ni compilación. Se copia en `<vault>/.obsidian/plugins/cerebro/` y se activa en Ajustes, Complementos de la comunidad (hay que desactivar antes el modo restringido). Al viajar dentro del vault, funciona igual desde el USB.

Arquitectura:
- Una sola vista (`ItemView` de tipo `cerebro-view`) a pantalla completa con barra lateral y 11 secciones: Inicio, Notas, Universo, Cerebro, A medida, Conexiones, IA, Diario, Hoy, Buscar y Preguntar. La función `go(sección)` cambia de sección sin recargar.
- **Universo:** nube 3D de unas 6.000 partículas dibujada en `<canvas>` 2D con proyección en perspectiva propia. Cada nota es un punto coloreado según su carpeta de primer nivel y los enlaces de Obsidian (`metadataCache.resolvedLinks`) se dibujan como líneas. Hay 8 figuras (cerebro, galaxia, nebulosa, supernova, esfera, cinta, árbol y átomo) que se transforman entre sí interpolando posiciones.
- **IA:** asistente local sin API. Reconoce intenciones con expresiones regulares (abrir el diario, crear una nota, abrir una nota, tiempo, correo, música, calendario, tareas de hoy) y, si no reconoce la orden, busca en las notas. Responde en voz con `speechSynthesis` en español.
- **Diario:** ánimo, emociones e influencias guardados en el frontmatter de `Diario/AAAA-MM-DD.md`, con racha y gráficas de 30 días.
- **Conexiones:** tiempo con Open-Meteo [3], correo IMAP de solo lectura con el módulo `tls` de Node (`EXAMINE`, `SEARCH UNSEEN` y `FETCH BODY.PEEK`, que no marcan nada como leído), calendario por enlace iCal (interpreta `TZID` y `RRULE`) y control del reproductor con `playerctl` (solo Linux).
- **Secretos:** las contraseñas de correo y los enlaces iCal se guardan con `app.secretStorage` de Obsidian, cifrados en el llavero del sistema, y nunca en `data.json` ni en el vault.
- **Estilo:** fondo negro, paneles con efecto cristal (`backdrop-filter: blur(24px) saturate(140%)`).

Comprobación automatizada. Se arranca Obsidian con el puerto de depuración de Chromium y se controla con el protocolo CDP desde Node (WebSocket nativo):

```bash
./Obsidian-1.15.1.AppImage --remote-debugging-port=9333
```

```js
// Recargar el plugin y recorrer las secciones desde la consola de la página app://obsidian.md
await app.plugins.disablePlugin('cerebro'); await app.plugins.enablePlugin('cerebro');
const v = app.workspace.getLeavesOfType('cerebro-view')[0].view;
for (const s of ['home','notes','universe','brain','custom','connections','ai','journal','today','search','ask']) v.go(s);
```

Resultado esperado: cada sección se dibuja, sin errores en la consola ni iconos vacíos. Las capturas del apartado 4 se tomaron con `Page.captureScreenshot`.

### 3.5 Procedimiento de privacidad
Antes de enseñar o copiar el vault:

1. **Copia completa, fuera del vault y solo legible por el propietario:**
   ```bash
   mkdir -p ~/.local/share/notas-privado && chmod 700 ~/.local/share/notas-privado
   tar -czf ~/.local/share/notas-privado/vault-original-$(date +%Y%m%d).tar.gz -C ~ Notas
   ```
2. **Búsqueda** de correos, IP, dominios, usuario, nombre, identificadores largos, teléfonos y palabras como `password` o `token`, en texto y en binarios (Material S4).
3. **Sustitución** por marcadores fijos: `midominio.example`, `192.168.0.X`, `usuario`, `correo@ejemplo.com`, `ID-DEL-TUNEL`. Las redes por defecto (`127.0.0.1`, `172.17.0.1`, `10.8.0.0/24`) se dejan porque no identifican a nadie.
4. **Archivos que necesitan los valores reales** para funcionar (scripts, copias de configuración, código) se sacan del vault a una carpeta privada y la nota indica dónde están.
5. **Revisión de capturas, metadatos y configuración de plugins:** saludos con el nombre, ubicación del tiempo, etiquetas de volumen.

Comprobación: la búsqueda del paso 2 repetida al final no devuelve nada.

## 4. Resultados

| Prueba | Resultado | Estado |
|---|---|---|
| Lanzador de Linux desde el USB (exFAT) | Abre el vault y guarda la configuración en `datos/` | Superada |
| Lanzador de Windows | Preparado, sin ejecutar en un Windows real | No probada |
| Lanzador de macOS | Preparado, sin ejecutar en un Mac real | No probada |
| Cerebro: 11 secciones en Obsidian 1.15.1 (Linux) | Todas se dibujan, sin errores de consola | Superada |
| Cerebro: universo con el vault real | 39 notas y 183 enlaces en 6 carpetas | Superada |
| Cerebro: secretos fuera del vault | `data.json` sin contraseñas ni enlaces iCal | Superada |
| Cerebro: correo IMAP contra un servidor real | Sin cuenta configurada | No probada |
| Cerebro: dictado por voz | `webkitSpeechRecognition` no está disponible en Electron | Fallida |
| Reglas de los agentes | Las notas nuevas aparecen en su carpeta y enlazadas desde `Inicio` | Superada |
| Privacidad: búsqueda final en el vault | 0 coincidencias de dominio, IP, usuario, nombre, correos e IDs | Superada |

![Figura 1. Vista Inicio de Cerebro](figuras/obsidian-inicio.png)

*Figura 1. Inicio de Cerebro: barra lateral con las secciones y las carpetas del vault, notas recientes y tareas pendientes leídas de `Inicio.md`. Las tareas y los títulos de las pestañas están difuminados a propósito.*

![Figura 2. Universo 3D](figuras/obsidian-universo.png)

*Figura 2. Universo: cada punto brillante es una nota, coloreada por carpeta; las líneas son los enlaces entre notas.*

![Figura 3. Sección IA](figuras/obsidian-ia.png)

*Figura 3. Sección IA: orbe de partículas con satélites (recordatorios, calendario) y widget del tiempo (ciudad por defecto del plugin). La agenda está difuminada. El asistente funciona sin conexión a ningún modelo.*

![Figura 4. Diario](figuras/obsidian-diario.png)

*Figura 4. Diario: registro de ánimo, emociones e influencias, guardado en el frontmatter de la nota del día.*

## 5. Discusión

### Problemas encontrados

| Síntoma | Causa | Solución |
|---|---|---|
| Obsidian se cierra solo al arrancar desde el USB en Linux | Chromium no puede crear el enlace simbólico `SingletonLock` en exFAT | Lanzador que usa una copia temporal de `datos/` (3.3, paso 4) |
| La `.app` de macOS no se puede copiar al USB | Contiene enlaces simbólicos | Llevar el `.dmg` y montarlo en solo lectura |
| Los botones del plugin se ven con el estilo gris de Obsidian | La regla `button:not(.clickable-icon)` de Obsidian es más específica | Selectores con más especificidad en `styles.css` |
| Las animaciones se congelan | Chromium frena el dibujo cuando la ventana no está activa | Se acepta; al volver a la ventana continúan |
| Al ocultar el nombre, el plugin lo volvía a escribir | El plugin abierto guardaba sus ajustes en memoria sobre `data.json` | Cambiar el ajuste desde el propio plugin y guardar |
| La sincronización en la nube daba conflictos y dudas | Varios equipos y un iPhone con reglas distintas | Se descartó: el vault es local y se copia al USB |

### Limitaciones
- La copia del USB no se sincroniza: si se edita fuera, hay que copiar los cambios de vuelta a mano.
- El USB no está cifrado. El vault ya no tiene datos privados, pero sigue describiendo la infraestructura personal.
- El control de música depende de `playerctl` y solo funciona en Linux.
- No se midió el consumo de CPU del universo 3D en equipos modestos.

### Alternativas descartadas
- **Obsidian Sync** (de pago): la opción más fiable si se usan varios equipos a diario.
- **iCloud Drive:** buena si el equipo principal es un Mac y el móvil un iPhone.
- **Syncthing:** no tiene cliente oficial en iPhone.
- **Plugins de comunidad de terceros para el panel:** se prefirió un plugin propio y sin dependencias para controlar qué datos lee y guarda.

### Trabajo futuro
- Probar los lanzadores en Windows 11 y macOS y medir el tiempo de arranque.
- Cifrar el USB (VeraCrypt) o al menos la carpeta `Notas/`.
- Conectar la barra del asistente con Claude Code para dar órdenes en lenguaje natural.
- Sustituir `playerctl` por AppleScript en macOS.

## 6. Conclusiones
1. Un vault de Obsidian puede llevarse en un USB exFAT y abrirse en Linux sin dejar rastro, con un lanzador de diez líneas que evita el problema de los enlaces simbólicos.
2. Un plugin propio de unas 2.000 líneas, sin dependencias, basta para tener un panel de inicio con grafo 3D, diario y asistente local, y viaja dentro del vault.
3. Un archivo de reglas para los agentes de IA mantiene el vault ordenado (una nota por asunto, índice al día) sin intervención manual.
4. La privacidad se consigue con marcadores fijos y sacando del vault los archivos con valores reales, comprobándolo con una búsqueda automática.

## Referencias
1. Obsidian. Versiones oficiales (obsidian-releases), v1.15.1. https://github.com/obsidianmd/obsidian-releases/releases. Consultado 2026-12-09.
2. Obsidian. Documentación para desarrolladores de plugins. https://docs.obsidian.md. Consultado 2026-12-10.
3. Open-Meteo. API de previsión meteorológica. https://open-meteo.com/en/docs. Consultado 2026-12-10.
4. Chrome DevTools Protocol. https://chromedevtools.github.io/devtools-protocol/. Consultado 2026-12-10.
5. Anthropic. Claude Code, memoria y archivos `CLAUDE.md`. https://code.claude.com/docs. Consultado 2026-12-10.

## Material suplementario
- **S1.** [`lanzadores/`](../lanzadores/): `Obsidian.sh` (Linux), `Obsidian.command` (macOS), `Obsidian.bat` (Windows).
- **S2.** [`cerebro/`](../cerebro/): `main.js`, `styles.css` y `manifest.json` del plugin, versión 4.1.0.
- **S3.** [`agentes/CLAUDE-notas.md`](../agentes/CLAUDE-notas.md): bloque de reglas para Claude Code.
- **S4.** [`scripts/buscar-datos-privados.sh`](../scripts/buscar-datos-privados.sh): búsqueda de datos privados en un vault.
- **S5.** [`plantilla-vault/`](../plantilla-vault/): `Inicio.md` y `Privacidad del vault.md` de ejemplo.

