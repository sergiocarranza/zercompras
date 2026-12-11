// Mantiene sincronizadas las versiones de ZerShopping (Flutter, núcleo Dart, servidor y app iOS)
// y revisa que la API tenga los mismos métodos en las cuatro implementaciones.
//   node contrato/sincronizar.mjs              copia contrato/version.json a todos lados
//   node contrato/sincronizar.mjs --verificar  no cambia nada: sale con error si algo no coincide
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ZC = path.dirname(path.dirname(fileURLToPath(import.meta.url)));   // ~/ClaudeRoot/zercompras
const IOS = path.join(ZC, 'ZerCompras-iOS');                 // ~/ClaudeRoot/zercompras/ZerCompras-iOS
const verificar = process.argv.includes('--verificar');
const leer = (f) => readFileSync(f, 'utf8');

const v = JSON.parse(leer(path.join(ZC, 'contrato', 'version.json'))).version;
if (!/^\d+\.\d+\.\d+$/.test(v)) { console.error(`Versión no válida en contrato/version.json: ${v}`); process.exit(1); }
const [a, b, c] = v.split('.').map(Number);
const build = a * 10000 + b * 100 + c;   // 1.3.0 → 10300

const destinos = [
  [path.join(ZC, 'nucleo', 'lib', 'almacen.dart'), /const String versionZer = '[^']*';/, `const String versionZer = '${v}';`],
  [path.join(ZC, 'pubspec.yaml'), /^version: .*$/m, `version: ${v}+${build}`],
  [path.join(ZC, 'nucleo', 'pubspec.yaml'), /^version: .*$/m, `version: ${v}`],
  [path.join(ZC, 'servidor', 'pubspec.yaml'), /^version: .*$/m, `version: ${v}`],
  [path.join(IOS, 'ZerCompras', 'Nucleo', 'Version.swift'), /static let numero = "[^"]*"/, `static let numero = "${v}"`],
  [path.join(IOS, 'ZerCompras.xcodeproj', 'project.pbxproj'), /MARKETING_VERSION = [^;]+;/g, `MARKETING_VERSION = ${v};`],
  [path.join(IOS, 'ZerCompras.xcodeproj', 'project.pbxproj'), /CURRENT_PROJECT_VERSION = [^;]+;/g, `CURRENT_PROJECT_VERSION = ${build};`],
];

let errores = 0;
const cambiados = new Set();
for (const [f, re, nuevo] of destinos) {
  const rel = path.relative(path.dirname(ZC), f);
  if (!existsSync(f)) { console.error(`Falta ${rel}`); errores++; continue; }
  const s = leer(f);
  if (!re.test(s)) { console.error(`No encontré la versión en ${rel}`); errores++; continue; }
  const t = s.replace(re, nuevo);
  if (t !== s) {
    if (verificar) { console.error(`Versión distinta de ${v} en ${rel}`); errores++; }
    else { writeFileSync(f, t); cambiados.add(rel); }
  }
}

// El ícono: el mismo archivo en Flutter (assets/icono/icono.png) y en la app iOS (AppIcon).
{
  const origen = path.join(ZC, 'assets', 'icono', 'icono.png');
  const destino = path.join(IOS, 'ZerCompras', 'Assets.xcassets', 'AppIcon.appiconset', 'icono.png');
  const rel = path.relative(path.dirname(ZC), destino);
  if (!existsSync(origen)) { console.error('Falta assets/icono/icono.png'); errores++; }
  else if (!existsSync(destino) || !readFileSync(origen).equals(readFileSync(destino))) {
    if (verificar) { console.error(`El ícono de ${rel} es distinto del de Flutter`); errores++; }
    else { writeFileSync(destino, readFileSync(origen)); cambiados.add(rel); }
  }
}

// La API: mismos métodos en el despachador y el cliente de Dart y de Swift, y todos con caso en el contrato.
const metodos = (archivo, re) => {
  if (!existsSync(archivo)) return null;
  return new Set([...leer(archivo).matchAll(re)].map((m) => m[1]));
};
const fuentes = {
  'Dart nucleo/lib/api.dart': metodos(path.join(ZC, 'nucleo', 'lib', 'api.dart'), /^\s*'(\w+)' =>/gm),
  'Dart nucleo/lib/remoto.dart': metodos(path.join(ZC, 'nucleo', 'lib', 'remoto.dart'), /_llamar\(\s*'(\w+)'/g),
  'Swift Nucleo/Despachador.swift': metodos(path.join(IOS, 'ZerCompras', 'Nucleo', 'Despachador.swift'), /case "(\w+)":/g),
  'Swift Nucleo/Remoto.swift': metodos(path.join(IOS, 'ZerCompras', 'Nucleo', 'Remoto.swift'), /llamar\("(\w+)"/g),
};
const base = fuentes['Dart nucleo/lib/api.dart'];
for (const [nombre, conj] of Object.entries(fuentes)) {
  if (!conj) { console.error(`Falta ${nombre}`); errores++; continue; }
  const faltan = [...base].filter((m) => !conj.has(m));
  const sobran = [...conj].filter((m) => !base.has(m));
  if (faltan.length) { console.error(`${nombre}: faltan ${faltan.join(', ')}`); errores++; }
  if (sobran.length) { console.error(`${nombre}: no están en api.dart: ${sobran.join(', ')}`); errores++; }
}
const casos = JSON.parse(leer(path.join(ZC, 'contrato', 'casos.json')));
const usados = new Set(casos.casos.flatMap((k) => k.pasos.map((p) => p.llamar).filter(Boolean)));
const sinCaso = [...base].filter((m) => !usados.has(m));
if (sinCaso.length) { console.error(`Métodos sin caso en contrato/casos.json: ${sinCaso.join(', ')}`); errores++; }

if (cambiados.size) console.log(`Versión ${v} copiada a: ${[...cambiados].join(', ')}`);
if (errores) { console.error(`\n${errores} diferencia(s) entre Dart y Swift. Ver zercompras/CLAUDE.md`); process.exit(1); }
console.log(`ZerShopping ${v}: versiones y API sincronizadas (${base.size} métodos).`);
