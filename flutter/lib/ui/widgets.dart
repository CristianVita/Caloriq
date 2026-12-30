import 'dart:io';

import 'package:flutter/material.dart';

import '../domain/dates.dart';
import 'theme.dart';

/// A tab's screen: a compact title bar and a scrolling list.
class CaloriqScreen extends StatelessWidget {
  const CaloriqScreen({super.key, required this.title, required this.children, this.onAdd});

  final String title;
  final List<Widget> children;

  /// Shows the "+" button when given.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    floatingActionButton: onAdd == null
        ? null
        : FloatingActionButton(onPressed: onAdd, tooltip: 'Add food', child: const Icon(Icons.add)),
    body: SafeArea(
      top: false,
      bottom: false,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(Spacing.screen, Spacing.xs, Spacing.screen, Spacing.xxl * 2),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: Spacing.md),
        itemBuilder: (_, index) => children[index],
      ),
    ),
  );
}

/// A screen opened on top of a tab: a title bar with "back" and a scrolling column.
class SubScreen extends StatelessWidget {
  const SubScreen({super.key, required this.title, required this.children, this.actions});

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.screen, vertical: Spacing.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Spacing.sm, children: children),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.badge});

  final IconData icon;
  final String title;
  final String body;
  final String? badge;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Spacing.xl, horizontal: Spacing.md),
    child: Column(
      spacing: Spacing.sm,
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: context.colors.primaryContainer,
          child: Icon(icon, size: 40, color: context.colors.onPrimaryContainer),
        ),
        Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
        Text(
          body,
          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        if (badge != null) Chip(label: Text(badge!.toUpperCase())),
      ],
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: Spacing.xxs, top: Spacing.xs),
    child: Text(title.toUpperCase(), style: context.text.labelMedium?.copyWith(color: context.colors.primary)),
  );
}

/// [value], reached smoothly: from zero when it first appears, from the previous value afterwards.
class Animated extends StatelessWidget {
  const Animated({super.key, required this.value, required this.builder});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value),
    duration: const Duration(milliseconds: 700),
    curve: Curves.fastOutSlowIn,
    builder: (context, value, _) => builder(context, value),
  );
}

/// A rounded bar made of coloured parts, each a fraction of the width.
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.parts, required this.track, required this.height});

  final List<(double, Color)> parts;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: Container(
      height: height,
      color: track,
      child: LayoutBuilder(
        builder: (context, box) {
          var used = 0.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (fraction, color) in parts)
                () {
                  final share = fraction.clamp(0.0, 1.0 - used);
                  used += share;
                  return Container(width: box.maxWidth * share, color: color);
                }(),
            ],
          );
        },
      ),
    ),
  );
}

/// A small product photo. Downloaded once (https only), then served from the
/// image cache and the app's cache folder, so photos already seen also show offline.
class RemoteImage extends StatefulWidget {
  const RemoteImage(this.url, {super.key, this.size = 56});

  final String? url;
  final double size;

  @override
  State<RemoteImage> createState() => _RemoteImageState();
}

class _RemoteImageState extends State<RemoteImage> {
  static const _maxBytes = 1000000;
  late Future<File?> _file = _load(widget.url);

  @override
  void didUpdateWidget(RemoteImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _file = _load(widget.url);
  }

  static Future<File?> _load(String? url) async {
    if (url == null || !url.startsWith('https://')) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final folder = Directory('${Directory.systemTemp.path}/product_images');
      // Stable across runs, unlike hashCode.
      final hash = url.codeUnits.fold(0xcbf29ce484222325, (h, c) => (h ^ c) * 0x100000001b3);
      final file = File('${folder.path}/${hash.toRadixString(16)}_${url.length}');
      if (await file.exists()) return file;
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'Caloriq/0.1 (food diary)');
      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != HttpStatus.ok || response.contentLength > _maxBytes) return null;
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 10))) {
        bytes.addAll(chunk);
        if (bytes.length > _maxBytes) return null;
      }
      await folder.create(recursive: true);
      final temp = await File('${file.path}.tmp').writeAsBytes(bytes);
      return await temp.rename(file.path);
    } on Exception {
      return null; // offline or unusable: the placeholder stays
    } finally {
      client.close(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(Icons.restaurant_outlined, color: context.colors.onSurfaceVariant);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: context.colors.surfaceContainerHighest,
        child: FutureBuilder(
          future: _file,
          builder: (context, snapshot) => snapshot.data == null
              ? placeholder
              : Image.file(snapshot.data!, fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder),
        ),
      ),
    );
  }
}

Future<LocalDate?> pickDate(BuildContext context, LocalDate initial) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(initial.year, initial.month, initial.day),
    firstDate: DateTime(1900),
    lastDate: DateTime(2100),
  );
  return picked == null ? null : LocalDate.fromDateTime(picked);
}

Future<LocalTime?> pickTime(BuildContext context, LocalTime initial) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    initialEntryMode: TimePickerEntryMode.input,
  );
  return picked == null ? null : LocalTime(picked.hour, picked.minute);
}

/// A yes/no question before deleting something.
Future<bool> confirmDelete(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: context.colors.error)),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for a positive number, typed with either decimal mark. Null when cancelled.
Future<double?> askNumber(BuildContext context, {required String title, required String label, String initial = ''}) =>
    showDialog<double>(
      context: context,
      builder: (_) => _NumberDialog(title: title, label: label, initial: initial),
    );

/// The number typed by the user, or null when it is not a positive one.
double? positiveNumber(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value == null || value <= 0 || !value.isFinite ? null : value;
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({required this.title, required this.label, required this.initial});

  final String title;
  final String label;
  final String initial;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  var _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final value = positiveNumber(_text.text);
    if (value == null) {
      setState(() => _wrong = true);
    } else {
      Navigator.pop(context, value);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: widget.label, errorText: _wrong ? 'Enter a number above 0' : null),
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _done, child: const Text('Add')),
    ],
  );
}
