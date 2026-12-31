import 'package:omninest/features/reader/domain/reader_models.dart';

/// 阅读器顶层书目分类定义（参考微信读书 / 豆瓣读书 / Apple Books / Calibre 主流分类体系）。
///
/// 原始 `item.genres` 常混杂图书馆主题词（如 `1801-1825--Fiction`、`Napoleonic Wars`）、
/// 出版社/期刊名（如 `周刊少年JUMP`）与众包书名/作者标签（如 `三体`、`刘慈欣`、`国产`）。
/// 顶层分类筛选只聚合为固定、克制的一级标准分类，原始细节标签仍保留在书籍详情与全文搜索中。
class ReaderBookCategory {
  const ReaderBookCategory({
    required this.key,
    required this.labelZh,
    required this.labelEn,
  });

  final String key;
  final String labelZh;
  final String labelEn;

  String label({required bool preferZh}) => preferZh ? labelZh : labelEn;
}

/// 顶层标准书目分类有序清单（决定筛选栏的稳定展示顺序）。
const List<ReaderBookCategory> kReaderBookCategories = <ReaderBookCategory>[
  ReaderBookCategory(key: 'literature', labelZh: '文学名著', labelEn: 'Literature'),
  ReaderBookCategory(key: 'fiction', labelZh: '小说', labelEn: 'Fiction'),
  ReaderBookCategory(
    key: 'scifi_fantasy',
    labelZh: '科幻奇幻',
    labelEn: 'Sci-Fi & Fantasy',
  ),
  ReaderBookCategory(
    key: 'mystery_thriller',
    labelZh: '悬疑推理',
    labelEn: 'Mystery & Thriller',
  ),
  ReaderBookCategory(
    key: 'history_war',
    labelZh: '历史军事',
    labelEn: 'History & War',
  ),
  ReaderBookCategory(
    key: 'philosophy_social',
    labelZh: '社科哲思',
    labelEn: 'Social & Philosophy',
  ),
  ReaderBookCategory(
    key: 'economy_business',
    labelZh: '经管商业',
    labelEn: 'Business & Econ',
  ),
  ReaderBookCategory(
    key: 'science_tech',
    labelZh: '科技科普',
    labelEn: 'Science & Tech',
  ),
  ReaderBookCategory(
    key: 'art_design',
    labelZh: '艺术设计',
    labelEn: 'Art & Design',
  ),
  ReaderBookCategory(
    key: 'life_growth',
    labelZh: '生活成长',
    labelEn: 'Lifestyle & Self',
  ),
  ReaderBookCategory(
    key: 'comics_manga',
    labelZh: '漫画绘本',
    labelEn: 'Comics & Manga',
  ),
];

final Map<String, ReaderBookCategory> _categoryByKey =
    <String, ReaderBookCategory>{
      for (final category in kReaderBookCategories) category.key: category,
    };

/// 将一批原始标签规范映射为标准一级分类键集合（保序、去重，绝不泄漏未映射噪声词）。
Set<String> resolveReaderCategoryKeysFromGenres(Iterable<String>? rawGenres) {
  final keys = <String>{};
  if (rawGenres == null) return keys;
  for (final raw in rawGenres) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    _matchRawToken(trimmed, keys);
  }
  return keys;
}

/// 解析单条书籍/漫画归属的标准一级分类键集合。
Set<String> resolveReaderCategoryKeys(ReaderItem item) {
  final keys = <String>{...resolveReaderCategoryKeysFromGenres(item.genres)};
  if (item.isDisplayedAsComic) {
    keys.add('comics_manga');
  }
  return keys;
}

