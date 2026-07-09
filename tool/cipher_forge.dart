// ignore_for_file: avoid_print
// ---------------------------------------------------------------
//  cipher_forge — matches lib/mask/scrambler.dart byte-for-byte.
// ---------------------------------------------------------------
// Run:  dart run tool/cipher_forge.dart
// Paste the printed byte lists into lib/keep/locked_vault.dart.
//
// Always execute via `dart run` (native 64-bit ints). PowerShell
// truncates at 32 bits on Windows and will silently corrupt bytes.
// ---------------------------------------------------------------

const String projectSalt = 'dd_LuXsphere_9r';
const int ringSize = 29;

List<int> _buildRing() {
  int mix = 0xCC9E2D51;
  for (final int c in projectSalt.codeUnits) {
    mix ^= (c * 0x1B873593) & 0xFFFFFFFF;
    mix = ((mix << 15) | (mix >> 17)) & 0xFFFFFFFF;
    mix = (mix * 0xE6546B64 + 0xC2B2AE35) & 0xFFFFFFFF;
  }
  if (mix == 0) mix = 0x9E3779B1;

  int lcg = mix;
  final List<int> ring = List<int>.filled(ringSize, 0);
  for (int i = 0; i < ringSize; i++) {
    lcg = (lcg * 1103515245 + 12345) & 0x7FFFFFFF;
    ring[i] = (lcg >> 11) & 0xFF;
  }
  return ring;
}

final List<int> ring = _buildRing();

List<int> mask(String plain) {
  final List<int> code = plain.codeUnits;
  final List<int> out = List<int>.filled(code.length, 0);
  for (int i = 0; i < code.length; i++) {
    out[i] = (code[i] ^ ring[i % ringSize] ^ ((i * 0x1B) & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, populate later)');
    print('const <int>[],\n');
    return;
  }
  final List<int> packed = mask(plain);
  print('// $label  <=  "$plain"');
  print('const <int>[${packed.join(', ')}],\n');
}

void main() {
  // ── Plaintext values shipped with THIS project. ──
  const String pilotEndpoint = 'https://dropdelluxe.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';

  // Fresh per-project Chrome version. Never copy across projects.
  //  Major=149, minor=0, build in 7500–7900, patch in 10–250.
  const String chromeTag = '149.0.7683.94';
  const String webkitTag = '537.36';

  // Delivered by manager.
  const String trackerKey = '7hxvuG2coWmnGh9B3Zpi2a';
  const String messagingId = '863302728855';

  print('=== Drop Deluxe cipher_forge output ===\n');
  emit('pilotEndpoint', pilotEndpoint);
  emit('gcdBase', gcdBase);
  emit('chromeTag', chromeTag);
  emit('webkitTag', webkitTag);
  emit('trackerKey', trackerKey);
  emit('messagingId', messagingId);
}
