import 'dart:io';

import 'package:material_ui/material_ui.dart' hide Text;

import '../app/localized_text.dart';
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
    final artwork = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: palette,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        if (song.artworkUrl case final artworkUrl?)
          Positioned.fill(
            child: Image.network(
              artworkUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Center(
                child: Text(
                  song.icon,
                  style: TextStyle(fontSize: (width * 0.24).clamp(38, 84)),
                ),
              ),
            ),
          )
        else if (song.artworkPath case final artworkPath?)
          Positioned.fill(
            child: Image.file(
              File(artworkPath),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Center(
                child: Text(
                  song.icon,
                  style: TextStyle(fontSize: (width * 0.24).clamp(38, 84)),
                ),
              ),
            ),
          ),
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
        if (song.artworkPath == null && song.artworkUrl == null)
          Center(
            child: Text(
              song.icon,
              style: TextStyle(
                fontSize: (width * 0.24).clamp(38, 84).toDouble(),
                shadows: const [Shadow(color: Colors.black45, blurRadius: 18)],
              ),
            ),
          ),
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
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: dominantColor.withValues(alpha: 0.2),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: circular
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
