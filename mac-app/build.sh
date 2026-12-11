#!/bin/bash
# Gera "Montador de Horários.app" a partir de horarios.html.
set -euo pipefail
cd "$(dirname "$0")"
APP="Montador de Horários.app"
BUILD=build
rm -rf "$BUILD" "$APP"
mkdir -p "$BUILD" "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Página: adiciona o cabeçalho HTML e troca a biblioteca do Excel pela cópia local (funciona sem internet).
python3 - ../horarios.html "$APP/Contents/Resources/index.html" <<'PY'
import sys
src = open(sys.argv[1], encoding="utf-8").read()
src = src.replace("https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js", "xlsx.full.min.js")
src = src.replace("https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js", "jszip.min.js")
head = ('<!doctype html><html lang="pt-BR"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '<style>html{color-scheme:light dark}body{margin:0}[hidden]{display:none!important}</style></head><body>')
open(sys.argv[2], "w", encoding="utf-8").write(head + src + "</body></html>")
PY
cp Resources/ponte.js Resources/xlsx.full.min.js Resources/jszip.min.js Resources/estado-inicial.json "$APP/Contents/Resources/"
# Modelo do Word da escola, embutido como base64
# (opcional: sem esse arquivo, o Word sai num formato simples)
if [ -f Resources/modelo-word.docx ]; then
  python3 -c "import base64,sys;open(sys.argv[2],'w').write('window.MODELO_WORD_B64=\"'+base64.b64encode(open(sys.argv[1],'rb').read()).decode()+'\";')" Resources/modelo-word.docx "$APP/Contents/Resources/modelo-word.js"
else
  echo "Aviso: Resources/modelo-word.docx não encontrado; o Word usará o formato simples."
fi

# Ícone
swiftc -O Sources/icone.swift -o "$BUILD/icone"
"$BUILD/icone" "$BUILD/AppIcon.iconset"
iconutil -c icns "$BUILD/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

# Programa (Apple Silicon e Intel)
swiftc -O -target arm64-apple-macos12 Sources/main.swift -o "$BUILD/app-arm64"
swiftc -O -target x86_64-apple-macos12 Sources/main.swift -o "$BUILD/app-x86_64"
lipo -create "$BUILD/app-arm64" "$BUILD/app-x86_64" -output "$APP/Contents/MacOS/MontadorDeHorarios"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Montador de Horários</string>
  <key>CFBundleDisplayName</key><string>Montador de Horários</string>
  <key>CFBundleIdentifier</key><string>local.montador-de-horarios</string>
  <key>CFBundleExecutable</key><string>MontadorDeHorarios</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleDevelopmentRegion</key><string>pt-BR</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.education</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Montador de Horários</string>
</dict></plist>
PLIST

codesign --force --deep --sign - "$APP"
rm -rf "$BUILD"
echo "Pronto: $(pwd)/$APP"
