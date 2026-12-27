/// 影视类型标准化与中英文映射工具。
///
/// TMDB 剧集/动漫接口常下发复合类型（如 `动作冒险`、`Action & Adventure`、
/// `Sci-Fi & Fantasy`、`War & Politics`）或英文原串。此处统一拆分为细粒度原子类型、
/// 按当前语言环境映射为地道中文或英文并保序去重，供列表筛选、详情顶幕、简介与详情卡共用。
List<String> normalizeVideoGenres(
  Iterable<String> rawGenres, {
  required bool preferZh,
}) {
  final result = <String>[];
  final seen = <String>{};

  void addCanonical(String canonicalKey) {
    final label = _localizedLabel(canonicalKey, preferZh: preferZh);
    final dedupeKey = label.toLowerCase();
    if (seen.add(dedupeKey)) {
      result.add(label);
    }
  }

  void addRaw(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    final dedupeKey = trimmed.toLowerCase();
    if (seen.add(dedupeKey)) {
      result.add(trimmed);
    }
  }

  for (final raw in rawGenres) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final expanded = _expandToken(trimmed);
    if (expanded != null) {
      for (final key in expanded) {
        addCanonical(key);
      }
      continue;
    }
    // 兜底按常见复合分隔符（& / 、 , 与 和）拆分，再逐段识别。
    final parts = trimmed.split(RegExp(r'\s*(?:&|/|、|,|，|与|和)\s*'));
    for (final part in parts) {
      final segment = part.trim();
      if (segment.isEmpty) continue;
      final sub = _expandToken(segment);
      if (sub != null) {
        for (final key in sub) {
          addCanonical(key);
        }
      } else {
        addRaw(segment);
      }
    }
  }

  return result;
}

List<String>? _expandToken(String value) {
  final normalized = value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  return _aliasToCanonicalKeys[normalized];
}

String _localizedLabel(String canonicalKey, {required bool preferZh}) {
  final pair = _canonicalLabels[canonicalKey];
  if (pair == null) return canonicalKey;
  return preferZh ? pair.$1 : pair.$2;
}

const Map<String, (String, String)> _canonicalLabels = {
  'action': ('动作', 'Action'),
  'adventure': ('冒险', 'Adventure'),
  'animation': ('动画', 'Animation'),
  'comedy': ('喜剧', 'Comedy'),
  'crime': ('犯罪', 'Crime'),
  'documentary': ('纪录', 'Documentary'),
  'drama': ('剧情', 'Drama'),
  'family': ('家庭', 'Family'),
  'fantasy': ('奇幻', 'Fantasy'),
  'history': ('历史', 'History'),
  'horror': ('恐怖', 'Horror'),
  'kids': ('儿童', 'Kids'),
  'music': ('音乐', 'Music'),
  'mystery': ('悬疑', 'Mystery'),
  'news': ('新闻', 'News'),
  'politics': ('政治', 'Politics'),
  'reality': ('真人秀', 'Reality'),
  'romance': ('爱情', 'Romance'),
  'sci_fi': ('科幻', 'Sci-Fi'),
  'soap': ('肥皂剧', 'Soap'),
  'talk': ('脱口秀', 'Talk'),
  'thriller': ('惊悚', 'Thriller'),
  'tv_movie': ('电视电影', 'TV Movie'),
  'war': ('战争', 'War'),
  'western': ('西部', 'Western'),
};

const Map<String, List<String>> _aliasToCanonicalKeys = {
  // 复合类型拆分
  'action & adventure': ['action', 'adventure'],
  'action and adventure': ['action', 'adventure'],
  'action/adventure': ['action', 'adventure'],
  '动作冒险': ['action', 'adventure'],
  '动作与冒险': ['action', 'adventure'],
  '动作/冒险': ['action', 'adventure'],
  'sci-fi & fantasy': ['sci_fi', 'fantasy'],
  'sci-fi and fantasy': ['sci_fi', 'fantasy'],
  'science fiction & fantasy': ['sci_fi', 'fantasy'],
  'sci-fi/fantasy': ['sci_fi', 'fantasy'],
  '科幻奇幻': ['sci_fi', 'fantasy'],
  '科幻与奇幻': ['sci_fi', 'fantasy'],
  '科幻/奇幻': ['sci_fi', 'fantasy'],
  'war & politics': ['war', 'politics'],
  'war and politics': ['war', 'politics'],
  '战争政治': ['war', 'politics'],
  '战争与政治': ['war', 'politics'],
  // 原子类型中英文映射
  'action': ['action'],
  '动作': ['action'],
  'adventure': ['adventure'],
  '冒险': ['adventure'],
  'animation': ['animation'],
  'anime': ['animation'],
  '动画': ['animation'],
  'comedy': ['comedy'],
  '喜剧': ['comedy'],
  'crime': ['crime'],
  '犯罪': ['crime'],
  'documentary': ['documentary'],
  '纪录': ['documentary'],
  '纪录片': ['documentary'],
  'drama': ['drama'],
  '剧情': ['drama'],
  'family': ['family'],
  '家庭': ['family'],
  'fantasy': ['fantasy'],
  '奇幻': ['fantasy'],
  'history': ['history'],
  '历史': ['history'],
  'horror': ['horror'],
  '恐怖': ['horror'],
  'kids': ['kids'],
  '儿童': ['kids'],
  'music': ['music'],
  '音乐': ['music'],
  'mystery': ['mystery'],
  '悬疑': ['mystery'],
  'news': ['news'],
  '新闻': ['news'],
  'politics': ['politics'],
  '政治': ['politics'],
  'reality': ['reality'],
  '真人秀': ['reality'],
  'romance': ['romance'],
  '爱情': ['romance'],
  'science fiction': ['sci_fi'],
  'sci-fi': ['sci_fi'],
  'scifi': ['sci_fi'],
  '科幻': ['sci_fi'],
  'soap': ['soap'],
  '肥皂剧': ['soap'],
  'talk': ['talk'],
  '脱口秀': ['talk'],
  'thriller': ['thriller'],
  '惊悚': ['thriller'],
  'tv movie': ['tv_movie'],
  '电视电影': ['tv_movie'],
  'war': ['war'],
  '战争': ['war'],
  'western': ['western'],
  '西部': ['western'],
};
