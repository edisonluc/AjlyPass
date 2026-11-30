String formatOpenTime([DateTime? now]) {
  final n = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${n.year}-${n.month}-${n.day} ${n.hour}:${two(n.minute)}:${two(n.second)}';
}

List<int> hexToBytes(String h) {
  final s = h.replaceAll(RegExp(r'[\s,]'), '');
  final out = <int>[];
  for (var i = 0; i + 1 < s.length; i += 2) {
    out.add(int.parse(s.substring(i, i + 2), radix: 16));
  }
  return out;
}

String bytesHex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0').toUpperCase()).join();

String prettyMac(String raw) {
  final clean = raw.toUpperCase().replaceAll(':', '').trim();
  if (clean.length != 12) return raw.toUpperCase();
  final parts = <String>[];
  for (var i = 0; i < 12; i += 2) {
    parts.add(clean.substring(i, i + 2));
  }
  return parts.join(':');
}

bool bytesContain(List<int> hay, List<int> needle) {
  if (needle.isEmpty || hay.length < needle.length) return false;
  for (var i = 0; i <= hay.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

class RoomTitleParts {
  final String building;
  final String heroName;
  final String shortNode;
  const RoomTitleParts(this.building, this.heroName, this.shortNode);
}

RoomTitleParts parseRoomParts(String address, {String activeProfile = ''}) {
  final trimmed = address.trim();
  if (trimmed.isEmpty) {
    final prof = activeProfile.trim();
    if (prof.isNotEmpty && prof != '默认') {
      return RoomTitleParts('智能门锁', prof, prof);
    }
    return const RoomTitleParts('智能门锁', '房门锁', '房门');
  }
  final m = RegExp(r'^(.*?栋)\s*(\d+[A-Za-z]?)(?:房|室)?$').firstMatch(trimmed);
  if (m != null) {
    final bld = m.group(1)!.trim();
    final room = m.group(2)!.trim();
    return RoomTitleParts(bld, '$room 房门锁', '$room 房门');
  }
  final tailNum = RegExp(r'(\d{3,4})$').firstMatch(trimmed);
  if (tailNum != null) {
    final room = tailNum.group(1)!;
    final prefix = trimmed.substring(0, tailNum.start).trim();
    return RoomTitleParts(
      prefix.isEmpty ? trimmed : prefix,
      '$room 房门锁',
      '$room 房门',
    );
  }
  return RoomTitleParts(trimmed, '房门锁', '房门');
}
