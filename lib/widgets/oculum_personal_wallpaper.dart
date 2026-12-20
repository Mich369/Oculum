import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/oculum_save_profile.dart';
import '../src/main/oculum_web_save_store_stub.dart'
    if (dart.library.js_interop) '../src/main/oculum_web_save_store_web.dart';

enum OculumWallpaperSlot { phone, tablet, desktop }

OculumWallpaperSlot wallpaperSlot(Size size, TargetPlatform platform) {
  final mobile =
      platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  if (!kIsWeb && !mobile) return OculumWallpaperSlot.desktop;
  if (size.shortestSide < 600) return OculumWallpaperSlot.phone;
  if (mobile || size.width < 1100) return OculumWallpaperSlot.tablet;
  return OculumWallpaperSlot.desktop;
}

String _key(OculumWallpaperSlot slot) =>
    oculumProfiledStorageKey('oculum.wallpaper.v1.${slot.name}');
final _revision = ValueNotifier<int>(0);

class OculumWallpaper {
  const OculumWallpaper(this.bytes, this.size, this.fit, this.alignment);
  final Uint8List bytes;
  final Size size;
  final BoxFit fit;
  final Alignment alignment;

  static Future<OculumWallpaper> inspect(
    Uint8List bytes, {
    BoxFit fit = BoxFit.cover,
    Alignment alignment = Alignment.center,
  }) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        // Validate an actual frame without expanding the full-size original.
        final codec = await descriptor.instantiateCodec(
          targetWidth: descriptor.width.clamp(1, 96),
          targetHeight: descriptor.height.clamp(1, 96),
        );
        try {
          final first = await codec.getNextFrame();
          first.image.dispose();
        } finally {
          codec.dispose();
        }
        return OculumWallpaper(
          bytes,
          Size(descriptor.width.toDouble(), descriptor.height.toDouble()),
          fit,
          alignment,
        );
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  static Future<File> _file(OculumWallpaperSlot slot, int bank) async {
    final dir = await getApplicationSupportDirectory();
    return File(
      '${dir.path}/theme-background$oculumProfileFileSuffix-${slot.name}-$bank.bin',
    );
  }

