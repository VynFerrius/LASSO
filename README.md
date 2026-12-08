<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo-wordmark-dark.png">
    <img src="docs/logo-wordmark-light.png" width="300" alt="Loupe">
  </picture>
</p>

<p align="center">
  Selecciona una región de la pantalla y pregúntale a Claude o a GPT sobre ella.<br>
  App nativa de macOS para la barra de menú · Swift + SwiftUI · sin dependencias externas.
</p>

---

## Qué hace

1. Pulsas **⇧⌘Espacio** (configurable) estés donde estés.
2. La pantalla se oscurece y arrastras para seleccionar una región, como con ⇧⌘4. **Esc** cancela.
3. Loupe captura **solo esa región** con ScreenCaptureKit; la selección se queda marcada en pantalla y a su derecha aparece un panel negro translúcido con desenfoque (blur) con:
   - abajo, la caja para preguntar con la miniatura y el selector de modelo (Claude u OpenAI GPT con visión): **↩** envía;
   - encima, la conversación: las respuestas llegan en streaming con Markdown y el panel crece hacia arriba;
   - **Nueva captura**, **Historial** (se abre dentro del mismo panel, con un botón para volver al chat; desde ahí retomas cualquier captura anterior) y **Continuar en Claude / ChatGPT** (abre la app con la conversación escrita y la captura en el portapapeles para pegarla con ⌘V).

   No existe una API para escribir directamente en el historial de Claude o ChatGPT: al enviar el mensaje que Loupe deja preparado, la conversación queda guardada allí.

El modelo recibe **únicamente** la imagen recortada, tus mensajes y el system prompt
*«Responde únicamente sobre el contenido de la imagen.»*, seguido de la instrucción de idioma.

<p align="center">
  <img src="docs/screenshot-chat.png" width="360" alt="Ventana de chat">
  &nbsp;
  <img src="docs/screenshot-history.png" width="360" alt="Historial">
  &nbsp;
  <img src="docs/screenshot-settings.png" width="380" alt="Ajustes">
</p>

## Privacidad

- **Captura:** solo la región que seleccionas, en el momento en que la seleccionas. Las ventanas de Loupe quedan excluidas de la imagen.
- **Disco:** no se graba vídeo. El **historial** (captura + conversación) se guarda solo en este Mac, en `~/Library/Application Support/io.github.loupe.Loupe/History` (últimas 100); se puede desactivar o borrar en Ajustes.
- **Continuar en Claude/ChatGPT:** solo ocurre si pulsas el botón; abre la app con la conversación en el cuadro de texto y copia la captura al portapapeles.
- **API keys:** se guardan en el **Llavero de macOS** y solo se envían al proveedor correspondiente.
- **OpenAI:** las peticiones se hacen con `store: false`.
- **Primer uso:** antes de que macOS pida el permiso de **Grabación de pantalla**, Loupe explica para qué lo necesita.

<p align="center"><img src="docs/screenshot-permission.png" width="420" alt="Permiso de pantalla"></p>

## Requisitos

