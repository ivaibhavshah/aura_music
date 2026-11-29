import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../services/aura_link_service.dart';

class ImportPlaylistDialog extends StatefulWidget {
  const ImportPlaylistDialog({super.key});

  @override
  State<ImportPlaylistDialog> createState() => _ImportPlaylistDialogState();
}

class _ImportPlaylistDialogState extends State<ImportPlaylistDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _ytUrlController = TextEditingController();
  final TextEditingController _saavnUrlController = TextEditingController();
  final TextEditingController _spotifyUrlController = TextEditingController();
  final TextEditingController _listNameController = TextEditingController(text: 'My Custom Mix');
  final TextEditingController _textTracksController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _ytUrlController.dispose();
    _saavnUrlController.dispose();
    _spotifyUrlController.dispose();
    _listNameController.dispose();
    _textTracksController.dispose();
    super.dispose();
  }

  Future<bool> _tryHandleAuraLink(String input) async {
    final parsed = AuraLinkService.parse(input);
    if (parsed == null) return false;

    final provider = context.read<MusicProvider>();
    if (parsed is AuraPlaylistLink) {
      await provider.importAuraPlaylist(parsed.playlist);
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported Aura Music playlist: ${parsed.playlist.name}'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
      return true;
    } else if (parsed is AuraSongLink) {
      await provider.playSong(parsed.song);
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Playing shared song: ${parsed.song.title}'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
      return true;
    }
    return false;
  }

  Future<void> _handleYouTubeImport() async {
    final url = _ytUrlController.text.trim();
    if (url.isEmpty) {
      setState(() => _errorMessage = 'Please enter a YouTube or YouTube Music playlist URL');
      return;
    }
    if (await _tryHandleAuraLink(url) || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<MusicProvider>();
    final success = await provider.importYouTubePlaylist(url);

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('YouTube Playlist imported successfully!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      } else {
        setState(() => _errorMessage = 'Could not load YouTube playlist. Make sure the playlist is Public.');
      }
    }
  }

  Future<void> _handleJioSaavnImport() async {
    final url = _saavnUrlController.text.trim();
    if (url.isEmpty) {
      setState(() => _errorMessage = 'Please enter a JioSaavn playlist/album URL or token');
      return;
    }
    if (await _tryHandleAuraLink(url) || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<MusicProvider>();
    final success = await provider.importJioSaavnPlaylist(url);

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('JioSaavn Playlist imported successfully!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      } else {
        setState(() => _errorMessage = 'Could not load JioSaavn playlist. Check URL or token.');
      }
    }
  }

  Future<void> _handleSpotifyImport() async {
    final url = _spotifyUrlController.text.trim();
    if (url.isEmpty) {
      setState(() => _errorMessage = 'Please enter a Spotify playlist or album URL');
      return;
    }
    if (await _tryHandleAuraLink(url) || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<MusicProvider>();
    final success = await provider.importSpotifyPlaylist(url);

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Spotify Playlist imported successfully!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      } else {
        setState(() => _errorMessage = 'Could not load Spotify playlist. Check if link is public or valid.');
      }
    }
  }

  Future<void> _handleTextImport() async {
    final name = _listNameController.text.trim();
    final text = _textTracksController.text.trim();
    if (text.isEmpty) {
      setState(() => _errorMessage = 'Please enter at least one song line.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final provider = context.read<MusicProvider>();
    await provider.importTextPlaylist(name.isEmpty ? 'Imported Mix' : name, text);

    if (mounted) {
      setState(() => _isLoading = false);
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Custom song list imported successfully!'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF161B26),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Import Playlist',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TabBar(
              controller: _tabController,
              indicatorColor: const Color(0xFF10B981),
              labelColor: const Color(0xFF10B981),
              unselectedLabelColor: Colors.white54,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(
                  icon: Icon(Icons.video_collection_rounded, size: 20),
                  text: 'YouTube',
                ),
                Tab(
                  icon: Icon(Icons.graphic_eq_rounded, size: 20),
                  text: 'JioSaavn',
                ),
                Tab(
                  icon: Icon(Icons.queue_music_rounded, size: 20),
                  text: 'Spotify',
                ),
                Tab(
                  icon: Icon(Icons.edit_note_rounded, size: 20),
                  text: 'Text List',
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ),
            SizedBox(
              height: 230,
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: YouTube
                  _buildUrlTab(
                    controller: _ytUrlController,
                    hintText: 'https://youtube.com/playlist?list=... or music.youtube.com/...',
                    helperText: 'Paste any YouTube or YouTube Music public playlist link',
                    buttonText: 'Import YouTube Playlist',
                    onImport: _handleYouTubeImport,
                  ),

                  // Tab 2: JioSaavn
                  _buildUrlTab(
                    controller: _saavnUrlController,
                    hintText: 'https://www.jiosaavn.com/featured/... or token',
                    helperText: 'Paste JioSaavn playlist or album URL',
                    buttonText: 'Import JioSaavn Playlist',
                    onImport: _handleJioSaavnImport,
                  ),

                  // Tab 3: Spotify
                  _buildUrlTab(
                    controller: _spotifyUrlController,
                    hintText: 'https://open.spotify.com/playlist/...',
                    helperText: 'Paste public Spotify playlist link',
                    buttonText: 'Import Spotify Playlist',
                    onImport: _handleSpotifyImport,
                  ),

                  // Tab 4: Text List
                  _buildTextTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUrlTab({
    required TextEditingController controller,
    required String hintText,
    required String helperText,
    required String buttonText,
    required VoidCallback onImport,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
            suffixIcon: IconButton(
              icon: const Icon(Icons.paste_rounded, color: Colors.white54, size: 20),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data?.text != null) {
                  controller.text = data!.text!.trim();
                }
              },
            ),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          helperText,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        const Spacer(),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _isLoading ? null : onImport,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                )
              : Text(
                  buttonText,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
        ),
      ],
    );
  }

  Widget _buildTextTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _listNameController,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            labelText: 'Playlist Name',
            labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: TextField(
            controller: _textTracksController,
            maxLines: 4,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Kesariya - Arijit Singh\nApna Bana Le - Arijit Singh\nStarboy - The Weeknd',
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _isLoading ? null : _handleTextImport,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                )
              : const Text('Import List', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