/// 按当前可见条目集合收集有书可筛的标准一级分类（按固定书目顺序返回，天然上限 11 项）。
///
/// 当调用方已限定在「漫画」类型下时，可传 [excludeComicCategory] 为 true 隐藏冗余的「漫画绘本」项，
/// 优先突出科幻奇幻、悬疑推理等子题材。
List<ReaderBookCategory> collectReaderBookCategories(
  Iterable<ReaderItem> items, {
  bool excludeComicCategory = false,
}) {
  final presentKeys = <String>{};
  for (final item in items) {
    presentKeys.addAll(resolveReaderCategoryKeys(item));
  }
  if (excludeComicCategory) {
    presentKeys.remove('comics_manga');
  }
  if (presentKeys.isEmpty) {
    return const <ReaderBookCategory>[];
  }
  return <ReaderBookCategory>[
    for (final category in kReaderBookCategories)
      if (presentKeys.contains(category.key)) category,
  ];
}

/// 根据分类键返回本地化显示名；未知键返回 null。
String? readerCategoryLabel(String? categoryKey, {required bool preferZh}) {
  if (categoryKey == null) return null;
  final category = _categoryByKey[categoryKey];
  if (category != null) {
    return category.label(preferZh: preferZh);
  }
  // 兼容旧版持久化下来的原始中文/英文标签（例如历史 SharedPreferences 中的 '科幻'）。
  final mapped = resolveReaderCategoryKeysFromGenres(<String>[categoryKey]);
  if (mapped.isNotEmpty) {
    return _categoryByKey[mapped.first]?.label(preferZh: preferZh);
  }
  return null;
}

/// 判断条目是否命中当前分类筛选（兼容标准分类键与旧版持久化原始标签）。
bool matchesReaderCategoryFilter(ReaderItem item, String? selectedCategory) {
  if (selectedCategory == null || selectedCategory.trim().isEmpty) {
    return true;
  }
  final normalized = selectedCategory.trim();
  final itemCategories = resolveReaderCategoryKeys(item);
  if (_categoryByKey.containsKey(normalized)) {
    return itemCategories.contains(normalized);
  }
  // 兼容旧版持久化的原始值：若能映射到标准分类则按标准分类匹配，否则兜底按原始标签匹配。
  final mappedSelected = resolveReaderCategoryKeysFromGenres(<String>[
    normalized,
  ]);
  if (mappedSelected.isNotEmpty) {
    return itemCategories.any(mappedSelected.contains);
  }
  final lower = normalized.toLowerCase();
  return (item.genres ?? const <String>[]).any(
    (genre) => genre.trim().toLowerCase() == lower,
  );
}

final RegExp _compoundSplit = RegExp(r'(?:--|/|·|\||,|，|;|；|、|\s+&\s+)');

void _matchRawToken(String raw, Set<String> out) {
  final whole = _normalizePhrase(raw);
  if (whole.isEmpty) return;
  final wholeExact = _exactAliasToCategories[whole];
  if (wholeExact != null) {
    out.addAll(wholeExact);
    return;
  }

  // 拆分图书馆复合主题词（例如 "1801-1825--Fiction"、"Fiction / Classics"）逐段识别。
  final segments = raw.split(_compoundSplit);
  for (final rawSeg in segments) {
    final seg = _normalizePhrase(rawSeg);
    if (seg.length < 2) continue;
    final exact = _exactAliasToCategories[seg];
    if (exact != null) {
      out.addAll(exact);
      continue;
    }
    _matchHeuristicStems(seg, out);
  }
}

