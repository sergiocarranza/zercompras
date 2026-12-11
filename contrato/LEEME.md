# Contrato de ZerShopping (Dart ↔ Swift)

ZerShopping existe en dos lenguajes:

| Dónde | Lenguaje | Qué es |
|---|---|---|
| `zercompras/` (app) | Dart / Flutter | iPhone, Android, Mac y web |
| `zercompras/nucleo/` | Dart | modelos, base SQLite, API, cliente HTTP, servidor HTTP (la Mac) |
| `zercompras/servidor/` | Dart | el servidor HTTP como programa aparte (pruebas) |
| `ZerCompras-iOS/` | Swift / SwiftUI | app nativa de iPhone/iPad (mismo núcleo reescrito en `ZerCompras/Nucleo/`) |

Para que hagan lo mismo:

- **Una sola versión:** `contrato/version.json`. `node contrato/sincronizar.mjs` la copia a `nucleo/lib/almacen.dart`
  (`versionZer`), los tres `pubspec.yaml`, `ZerCompras-iOS/ZerCompras/Nucleo/Version.swift` y el proyecto Xcode
  (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`).
- **Una sola API:** POST `/api/<método>` con los argumentos en JSON (`nucleo/lib/api.dart`). Swift la implementa igual en
  `Nucleo/Despachador.swift` (para la base local) y `Nucleo/Remoto.swift` (cliente HTTP, para sincronizar con la Mac). `sincronizar.mjs`
  revisa que los cuatro tengan exactamente los mismos métodos y que cada método tenga un caso en `casos.json`.
- **Los mismos casos:** `contrato/casos.json` describe pasos (llamada + resultado esperado, en el JSON de la API) y
  formatos (fechas, montos, cantidades, orden alfabético). Los corren:
  - `nucleo/test/contrato_test.dart` — base SQLite de Dart
  - `servidor/test/contrato_test.dart` — cliente HTTP de Dart → servidor
  - `ZerCompras-iOS/Contrato/` — base SQLite de Swift y, con `--servidor`, cliente Swift → servidor Dart
- **Todo junto:** `zsh contrato/probar.sh`.

El formato de los pasos está explicado al principio de `nucleo/lib/contrato.dart` (y su gemelo
`ZerCompras-iOS/Contrato/Contrato.swift`).

## Sincronizar

`exportar` devuelve todo (compras solo cerradas) con identificadores globales (`uid`) en lugar de los números de cada
base; `importar` suma lo que falta y devuelve cuántas filas agregó por tabla; `sincronizar` hace `importar` y después
`exportar` (lo que corre la Mac cuando el iPhone/iPad le manda su paquete). Los casos «Equipo de origen…» y
«Sincronizar: solo se suma lo que falta» del contrato fijan cómo se reconocen los maestros (uid o nombre/código), que
no se duplica nada al repetir, que la moneda predeterminada no cambia y que un plan ejecutado en otro equipo queda
ejecutado. El paso `{"origen": "ipad"}` hace que lo siguiente se ingrese «en el iPad».
