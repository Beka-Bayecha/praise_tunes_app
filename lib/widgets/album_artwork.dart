import 'dart:io';

import 'package:material_ui/material_ui.dart' hide Text;

import '../models/song.dart';

class AlbumArtwork extends StatelessWidget {
  const AlbumArtwork({
    required this.song,
    required this.width,
    required this.height,
    this.circular = false,
    this.borderRadius = 22,
    super.key,
  });

  final Song song;
  final double width;
  final double height;
  final bool circular;
  final double borderRadius;

  static const _palettes = [
    [Color(0xFF3CA9FF), Color(0xFF263B74), Color(0xFF101722)],
    [Color(0xFF56D0D9), Color(0xFF235264), Color(0xFF11191F)],
    [Color(0xFF836DFF), Color(0xFF373765), Color(0xFF131520)],
    [Color(0xFF63C7A7), Color(0xFF315B66), Color(0xFF11191C)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette =
        _palettes[song.id.hashCode.remainder(_palettes.length).abs()];
    final dominantColor = _dominantColor() ?? palette.first;
    final artworkUrl = song.artworkUrl;
    final artworkPath = song.artworkPath;
    final trimmedArtworkPath = artworkPath?.trim();
    final artworkFile = trimmedArtworkPath == null || trimmedArtworkPath.isEmpty
        ? null
        : trimmedArtworkPath.startsWith('file://')
        ? File.fromUri(Uri.parse(trimmedArtworkPath))
        : File(trimmedArtworkPath);
    final hasThumbnail = artworkUrl?.isNotEmpty == true || artworkFile != null;
    final isCircular = circular || !hasThumbnail;
    final showDecorations = hasThumbnail && !isCircular;
    Widget fallbackArtwork() => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
    Widget circularFallbackArtwork() => ClipOval(child: fallbackArtwork());
    final artwork = Stack(
      fit: StackFit.expand,
      children: [
        if (showDecorations)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: palette,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        if (!hasThumbnail) Positioned.fill(child: fallbackArtwork()),
        if (artworkUrl != null && artworkUrl.isNotEmpty)
          Positioned.fill(
            child: Image.network(
              artworkUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  circularFallbackArtwork(),
            ),
          )
        else if (artworkFile != null)
          Positioned.fill(
            child: Image.file(
              artworkFile,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  circularFallbackArtwork(),
            ),
          ),
        if (showDecorations)
          Positioned(
            top: -width * 0.12,
            right: -width * 0.08,
            child: Container(
              width: width * 0.7,
              height: width * 0.7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
        if (showDecorations)
          Positioned(
            bottom: -width * 0.3,
            left: -width * 0.12,
            child: Container(
              width: width * 0.72,
              height: width * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dominantColor.withValues(alpha: 0.24),
              ),
            ),
          ),
        if (showDecorations)
          Positioned(
            right: 12,
            top: 12,
            child: Icon(
              Icons.graphic_eq_rounded,
              color: Colors.white.withValues(alpha: 0.78),
              size: 20,
            ),
          ),
      ],
    );

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: dominantColor.withValues(alpha: 0.2),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: isCircular
          ? ClipOval(child: artwork)
          : ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: artwork,
            ),
    );
  }

  Color? _dominantColor() {
    final value = song.dominantColor;
    if (value == null || value.isEmpty) return null;
    try {
      return Color(int.parse(value.replaceFirst('#', ''), radix: 16))
          .withValues(alpha: 1);
    } on FormatException {
      return null;
    }
  }
}
