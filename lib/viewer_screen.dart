import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'photo_store.dart';
import 'theme.dart';
import 'widgets.dart';

class ViewerScreen extends StatefulWidget {
  const ViewerScreen({super.key, required this.files, required this.initialIndex});
  final List<File> files;
  final int initialIndex;

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late final List<File> _files = List<File>.of(widget.files);
  late final PageController _pc = PageController(initialPage: widget.initialIndex);
  late int _i = widget.initialIndex;
  bool _ui = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      await Share.shareXFiles([XFile(_files[_i].path)]);
    } catch (_) {}
  }

  Future<void> _delete() async {
    final ok = await kConfirm(
      context,
      title: 'Delete this photo?',
      message:
          'This removes it from K-Camera. A copy already saved in your phone gallery is not touched.',
      confirm: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _files[_i].delete();
    } catch (_) {}
    _files.removeAt(_i);
    if (_files.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final target = math.min(_i, _files.length - 1);
    setState(() => _i = target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pc.hasClients) _pc.jumpToPage(target);
    });
  }

  Future<void> _info() async {
    final f = _files[_i];
    final stat = await f.stat();
    if (!mounted) return;
    final name = f.path.split('/').last;
    await showKDialog<void>(
      context,
      title: 'Photo details',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Name: $name'),
          const SizedBox(height: 6),
          Text('Taken: ${PhotoStore.formatDate(stat.modified)}'),
          const SizedBox(height: 6),
          Text('Size: ${PhotoStore.formatSize(stat.size)}'),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => KPrimaryButton(
              label: 'Close', onTap: () => Navigator.of(ctx).pop()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => setState(() => _ui = !_ui),
            child: PageView.builder(
              controller: _pc,
              itemCount: _files.length,
              onPageChanged: (v) => setState(() => _i = v),
              itemBuilder: (_, i) => InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Image.file(_files[i],
                      key: ValueKey(_files[i].path),
                      fit: BoxFit.contain,
                      cacheWidth: 2400),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              ignoring: !_ui,
              child: AnimatedOpacity(
                opacity: _ui ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xCC000000), Color(0x00000000)],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                      child: Row(
                        children: [
                          GlassIconButton(
                              icon: Icons.arrow_back_rounded,
                              size: 42,
                              onTap: () => Navigator.of(context).pop()),
                          const Spacer(),
                          GlassIconButton(
                              icon: Icons.share_outlined,
                              size: 42,
                              onTap: _share),
                          const SizedBox(width: 10),
                          GlassIconButton(
                              icon: Icons.delete_outline_rounded,
                              size: 42,
                              onTap: _delete),
                          const SizedBox(width: 10),
                          GlassIconButton(
                              icon: Icons.info_outline_rounded,
                              size: 42,
                              onTap: _info),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
