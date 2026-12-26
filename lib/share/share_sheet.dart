import 'package:share_plus/share_plus.dart';

/// Opens Android's share sheet, so the user picks the app (email, chat,
/// Drive). The REEL-3 test screen shares its report with it, and the finished
/// video (`lib/reel/`) uses [shareVideo].
class ShareSheet {
  const ShareSheet._();

  /// Shares plain [text]. [subject] fills the subject line when the user
  /// picks an email app.
  static Future<ShareResult> shareText(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));

  /// Shares the video file at [path], with optional [text] alongside it.
  static Future<ShareResult> shareVideo(
    String path, {
    String? text,
    String? subject,
  }) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(path, mimeType: 'video/mp4')],
      text: text,
      subject: subject,
    ),
  );
}
