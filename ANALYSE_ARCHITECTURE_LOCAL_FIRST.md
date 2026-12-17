# NutriPrecision v2 — Architecture 100 % Locale sur iPhone (Local-First + Vault iCloud Drive)

## 1. Vue d'ensemble
Cette version supprime totalement le backend Go, PostgreSQL et Docker. L'intégralité de l'application tourne nativement sur l'iPhone en **Flutter (Dart)** avec un pont **Swift** minimaliste pour l'accès sécurisé au dossier iCloud Drive :

- **Moteur de calcul pur (`lib/engine/nutrition_engine.dart`)** : 100 % déterministe, couvert par des tests unitaires (`test/nutrition_engine_test.dart`), garantissant la conservation stricte de la masse et des nutriments entre ingrédients crus pesés et portion cuite dans l'assiette.
- **Base locale rapide (`lib/data/local_db.dart`)** : SQLite (`sqflite`) stocké dans le bac à sable local (`Application Support/`) avec table virtuelle **FTS5** pour la recherche floue instantanée hors-ligne (table Ciqual ANSES + produits scannés Open Food Facts + produits manuels).
- **Clients directs (`lib/infra/`)** :
  - `off_client.dart` : requêtes directes vers l'API v2 Open Food Facts (`User-Agent` conforme) + validation énergétique Atwater + mise en cache locale définitive.
  - `recipe_parser.dart` : import direct d'URL **Marmiton** et **Jow** (extraction `JSON-LD` / `schema.org/Recipe` + conversion des unités culinaires françaises en grammes).
- **Synchronisation Apple Santé (`lib/services/health_service.dart`)** : écriture native dans **HealthKit** à chaque log avec timestamp exact.

---

## 2. Résilience à l'expiration de signature (7 jours) via iCloud Drive

### Pourquoi ne pas utiliser l'entitlement iCloud natif ?
Un compte Apple gratuit (certificat de 7 jours) interdit l'entitlement `iCloud Documents` / `CloudKit`. L'application contourne proprement cette limite grâce au plugin natif Swift (`ios_bridge/ICloudVaultPlugin.swift`) :
1. L'utilisateur choisit **une seule fois** un dossier dans l'app **Fichiers** (ex: `iCloud Drive/NutriPrecision/`) via `UIDocumentPickerViewController`.
2. iOS délivre un **security-scoped bookmark** sauvegardé dans `UserDefaults`, permettant de lire et écrire dans ce dossier de façon persistante sans compte développeur payant.
3. Toutes les écritures dans iCloud Drive passent par **`NSFileCoordinator`** (écriture atomique) pour éviter toute corruption lors des synchronisations Apple.

### Pourquoi ne jamais mettre le fichier `.db` actif dans iCloud Drive ?
SQLite (notamment en mode WAL avec `-wal` / `-shm`) se corrompt fréquemment dans un dossier synchronisé par iCloud.
La séparation retenue est donc :
- **Cache d'exécution local (bac à sable iOS)** : `nutri_precision.db` (SQLite + FTS5).
- **Source de vérité durable dans `iCloud Drive/NutriPrecision/`** :
  - `logs/YYYY-MM.jsonl` : historique mensuel immuable en ajout seul (*append-only*), 1 ligne JSON par consommation.
  - `products_custom.json` : tous les produits scannés (OFF) et créés/corrigés manuellement.
  - `recipes/<uuid>.json` : un fichier par recette (ingrédients, grammages, mappings EAN et poids cuit manuel).

### Scénarios de survie
1. **Renouvellement par-dessus (SideStore / AltStore / Xcode, même Bundle ID)** : iOS conserve le bac à sable local, la base SQLite et le bookmark. Rien à faire.
2. **Désinstallation / Changement d'iPhone / Perte de signature** : réinstaller l'app, sélectionner le dossier `iCloud Drive/NutriPrecision/` dans l'onglet **Coffre**, et cliquer sur **Reconstruire depuis iCloud**. Toute la base SQLite et l'index FTS5 sont régénérés en quelques millisecondes.
3. **Conseil iOS 18+** : dans l'app Fichiers, faire un appui long sur le dossier `NutriPrecision` -> **Garder téléchargé** pour garantir l'accès hors-ligne en supermarché.