String _normalizePhrase(String raw) {
  return raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

void _matchHeuristicStems(String seg, Set<String> out) {
  // 过滤纯年份/分类号（例如 "1801-1825"、"i247.5"）。
  if (RegExp(r'^[a-z]{0,3}\d[\d.\-\s]*$').hasMatch(seg)) {
    return;
  }

  // 中文词根匹配（高信噪比，不匹配人名/书名/期刊名）
  if (_containsAny(seg, const [
    '科幻',
    '赛博朋克',
    '太空歌剧',
    '奇幻',
    '玄幻',
    '魔幻',
    '仙侠',
    '武侠',
    '轻小说',
    '异世界',
  ])) {
    out.add('scifi_fantasy');
  }
  if (_containsAny(seg, const ['悬疑', '推理', '侦探', '惊悚', '恐怖', '犯罪', '灵异'])) {
    out.add('mystery_thriller');
  }
  if (_containsAny(seg, const [
    '历史',
    '史学',
    '古代史',
    '近代史',
    '军事',
    '战争',
    '传记',
    '回忆录',
    '自传',
    '纪实',
  ])) {
    out.add('history_war');
  }
  if (_containsAny(seg, const [
    '文学',
    '名著',
    '散文',
    '随笔',
    '诗歌',
    '诗词',
    '戏剧',
    '剧本',
    '杂文',
    '寓言',
    '经典',
  ])) {
    out.add('literature');
  }
  if (_containsAny(seg, const ['小说', '言情', '都市', '青春', '校园'])) {
    out.add('fiction');
  }
  if (_containsAny(seg, const [
    '哲学',
    '哲思',
    '社会学',
    '社科',
    '政治',
    '法律',
    '法学',
    '心理学',
    '人类学',
    '宗教',
    '思想',
    '文化',
    '伦理',
    '逻辑',
    '马克思',
  ])) {
    out.add('philosophy_social');
  }
  if (_containsAny(seg, const [
    '经济',
    '金融',
    '商业',
    '管理',
    '投资',
    '理财',
    '经管',
    '营销',
    '创业',
    '资本',
  ])) {
    out.add('economy_business');
  }
  if (_containsAny(seg, const [
    '科技',
    '科普',
    '科学',
    '计算机',
    '编程',
    '软件',
    '算法',
    '互联网',
    '人工智能',
    '数学',
    '物理',
    '化学',
    '生物',
    '天文',
    '医学',
    '自然',
  ])) {
    out.add('science_tech');
  }
  if (_containsAny(seg, const [
    '艺术',
    '设计',
    '建筑',
    '摄影',
    '音乐',
    '电影',
    '绘画',
    '插画',
    '画集',
    '美学',
    '书法',
  ])) {
    out.add('art_design');
  }
  if (_containsAny(seg, const [
    '生活',
    '旅行',
    '游记',
    '美食',
    '烹饪',
    '健康',
    '养生',
    '教育',
    '育儿',
    '成长',
    '职场',
    '心理自助',
    '自我提升',
  ])) {
    out.add('life_growth');
  }
  if (_containsAny(seg, const ['漫画', '日漫', '国漫', '美漫', '条漫', '绘本', '连环画'])) {
    out.add('comics_manga');
  }

  // 英文词界匹配（准确归并 BISAC / Open Library / Project Gutenberg 主题词）
  if (_hasWord(seg, const [
    'sci-fi',
    'scifi',
    'science fiction',
    'fantasy',
    'cyberpunk',
    'dystopia',
    'dystopian',
    'light novel',
  ])) {
    out.add('scifi_fantasy');
  }
  if (_hasWord(seg, const [
    'mystery',
    'detective',
    'thriller',
    'suspense',
    'crime',
    'horror',
    'noir',
  ])) {
    out.add('mystery_thriller');
  }
  if (_hasWord(seg, const [
    'history',
    'historical',
    'war',
    'wars',
    'military',
    'napoleonic',
    'biography',
    'autobiography',
    'memoir',
    'memoirs',
    'chronicle',
  ])) {
    out.add('history_war');
  }
  if (_hasWord(seg, const [
    'literature',
    'literary',
    'classic',
    'classics',
    'poetry',
    'poems',
    'drama',
    'essays',
    'essay',
    'prose',
    'criticism',
  ])) {
    out.add('literature');
  }
  if (_hasWord(seg, const [
    'fiction',
    'novel',
    'novels',
    'romance',
    'short stories',
    'stories',
  ])) {
    // 若仅命中 "war stories"，优先保留更具体的历史军事而不再泛化为小说。
    if (!out.contains('history_war') || seg.contains('fiction')) {
      out.add('fiction');
    }
  }
  if (_hasWord(seg, const [
    'philosophy',
    'sociology',
    'politics',
    'political',
    'psychology',
    'anthropology',
    'religion',
    'theology',
    'social science',
    'law',
    'ethics',
    'culture',
  ])) {
    out.add('philosophy_social');
  }
  if (_hasWord(seg, const [
    'economics',
    'economy',
    'business',
    'finance',
    'management',
    'investing',
    'marketing',
    'capitalism',
  ])) {
    out.add('economy_business');
  }
  if (_hasWord(seg, const [
    'science',
    'technology',
    'computer',
    'computers',
    'programming',
    'software',
    'mathematics',
    'physics',
    'biology',
    'medicine',
    'engineering',
    'astronomy',
    'nature',
  ])) {
    out.add('science_tech');
  }
  if (_hasWord(seg, const [
    'art',
    'arts',
    'design',
    'architecture',
    'photography',
    'music',
    'film',
    'cinema',
    'illustration',
    'aesthetics',
  ])) {
    out.add('art_design');
  }
  if (_hasWord(seg, const [
    'travel',
    'cooking',
    'food',
    'health',
    'fitness',
    'education',
    'self-help',
    'lifestyle',
    'parenting',
  ])) {
    out.add('life_growth');
  }
  if (_hasWord(seg, const [
    'manga',
    'comic',
    'comics',
    'graphic novel',
    'graphic novels',
    'shonen',
    'seinen',
    'shojo',
  ])) {
    out.add('comics_manga');
  }
}

bool _containsAny(String haystack, List<String> needles) {
  for (final needle in needles) {
    if (haystack.contains(needle)) return true;
  }
  return false;
}

bool _hasWord(String haystack, List<String> words) {
  for (final word in words) {
    final pattern = RegExp('(?:^|[^a-z])${RegExp.escape(word)}(?:\$|[^a-z])');
    if (pattern.hasMatch(haystack)) return true;
  }
  return false;
}

const Map<String, List<String>> _exactAliasToCategories =
    <String, List<String>>{
      // 复合直达映射
      'historical fiction': <String>['history_war', 'fiction'],
      '历史小说': <String>['history_war', 'fiction'],
      '科幻小说': <String>['scifi_fantasy', 'fiction'],
      '悬疑小说': <String>['mystery_thriller', 'fiction'],
      '推理小说': <String>['mystery_thriller', 'fiction'],
      '奇幻小说': <String>['scifi_fantasy', 'fiction'],
      '武侠小说': <String>['scifi_fantasy', 'fiction'],
      '文学评论': <String>['literature'],
      'literary criticism': <String>['literature'],
      'literary fiction': <String>['literature', 'fiction'],
      'war stories': <String>['history_war'],
      'napoleonic wars': <String>['history_war'],
      // 单一标准分类直达
      '文学名著': <String>['literature'],
      '文学': <String>['literature'],
      '名著': <String>['literature'],
      '小说': <String>['fiction'],
      '科幻奇幻': <String>['scifi_fantasy'],
      '科幻': <String>['scifi_fantasy'],
      '硬科幻': <String>['scifi_fantasy'],
      '奇幻': <String>['scifi_fantasy'],
      '悬疑推理': <String>['mystery_thriller'],
      '悬疑': <String>['mystery_thriller'],
      '推理': <String>['mystery_thriller'],
      '历史军事': <String>['history_war'],
      '历史': <String>['history_war'],
      '军事': <String>['history_war'],
      '社科哲思': <String>['philosophy_social'],
      '社科': <String>['philosophy_social'],
      '哲学': <String>['philosophy_social'],
      '政治': <String>['philosophy_social'],
      '经管商业': <String>['economy_business'],
      '经济': <String>['economy_business'],
      '科技科普': <String>['science_tech'],
      '科普': <String>['science_tech'],
      '艺术设计': <String>['art_design'],
      '艺术': <String>['art_design'],
      '生活成长': <String>['life_growth'],
      '生活': <String>['life_growth'],
      '漫画绘本': <String>['comics_manga'],
      '漫画': <String>['comics_manga'],
      'manga': <String>['comics_manga'],
      'comics': <String>['comics_manga'],
    };
