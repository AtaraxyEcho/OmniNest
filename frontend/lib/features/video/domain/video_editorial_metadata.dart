/// 影视编辑级档案元信息与核心主创提取工具。
///
/// 从后端下发的 `metadata`（含 TMDB 刮削落库的 `studios` / `countries` / `status` /
/// `provider` / `externalId`）提取本地化后的制作公司、国家地区、连载/完结状态与数据源标识，
/// 并从原始 `crew` 列表中精准筛选核心主创（排除 Associate Producer、3D Director 等非核心噪声）。
class VideoEditorialMeta {
  const VideoEditorialMeta({
    this.studios = const <String>[],
    this.countries = const <String>[],
    this.statusLabel,
    this.statusTone = VideoStatusTone.neutral,
    this.externalSourceLabel,
  });

  final List<String> studios;
  final List<String> countries;
  final String? statusLabel;
  final VideoStatusTone statusTone;
  final String? externalSourceLabel;

  bool get hasEditorialLine =>
      studios.isNotEmpty ||
      countries.isNotEmpty ||
      (statusLabel != null && statusLabel!.isNotEmpty);

  List<String> get archiveSegments => <String>[
    if (studios.isNotEmpty) studios.take(2).join(' · '),
    if (countries.isNotEmpty) countries.take(2).join(' / '),
  ];
}

enum VideoStatusTone { neutral, active, completed }

/// 主创团队精简条目（用于无头像噪声的纯排版主创网格）。
class VideoCreditItem {
  const VideoCreditItem({
    required this.name,
    required this.roleLabel,
    required this.priority,
  });

  final String name;
  final String roleLabel;
  final int priority;
}

/// 按职衔归并后的主创分组（如「导演：吴锦源 · 李国立 · 梁胜权 · 麦贯之」），
/// 避免多人同职时重复刷屏并挤占其他核心职衔的展示槽位。
class VideoCrewRoleGroup {
  const VideoCrewRoleGroup({
    required this.roleLabel,
    required this.names,
    required this.totalCount,
    required this.priority,
  });

  final String roleLabel;
  final List<String> names;
  final int totalCount;
  final int priority;

  int get overflowCount =>
      totalCount > names.length ? totalCount - names.length : 0;
}

VideoEditorialMeta extractVideoEditorialMeta(
  Map<String, Object?> metadata, {
  required bool preferZh,
}) {
  final studios = _extractStringList(
    metadata['studios'],
    fallbackSingle: metadata['studio'],
    limit: 3,
  );
  final rawCountries = _extractStringList(
    metadata['countries'],
    fallbackSingle: metadata['country'],
    limit: 3,
  );
  final countries = <String>[];
  final seenCountries = <String>{};
  for (final raw in rawCountries) {
    final localized = localizeVideoCountry(raw, preferZh: preferZh);
    if (localized.isNotEmpty && seenCountries.add(localized.toLowerCase())) {
      countries.add(localized);
    }
  }

  final rawStatus = (metadata['status'] ?? '').toString().trim();
  final statusResult = _localizeVideoStatus(rawStatus, preferZh: preferZh);

  final provider = (metadata['provider'] ?? '').toString().trim().toUpperCase();
  final externalId = (metadata['externalId'] ?? '').toString().trim();
  String? externalSource;
  if (provider.isNotEmpty && externalId.isNotEmpty) {
    externalSource = '$provider #$externalId';
  } else if (provider.isNotEmpty) {
    externalSource = provider;
  }

  return VideoEditorialMeta(
    studios: studios,
    countries: countries,
    statusLabel: statusResult?.$1,
    statusTone: statusResult?.$2 ?? VideoStatusTone.neutral,
    externalSourceLabel: externalSource,
  );
}

/// 将 ISO 3166-1 国家码或英文国家名本地化为地道中文或英文。
String localizeVideoCountry(String raw, {required bool preferZh}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final upper = trimmed.toUpperCase();
  final byIso = _countryByIso[upper];
  if (byIso != null) {
    return preferZh ? byIso.$1 : byIso.$2;
  }
  final byName = _countryByName[trimmed.toLowerCase()];
  if (byName != null) {
    return preferZh ? byName.$1 : byName.$2;
  }
  return trimmed;
}

/// 演员表稳定排序：有真实肖像照的演员排在前面，防止无头像条目挤占首屏视觉重心。
List<T> sortCastWithPortraitsFirst<T>(
  Iterable<T> cast,
  String? Function(T item) imageUrlOf,
) {
  final withPortrait = <T>[];
  final withoutPortrait = <T>[];
  for (final member in cast) {
    final url = imageUrlOf(member)?.trim() ?? '';
    if (url.isNotEmpty) {
      withPortrait.add(member);
    } else {
      withoutPortrait.add(member);
    }
  }
  return <T>[...withPortrait, ...withoutPortrait];
}

