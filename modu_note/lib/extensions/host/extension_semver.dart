/// Strict SemVer 2.0.0 value used for installed extension policy decisions.
class ExtensionSemVer implements Comparable<ExtensionSemVer> {
  /// Creates a parsed semantic version.
  const ExtensionSemVer({
    required this.major,
    required this.minor,
    required this.patch,
    required this.prerelease,
    required this.build,
    required this.original,
  });

  /// Major version.
  final int major;

  /// Minor version.
  final int minor;

  /// Patch version.
  final int patch;

  /// Prerelease identifiers.
  final List<String> prerelease;

  /// Build metadata identifiers.
  final List<String> build;

  /// Original version string.
  final String original;

  static final RegExp _pattern = RegExp(
    r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
    r'(?:-((?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*)'
    r'(?:\.(?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*))*))?'
    r'(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$',
  );

  /// Parses [version] as strict SemVer 2.0.0.
  factory ExtensionSemVer.parse(String version) {
    final RegExpMatch? match = _pattern.firstMatch(version);
    if (match == null) {
      throw ExtensionSemVerException(version);
    }
    return ExtensionSemVer(
      major: int.parse(match.group(1)!),
      minor: int.parse(match.group(2)!),
      patch: int.parse(match.group(3)!),
      prerelease: _splitIdentifiers(match.group(4)),
      build: _splitIdentifiers(match.group(5)),
      original: version,
    );
  }

  /// Returns whether [version] is strict SemVer 2.0.0.
  static bool isValid(String version) {
    return _pattern.hasMatch(version);
  }

  @override
  int compareTo(ExtensionSemVer other) {
    final int majorComparison = major.compareTo(other.major);
    if (majorComparison != 0) {
      return majorComparison;
    }
    final int minorComparison = minor.compareTo(other.minor);
    if (minorComparison != 0) {
      return minorComparison;
    }
    final int patchComparison = patch.compareTo(other.patch);
    if (patchComparison != 0) {
      return patchComparison;
    }
    return _comparePrerelease(prerelease, other.prerelease);
  }

  @override
  String toString() {
    return original;
  }
}

/// Error thrown when a version is not strict SemVer 2.0.0.
class ExtensionSemVerException implements Exception {
  /// Creates a semantic version parse error.
  const ExtensionSemVerException(this.version);

  /// Rejected version string.
  final String version;

  @override
  String toString() {
    return 'Invalid extension SemVer: $version';
  }
}

List<String> _splitIdentifiers(String? value) {
  if (value == null || value.isEmpty) {
    return const <String>[];
  }
  return List<String>.unmodifiable(value.split('.'));
}

int _comparePrerelease(List<String> left, List<String> right) {
  if (left.isEmpty && right.isEmpty) {
    return 0;
  }
  if (left.isEmpty) {
    return 1;
  }
  if (right.isEmpty) {
    return -1;
  }
  final int length = left.length < right.length ? left.length : right.length;
  for (int index = 0; index < length; index += 1) {
    final int comparison = _comparePrereleaseIdentifier(
      left[index],
      right[index],
    );
    if (comparison != 0) {
      return comparison;
    }
  }
  return left.length.compareTo(right.length);
}

int _comparePrereleaseIdentifier(String left, String right) {
  final int? leftNumber = _numericIdentifier(left);
  final int? rightNumber = _numericIdentifier(right);
  if (leftNumber != null && rightNumber != null) {
    return leftNumber.compareTo(rightNumber);
  }
  if (leftNumber != null) {
    return -1;
  }
  if (rightNumber != null) {
    return 1;
  }
  return left.compareTo(right);
}

int? _numericIdentifier(String value) {
  if (!RegExp(r'^(0|[1-9]\d*)$').hasMatch(value)) {
    return null;
  }
  return int.parse(value);
}
