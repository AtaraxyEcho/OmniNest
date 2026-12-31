import 'dart:typed_data';

/// 单个可选神经语音音色元数据（用于阅读器内个人音色选择与配置中心预设）。
class ReaderTtsVoiceOption {
  const ReaderTtsVoiceOption({
    required this.id,
    required this.label,
    this.language = 'zh-CN',
    this.style = '',
  });

  factory ReaderTtsVoiceOption.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    return ReaderTtsVoiceOption(
      id: id,
      label: json['label']?.toString() ?? id,
      language: json['language']?.toString() ?? 'zh-CN',
      style: json['style']?.toString() ?? '',
    );
  }

  final String id;
  final String label;
  final String language;
  final String style;
}

/// 单个已由管理员配置并开放给读者的神经语音渠道描述。
class ReaderTtsProviderOption {
  const ReaderTtsProviderOption({
    required this.id,
    required this.label,
    this.model = '',
    this.defaultVoice = '',
    this.voices = const <ReaderTtsVoiceOption>[],
  });

  factory ReaderTtsProviderOption.fromJson(Map<String, dynamic> json) {
    final rawVoices = json['voices'];
    final voices =
        rawVoices is List
            ? rawVoices
                .whereType<Map>()
                .map(
                  (item) => ReaderTtsVoiceOption.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .where((v) => v.id.isNotEmpty)
                .toList(growable: false)
            : const <ReaderTtsVoiceOption>[];
    final id = json['id']?.toString().trim().toLowerCase() ?? '';
    return ReaderTtsProviderOption(
      id: id,
      label: json['label']?.toString() ?? id,
      model: json['model']?.toString() ?? '',
      defaultVoice: json['defaultVoice']?.toString() ?? '',
      voices: voices,
    );
  }

  /// `sidecar` / `azure` / `openai`
  final String id;
  final String label;
  final String model;
  final String defaultVoice;
  final List<ReaderTtsVoiceOption> voices;
}

/// 设备本机系统 TTS 可选音色条目（源自 `flutter_tts.getVoices()`）。
class ReaderSystemVoiceOption {
  const ReaderSystemVoiceOption({required this.name, required this.locale});

  final String name;
  final String locale;
}

/// 服务端阅读器多渠道神经语音能力状态（不含任何内部地址或密钥）。
class ReaderTtsConfigStatus {
  const ReaderTtsConfigStatus({
    this.neuralEnabled = false,
    this.provider = 'system',
    this.model = '',
    this.defaultVoice = '',
    this.voices = const <ReaderTtsVoiceOption>[],
    this.providers = const <ReaderTtsProviderOption>[],
  });

  factory ReaderTtsConfigStatus.fromJson(Map<String, dynamic> json) {
    final rawVoices = json['voices'];
    final voices =
        rawVoices is List
            ? rawVoices
                .whereType<Map>()
                .map(
                  (item) => ReaderTtsVoiceOption.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .where((v) => v.id.isNotEmpty)
                .toList(growable: false)
            : const <ReaderTtsVoiceOption>[];
    final rawProviders = json['providers'];
    final providers =
        rawProviders is List
            ? rawProviders
                .whereType<Map>()
                .map(
                  (item) => ReaderTtsProviderOption.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .where((p) => p.id.isNotEmpty && p.id != 'system')
                .toList(growable: false)
            : const <ReaderTtsProviderOption>[];
    return ReaderTtsConfigStatus(
      neuralEnabled: json['neuralEnabled'] == true,
      provider: json['provider']?.toString() ?? 'system',
      model: json['model']?.toString() ?? '',
      defaultVoice: json['defaultVoice']?.toString() ?? '',
      voices: voices,
      providers: providers,
    );
  }

  final bool neuralEnabled;

  /// 默认推荐渠道：`system` / `sidecar` / `azure` / `openai`
  final String provider;
  final String model;
  final String defaultVoice;
  final List<ReaderTtsVoiceOption> voices;

  /// 管理员已启用且就绪的全部神经语音渠道清单（可同时存在多个）。
  final List<ReaderTtsProviderOption> providers;

  /// 兼容旧版单渠道响应的规范化可用渠道列表。
  List<ReaderTtsProviderOption> get effectiveProviders {
    if (providers.isNotEmpty) return providers;
    if (neuralEnabled && provider.isNotEmpty && provider != 'system') {
      final fallbackLabel = switch (provider) {
        'sidecar' => '本地离线',
        'azure' => '微软 Azure',
        'openai' => 'OpenAI 兼容',
        _ => provider,
      };
      return <ReaderTtsProviderOption>[
        ReaderTtsProviderOption(
          id: provider,
          label: fallbackLabel,
          model: model,
          defaultVoice: defaultVoice,
          voices: voices,
        ),
      ];
    }
    return const <ReaderTtsProviderOption>[];
  }

  ReaderTtsProviderOption? providerById(String id) {
    final normalized = id.trim().toLowerCase();
    for (final item in effectiveProviders) {
      if (item.id == normalized) return item;
    }
    return null;
  }
}

/// 合成完成的单句音频载荷（内存缓存与无缝队列播放共用）。
class ReaderTtsAudioClip {
  const ReaderTtsAudioClip({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

/// 管理端配置中心读写用的多渠道 TTS 运行时配置视图（各渠道独立开关、互不互斥，绝不回传明文密钥）。
class ReaderTtsAdminConfig {
  const ReaderTtsAdminConfig({
    this.canManage = false,
    this.defaultProvider = 'system',
    this.sidecarEnabled = false,
    this.sidecarVoice = 'matcha_zh_en',
    this.azureEnabled = false,
    this.azureRegion = 'eastasia',
    this.azureApiKeyConfigured = false,
    this.azureVoice = 'zh-CN-XiaoxiaoNeural',
    this.openAiEnabled = false,
    this.openAiBaseUrl = '',
    this.openAiApiKeyConfigured = false,
    this.openAiModel = 'tts-1',
    this.openAiVoice = 'zh-CN-XiaoxiaoNeural',
  });

  final bool canManage;

  /// 新用户默认推荐渠道：`system` / `sidecar` / `azure` / `openai`
  final String defaultProvider;
  final bool sidecarEnabled;
  final String sidecarVoice;
  final bool azureEnabled;
  final String azureRegion;
  final bool azureApiKeyConfigured;
  final String azureVoice;
  final bool openAiEnabled;
  final String openAiBaseUrl;
  final bool openAiApiKeyConfigured;
  final String openAiModel;
  final String openAiVoice;
}
