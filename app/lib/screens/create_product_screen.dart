import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../domain/models.dart';
import '../services/nutrition_coordinator.dart';
import '../widgets/smart_image.dart';

class CreateProductScreen extends StatefulWidget {
  final NutritionCoordinator coordinator;
  final Product? existing;

  const CreateProductScreen({super.key, required this.coordinator, this.existing});

  @override
  State<CreateProductScreen> createState() => _CreateProductScreenState();
}

class _CreateProductScreenState extends State<CreateProductScreen> {
  final _picker = ImagePicker();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _eanCtrl = TextEditingController();
  final _kcalCtrl = TextEditingController(text: '0');
  final _protCtrl = TextEditingController(text: '0');
  final _carbCtrl = TextEditingController(text: '0');
  final _sugCtrl = TextEditingController(text: '0');
  final _fatCtrl = TextEditingController(text: '0');
  final _satCtrl = TextEditingController(text: '0');
  final _fibCtrl = TextEditingController(text: '0');
  final _saltCtrl = TextEditingController(text: '0');

  String _imagePath = '';
  bool _ocrBusy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _brandCtrl.text = e.brand;
      _eanCtrl.text = e.ean ?? '';
      _imagePath = e.imageUrl;
      _kcalCtrl.text = e.macrosPer100g.kcal.toString();
      _protCtrl.text = e.macrosPer100g.proteins.toString();
      _carbCtrl.text = e.macrosPer100g.carbs.toString();
      _sugCtrl.text = e.macrosPer100g.sugars.toString();
      _fatCtrl.text = e.macrosPer100g.fats.toString();
      _satCtrl.text = e.macrosPer100g.saturatedFats.toString();
      _fibCtrl.text = e.macrosPer100g.fibers.toString();
      _saltCtrl.text = e.macrosPer100g.salt.toString();
    }
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl, _brandCtrl, _eanCtrl, _kcalCtrl, _protCtrl,
      _carbCtrl, _sugCtrl, _fatCtrl, _satCtrl, _fibCtrl, _saltCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takeProductPhoto() async {
    final picked = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1024, imageQuality: 85);
    if (picked == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'prod_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(picked.path).copy(dest);
    if (mounted) setState(() => _imagePath = dest);
  }

  Future<void> _scanBarcode() async {
    bool done = false;
    final code = await Navigator.push<String?>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Scanner code-barres')),
          body: MobileScanner(
            onDetect: (cap) {
              if (done) return;
              final raw = cap.barcodes.firstOrNull?.rawValue;
              if (raw == null || raw.isEmpty) return;
              done = true;
              Navigator.pop(context, raw);
            },
          ),
        ),
      ),
    );
    if (code != null && mounted) {
      setState(() => _eanCtrl.text = code);
    }
  }

  Future<void> _scanNutritionTableOCR() async {
    final picked = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1600);
    if (picked == null) return;

    setState(() => _ocrBusy = true);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFilePath(picked.path);
      final recognized = await recognizer.processImage(input);
      _parseNutritionText(recognized.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tableau analysé : vérifie et ajuste les valeurs si besoin.')),
        );
      }
    } finally {
      await recognizer.close();
      if (mounted) setState(() => _ocrBusy = false);
    }
  }

  void _parseNutritionText(String raw) {
    final text = raw.toLowerCase().replaceAll('\n', ' ');

    double? extract(RegExp rx) {
      final m = rx.firstMatch(text);
      if (m == null) return null;
      return double.tryParse(m.group(1)!.replaceAll(',', '.'));
    }

    final kcal = extract(RegExp(r'(\d+(?:[.,]\d+)?)\s*kcal'));
    final fat = extract(RegExp(r'(?:mati[eè]res?\s+grasses?|lipides?)[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final sat = extract(RegExp(r'(?:satur[eé]s?)[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final carb = extract(RegExp(r'glucides?[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final sug = extract(RegExp(r'sucres?[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final fib = extract(RegExp(r'fibres?[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final prot = extract(RegExp(r'prot[eé]ines?[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));
    final salt = extract(RegExp(r'sel[^0-9]{0,20}(\d+(?:[.,]\d+)?)'));

    setState(() {
      if (kcal != null) _kcalCtrl.text = kcal.toString();
      if (fat != null) _fatCtrl.text = fat.toString();
      if (sat != null) _satCtrl.text = sat.toString();
      if (carb != null) _carbCtrl.text = carb.toString();
      if (sug != null) _sugCtrl.text = sug.toString();
      if (fib != null) _fibCtrl.text = fib.toString();
      if (prot != null) _protCtrl.text = prot.toString();
      if (salt != null) _saltCtrl.text = salt.toString();
    });
  }

  double _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0.0;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Indique un nom de produit.')));
      return;
    }

    final prod = Product(
      id: widget.existing?.id ?? 'manual-${const Uuid().v4()}',
      ean: _eanCtrl.text.trim().isEmpty ? null : _eanCtrl.text.trim(),
      name: name,
      brand: _brandCtrl.text.trim(),
      source: 'manual',
      imageUrl: _imagePath,
      macrosPer100g: Macros(
        kcal: _d(_kcalCtrl),
        proteins: _d(_protCtrl),
        carbs: _d(_carbCtrl),
        sugars: _d(_sugCtrl),
        fats: _d(_fatCtrl),
        saturatedFats: _d(_satCtrl),
        fibers: _d(_fibCtrl),
        salt: _d(_saltCtrl),
      ),
    );

    await widget.coordinator.saveProduct(prod);
    if (mounted) Navigator.pop(context, prod);
  }

  Widget _numField(String label, TextEditingController ctrl) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: Text(widget.existing == null ? 'Créer un produit' : 'Modifier le produit')),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                SmartImage(pathOrUrl: _imagePath, width: 76, height: 76, fallbackIcon: Icons.camera_alt),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _takeProductPhoto,
                        icon: const Icon(Icons.photo_camera),
                        label: const Text('Prendre une photo'),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: _ocrBusy ? null : _scanNutritionTableOCR,
                        icon: _ocrBusy
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.document_scanner),
                        label: const Text('Scanner tableau nutritionnel'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nom du produit *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _brandCtrl,
              decoration: const InputDecoration(labelText: 'Marque', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _eanCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Code-barres (EAN)', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _scanBarcode,
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: 'Scanner le code-barres',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Valeurs pour 100 g (modifiables)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            _numField('Énergie (kcal)', _kcalCtrl),
            _numField('Protéines (g)', _protCtrl),
            _numField('Glucides (g)', _carbCtrl),
            _numField('dont Sucres (g)', _sugCtrl),
            _numField('Lipides (g)', _fatCtrl),
            _numField('dont Acides gras saturés (g)', _satCtrl),
            _numField('Fibres (g)', _fibCtrl),
            _numField('Sel (g)', _saltCtrl),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Enregistrer le produit'),
            ),
          ],
        ),
      ),
    );
  }
}