/// 从原始剧组列表提取核心主创（导演、总导演、主创、编剧/系列构成、原作、音乐、摄影、制片）。
///
/// 显式过滤 Associate Producer、3D Director、Assistant 等边缘职位，
/// 并将兼任多职的同一主创（如导演兼编剧）合并为单条信用记录。
List<VideoCreditItem> extractCoreVideoCrew(
  Iterable<({String name, String? job, String? department})> crew, {
  required bool preferZh,
  int maxItems = 6,
}) {
  final entries = <String, _MutableCredit>{};
  for (final member in crew) {
    final name = member.name.trim();
    if (name.isEmpty) continue;
    final rawJob = (member.job ?? '').trim();
    if (rawJob.isEmpty) continue;
    final matched = _matchCoreCrewRole(rawJob, preferZh: preferZh);
    if (matched == null) continue;

    final key = name.toLowerCase();
    final existing = entries[key];
    if (existing == null) {
      entries[key] = _MutableCredit(
        name: name,
        priority: matched.$2,
        roles: <String>[matched.$1],
      );
    } else {
      if (matched.$2 < existing.priority) {
        existing.priority = matched.$2;
      }
      if (!existing.roles.contains(matched.$1)) {
        existing.roles.add(matched.$1);
      }
    }
  }

  final sorted =
      entries.values.toList()..sort((a, b) => a.priority.compareTo(b.priority));
  return sorted
      .take(maxItems)
      .map(
        (entry) => VideoCreditItem(
          name: entry.name,
          roleLabel: entry.roles.take(2).join(' · '),
          priority: entry.priority,
        ),
      )
      .toList(growable: false);
}

/// 按核心创作职衔分组提取主创名单（对齐 Apple TV+ / Infuse 极简口径）：
/// - 仅保留创作核心（导演/总导演/主创、编剧/系列构成、原作、音乐），剔除制作委员会与各类制片人；
/// - 同一职衔归并为单行，每组默认最多展示 2 位代表姓名（总计最多 3 组），避免长串刷屏；
/// - 无核心创作名单时返回空列表，由页面自动隐藏剧组栏让简介全宽舒展。
List<VideoCrewRoleGroup> groupVideoCrewByRole(
  Iterable<({String name, String? job, String? department})> crew, {
  required bool preferZh,
  int maxGroups = 3,
  int maxNamesPerRole = 2,
}) {
  final groups = <String, _MutableRoleGroup>{};
  for (final member in crew) {
    final name = member.name.trim();
    if (name.isEmpty) continue;
    final rawJob = (member.job ?? '').trim();
    if (rawJob.isEmpty) continue;
    final matched = _matchCoreCrewRole(rawJob, preferZh: preferZh);
    if (matched == null) continue;

    final roleLabel = matched.$1;
    final group = groups.putIfAbsent(
      roleLabel,
      () => _MutableRoleGroup(roleLabel: roleLabel, priority: matched.$2),
    );
    final nameKey = name.toLowerCase();
    if (group.seenNames.add(nameKey)) {
      group.names.add(name);
    }
  }

  final sorted =
      groups.values.toList()..sort((a, b) => a.priority.compareTo(b.priority));
  return sorted
      .take(maxGroups)
      .map(
        (group) => VideoCrewRoleGroup(
          roleLabel: group.roleLabel,
          names: group.names.take(maxNamesPerRole).toList(growable: false),
          totalCount: group.names.length,
          priority: group.priority,
        ),
      )
      .toList(growable: false);
}

class _MutableRoleGroup {
  _MutableRoleGroup({required this.roleLabel, required this.priority});

  final String roleLabel;
  final int priority;
  final List<String> names = <String>[];
  final Set<String> seenNames = <String>{};
}

class _MutableCredit {
  _MutableCredit({
    required this.name,
    required this.priority,
    required this.roles,
  });

  final String name;
  int priority;
  final List<String> roles;
}

(String, int)? _matchCoreCrewRole(String rawJob, {required bool preferZh}) {
  final normalized = rawJob.trim().toLowerCase().replaceAll(
    RegExp(r'\s+'),
    ' ',
  );
  // 仅保留创作核心，显式排除制作委员会制片人与各类边缘/助理职衔。
  if (normalized.contains('producer') ||
      normalized.contains('制片') ||
      normalized.contains('associate') ||
      normalized.contains('assistant') ||
      normalized.contains('3d ') ||
      normalized.contains('casting') ||
      normalized.contains('art director') ||
      normalized.contains('sound director') ||
      normalized.contains('animation director')) {
    return null;
  }
  final spec = _coreCrewRoles[normalized];
  if (spec == null) return null;
  return (preferZh ? spec.$1 : spec.$2, spec.$3);
}

(String, VideoStatusTone)? _localizeVideoStatus(
  String rawStatus, {
  required bool preferZh,
}) {
  if (rawStatus.isEmpty) return null;
  final key = rawStatus.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final matched = _statusLabels[key];
  if (matched == null) {
    return (rawStatus, VideoStatusTone.neutral);
  }
  return (preferZh ? matched.$1 : matched.$2, matched.$3);
}

