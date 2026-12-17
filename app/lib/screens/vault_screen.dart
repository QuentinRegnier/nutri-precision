import 'package:flutter/material.dart';
import '../data/icloud_vault_store.dart';
import '../services/nutrition_coordinator.dart';

class VaultScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  const VaultScreen({super.key, required this.coordinator});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  VaultStatus _status = const VaultStatus(false, '');
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await widget.coordinator.vault.getStatus();
    if (mounted) setState(() => _status = s);
  }

  Future<void> _pickFolder() async {
    await widget.coordinator.vault.pickVaultDirectory();
    await _refresh();
  }

  Future<void> _rebuild() async {
    setState(() => _busy = true);
    try {
      final count = await widget.coordinator.rebuildFromICloudVault();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Base locale reconstruite : $count entrées restaurées.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Coffre iCloud Drive')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: Icon(
                _status.configured ? Icons.cloud_done : Icons.cloud_off,
                color: _status.configured ? Colors.green : Colors.orange,
              ),
              title: Text(_status.configured ? 'Dossier connecté : ${_status.folderName}' : 'Aucun dossier iCloud sélectionné'),
              subtitle: const Text('Stockage atomique JSON/JSONL indépendant de la signature iOS.'),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickFolder,
            icon: const Icon(Icons.folder_open),
            label: const Text('Choisir le dossier iCloud Drive'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: (_status.configured && !_busy) ? _rebuild : null,
            icon: const Icon(Icons.restore),
            label: Text(_busy ? 'Reconstruction en cours...' : 'Reconstruire SQLite depuis iCloud'),
          ),
          const SizedBox(height: 24),
          const Text(
            'Conseil iOS 18+ : dans l’app Fichiers, faites un appui long sur votre dossier NutriPrecision puis sélectionnez « Garder téléchargé » pour un fonctionnement 100 % hors-ligne.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
