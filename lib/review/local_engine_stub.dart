import 'local_engine_manifest.dart';

final class LocalReviewEngine {
  LocalReviewEngine({this.networkAllowed = false});
  bool networkAllowed;
  bool get supported => false;
  LocalReviewManifest? get manifest => null;
  Future<bool> isReady() async => false;
  Future<void> install({
    bool confirmed = false,
    void Function(int received, int total)? progress,
  }) async => throw const LocalReviewException('unsupported');
  void cancel() {}
  Future<String> complete({
    required String prompt,
    required String grammar,
    int maxTokens = 128,
  }) async => throw const LocalReviewException('unsupported');
  Future<void> uninstall() async =>
      throw const LocalReviewException('unsupported');
}
