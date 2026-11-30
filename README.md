# DSJRetro

Juego de fútbol arcade **6 contra 6** con clubes de la Liga 1, desarrollado con Godot 4.7. Cada equipo tiene un arquero y 5 jugadores de campo en formación. Dirige a tu club en un torneo contra la CPU o enfrenta a un amigo en el mismo teclado.

## Ejecutar

- **Ejecutable:** abre `DSJRetro.exe`. No requiere instalar nada. Ver [Generar el ejecutable y la versión web](#generar-el-ejecutable-y-la-versión-web).
- **Navegador:** la versión web se publica en itch.io. Ver [docs/DEPLOY_ITCH.md](docs/DEPLOY_ITCH.md).
- **Desde el código:** abre `project.godot` en Godot 4.7 y pulsa **F5**. La escena principal es `scenes/ui/main_menu.tscn`.
- **Windows sin abrir el editor:** usa `Jugar.cmd`. Busca Godot en `GODOT_EXE`, en el PATH o como `Godot.exe` junto al proyecto.

## Cómo se juega

1. **Menú principal:**
   - `1 PLAYER`: torneo dirigiendo a tu club contra la CPU.
   - `2 PLAYERS`: con izquierda/derecha eliges entre **CO-OP** (P1 y P2 en el mismo club, torneo contra la CPU) y **VERSUS** (P1 contra P2, un partido).
   - `OPTIONS`, `ENTRENAMIENTO` y `SALIR`.
2. **Selección de equipo:** Melgar, Alianza Lima, Sporting Cristal o Cienciano. Se ven la camiseta, la formación y la plantilla del club. En versus elige primero P1 y luego P2, y no pueden repetir club.
3. **Torneo:** el rival de la semifinal se sortea y la otra llave se simula. Si ganas, juegas la final; si ganas la final, eres campeón.
4. **Partido 6 contra 6:**
   - Controlas a un jugador a la vez. El control pasa solo al compañero más cercano al balón o al que recibe tu pase. Sin balón, el botón de pase cambia de jugador a mano.
   - Tus compañeros y el rival juegan con la IA de árbol de decisión. Los arqueros siempre los maneja la CPU.
   - Gana quien llegue primero a los goles configurados o quien vaya adelante cuando se acabe el tiempo.
   - Si hay empate al terminar el tiempo, se juega **gol de oro**.
   - El reloj se detiene durante los saques y los goles.

### Controles

| Acción | P1 | P2 |
| --- | --- | --- |
| Moverse y apuntar | Flechas | WASD |
| Pasar / cambiar de jugador (sin balón) | K | F |
| Cargar y disparar | Mantener L y soltar | Mantener G y soltar |
| Robar sin balón | Moverse horizontalmente + L | Moverse horizontalmente + G |

| Tecla | Efecto |
| --- | --- |
| Flechas o WASD + K, F o Enter | Navegar y elegir en los menús |
| Esc | Volver, o pausar el partido (continuar, reiniciar, controles, salir al menú) |
| F1 | Ayuda de controles; pausa el partido |
| F11 o Alt+Enter | Pantalla completa |
| R | Reiniciar las posiciones en el entrenamiento |

### Opciones

Se guardan en `user://settings.cfg`.

| Opción | Valores |
| --- | --- |
| Dificultad de la CPU | Fácil, normal o difícil. Ajusta la reacción, la anticipación y la puntería, no la velocidad. |
| Duración | 1, 2 o 3 minutos, o sin límite |
| Goles para ganar | 1, 3 o 5 |
| Formación | La del club, 2-1-2, 2-2-1, 3-1-1 o 1-2-2 (para tu equipo) |
| Volumen | Música y efectos por separado |
| Pantalla completa | Sí o no |

## Inteligencia artificial

**Jugadores de campo:** `scenes/characters/ai/cpu_decision_brain.gd`. Usan un árbol de decisión binario. Cada nodo es una pregunta de sí o no y cada hoja, una acción. El árbol se recorre de nuevo cada cierto tiempo según la dificultad, o en cuanto cambia la posesión.

```
¿Tengo el balón?
├─ SÍ: ¿Acabo de recibirlo? → CONDUCIR
│      sino ¿Tiro claro? → TIRAR
│      sino ¿Compañero adelantado libre? → PASE ADELANTE
│      sino ¿Rival encima? → (¿Pase seguro? → PASE SEGURO | CONDUCIR) | CONDUCIR
└─ NO: ¿Mi equipo tiene el balón? → APOYAR
       sino ¿Balón libre? → (¿Pase para mí? → RECIBIR | ¿Soy el más cercano? → IR AL BALÓN | FORMACIÓN)
       sino ¿Soy el marcador? → PRESIONAR (y entrar) | ¿Soy la cobertura? → CUBRIR | FORMACIÓN
```

La dificultad cambia el tiempo de reacción, la anticipación y la puntería de la CPU, nunca la velocidad. `MatchTeam` reparte los roles del equipo (quién va al balón, quién marca y quién cubre) y calcula la formación dinámica, que avanza con el balón y se estira al atacar.

**Arqueros:** `scenes/characters/ai/goalkeeper_brain.gd`.
- Cubren la portería siguiendo al balón y proyectan la trayectoria de los tiros para atajarlos.
- Salen a recoger los balones libres de su área y a quitárselo al rival que entra conduciendo.
- Sacan con un pase al compañero más libre o con un despeje largo.

## Plantillas

Las plantillas están en `assets/json/squads_liga1.json`: 6 jugadores por club (arquero, defensas, mediocampistas y delanteros) y la formación del club. Cada jugador tiene:
- `name`: nombre.
- `skin`: tono de piel (0 a 2).
- `role`: rol (0 = arquero, 1 = defensa, 2 = mediocampista, 3 = delantero).
- `speed` y `power`: atributos que escalan la velocidad y la potencia de tiro.

Los nombres son ficticios y se pueden editar sin tocar el código.

## Organización

- `scenes/game/game_state.gd`: autoload `GameState` con las opciones, los clubes y el avance del torneo.
- `scenes/ui/`: menú principal, opciones, selección de equipo, cuadro del torneo y `MenuInput`.
- `scenes/match/`: partido 6v6, reloj, gol de oro, marcador, pausa, cámara y ayuda.
  - `match_session.gd`: crea los equipos desde las plantillas.
  - `match_team.gd`: roles y formación de cada equipo.
  - `human_control.gd`: cambio de jugador de cada humano.
- `scenes/characters/ai/`: árbol de decisión, arquero, movimiento (Seek, Arrive, Pursuit), dificultad e intercepción. La patrulla, la defensa y el ataque originales se usan en el entrenamiento.
- `scenes/characters/ball/`: conducción, pases, disparos y entradas.
- `scenes/ball/`: posesión, física y predicción del balón.
- `scenes/main.tscn`: modo entrenamiento 2 contra 2, con la práctica de waypoints.

Los perfiles `easy.tres`, `normal.tres` y `hard.tres` ajustan la reacción, la anticipación y la precisión desde el Inspector de `CpuMovement`.

## Equipaciones

Las camisetas se cambian con `team_row` y `shirt_pattern` en el material de cada `playerSprite` (shader `scenes/match/player_palette.gdshader`). La lista de clubes está en `GameState.TEAMS`. Vista previa en `docs/kits-liga1-preview.png`.

| `team_row` | Club | `shirt_pattern` |
| --- | --- | --- |
| 9 | Melgar | 1 (mitades) |
| 10 | Alianza Lima | 2 (franjas) |
| 11 | Sporting Cristal | 0 (liso) |
| 12 | Cienciano | 0 (liso) |

## Generar el ejecutable y la versión web

`export_presets.cfg` tiene dos presets:
- **Windows Desktop:** un único `DSJRetro.exe` con el juego incrustado.
- **Web:** HTML5 sin hilos, compatible con itch.io.

Con Godot 4.7.2 y sus *export templates* instaladas (**Editor → Manage Export Templates**), un solo comando genera las dos versiones y sus `.zip`:

```powershell
powershell -ExecutionPolicy Bypass -File toolsuild_release.ps1
```

Los archivos quedan en `builds/itch/`, una carpeta que no se sube al repositorio. Para publicarlos en itch.io, sigue [docs/DEPLOY_ITCH.md](docs/DEPLOY_ITCH.md).

## Evaluación

El instrumento de experiencia de usuario **GUESS-18** está en [docs/GUESS-18.md](docs/GUESS-18.md). Incluye los ítems, las instrucciones y el cálculo por dimensión.

Referencia: [Soccer Course de Nicolas Bize](https://github.com/nicolasbize/soccer-course/releases/tag/v0.2.4). Créditos y licencia en [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
