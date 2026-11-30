import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'ui.dart';

final _picker = ImagePicker();

Widget _sourceRow(BuildContext ctx, IconData icon, String label, ImageSource src) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: kBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pop(ctx, src),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: kPrimary),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: kInk,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: kPrimary, size: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Pilih foto dari kamera atau galeri. Hasilnya bytes (aman untuk Android & web).
Future<List<Uint8List>> pickPhotos(BuildContext context) async {
  final src = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Tambah foto', style: kDisplay(20)),
            const SizedBox(height: 16),
            _sourceRow(ctx, Icons.photo_camera_outlined, 'Ambil foto', ImageSource.camera),
            _sourceRow(
                ctx, Icons.image_outlined, 'Pilih dari galeri', ImageSource.gallery),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal',
                    style: TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (src == null) return [];
  try {
    if (src == ImageSource.camera) {
      final x = await _picker.pickImage(source: src, maxWidth: 1280, imageQuality: 80);
      return x == null ? [] : [await x.readAsBytes()];
    }
    final xs = await _picker.pickMultiImage(maxWidth: 1280, imageQuality: 80);
    return [for (final x in xs) await x.readAsBytes()];
  } catch (_) {
    if (context.mounted) snack(context, 'Tidak bisa mengakses kamera/galeri.');
    return [];
  }
}

/// Penampil foto layar penuh (geser antar foto, cubit untuk memperbesar).
void openPhotoViewer(
  BuildContext context,
  List<Uint8List> photos,
  int index, {
  String? caption,
  String? subcaption,
}) {
  Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _PhotoViewer(
      photos: photos,
      index: index,
      caption: caption,
      subcaption: subcaption,
    ),
  ));
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.photos,
    required this.index,
    this.caption,
    this.subcaption,
  });
  final List<Uint8List> photos;
  final int index;
  final String? caption;
  final String? subcaption;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _ctrl = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multi = widget.photos.length > 1;
    return Scaffold(
      backgroundColor: kDeep,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Tutup',
                  ),
                  const Expanded(
                    child: Text(
                      'Bukti pekerjaan',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${_i + 1}/${widget.photos.length}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _ctrl,
                itemCount: widget.photos.length,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  child: Center(child: Image.memory(widget.photos[i])),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.caption != null)
                    Text(
                      widget.caption!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: kDisplay(17, color: Colors.white),
                    ),
                  if (widget.subcaption != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.subcaption!,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      multi
                          ? 'Geser untuk foto lain \u00b7 Cubit untuk memperbesar'
                          : 'Cubit untuk memperbesar',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Deretan thumbnail foto. Jika [onRemove] diisi, tampil tombol hapus.
class PhotoThumbs extends StatelessWidget {
  const PhotoThumbs({super.key, required this.photos, this.onRemove, this.size = 84});
  final List<Uint8List> photos;
  final void Function(int index)? onRemove;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Stack(
          children: [
            GestureDetector(
              onTap: () => openPhotoViewer(context, photos, i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(photos[i], width: size, height: size, fit: BoxFit.cover),
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => onRemove!(i),
                  child: const CircleAvatar(
                    radius: 11,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

typedef ReportInput = ({String note, List<Uint8List> photos});

/// Bottom sheet untuk lapor progres / bukti penyelesaian (catatan + foto).
Future<ReportInput?> showReportSheet(
  BuildContext context, {
  required String title,
  required String hint,
  required bool requirePhoto,
  String? subtitle,
  String noteLabel = 'Catatan pekerjaan',
  String? footnote,
}) {
  return showModalBottomSheet<ReportInput>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ReportSheet(
      title: title,
      hint: hint,
      requirePhoto: requirePhoto,
      subtitle: subtitle,
      noteLabel: noteLabel,
      footnote: footnote,
    ),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.title,
    required this.hint,
    required this.requirePhoto,
    required this.noteLabel,
    this.subtitle,
    this.footnote,
  });
  final String title;
  final String hint;
  final bool requirePhoto;
  final String noteLabel;
  final String? subtitle;
  final String? footnote;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _note = TextEditingController();
  final List<Uint8List> _photos = [];
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final p = await pickPhotos(context);
    if (p.isEmpty) return;
    setState(() {
      _photos.addAll(p);
      if (_photos.length > 6) _photos.removeRange(6, _photos.length);
      _error = null;
    });
  }

  void _submit() {
    final note = _note.text.trim();
    if (widget.requirePhoto && _photos.isEmpty) {
      setState(() => _error = 'Foto bukti wajib diisi (minimal 1).');
      return;
    }
    if (note.isEmpty && _photos.isEmpty) {
      setState(() => _error = 'Isi catatan atau tambahkan foto.');
      return;
    }
    Navigator.pop(context, (note: note, photos: List<Uint8List>.of(_photos)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(widget.title, style: kDisplay(20))),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: kInk),
                  tooltip: 'Tutup',
                ),
              ],
            ),
            if (widget.subtitle != null)
              Text(widget.subtitle!, style: const TextStyle(fontSize: 12.5, color: kMuted)),
            const SizedBox(height: 18),
            Text(widget.noteLabel,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700, color: kInk)),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              minLines: 3,
              maxLines: 5,
              style: const TextStyle(fontSize: 13.5, height: 1.4, color: kInk),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: const TextStyle(fontSize: 13.5, color: kMuted),
                filled: true,
                fillColor: kBg,
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: kPrimary, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.requirePhoto ? 'Foto bukti (wajib)' : 'Foto bukti (opsional)',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: kInk),
                  ),
                ),
                Text('${_photos.length}/6 foto',
                    style: const TextStyle(fontSize: 12, color: kMuted)),
              ],
            ),
            const SizedBox(height: 10),
            if (_photos.isNotEmpty) ...[
              PhotoThumbs(
                photos: _photos,
                size: 78,
                onRemove: (i) => setState(() => _photos.removeAt(i)),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: kInk,
                  side: const BorderSide(color: kBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                onPressed: _photos.length >= 6 ? null : _add,
                child: const Text('Tambah foto'),
              ),
            ),
            if (widget.footnote != null) ...[
              const SizedBox(height: 8),
              Text(widget.footnote!, style: const TextStyle(fontSize: 12, color: kMuted)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style: const TextStyle(
                      color: Color(0xFFB93F43),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  foregroundColor: kInk,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                onPressed: _submit,
                child: const Text('Kirim'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
