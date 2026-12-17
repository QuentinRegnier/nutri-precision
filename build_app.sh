#!/usr/bin/env bash
set -euo pipefail

# Script de génération, test et compilation iOS de NutriPrecision (100 % local-first)
# Usage :
#   ./build_app.sh test     -> Exécute les tests unitaires Dart (moteur mathématique)
#   ./build_app.sh init     -> Génère le projet iOS Flutter + injecte le pont Swift iCloud & permissions Info.plist
#   ./build_app.sh ios      -> Compile le build iOS release (--no-codesign, prêt pour Xcode / SideStore)
#   ./build_app.sh ipa      -> Compile une archive .ipa (nécessite signature configurée dans Xcode)

MODE="${1:-init}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$ROOT_DIR/app"

info()  { echo -e "\033[1;32m[INFO]\033[0m $*"; }
warn()  { echo -e "\033[1;33m[WARN]\033[0m $*"; }
error() { echo -e "\033[1;31m[ERR]\033[0m $*" >&2; exit 1; }

require_flutter() {
    command -v flutter >/dev/null 2>&1 || error "Flutter SDK introuvable dans le PATH."
}

run_tests() {
    require_flutter
    info "Installation des dépendances Dart..."
    (cd "$APP_DIR" && flutter pub get)
    info "Exécution des tests unitaires du moteur nutritionnel..."
    (cd "$APP_DIR" && flutter test)
}

init_ios() {
    require_flutter
    cd "$APP_DIR"

    if [ ! -d "ios" ]; then
        info "Génération du projet natif iOS Flutter..."
        flutter create --platforms=ios --org com.nutriprecision .
    fi

    info "Injection du pont natif Swift (ICloudVaultPlugin & AppDelegate)..."
    cp "$ROOT_DIR/ios_bridge/ICloudVaultPlugin.swift" "$APP_DIR/ios/Runner/ICloudVaultPlugin.swift"
    cp "$ROOT_DIR/ios_bridge/AppDelegate.swift" "$APP_DIR/ios/Runner/AppDelegate.swift"

    PLIST="$APP_DIR/ios/Runner/Info.plist"
    if [ -f "$PLIST" ] && command -v /usr/libexec/PlistBuddy >/dev/null 2>&1; then
        info "Configuration des permissions iOS (Caméra, HealthKit, Fichiers) dans Info.plist..."
        /usr/libexec/PlistBuddy -c "Add :NSCameraUsageDescription string 'Scanner les codes-barres EAN-13 des produits alimentaires.'" "$PLIST" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Add :NSHealthShareUsageDescription string 'Lire les données nutritionnelles Apple Santé.'" "$PLIST" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Add :NSHealthUpdateUsageDescription string 'Enregistrer automatiquement vos repas et macros dans Apple Santé.'" "$PLIST" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Add :LSSupportsOpeningDocumentsInPlace bool true" "$PLIST" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Add :UIFileSharingEnabled bool true" "$PLIST" 2>/dev/null || true
    else
        warn "PlistBuddy absent (non-macOS) : ajoutez manuellement les clés NSCameraUsageDescription et NSHealthUpdateUsageDescription dans ios/Runner/Info.plist."
    fi

    info "Installation des dépendances Flutter..."
    flutter pub get
    info "Projet iOS prêt. Pensez à ajouter ICloudVaultPlugin.swift au target Runner dans Xcode (ios/Runner.xcworkspace) et activer la capability HealthKit."
}

build_ios() {
    [[ "$(uname)" == "Darwin" ]] || error "La compilation iOS nécessite macOS et Xcode."
    init_ios
    run_tests
    info "Compilation iOS release (sans signature)..."
    (cd "$APP_DIR" && flutter build ios --release --no-codesign)
    info "Build iOS terminé. Ouvrez app/ios/Runner.xcworkspace dans Xcode pour signer et installer sur votre iPhone (ou générer l'IPA pour SideStore)."
}

build_ipa() {
    [[ "$(uname)" == "Darwin" ]] || error "La compilation .ipa nécessite macOS et Xcode."
    init_ios
    run_tests
    info "Génération de l'archive .ipa..."
    (cd "$APP_DIR" && flutter build ipa)
}

case "$MODE" in
    test) run_tests ;;
    init) init_ios ;;
    ios)  build_ios ;;
    ipa)  build_ipa ;;
    *)    error "Usage: $0 {test|init|ios|ipa}" ;;
esac
