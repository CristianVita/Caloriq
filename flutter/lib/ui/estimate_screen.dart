import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/entry_form.dart';
import '../domain/food.dart';
import '../domain/photo_estimate.dart';
import 'app_scope.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

const _format =
    'Reply only with a JSON array, one object per food, with the keys name (in Romanian), grams, kcal_100g, '
    'protein_100g, carbs_100g and fat_100g. All values except name are numbers.';

const photoPrompt =
    'This is a photo of my meal. List each food with its estimated weight in grams and typical values per 100 g, '
    'counting oil or sauce used in cooking. $_format';

String describePrompt(String description) =>
    'This is what I ate: $description\n\nList each food with its weight in grams and typical values per 100 g, '
    'counting oil or sauce used in cooking. Keep any weight I gave exactly; estimate a usual portion for the rest. '
    '$_format';

/// One proposed food; the user may correct the name and the weight.
class _Proposed {
  _Proposed(this.food) : name = food.name, grams = toInputText(food.grams);

  final EstimatedFood food;
  String name;
  String grams;

  double? get validGrams {
    final value = parseDecimal(grams);
    return value != null && value > 0 && value <= maxPortion ? value : null;
  }

  bool get isValid => name.trim().isNotEmpty && validGrams != null;
}

/// A photo of a meal, or with [fromText] its written description, analysed in the
/// user's own Claude app; the answer is pasted back and reviewed here.
class EstimateScreen extends StatefulWidget {
  const EstimateScreen({super.key, required this.mealId, this.fromText = false});

  final int mealId;
  final bool fromText;

  @override
  State<EstimateScreen> createState() => _EstimateScreenState();
}

class _EstimateScreenState extends State<EstimateScreen> {
  late final _services = AppScope.of(context);
  final _description = TextEditingController();
  Uint8List? _photo;
  var _foods = <_Proposed>[];
  String? _error;
  var _saving = false;

  @override
  void dispose() {
    _description.dispose();
    if (!widget.fromText) _services.claude.deletePhoto();
    super.dispose();
  }

  Future<void> _pick({required bool fromCamera}) async {
    final Uint8List? photo;
    try {
      photo = await _services.pickPhoto(fromCamera: fromCamera);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _error = fromCamera ? 'Without camera access, choose a photo instead.' : 'The photo could not be read.',
        );
      }
      return;
    }
    if (photo == null || !mounted) return;
    setState(() {
      _error = photo!.isEmpty ? 'The photo could not be read.' : null;
      if (photo.isNotEmpty) _photo = photo;
    });
  }

  Future<void> _send(BuildContext button) async {
    final box = button.findRenderObject()! as RenderBox;
    final sent = await _services.claude.send(
      widget.fromText ? describePrompt(_description.text.trim()) : photoPrompt,
      photo: widget.fromText ? null : _photo,
      origin: box.localToGlobal(Offset.zero) & box.size,
    );
    if (mounted) setState(() => _error = sent ? null : 'The Claude app is not installed.');
  }

  Future<void> _paste() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    final foods = parsePhotoEstimate(clipboard?.text ?? '');
    if (!mounted) return;
    setState(() {
      if (foods.isEmpty) {
        _error = 'No food list found in the copied text. In Claude, copy the whole answer and try again.';
      } else {
        _error = null;
        _foods = [for (final food in foods) _Proposed(food)];
      }
    });
  }

  Future<void> _save() async {
    if (_saving || _foods.isEmpty || !_foods.every((f) => f.isValid)) return;
    setState(() => _saving = true);
    for (final food in _foods) {
      await _services.log.logFood(
        FoodEntryDraft(
          foodName: food.name.trim(),
          per100: food.food.per100,
          quantity: food.validGrams!,
          mealId: widget.mealId,
          source: FoodSource.aiEstimate,
        ),
      );
    }
    if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final direct = _services.claude.opensDirectly;
    final total = _foods.fold(0.0, (sum, f) => sum + (f.food.per100.energyKcal ?? 0) * (f.validGrams ?? 0) / 100);
    final canSend = widget.fromText ? _description.text.trim().isNotEmpty : _photo != null;
    return SubScreen(
      title: widget.fromText ? 'Describe meal' : 'Meal photo',
      children: [
        Text(
          '${widget.fromText ? 'Write or dictate what you ate, send it' : 'Send a photo'} to your Claude app, copy '
          'its answer, then paste it here. The ${widget.fromText ? 'text' : 'photo'} leaves the phone only when you '
          'send it.${direct ? '' : ' In the share menu, pick Claude.'}',
          style: context.text.bodyMedium,
        ),
        if (widget.fromText)
          TextField(
            controller: _description,
            onChanged: (_) => setState(() {}),
            minLines: 3,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What did you eat?',
              hintText: '2 boiled eggs, a slice of bread, a tomato',
              alignLabelWithHint: true,
            ),
          )
        else ...[
          if (_photo != null) Image.memory(_photo!, height: 220, fit: BoxFit.contain, gaplessPlayback: true),
          Wrap(
            spacing: Spacing.xs,
            children: [
              OutlinedButton(onPressed: () => _pick(fromCamera: true), child: const Text('Take photo')),
              OutlinedButton(onPressed: () => _pick(fromCamera: false), child: const Text('Choose photo')),
            ],
          ),
        ],
        Builder(
          builder: (button) =>
              FilledButton(onPressed: canSend ? () => _send(button) : null, child: const Text('Send to Claude')),
        ),
        OutlinedButton(onPressed: _paste, child: const Text('Paste answer')),
        if (_error != null) Text(_error!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
        for (final food in _foods) _card(food),
        if (_foods.isNotEmpty) ...[
          Text('Total: ${formatKcal(total)} (estimate)', style: context.text.titleMedium),
          FilledButton(onPressed: !_saving && _foods.every((f) => f.isValid) ? _save : null, child: const Text('Save')),
        ],
      ],
    );
  }

  Widget _card(_Proposed food) => Card(
    key: ObjectKey(food),
    child: Padding(
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        spacing: Spacing.xs,
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: food.name,
                  onChanged: (v) => setState(() => food.name = v),
                  decoration: const InputDecoration(labelText: 'Food name'),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _foods.remove(food)),
                tooltip: 'Remove food',
                icon: const Icon(Icons.clear),
              ),
            ],
          ),
          Row(
            spacing: Spacing.sm,
            children: [
              SizedBox(
                width: 140,
                child: TextFormField(
                  initialValue: food.grams,
                  onChanged: (v) => setState(() => food.grams = v),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    suffixText: 'g',
                    enabledBorder: food.validGrams != null
                        ? null
                        : OutlineInputBorder(borderSide: BorderSide(color: context.colors.error)),
                  ),
                ),
              ),
              Expanded(
                child: Text('${formatKcal(food.food.per100.energyKcal)} per 100 g', style: context.text.bodySmall),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
