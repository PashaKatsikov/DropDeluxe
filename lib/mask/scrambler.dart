import 'dart:typed_data';

// ─────────────────────────────────────────────────────────────
//   scrambler — per-project string masking
// ─────────────────────────────────────────────────────────────
// Sensitive URLs, keys and identifiers are stored as plain
// integer lists that are XOR-blended against a locally derived
// keystream. Nothing ships as a plaintext literal.
//
// Algorithm chosen for THIS project (differs slightly from the
// template so two apps built from the same template do not share
// byte-for-byte encoded output for the same input):
//
//   1. Seed → 32-bit Murmur3-style avalanche (mix constants
//      picked below).
//   2. That state feeds a Linear-Congruential Generator to fill
//      a [_keyRing] byte ring.
//   3. Each output byte = plain[i] ^ ring[i % ring.length]
//                                  ^ (i * 0x1B & 0xFF).
//      The `i * 0x1B` positional term breaks constant runs and
//      differs from the template's `i & 0xFF` — two identical
//      plaintexts encode to different bytes here.
//
// Do NOT copy [_projectSalt] or [_keyRing] length values into a
// sibling project — the whole point is that each build has its
// own scrambled at-rest form.

const String _projectSalt = 'dd_LuXsphere_9r'; // 15-char opaque salt
const int _ringSize = 29; // co-prime with 24 (template default)

Uint8List _computeRing() {
  int mix = 0xCC9E2D51;
  for (final int c in _projectSalt.codeUnits) {
    mix ^= (c * 0x1B873593) & 0xFFFFFFFF;
    mix = ((mix << 15) | (mix >> 17)) & 0xFFFFFFFF;
    mix = (mix * 0xE6546B64 + 0xC2B2AE35) & 0xFFFFFFFF;
  }
  if (mix == 0) mix = 0x9E3779B1;

  int lcg = mix;
  final Uint8List ring = Uint8List(_ringSize);
  for (int i = 0; i < _ringSize; i++) {
    lcg = (lcg * 1103515245 + 12345) & 0x7FFFFFFF;
    ring[i] = (lcg >> 11) & 0xFF;
  }
  return ring;
}

final Uint8List _ring = _computeRing();

/// Reverses a masked byte list back into the original UTF-16 string.
/// Empty in → empty out (safe path used before real secrets land).
String unmask(List<int> masked) {
  if (masked.isEmpty) return '';
  final Uint8List raw = Uint8List(masked.length);
  for (int i = 0; i < masked.length; i++) {
    raw[i] = (masked[i] ^ _ring[i % _ringSize] ^ ((i * 0x1B) & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(raw);
}