List<String> _extractStringList(
  Object? rawList, {
  Object? fallbackSingle,
  int limit = 4,
}) {
  final values = <String>[];
  final seen = <String>{};

  void addValue(Object? candidate) {
    if (values.length >= limit || candidate == null) return;
    if (candidate is Map) {
      final iso = (candidate['iso_3166_1'] ?? '').toString().trim();
      final name = (candidate['name'] ?? '').toString().trim();
      final picked = iso.isNotEmpty ? iso : name;
      if (picked.isNotEmpty && seen.add(picked.toLowerCase())) {
        values.add(picked);
      }
      return;
    }
    final text = candidate.toString().trim();
    if (text.isNotEmpty && seen.add(text.toLowerCase())) {
      values.add(text);
    }
  }

  if (rawList is Iterable) {
    for (final item in rawList) {
      addValue(item);
    }
  } else if (rawList is String && rawList.trim().isNotEmpty) {
    addValue(rawList);
  }
  if (values.isEmpty) {
    addValue(fallbackSingle);
  }
  return values;
}

const Map<String, (String, String, int)> _coreCrewRoles = {
  'director': ('导演', 'Director', 1),
  '导演': ('导演', 'Director', 1),
  'chief director': ('总导演', 'Chief Director', 1),
  'series director': ('系列导演', 'Series Director', 1),
  'creator': ('主创', 'Creator', 1),
  '主创': ('主创', 'Creator', 1),
  'series composition': ('系列构成', 'Series Composition', 2),
  'screenplay': ('编剧', 'Screenplay', 2),
  'writer': ('编剧', 'Writer', 2),
  '编剧': ('编剧', 'Writer', 2),
  'story': ('故事', 'Story', 2),
  'original story': ('原作', 'Original Story', 2),
  'novel': ('原作', 'Original Novel', 2),
  'comic book': ('原作漫画', 'Original Manga', 2),
  'original music composer': ('音乐', 'Music', 3),
  'music': ('音乐', 'Music', 3),
  'composer': ('配乐', 'Composer', 3),
};

const Map<String, (String, String, VideoStatusTone)> _statusLabels = {
  'returning series': ('连载中', 'Returning', VideoStatusTone.active),
  'in production': ('制作中', 'In Production', VideoStatusTone.active),
  'post production': ('后期制作', 'Post Production', VideoStatusTone.active),
  'planned': ('筹备中', 'Planned', VideoStatusTone.neutral),
  'pilot': ('试播集', 'Pilot', VideoStatusTone.neutral),
  'ended': ('已完结', 'Ended', VideoStatusTone.completed),
  'released': ('已上映', 'Released', VideoStatusTone.completed),
  'canceled': ('已取消', 'Canceled', VideoStatusTone.neutral),
  'cancelled': ('已取消', 'Canceled', VideoStatusTone.neutral),
};

const Map<String, (String, String)> _countryByIso = {
  'CN': ('中国大陆', 'China'),
  'HK': ('中国香港', 'Hong Kong'),
  'TW': ('中国台湾', 'Taiwan'),
  'JP': ('日本', 'Japan'),
  'KR': ('韩国', 'South Korea'),
  'US': ('美国', 'United States'),
  'GB': ('英国', 'United Kingdom'),
  'UK': ('英国', 'United Kingdom'),
  'FR': ('法国', 'France'),
  'DE': ('德国', 'Germany'),
  'CA': ('加拿大', 'Canada'),
  'AU': ('澳大利亚', 'Australia'),
  'IT': ('意大利', 'Italy'),
  'ES': ('西班牙', 'Spain'),
  'IN': ('印度', 'India'),
  'RU': ('俄罗斯', 'Russia'),
  'SE': ('瑞典', 'Sweden'),
  'DK': ('丹麦', 'Denmark'),
  'NO': ('挪威', 'Norway'),
  'FI': ('芬兰', 'Finland'),
  'TH': ('泰国', 'Thailand'),
  'NZ': ('新西兰', 'New Zealand'),
  'IE': ('爱尔兰', 'Ireland'),
  'BE': ('比利时', 'Belgium'),
  'NL': ('荷兰', 'Netherlands'),
  'PL': ('波兰', 'Poland'),
  'BR': ('巴西', 'Brazil'),
  'MX': ('墨西哥', 'Mexico'),
  'SG': ('新加坡', 'Singapore'),
};

const Map<String, (String, String)> _countryByName = {
  'china': ('中国大陆', 'China'),
  'hong kong': ('中国香港', 'Hong Kong'),
  'taiwan': ('中国台湾', 'Taiwan'),
  'japan': ('日本', 'Japan'),
  'south korea': ('韩国', 'South Korea'),
  'united states of america': ('美国', 'United States'),
  'united states': ('美国', 'United States'),
  'united kingdom': ('英国', 'United Kingdom'),
  'france': ('法国', 'France'),
  'germany': ('德国', 'Germany'),
  'canada': ('加拿大', 'Canada'),
  'australia': ('澳大利亚', 'Australia'),
  'italy': ('意大利', 'Italy'),
  'spain': ('西班牙', 'Spain'),
  'india': ('印度', 'India'),
  'russia': ('俄罗斯', 'Russia'),
};