  static Future<OculumWallpaper?> read(OculumWallpaperSlot slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(slot));
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map;
      final bank = data['bank'] == 1 ? 1 : 0;
      final bytes = kIsWeb
          ? base64Decode((await oculumWebSaveRead('${_key(slot)}.$bank'))!)
          : await (await _file(slot, bank)).readAsBytes();
      return await inspect(
        bytes,
        fit: data['contain'] == true ? BoxFit.contain : BoxFit.cover,
        alignment: Alignment(
          (data['x'] as num).toDouble().clamp(-1, 1),
          (data['y'] as num).toDouble().clamp(-1, 1),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(
    OculumWallpaperSlot slot,
    OculumWallpaper? image,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(slot);
    if (image == null) {
      if (!await prefs.remove(key)) throw StateError('reset');
    } else {
      final old = prefs.get(key);
      var bank = 1;
      if (old is String) {
        try {
          final data = jsonDecode(old);
          if (data is Map && data['bank'] == 1) bank = 0;
        } on FormatException {
          // A fresh selection can repair an unreadable local preference.
        }
      }
      // Commit only after the inactive copy has been written and checked.
      if (kIsWeb) {
        final encoded = base64Encode(image.bytes);
        if (!await oculumWebSaveWrite('$key.$bank', encoded) ||
            await oculumWebSaveRead('$key.$bank') != encoded) {
          throw StateError('storage');
        }
      } else {
        final file = await _file(slot, bank);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(image.bytes, flush: true);
        if (!listEquals(await file.readAsBytes(), image.bytes)) {
          throw StateError('storage');
        }
      }
      final ok = await prefs.setString(
        key,
        jsonEncode({
          'bank': bank,
          'contain': image.fit == BoxFit.contain,
          'x': image.alignment.x,
          'y': image.alignment.y,
        }),
      );
      if (!ok) throw StateError('preferences');
    }
    _revision.value++;
  }

  int decodeWidth(Size physical) {
    final drawn = applyBoxFit(fit, size, physical);
    if (drawn.source.width <= 0) return size.width.ceil();
    return (size.width * drawn.destination.width / drawn.source.width)
        .ceil()
        .clamp(1, size.width.ceil());
  }

  Widget render({Widget? fallback, int? previewWidth}) => ColoredBox(
    color: const Color(0xff100f15),
    child: Image.memory(
      bytes,
      fit: fit,
      alignment: alignment,
      cacheWidth: previewWidth,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          fallback ?? const Icon(Icons.broken_image_outlined),
    ),
  );
}

/// Only read the active format. Keep the default artwork until loading finishes.
class OculumWallpaperLayer extends StatefulWidget {
  const OculumWallpaperLayer({super.key, required this.fallback});
  final Widget fallback;
  @override
  State<OculumWallpaperLayer> createState() => _WallpaperLayerState();
}

class _WallpaperLayerState extends State<OculumWallpaperLayer> {
  OculumWallpaperSlot? slot;
  Future<OculumWallpaper?>? pending;
  @override
  void initState() {
    super.initState();
    _revision.addListener(refresh);
  }

  @override
  void dispose() {
    _revision.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    setState(() {
      pending = OculumWallpaper.read(slot!);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = wallpaperSlot(
      MediaQuery.sizeOf(context),
      defaultTargetPlatform,
    );
    if (slot != next) {
      slot = next;
      pending = OculumWallpaper.read(next);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<OculumWallpaper?>(
    future: pending,
    builder: (_, snapshot) =>
        snapshot.connectionState == ConnectionState.done && snapshot.hasData
        ? snapshot.data!.render(
            fallback: widget.fallback,
            previewWidth: snapshot.data!.decodeWidth(
              MediaQuery.sizeOf(context) *
                  MediaQuery.devicePixelRatioOf(context),
            ),
          )
        : widget.fallback,
  );
}

class OculumWallpaperSettings extends StatelessWidget {
  const OculumWallpaperSettings({super.key, required this.english});
  final bool english;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const ValueKey('theme-wallpaper'),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => OculumWallpaperDialog(english: english),
    ),
    icon: const Icon(Icons.wallpaper),
    label: Text(
      english ? 'Personal theme background' : 'Sfondo personale del tema',
    ),
  );
}

class OculumWallpaperDialog extends StatefulWidget {
  const OculumWallpaperDialog({super.key, required this.english, this.pick});
  final bool english;
  final Future<Uint8List?> Function()? pick;
  @override
  State<OculumWallpaperDialog> createState() => _WallpaperDialogState();
}

class _WallpaperDialogState extends State<OculumWallpaperDialog> {
  late OculumWallpaperSlot selected;
  bool initialized = false, busy = false;
  int request = 0;
  OculumWallpaper? image;
  String? error;
  String t(String it, String en) => widget.english ? en : it;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!initialized) {
      initialized = true;
      selected = wallpaperSlot(
        MediaQuery.sizeOf(context),
        defaultTargetPlatform,
      );
      load(selected);
    }
  }

  Future<void> load(OculumWallpaperSlot slot) async {
    final id = ++request;
    final value = await OculumWallpaper.read(slot);
    if (mounted && id == request) setState(() => image = value);
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    ++request;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Immagine non leggibile o spazio insufficiente.',
            'Unreadable image or storage full.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose() async {
    final bytes = widget.pick != null
        ? await widget.pick!()
        : await (await ImagePicker().pickImage(
            source: ImageSource.gallery,
          ))?.readAsBytes();
    if (bytes == null || !mounted) return;
    final result = await OculumWallpaper.inspect(bytes);
    if (mounted) setState(() => image = result);
  }

  Future<void> commit(OculumWallpaper? value) async {
    await OculumWallpaper.save(selected, value);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.sizeOf(context);
    final active = wallpaperSlot(view, defaultTargetPlatform);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final dimensions = selected == active
        ? Size(view.width * ratio, view.height * ratio)
        : switch (selected) {
            OculumWallpaperSlot.phone => const Size(1080, 1920),
            OculumWallpaperSlot.tablet => const Size(2048, 1536),
            OculumWallpaperSlot.desktop => const Size(1920, 1080),
          };
    String pixels(Size s) => '${s.width.round()} × ${s.height.round()} px';
    final art = image;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      scrollable: true,
      title: Text(t('Sfondo del tema', 'Theme background')),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final slot in OculumWallpaperSlot.values)
                  ChoiceChip(
                    label: Text(
                      [t('Telefono', 'Phone'), 'Tablet', 'PC'][slot.index],
                    ),
                    selected: selected == slot,
                    onSelected: busy
                        ? null
                        : (on) {
                            if (!on || slot == selected) return;
                            setState(() {
                              selected = slot;
                              image = null;
                              error = null;
                            });
                            load(slot);
                          },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${t("Consigliato", "Recommended")} · ${pixels(dimensions)}'),
            Text(
              t(
                'Solo su questo dispositivo. Il tema originale resta disponibile.',
                'On this device only. Original theme preserved.',
              ),
            ),
            if (art != null) ...[
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: AspectRatio(
                    aspectRatio: dimensions.aspectRatio,
                    child: art.render(previewWidth: minPreview(art)),
                  ),
                ),
              ),
              Text('${t("Originale", "Original")} · ${pixels(art.size)}'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('Mostra per intero', 'Show whole image')),
                value: art.fit == BoxFit.contain,
                onChanged: busy
                    ? null
                    : (on) => setState(
                        () => image = OculumWallpaper(
                          art.bytes,
                          art.size,
                          on ? BoxFit.contain : BoxFit.cover,
                          art.alignment,
                        ),
                      ),
              ),
              if (art.fit == BoxFit.cover) ...[
                Text(t('Inquadratura', 'Framing')),
                Slider(
                  value: art.size.aspectRatio > dimensions.aspectRatio
                      ? art.alignment.x
                      : art.alignment.y,
                  min: -1,
                  max: 1,
                  onChanged: busy
                      ? null
                      : (v) => setState(
                          () => image = OculumWallpaper(
                            art.bytes,
                            art.size,
                            art.fit,
                            art.size.aspectRatio > dimensions.aspectRatio
                                ? Alignment(v, 0)
                                : Alignment(0, v),
                          ),
                        ),
                ),
              ],
            ],
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            OutlinedButton.icon(
              key: const ValueKey('theme-pick'),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(t('Scegli immagine', 'Choose image')),
              onPressed: busy ? null : () => run(choose),
            ),
            if (art != null)
              TextButton(
                onPressed: busy ? null : () => run(() => commit(null)),
                child: Text(t('Ripristina tema', 'Restore theme')),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(t('Annulla', 'Cancel')),
        ),
        FilledButton(
          key: const ValueKey('theme-apply'),
          onPressed: busy || art == null ? null : () => run(() => commit(art)),
          child: Text(t('Applica', 'Apply')),
        ),
      ],
    );
  }

  int minPreview(OculumWallpaper art) => art.size.width.clamp(1, 768).toInt();
}
