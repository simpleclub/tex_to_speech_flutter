import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;

/// The hash that identifies a crate's precompiled binaries.
abstract final class CrateHash {
  static const _crateFiles = ['Cargo.toml', 'Cargo.lock', 'build.rs'];

  /// The path dependencies of the crate, relative to its directory.
  static const _pathDependencies = ['../../tex_to_speech_core'];

  // Cargo resolves a path dependency from the lockfile of the crate that
  // depends on it, so the dependency's own `Cargo.lock` never reaches the
  // binary.
  static const _pathDependencyFiles = ['Cargo.toml', 'build.rs'];

  /// The files whose content makes up the hash of the crate in
  /// [crateDirectory], in hashing order.
  ///
  /// Includes the sources of the crate's path dependencies, which are compiled
  /// into the same binary.
  static List<File> files(Directory crateDirectory) {
    return [
      ..._sourcesAndFiles(crateDirectory.path, _crateFiles),
      for (final dependency in _pathDependencies)
        ..._sourcesAndFiles(
          path.normalize(path.join(crateDirectory.path, dependency)),
          _pathDependencyFiles,
        ),
    ];
  }

  static List<File> _sourcesAndFiles(String directory, List<String> names) {
    final files =
        Directory(path.join(directory, 'src'))
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final name in names) {
      final file = File(path.join(directory, name));
      if (file.existsSync()) {
        files.add(file);
      }
    }
    return files;
  }

  /// The hex-encoded hash of [files].
  static String compute(List<File> files) {
    final bytes = BytesBuilder(copy: false);
    for (final file in files) {
      // Hashed line by line so checkouts with converted line endings match.
      for (final line in const LineSplitter().convert(
        file.readAsStringSync(),
      )) {
        bytes.add(utf8.encode(line));
      }
    }
    final digest = sha256.convert(bytes.takeBytes()).bytes.sublist(0, 16);
    return [
      for (final byte in digest) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}
