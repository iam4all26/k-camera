import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'photo_store.dart';
import 'theme.dart';
import 'viewer_screen.dart';
import 'widgets.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  List<File>? _files;
  bool _select = false;
  final Set<String> _sel = {};

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _load();
  }

  Future<void> _load() async {
    final f = await PhotoStore.list();
    if (mounted) setState(() => _files = f);
  }

  Future<void> _open(File f, int i) async {
    if (_select) {
      setState(() {
        if (!_sel.remove(f.path)) _sel.add(f.path);
      });
      return;
    }
    await Navigator.of(context)
        .push(kFadeRoute(ViewerScreen(files: _files!, initialIndex: i)));
    _load();
  }

  void _exitSelect() => setState(() {
        _select = false;
        _sel.clear();
      });

  Future<void> _deleteSelected() async {
    if (_sel.isEmpty) return;
    final n = _sel.length;
    final ok = await kConfirm(
      context,
      title: n == 1 ? 'Delete this photo?' : 'Delete $n photos?',
      message:
          'This removes them from K-Camera. Copies already saved in your phone gallery are not touched.',
      confirm: 'Delete',
    );
    if (!ok) return;
    for (final p in _sel) {
      try {
        await File(p).delete();
      } catch (_) {}
    }
    _exitSelect();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final files = _files;
    return PopScope(
      canPop: !_select,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelect();
      },
      child: Scaffold(
        body: KBackground(
          child: SafeArea(
            child: Column(
              children: [
                _header(files?.length ?? 0),
                Expanded(
                  child: files == null
                      ? const Center(child: KProgressBar())
                      : files.isEmpty
                          ? _empty()
                          : _grid(files),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          GlassIconButton(
            icon: Icons.arrow_back_rounded,
            size: 42,
            onTap: () => _select ? _exitSelect() : Navigator.of(context).pop(),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_select ? '${_sel.length} selected' : 'Photos',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                Text('$count items',
                    style: const TextStyle(
                        fontSize: 13, color: KColors.textDim)),
              ],
            ),
          ),
          if (_select) ...[
            GlassIconButton(
                icon: Icons.delete_outline_rounded,
                size: 42,
                dim: _sel.isEmpty,
                onTap: _deleteSelected),
            const SizedBox(width: 10),
          ],
          GlassIconButton(
            icon: Icons.check_box_outlined,
            size: 42,
            active: _select,
            onTap: () => _select ? _exitSelect() : setState(() => _select = true),
          ),
        ],
      ),
    );
  }

  Widget _empty() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.photo_library_outlined, size: 56, color: KColors.purpleSoft),
          SizedBox(height: 14),
          Text('No photos yet',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          SizedBox(height: 6),
          Text('Photos you take appear here.',
              style: TextStyle(fontSize: 14, color: KColors.textDim)),
        ],
      ),
    );
  }

  Widget _grid(List<File> files) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.85,
      ),
      itemCount: files.length,
      itemBuilder: (_, i) {
        final f = files[i];
        final picked = _sel.contains(f.path);
        return GestureDetector(
          onTap: () => _open(f, i),
          onLongPress: () {
            if (!_select) {
              setState(() {
                _select = true;
                _sel.add(f.path);
              });
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.file(f,
                    key: ValueKey(f.path),
                    fit: BoxFit.cover,
                    cacheWidth: 400,
                    errorBuilder: (_, __, ___) =>
                        const ColoredBox(color: KColors.bgDeep)),
              ),
              if (picked)
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: KColors.gold, width: 3),
                  ),
                ),
              if (_select)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: picked ? KColors.gold : const Color(0x66000000),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: picked
                        ? const Icon(Icons.check_rounded,
                            size: 15, color: KColors.ink)
                        : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
