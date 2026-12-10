# Obsidian portable + Cerebro

Sistema de notas local con Obsidian que se abre desde un USB en Linux, Windows y macOS sin instalar nada, con un panel de inicio propio (**Cerebro**: universo 3D de las notas, diario y asistente local) y reglas para que los agentes de IA de Claude Code escriban y ordenen las notas solos. Todo documentado como un informe científico, para que cualquiera pueda replicarlo.

![Universo 3D de Cerebro: cada punto es una nota y las líneas son sus enlaces](docs/universo.gif)

**[Leer el informe completo](docs/informe.md)** · [versión web](https://USUARIO.github.io/obsidian-portable-cerebro/)

## Qué hay aquí

| Carpeta | Contenido |
|---|---|
| [`docs/`](docs/) | El informe (introducción, materiales, métodos, resultados y discusión), sus figuras y la versión HTML |
| [`lanzadores/`](lanzadores/) | `Obsidian.sh` (Linux), `Obsidian.command` (macOS) y `Obsidian.bat` (Windows) para usar Obsidian desde un USB exFAT |
| [`cerebro/`](cerebro/) | El plugin Cerebro: `main.js`, `styles.css` y `manifest.json`, sin dependencias ni compilación |
| [`agentes/`](agentes/) | Reglas para que Claude Code escriba en el vault con orden |
| [`scripts/`](scripts/) | `buscar-datos-privados.sh`: comprueba que un vault no tiene correos, IP, IDs ni contraseñas antes de enseñarlo |
| [`plantilla-vault/`](plantilla-vault/) | `Inicio.md` y una nota de privacidad para empezar |

## Empezar en 3 pasos

1. Descarga Obsidian 1.15.1 desde las [versiones oficiales](https://github.com/obsidianmd/obsidian-releases/releases) y comprueba la suma SHA-256 que da el informe (apartado 2). Obsidian no se incluye en este repositorio.
2. Copia el lanzador de tu sistema junto a Obsidian en el USB, siguiendo el apartado 3.3 del informe.
3. Copia la carpeta `cerebro/` en `<tu vault>/.obsidian/plugins/cerebro/` y actívalo en Ajustes, Complementos de la comunidad.

## Estado

| Parte | Estado |
|---|---|
| Lanzador de Linux | Probado |
| Lanzadores de Windows y macOS | Preparados, sin probar en equipos reales |
| Cerebro en Obsidian 1.15.1 (Linux) | Probado: 11 secciones sin errores |
| Correo IMAP en Cerebro | Sin probar contra un servidor real |

El detalle de cada prueba está en el apartado 4 del informe.

## Capturas

| Inicio | IA |
|---|---|
| ![Inicio de Cerebro](docs/figuras/obsidian-inicio.png) | ![Sección IA de Cerebro](docs/figuras/obsidian-ia.png) |

Las tareas, la agenda y los títulos de las pestañas están difuminados a propósito.

## Créditos

El aspecto visual de la versión 4 del panel imita el de una aplicación mostrada en un vídeo de TikTok de @eight.aesthetics. El código se escribió desde cero. Obsidian es software de terceros y este proyecto no está afiliado a él.

## Licencia

Código y documentación bajo licencia [MIT](LICENSE).

---

## English summary

A local-only Obsidian setup that runs from a USB stick on Linux, Windows and macOS without installing anything. It includes **Cerebro**, a dependency-free Obsidian plugin with a 3D "universe" of your notes, a mood journal and an offline assistant, plus rules that let Claude Code agents write and file notes consistently. The launchers work around exFAT's lack of symlinks, which Chromium needs, by running Obsidian on a temporary copy of its data folder. A privacy procedure and script keep personal data out of the vault. Everything is written up as a replicable report in Spanish: [docs/informe.md](docs/informe.md).
