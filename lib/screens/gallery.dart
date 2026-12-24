import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../ui.dart';

/// Galerie d'un pack : la vidéo (si disponible) puis les images, dans la même carte.
class PackGallery extends StatefulWidget {
  const PackGallery({super.key, required this.video, required this.images});
  final String video;
  final List<String> images;

  @override
  State<PackGallery> createState() => _PackGalleryState();
}

class _PackGalleryState extends State<PackGallery> {
  VideoPlayerController? _video;
  bool _failed = false;
  int _page = 0;

  bool get _hasVideo => widget.video.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (!_hasVideo) return;
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.video));
    _video = c;
    c.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  Widget _player() {
    final c = _video!;
    if (_failed) return const Center(child: Text('Vidéo indisponible', style: TextStyle(color: Colors.white)));
    if (!c.value.isInitialized) return const Center(child: CircularProgressIndicator(color: p2gRed));
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: c,
      builder: (_, v, _) => GestureDetector(
        onTap: () {
          if (v.isPlaying) {
            c.pause();
          } else {
            if (v.position >= v.duration) c.seekTo(Duration.zero);
            c.play();
          }
        },
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c)),
            ),
          ),
          if (!v.isPlaying) const Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
          Positioned(left: 0, right: 0, bottom: 0, child: VideoProgressIndicator(c, allowScrubbing: true, colors: const VideoProgressColors(playedColor: p2gRed))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final offset = _hasVideo ? 1 : 0;
    final total = widget.images.length + offset;
    // Avec vidéo (souvent verticale), la carte est plus haute pour limiter le recadrage.
    return AspectRatio(
      aspectRatio: _hasVideo ? 3 / 4 : 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(children: [
          PageView.builder(
            itemCount: total,
            onPageChanged: (i) {
              if (i != 0) _video?.pause();
              setState(() => _page = i);
            },
            itemBuilder: (_, i) => i < offset
                ? ColoredBox(color: Colors.black, child: _player())
                : ColoredBox(color: Colors.white, child: ProductImage(url: widget.images[i - offset], fit: BoxFit.contain)),
          ),
          if (total > 1) Positioned(right: 10, top: 10, child: Chip(label: Text('${_page + 1}/$total'))),
        ]),
      ),
    );
  }
}
