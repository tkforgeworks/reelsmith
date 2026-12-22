import 'package:flutter/services.dart';

/// The app's albums in the phone's gallery (folders under Movies), through Android's MediaStore (android/.../Gallery.kt). The app needs no
/// permission for files it added itself, but it can only remove those.
class Gallery {
  const Gallery([this._channel = const MethodChannel('reelsmith/gallery')]);

  final MethodChannel _channel;

  /// One copy of every day's clip.
  static const clipsAlbum = 'Reelsmith';

  /// The finished videos, apart from the clips they're made of.
  static const videosAlbum = 'Reelsmith videos';

  /// Copies the video at [path] into [album] as [name] and returns its URI.
  Future<String> saveVideo({
    required String path,
    required String name,
    String album = clipsAlbum,
  }) async {
    final uri = await _channel.invokeMethod<String>('saveVideo', {
      'path': path,
      'name': name,
      'album': album,
    });
    return uri!;
  }

  /// Removes the copy at [uri] if it is still the one saved as [name].
  /// Returns false when there was nothing to remove, e.g. because the user
  /// already deleted it or the app was reinstalled since.
  Future<bool> delete({required String uri, required String name}) async =>
      await _channel.invokeMethod<bool>('delete', {'uri': uri, 'name': name}) ??
      false;

  /// Whether the copy at [uri] is still there.
  Future<bool> exists(String uri) async =>
      await _channel.invokeMethod<bool>('exists', {'uri': uri}) ?? false;
}
