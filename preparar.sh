#!/bin/zsh
# Prepara ZerShopping la primera vez (o después de borrar ios/, android/ o macos/):
# crea las carpetas de cada plataforma (iPhone, Android, Mac y web), baja los paquetes y corre el análisis
# y las pruebas (app, núcleo y servidor).
# Uso (en la Terminal del Mac):  zsh ~/ClaudeRoot/zercompras/preparar.sh
set -euo pipefail
cd "${0:A:h}"
if ! command -v flutter >/dev/null; then
  echo "Falta Flutter. Instalalo con:  brew install --cask flutter   (o desde docs.flutter.dev)"; exit 1
fi
flutter create --org com.sergiocarranza --project-name zercompras --platforms ios,android,macos,web . >/dev/null
# flutter create agrega una prueba de ejemplo que no aplica a esta app
if [[ -f test/widget_test.dart ]] && grep -q MyApp test/widget_test.dart; then
  mv test/widget_test.dart test/widget_test.dart.ejemplo
fi
# Nombre visible de la app
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName ZerShopping" ios/Runner/Info.plist 2>/dev/null || true
sed -i '' 's/android:label="[^"]*"/android:label="ZerShopping"/' android/app/src/main/AndroidManifest.xml 2>/dev/null || true
# Android: permite http a la Mac (puerto 3003) para sincronizar
grep -q usesCleartextTraffic android/app/src/main/AndroidManifest.xml || \
  perl -0pi -e 's#(android:label="[^"]*")#$1\n        android:usesCleartextTraffic="true"#' android/app/src/main/AndroidManifest.xml
# Título de la ventana en la Mac: «ZerShopping - v<versión>»
grep -q 'ZerShopping - v' macos/Runner/MainFlutterWindow.swift || \
  perl -0pi -e 's#(\n\s*super\.awakeFromNib\(\)\n)#$1\n    // Título de la ventana: «ZerShopping - v…» (la versión sale de pubspec.yaml)\n    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""\n    self.title = "ZerShopping - v\\(version)"\n#' macos/Runner/MainFlutterWindow.swift
# Red: sincronizar con la Mac (sandbox de la Mac) y permiso de internet en Android (versión final)
for f in macos/Runner/DebugProfile.entitlements macos/Runner/Release.entitlements; do
  /usr/libexec/PlistBuddy -c "Add :com.apple.security.network.client bool true" "$f" 2>/dev/null || true
  # La Mac recibe las sincronizaciones del iPhone/iPad (puerto 3003)
  /usr/libexec/PlistBuddy -c "Add :com.apple.security.network.server bool true" "$f" 2>/dev/null || true
done
# iPhone/iPad: permiso para buscar la Mac en la red local
/usr/libexec/PlistBuddy -c "Add :NSLocalNetworkUsageDescription string 'Para sincronizar con ZerShopping en tu Mac.'" ios/Runner/Info.plist 2>/dev/null || true
grep -q 'android.permission.INTERNET' android/app/src/main/AndroidManifest.xml || \
  perl -0pi -e 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' android/app/src/main/AndroidManifest.xml
flutter pub get
# Ícono (carrito de compras) en todas las plataformas
dart run flutter_launcher_icons >/dev/null && echo "Ícono generado"
echo "\n== Análisis ==";  flutter analyze || true
(cd nucleo && dart pub get >/dev/null && dart analyze) || true
(cd servidor && dart pub get >/dev/null && dart analyze) || true
echo "\n== Pruebas de la app ==";      flutter test
echo "\n== Pruebas del núcleo ==";     (cd nucleo && dart test)
echo "\n== Pruebas del servidor ==";   (cd servidor && dart test)
echo "\n== Versiones y API (Dart ↔ Swift) =="; node contrato/sincronizar.mjs --verificar || true
echo
echo "Listo. Para probar:  cd ${0:A:h} && flutter run      (elegí el iPhone, el simulador, Android, macOS o Chrome)"
echo "Dart y Swift (app iOS) iguales:  zsh ${0:A:h}/contrato/probar.sh"