- macOS 14 Sonoma o posterior.
- Las Command Line Tools de Xcode (`xcode-select --install`) o Xcode completo.
- Una API key de [Anthropic](https://console.anthropic.com/settings/keys), de [OpenAI](https://platform.openai.com/api-keys) o de los dos.

## Compilar

```bash
scripts/build-app.sh            # → build/Loupe.app (release, firma ad-hoc)
scripts/test.sh                 # tests (Swift Testing)
```

Los scripts usan `swiftc` directamente, así que funcionan solo con las Command Line Tools, sin SwiftPM ni Xcode.
Con un toolchain completo también puedes usar `swift build`, `swift test` o abrir `Package.swift` en Xcode.

Para usar la app, mueve `build/Loupe.app` a `/Applications` (opcional) y ábrela. Aparecerá su icono en la barra de menú.
Abre **Ajustes…** y pega tu API key.

## Probar sin tocar nada: modo demo

```bash
scripts/run-demo.sh
```

Lanza **Loupe Demo**, una copia aislada de la app:

| | Loupe | Loupe Demo |
|---|---|---|
| Bundle id | `io.github.loupe.Loupe` | `io.github.loupe.Loupe.demo` |
| API keys | Llavero | solo en memoria |
| Preferencias | `UserDefaults` | solo en memoria |
| Modelo | Claude / GPT reales | simulado: respuestas en streaming, sin red ni coste |
| Captura | ScreenCaptureKit (pide permiso) | imagen sintética, sin permiso |

El atajo, la selección, la ventana flotante, el Markdown y las conversaciones de seguimiento funcionan igual que en la app real.
Para cerrarla, usa *Salir de Loupe Demo* en su menú. No instala nada.

## Firmar para uso personal

`build-app.sh` firma **ad-hoc** por defecto (`codesign --sign -`), lo que basta para ejecutarla en tu Mac.
El inconveniente es que macOS asocia el permiso de Grabación de pantalla y el acceso al Llavero a la firma.
Con firma ad-hoc, cada recompilación cambia la firma y macOS vuelve a pedir el permiso.

Para que el permiso se mantenga entre compilaciones, firma con un certificado propio y estable:

1. Abre **Acceso a Llaveros** y ve a **Asistente de certificados › Crear un certificado…**
2. Nombre: `Loupe Dev`. Tipo de identidad: *Raíz autofirmada*. Tipo de certificado: **Firma de código**.
3. Compila con ese certificado:

```bash
LOUPE_SIGN_IDENTITY="Loupe Dev" scripts/build-app.sh
```

Si tienes una cuenta de desarrollador de Apple, puedes usar tu identidad *Apple Development* de la misma forma.
Como la app se compila en tu Mac, no lleva atributo de cuarentena y Gatekeeper no la bloquea. Para distribuirla a otras personas habría que notarizarla.

## Modelos

La lista está en [`Sources/LoupeLLM/Models.swift`](Sources/LoupeLLM/Models.swift). Se comprobó con la documentación oficial
([Anthropic](https://platform.claude.com/docs/en/about-claude/models/overview), [OpenAI](https://developers.openai.com/api/docs/models)) en diciembre de 2026:

| Anthropic (Messages API) | OpenAI (Responses API) |
|---|---|
| `claude-opus-5-5` *(por defecto)* | `gpt-6.2-astra` |
| `claude-sonnet-5-5` | `gpt-6.2-sol` |
| `claude-haiku-5-5` | `gpt-6.1-terra` |
| `claude-fable-5-2` | `gpt-6-luna` |

Cuando salgan modelos nuevos, añádelos en ese archivo.

## Arquitectura

```
Sources/
├─ LoupeHotkey/    Atajo global (Carbon RegisterEventHotKey, sin permiso de Accesibilidad) y modelo KeyCombo
├─ LoupeSettings/  SettingsStore, Keychain y almacenes en memoria, idiomas, proveedores
├─ LoupeCapture/   ScreenCaptureKit (solo la región), permiso, captura demo, codificación PNG
├─ LoupeOverlay/   Overlay multipantalla para seleccionar y geometría (probada con tests)
├─ LoupeLLM/       Protocolo LLMClient, parser SSE, clientes de Anthropic, OpenAI y Mock, catálogo de modelos
├─ LoupeHistory/   Historial local de capturas y conversaciones (JSON + PNG; en memoria en la demo)
├─ LoupeUI/        Paneles de cristal (chat, historial), Markdown, Ajustes, atajos, permiso, logo, "Continuar en…"
└─ Loupe/          Punto de entrada (MenuBarExtra) y AppCoordinator (atajo → selección → captura → chat)
Tools/
├─ loupe-icon/       Genera el .icns y el logo desde código (LogoArtwork)
└─ loupe-snapshots/  Renderiza las capturas del README fuera de pantalla
```

Los clientes de modelos usan `URLSession` con streaming SSE y un transporte inyectable,
así que los tests reproducen respuestas grabadas sin tocar la red.

Para regenerar el icono:

```bash
scripts/build.sh && build/debug/bin/loupe-icon build/icon && iconutil -c icns build/icon/AppIcon.iconset -o Resources/AppIcon.icns
```

## Solución de problemas

- **«Ese atajo ya lo usa otra app»:** elige otro en Ajustes. En el menú aparece un aviso mientras el atajo no esté activo.
- **No aparece el aviso de permiso:** activa Loupe en *Ajustes del Sistema › Privacidad y seguridad › Grabación de pantalla* y vuelve a abrir la app.
- **`redefinition of module 'SwiftBridging'` al compilar:** algunas instalaciones de Command Line Tools traen un modulemap duplicado. `scripts/build.sh` lo detecta y lo evita con un overlay virtual dentro de `build/`, sin modificar el sistema.

## Licencia

[MIT](LICENSE)
