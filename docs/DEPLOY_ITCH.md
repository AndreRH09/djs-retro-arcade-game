# Publicar DSJRetro en itch.io

**Página del juego:** https://min4to0.itch.io/dsjretro (creada como *Draft*; cambia la visibilidad en *Edit game → Visibility & access*).
**Cuestionario GUESS-18:** https://forms.gle/vRHnyALQ6qtrHk1D7

## 1. Generar los archivos

Desde la raíz del proyecto:

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
```

El script deja en `builds/itch/` (carpeta que no se sube a git):

| Archivo | Qué es | Tamaño aprox. |
| --- | --- | --- |
| `DSJRetro-web.zip` | Versión para jugar en el navegador (`index.html` en la raíz) | 11 MB |
| `DSJRetro-windows.zip` | `DSJRetro.exe`, se ejecuta sin instalar | 38 MB |

Requisito: Godot 4.7.2 con sus *export templates* instaladas en
`%APPDATA%\Godot\export_templates\4.7.2.stable\`. Si faltan, ábrelas desde el editor: **Editor → Manage Export Templates → Download and Install**.

## 2. Crear la página en itch.io

1. Inicia sesión en itch.io y entra a **Dashboard → Create new project**.
2. Completa los campos principales:

   | Campo | Valor |
   | --- | --- |
   | Title | DSJRetro |
   | Project URL | por ejemplo, `dsjretro` |
   | Short description | Fútbol arcade 6 contra 6 con clubes de la Liga 1 |
   | Classification | Games |
   | Kind of project | **HTML** |
   | Pricing | No payments |

3. En **Uploads**, sube los dos archivos:
   - `DSJRetro-web.zip`: marca **This file will be played in the browser**.
   - `DSJRetro-windows.zip`: marca la plataforma **Windows**.
4. En **Embed options**:

   | Opción | Valor |
   | --- | --- |
   | Viewport dimensions | **1120 × 720**, la resolución del juego (280 × 180) multiplicada por 4 |
   | Mobile friendly | No (el juego necesita teclado) |
   | Fullscreen button | Activado |
   | Automatically start on page load | Desactivado (el navegador necesita un clic para el audio y el teclado) |
   | SharedArrayBuffer support | **No hace falta**: la exportación web no usa hilos |

5. En **Visibility & access**, elige **Restricted** (solo quien tiene el enlace) o **Draft** mientras lo revisan. Se recomienda no dejarlo en Public; ver la sección 5.
6. Guarda y abre **View page** para probarlo. Haz clic dentro del juego antes de usar el teclado.

## 3. Texto sugerido para la página

> **DSJRetro** es un juego de fútbol arcade 6 contra 6 con clubes de la Liga 1: Melgar, Alianza Lima, Sporting Cristal y Cienciano.
>
> - **1 PLAYER:** dirige a tu club en un torneo (semifinal y final) contra la CPU.
> - **2 PLAYERS CO-OP:** P1 y P2 en el mismo equipo.
> - **2 PLAYERS VERSUS:** P1 contra P2 en el mismo teclado.
>
> La CPU juega con un árbol de decisión y los arqueros atajan solos.
>
> **Controles**
>
> | | P1 | P2 |
> | --- | --- | --- |
> | Moverse | Flechas | WASD |
> | Pase / cambiar de jugador | K | F |
> | Tiro (mantener y soltar) | L | G |
>
> Sin balón, moverse + tiro hace una entrada. Esc pausa, F1 muestra la ayuda y F11 activa la pantalla completa.
>
> Proyecto académico desarrollado con Godot 4.7. Mecánicas base adaptadas del curso *Create a Soccer Game in Godot!* de Nicolas Bize (MIT).

## 4. (Opcional) Subir con butler

`butler` es la herramienta de línea de comandos de itch.io. Sirve para actualizar versiones sin entrar a la web. Primero inicia sesión con `butler login` (la clave la gestiona butler; no la pegues en archivos del proyecto). Luego:

```powershell
butler push builds\itch\DSJRetro-web.zip USUARIO/dsjretro:web
```

```powershell
butler push builds\itch\DSJRetro-windows.zip USUARIO/dsjretro:windows
```

## 5. Antes de hacerlo público

- **Fuente Daydream** (título del menú): su licencia es *solo uso personal* (`assets/fonts/Daydream 1.0 Personal License.txt`). Si la página va a ser pública, conviene reemplazarla por Pixeled o comprar la licencia.
- **Nombres y escudos de clubes reales:** son marcas registradas. Para un trabajo académico gratuito, publícalo como **Restricted**.
- **Música, efectos y sprites** provienen del curso de referencia. Ver [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).
