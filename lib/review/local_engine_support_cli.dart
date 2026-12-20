import 'dart:io';
import 'local_engine_manifest.dart';

// Command-line tests inject a private scratch directory. Never pick HOME.
Future<Directory> localReviewSupport() async =>
    throw const LocalReviewException('unsupported');
