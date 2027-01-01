// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'OmniNest';

  @override
  String get mobileNavHome => '首页';

  @override
  String get mobileNavFiles => '文件';

  @override
  String get mobileNavMusic => '音乐';

  @override
  String get mobileNavVisual => '影像';

  @override
  String get mobileNavReader => '阅读';

  @override
  String get mobileOfflineBanner => '当前处于离线状态，部分操作暂不可用';

  @override
  String get fullscreenEnterShortcut => '全屏（F11）';

  @override
  String get fullscreenExitShortcut => '退出全屏（F11）';

  @override
  String get portalImmersiveModeEnter => '沉浸模式';

  @override
  String get portalImmersiveModeExit => '退出沉浸模式';

  @override
  String get searchTitle => '搜索';

  @override
  String get searchHint => '搜索文件、书籍、视频…';

  @override
  String get searchEmptyQuery => '输入关键词开始搜索';

  @override
  String get searchEmptyResult => '未找到匹配结果';

  @override
  String get searchFailed => '搜索失败';

  @override
  String get searchScopeAll => '全部';

  @override
  String get searchGroupFile => '文件';

  @override
  String get searchGroupBook => '书籍';

  @override
  String get searchGroupVideo => '视频';

  @override
  String get searchGroupMusic => '音乐';

  @override
  String get searchGroupPhoto => '照片';

  @override
  String get searchGroupCommand => '命令';

  @override
  String get searchPaletteHint => '搜索媒体、音乐、书籍、文件，或输入命令…';

  @override
  String get searchFooterNavigate => '导航';

  @override
  String get searchFooterSelect => '选择';

  @override
  String get searchFooterFilter => '筛选';

  @override
  String get searchFooterClose => '关闭';

  @override
  String tasksTimeMinutesAgo(Object count) {
    return '$count 分钟前';
  }

  @override
  String tasksTimeHoursAgo(Object count) {
    return '$count 小时前';
  }

  @override
  String tasksTimeDaysAgo(Object count) {
    return '$count 天前';
  }

  @override
  String get settingsTitle => '设置';

  @override
  String settingsLoadFailed(Object error) {
    return '加载失败：$error';
  }

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色模式';

  @override
  String get settingsThemeDark => '深色模式';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLanguageChinese => '中文';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsNotification => '通知';

  @override
  String get settingsNotificationEnable => '启用通知';

  @override
  String get settingsNotificationEnableHint => '接收系统推送通知';

  @override
  String get settingsEmailNotification => '邮件通知';

  @override
  String get settingsEmailNotificationHint => '通过邮件接收重要通知';

  @override
  String get settingsSyncOffline => '同步与离线';

  @override
  String get settingsSyncOfflineHint => '管理在线同步状态和离线内容';

  @override
  String get settingsSecurity => '安全与设备';

  @override
  String get settingsSecurityHint => '管理密码和当前登录会话';

  @override
  String get settingsAbout => '关于 OmniNest';

  @override
  String get settingsAboutHint => '版本 0.1.0';

  @override
  String get setupTitle => '首次安装';

  @override
  String get setupSubtitle => '创建此 OmniNest 实例的超级管理员账户。';

  @override
  String get setupUnavailableTitle => '安装向导尚未就绪';

  @override
  String get setupUnavailableMessage =>
      '请在服务端配置至少 32 个字符的 OMNINEST_SETUP_TOKEN，然后重启后端。';

  @override
  String get setupToken => '安装令牌';

  @override
  String get setupTokenHint => '输入服务端配置的安装令牌';

  @override
  String get setupInstanceName => '实例名称';

  @override
  String get setupInstanceNameRequired => '请输入实例名称';

  @override
  String get setupDefaultLocale => '默认语言';

  @override
  String get setupDefaultTimezone => '默认时区';

  @override
  String get setupDisplayName => '显示名称';

  @override
  String get setupEmail => '邮箱（可选）';

  @override
  String get setupConfirmPassword => '确认密码';

  @override
  String get setupPasswordLength =>
      '超级管理员密码长度必须在 8 到 64 个字符之间，且不超过 72 个 UTF-8 字节';

  @override
  String get setupTwoFactorSection => '两步验证';

  @override
  String get setupTwoFactorHint =>
      '当前部署要求为超级管理员开启两步验证：使用验证器 App 扫码后输入 6 位验证码完成安装。';

  @override
  String get setupTwoFactorGenerate => '生成二维码';

  @override
  String get setupTwoFactorRegenerate => '重新生成秘钥';

  @override
  String get setupTwoFactorGenerateFirst => '请先生成两步验证二维码并输入验证码';

  @override
  String get setupTwoFactorGoLogin => '备份码已保存，前往登录';

  @override
  String get setupPasswordMismatch => '两次输入的密码不一致';

  @override
  String get setupCreateAdmin => '创建超级管理员';

  @override
  String get setupRetryStatus => '重新检查';

  @override
  String get setupStatusFailed => '无法读取安装状态';

  @override
  String get setupCreateFailed => '创建超级管理员失败';

  @override
  String get setupAdminCreated => '超级管理员已创建';

  @override
  String get setupAutoLoginFailed => '超级管理员已创建，但自动登录失败，请手动登录。';

  @override
  String get setupSecureNotice => '安装令牌仅用于本次初始化，不会保存在客户端。';

  @override
  String get setupLanguageSelector => '界面语言';

  @override
  String get setupLanguageChineseSimplified => '中文（简体）';

  @override
  String get setupTwoFactorOptional => '可选';

  @override
  String get setupTwoFactorRequired => '必需';

  @override
  String get setupTwoFactorOptionalHint =>
      '现在可以扫码启用两步验证并输入 6 位验证码完成校验，也可以跳过，稍后再开启。';

  @override
  String get setupDisplayNameRequired => '请输入显示名称。';

  @override
  String get setupUsernameInvalid =>
      '请输入 3–32 个字符，以小写字母开头，只能包含小写字母、数字、点、下划线和连字符。';

  @override
  String get setupPasswordStrengthWeak => '弱';

  @override
  String get setupPasswordStrengthFair => '一般';

  @override
  String get setupPasswordStrengthGood => '良好';

  @override
  String get setupPasswordStrengthStrong => '强';

  @override
  String get setupSectionInstance => '实例信息';

  @override
  String get setupSectionAdmin => '管理员账户';

  @override
  String get setupFeatureFiles => '文件管理 · 多存储位';

  @override
  String get setupFeatureMedia => '影视 · 音乐 · 相册';

  @override
  String get setupFeatureReader => '阅读 · 离线同步';

  @override
  String get adminSearchHint => '搜索…';

  @override
  String get adminNoMatch => '未找到匹配数据。';

  @override
  String get adminClearFilters => '清空筛选';

  @override
  String get notificationTitle => '通知';

  @override
  String notificationTitleWithCount(Object count) {
    return '通知 ($count)';
  }

  @override
  String get notificationNoTitle => '无标题';

  @override
  String get notificationLoadFailed => '通知加载失败';

  @override
  String get notificationEmpty => '暂无通知';

  @override
  String get notificationEmptyHint => '新通知会实时推送到这里';

  @override
  String get coreSignOutConfirmTitle => '确认退出登录？';

  @override
  String get coreSignOutConfirmMessage => '退出后需要重新输入账号密码才能继续使用。';

  @override
  String get notificationForegroundToastView => '查看';

  @override
  String get notificationForegroundToastToggle => '新通知前台提示';

  @override
  String get notificationForegroundToastToggleSubtitle => '通知到达时弹出轻量提示条';

  @override
  String get notificationQuietHours => '免打扰时段';

  @override
  String get profileNotificationEmail => '邮件通知';

  @override
  String get profileNotificationEmailHint => '通过邮件接收通知，需管理员启用邮件服务';

  @override
  String get notificationQuietHoursHint => '时段内不弹提示、不播放提示音';

  @override
  String get notificationQuietHoursStart => '开始';

  @override
  String get notificationQuietHoursEnd => '结束';

  @override
  String get notificationContentHidden => '收到新通知';

  @override
  String get notificationFilterAllLabel => '全部';

  @override
  String get notificationFilterUnreadLabel => '未读';

  @override
  String get notificationMarkAllRead => '全部已读';

  @override
  String get notificationMarkAllReadFailed => '全部标为已读失败，请重试。';

  @override
  String get notificationMarkReadFailed => '标记已读失败，请重试。';

  @override
  String get notificationDelete => '删除通知';

  @override
  String get notificationClearAll => '清空通知';

  @override
  String get notificationClearConfirmTitle => '清空全部通知？';

  @override
  String get notificationClearConfirmMessage => '此操作会永久删除当前账户的全部通知。';

  @override
  String get notificationDeleteFailed => '删除通知失败，请重试';

  @override
  String get notificationClearFailed => '清空通知失败，请重试';

  @override
  String get notificationTypeCompleted => '完成';

  @override
  String get notificationTypeFailed => '失败';

  @override
  String get notificationTypeShare => '分享';

  @override
  String get notificationTypeTaskCompleted => '任务完成';

  @override
  String get notificationTypeTaskCompletedDesc => '异步任务执行成功';

  @override
  String get notificationTypeTaskFailed => '任务失败';

  @override
  String get notificationTypeTaskFailedDesc => '异步任务执行失败';

  @override
  String get notificationTypeShareAccess => '分享访问';

  @override
  String get notificationTypeShareAccessDesc => '有人访问了你的分享链接';

  @override
  String get notificationTypeSystemMessage => '系统消息';

  @override
  String get notificationTypeSystemMessageDesc => '系统级通知';

  @override
  String get notificationTypeMetadataScrape => '元数据刮削';

  @override
  String get notificationTypeMetadataScrapeDesc => '媒体元数据抓取完成';

  @override
  String get notificationTypeShareVisited => '分享被访问';

  @override
  String get notificationTypeShareVisitedDesc => '你的分享链接被他人访问';

  @override
  String get notificationTypeStorageWarning => '存储预警';

  @override
  String get notificationTypeStorageWarningDesc => '存储空间使用率过高';

  @override
  String get notificationTypeNewDeviceLogin => '新设备登录';

  @override
  String get notificationTypeNewDeviceLoginDesc => '检测到新设备登录';

  @override
  String get notificationTypePasswordChanged => '密码已修改';

  @override
  String get notificationTypePasswordChangedDesc => '账户密码已成功修改';

  @override
  String get notificationTypeSecurityThreat => '安全威胁';

  @override
  String get notificationTypeSecurityThreatDesc => '检测到可疑的文件上传行为';

  @override
  String get notificationTypeSecurityScanFailed => '安全扫描失败';

  @override
  String get notificationTypeSecurityScanFailedDesc => '文件未能通过安全扫描，已被隔离';

  @override
  String get notificationTypesHeader => '通知类型';

  @override
  String get notificationEmailTestTitle => '测试邮件';

  @override
  String get notificationEmailTestSubtitle =>
      '按当前 SMTP 配置立即发送一封测试邮件，便于确认配置是否可用。';

  @override
  String get notificationEmailTestAction => '发送测试邮件';

  @override
  String get notificationEmailTestConfirm => '将按当前 SMTP 配置发送一封测试邮件，继续？';

  @override
  String get notificationEmailTestRecipient => '收件邮箱（可选）';

  @override
  String get notificationEmailTestRecipientHint => '留空则发送给当前管理员绑定的邮箱';

  @override
  String get notificationEmailTestSent => '测试邮件已发送';

  @override
  String get notificationTypeAdminTitle => '通知类型管理';

  @override
  String get notificationTypeAdminSubtitle => '全局启用或停用通知类型；停用后所有用户都不再收到该类通知。';

  @override
  String get notificationTypeAdminEmpty => '暂无通知类型。';

  @override
  String get notificationTypeAdminConfirm => '修改';

  @override
  String get notificationTypeAdminUpdated => '通知类型已更新';

  @override
  String notificationTypeAdminToggleConfirm(String label, String state) {
    return '将把「$label」设为$state，继续？';
  }

  @override
  String get notificationTypeAdminStateEnabled => '启用';

  @override
  String get notificationTypeAdminStateDisabled => '停用';

  @override
  String get notificationTimeNow => '刚刚';

  @override
  String notificationTimeMinutes(Object n) {
    return '$n分钟';
  }

  @override
  String notificationTimeHours(Object n) {
    return '$n小时';
  }

  @override
  String notificationTimeDays(Object n) {
    return '$n天';
  }

  @override
  String get profileTitle => '个人中心';

  @override
  String get profileBackTooltip => '返回 Portal';

  @override
  String get profileAvatarFormatError => '仅支持 JPG、PNG、WebP 格式';

  @override
  String get profileAvatarSizeError => '头像大小不能超过 5MB';

  @override
  String get profileAvatarSuccess => '头像更新成功';

  @override
  String get profileAvatarFailed => '头像上传失败，请重试';

  @override
  String get profileEditAvatar => '更换头像';

  @override
  String get profileUnknownUser => '未知用户';

  @override
  String get profileEmailNotSet => '未设置邮箱';

  @override
  String get profileRole => '角色';

  @override
  String get profileRoleSuperAdmin => '超级管理员';

  @override
  String get envSheetSubtitle => '一切背后的那幅画面';

  @override
  String get envSheetLibrary => '你的图库';

  @override
  String get envSheetBehavior => '行为';

  @override
  String get envSheetLive => '实况环境';

  @override
  String get envSheetLiveSub => '模糊与明暗随当前空间联动';

  @override
  String get envSheetActive => '使用中';

  @override
  String get envSheetUpload => '上传图片';

  @override
  String get envSheetEmpty => '还没有环境图片';

  @override
  String get profileGroupAppearance => '外观';

  @override
  String get profileGroupSecurity => '安全';

  @override
  String get profileGroupServer => '服务器';

  @override
  String get profileGroupAbout => '关于';

  @override
  String get profileRowAccountInfo => '个人信息';

  @override
  String get profileAccountSubtitle => '头像 · 名称 · 邮箱';

  @override
  String get profileRowChangePassword => '修改密码';

  @override
  String get profileRowTwoFactor => '两步验证';

  @override
  String get profileRowSessions => '设备与会话';

  @override
  String get profileSessionsCurrent => '当前设备';

  @override
  String get profileSessionsRevoke => '下线';

  @override
  String get profileSessionsEmpty => '没有其他活跃会话';

  @override
  String get profileSaveChanges => '保存修改';

  @override
  String get profileResetChanges => '重置';

  @override
  String get profileDisplayNameField => '显示名称';

  @override
  String get profileEmailField => '邮箱';

  @override
  String get profileChangeAvatar => '更换头像';

  @override
  String get profileThemeLabel => '主题';

  @override
  String get profileLanguageLabel => '语言';

  @override
  String get profileFontScaleLabel => '字号';

  @override
  String get profileServerAddress => '服务器地址';

  @override
  String get profileSwitchServer => '更换服务器';

  @override
  String get envSheetClearAll => '清空全部图片';

  @override
  String get envSheetSeparate => '手机与桌面使用不同图片';

  @override
  String get envSheetSeparateSub => '为每类设备单独挑选背景';

  @override
  String get envSheetUploadHint => '支持 JPG / PNG / WEBP 与短视频';

  @override
  String get profileRowEnvironment => '背景库';

  @override
  String get profileRowTheme => '主题与外观';

  @override
  String get profileRowNotifications => '通知偏好';

  @override
  String get profileRowSecurity => '密码 · 两步验证 · 设备';

  @override
  String get profileRowServer => '服务器信息';

  @override
  String get profileRowAbout => '关于 OmniNest';

  @override
  String get profileFooterTag => 'OmniNest · 自托管家庭媒体';

  @override
  String get profileRoleAdmin => '管理员';

  @override
  String get profileRoleMember => '成员';

  @override
  String get profileUnreadNotifications => '未读通知';

  @override
  String get profileLastLogin => '上次登录';

  @override
  String get profileToday => '今天';

  @override
  String get profileAccountStatus => '账户状态';

  @override
  String get profileStatusNormal => '正常';

  @override
  String get profileAccountInfo => '账户信息';

  @override
  String get profileSectionAccount => '个人信息 (Account)';

  @override
  String get profileSectionAppearance => '外观个性化 (Appearance)';

  @override
  String get profileSectionNotifications => '通知偏好 (Notifications)';

  @override
  String get profileSectionSecurity => '安全与会话 (Security)';

  @override
  String get profileSectionAbout => '关于系统 (About)';

  @override
  String get profileManageBackdrop => '管理背景';

  @override
  String get profileUsername => '用户名';

  @override
  String get profileEmail => '邮箱';

  @override
  String get profileUserId => '用户 ID';

  @override
  String get profileChangePassword => '修改密码';

  @override
  String get profileChangePasswordSubtitle => '更新账户登录密码';

  @override
  String get profileWeatherCity => '天气城市';

  @override
  String get profileWeatherCityHint => '设置天气显示的城市，留空则使用 GPS 定位或系统默认值';

  @override
  String get profileWeatherCityPlaceholder => '输入城市名，如 北京、上海';

  @override
  String get profileWeatherCitySave => '保存';

  @override
  String get profileWeatherCityNotSet => '未设置（使用 GPS / 系统默认）';

  @override
  String profileWeatherCitySaveFailed(Object error) {
    return '保存城市偏好失败：$error';
  }

  @override
  String get profileNotificationSettings => '通知设置';

  @override
  String get profileNotificationMasterSwitch => '通知总开关';

  @override
  String get profileNotificationMasterSwitchHint => '关闭后不再接收任何通知';

  @override
  String get profileNotificationTypesLoadFailed => '加载通知类型失败';

  @override
  String get profileNotificationSaveFailed => '保存通知偏好失败，请重试';

  @override
  String get profileNotificationSound => '提示音';

  @override
  String get profileNotificationSoundHint => '收到通知时播放声音';

  @override
  String get profileNotificationPreview => '通知预览';

  @override
  String get profileNotificationPreviewHint => '在通知中显示消息内容';

  @override
  String profileNotificationTypes(Object count) {
    return '通知类型 ($count)';
  }

  @override
  String profileLoadFailed(Object error) {
    return '加载失败：$error';
  }

  @override
  String get profileSessionManagement => '会话管理';

  @override
  String get profileSessionManagementSubtitle => '查看和管理当前登录的设备会话';

  @override
  String get profileActiveSessions => '活跃会话';

  @override
  String get profileNoSessions => '暂无活跃会话';

  @override
  String get profileSessionDevice => '设备';

  @override
  String get profileSessionIp => 'IP 地址';

  @override
  String get profileSessionLastActive => '最后活跃';

  @override
  String get profileSessionExpires => '过期时间';

  @override
  String get profileRevokeSession => '撤销会话';

  @override
  String get profileRevokeSessionConfirm => '撤销会话？';

  @override
  String get profileRevokeSessionMessage => '撤销后该设备将被强制登出，需要重新登录。';

  @override
  String get profileSessionRevoked => '会话已撤销';

  @override
  String get profileSessionRevokeFailed => '撤销失败，请重试';

  @override
  String get profileSessionsLoadFailed => '加载会话失败';

  @override
  String get profileSessionCurrentDevice => '当前设备';

  @override
  String get changePasswordOldPassword => '原密码';

  @override
  String get changePasswordNewPassword => '新密码';

  @override
  String get changePasswordEnterNew => '请输入新密码';

  @override
  String get changePasswordMinLength => '密码至少 8 位';

  @override
  String get changePasswordStrengthTooShort => '太短';

  @override
  String get changePasswordMaxLength => '密码最多 64 位，且不超过 72 个 UTF-8 字节';

  @override
  String get changePasswordConfirmNew => '确认新密码';

  @override
  String get loginTwoFactorTitle => '两步验证';

  @override
  String get loginInitialPasswordChangeTitle => '请设置新密码';

  @override
  String get loginInitialPasswordChangeSubtitle => '管理员提供的是临时密码，请先替换后继续使用。';

  @override
  String get loginInitialPasswordLabel => '新密码';

  @override
  String get loginInitialPasswordConfirmLabel => '确认新密码';

  @override
  String get loginInitialPasswordMismatch => '两次输入的密码不一致。';

  @override
  String get loginInitialPasswordLength => '密码长度需为 8 到 64 个字符。';

  @override
  String get loginInitialPasswordChangeAction => '保存密码并继续';

  @override
  String get loginTwoFactorSubtitle => '输入验证器 App 中的 6 位验证码完成登录';

  @override
  String get loginTwoFactorCodeLabel => '验证码';

  @override
  String get loginTwoFactorCodeHint => '请输入 6 位验证码';

  @override
  String get loginTwoFactorUseBackupHint => '丢失认证器时可输入一次性备份码（XXXX-XXXX）';

  @override
  String get loginTwoFactorVerifyAndSignIn => '验证并登录';

  @override
  String get loginTwoFactorBackToLogin => '返回重新登录';

  @override
  String get twoFactorEnrollTitle => '开启两步验证';

  @override
  String get twoFactorEnrollSubtitle => '当前角色要求开启两步验证，请先完成注册引导';

  @override
  String get twoFactorEnrollPasswordLabel => '登录密码';

  @override
  String get twoFactorEnrollPasswordHint => '请输入登录密码';

  @override
  String get twoFactorEnrollContinue => '下一步：扫码';

  @override
  String get twoFactorEnrollScanHint => '使用验证器 App 扫描二维码，或复制秘钥手动添加';

  @override
  String get twoFactorEnrollSecretLabel => '复制秘钥';

  @override
  String get twoFactorEnrollConfirmCode => '确认开启';

  @override
  String get twoFactorEnrollBackupTitle => '备份码';

  @override
  String get twoFactorEnrollBackupHint => '以下一次性备份码仅显示这一次，丢失认证器时用于恢复登录，请妥善保存。';

  @override
  String get twoFactorEnrollBackupSavedCheck => '我已保存备份码';

  @override
  String get twoFactorEnrollSavedAndFinish => '完成并登录';

  @override
  String get twoFactorCopied => '已复制到剪贴板';

  @override
  String get twoFactorCopyCodes => '复制全部备份码';

  @override
  String get twoFactorDisableHint => '关闭后登录将不再需要验证码，请确认。';

  @override
  String get profileTwoFactorTitle => '两步验证';

  @override
  String get profileTwoFactorSubtitle => '为登录增加一次性验证码保护';

  @override
  String get profileTwoFactorEnabled => '已开启';

  @override
  String get profileTwoFactorDisabled => '未开启';

  @override
  String get profileTwoFactorRequiredBadge => '当前角色要求开启，尚未开启';

  @override
  String get profileTwoFactorEnableAction => '开启';

  @override
  String get profileTwoFactorDisableAction => '关闭';

  @override
  String get profileTwoFactorDisableConfirm => '确认关闭';

  @override
  String profileTwoFactorBackupRemaining(Object remaining, Object total) {
    return '剩余 $remaining / 共 $total 个';
  }

  @override
  String get profileTwoFactorRegenerateAction => '重生备份码';

  @override
  String get profileTwoFactorRegenerateHint => '重生后旧备份码立即失效；新码仅显示一次，请保存。';

  @override
  String get profileTwoFactorLoadFailed => '状态加载失败';

  @override
  String get changePasswordMismatch => '两次密码不一致';

  @override
  String get changePasswordCancel => '取消';

  @override
  String get changePasswordConfirm => '确认修改';

  @override
  String get changePasswordSuccess => '密码修改成功';

  @override
  String get changePasswordWrongOld => '原密码错误';

  @override
  String get changePasswordFailed => '密码修改失败，请重试';

  @override
  String changePasswordEnterField(Object field) {
    return '请输入$field';
  }

  @override
  String get loginWelcome => '欢迎回来';

  @override
  String get loginDescription => '使用 OmniNest 内置账号登录。';

  @override
  String get loginSubtitle => '把家庭媒体、阅读、文件与自动化任务收拢到一个稳定的个人空间。';

  @override
  String get loginRedirectHint => '登录后将自动返回您刚才访问的页面';

  @override
  String get loginFeatureMedia => '媒体中心';

  @override
  String get loginFeatureReader => '阅读书库';

  @override
  String get loginFeatureFiles => '文件管理';

  @override
  String get loginFeatureAdmin => '系统控制台';

  @override
  String get loginUsername => '用户名';

  @override
  String get loginUsernameHint => '请输入用户名';

  @override
  String get loginPassword => '密码';

  @override
  String get loginShowPassword => '显示密码';

  @override
  String get loginHidePassword => '隐藏密码';

  @override
  String get loginPasswordHint => '请输入密码';

  @override
  String get loginSigningIn => '正在登录';

  @override
  String get loginSetupNewServer => '设置新服务器';

  @override
  String get loginSignIn => '登录';

  @override
  String get loginMobileWelcomeHome => '欢迎回家';

  @override
  String get loginMobileDescription => '你在互联网上的安静角落，所有收藏都在同一个巢里。';

  @override
  String get loginTabletArtHeadline => '把你珍藏的一切，静静安放在一个地方。';

  @override
  String get loginTabletArtDescription => '电影、照片、音乐、书籍与文件，尽在你的个人服务器。';

  @override
  String get loginMobileEnter => '进入 OmniNest';

  @override
  String get loginSelfHostedFooter => '自托管 · 你的媒体不经过云端';

  @override
  String get loginFailed => '登录失败，请稍后重试';

  @override
  String get loginConnectionError => '无法连接后端服务，请确认服务已启动';

  @override
  String get loginRequestFailed => '登录请求失败，请检查账号或网络';

  @override
  String get coreRetry => '重试';

  @override
  String get coreStartupFailed => '启动失败';

  @override
  String get coreStartupFailedHint => '运行依赖初始化失败，请重试。若问题持续，请检查本机媒体组件和应用日志。';

  @override
  String get coreCancel => '取消';

  @override
  String get coreConfirm => '确认';

  @override
  String get coreSave => '保存';

  @override
  String get coreClose => '关闭';

  @override
  String get coreBack => '返回';

  @override
  String get coreBackToPortal => '返回 Portal';

  @override
  String get coreDelete => '删除';

  @override
  String get coreClear => '清除';

  @override
  String get coreUnknownDate => '未知日期';

  @override
  String get coreUndetermined => '未确定';

  @override
  String get videoSubtitleLangZh => '中文';

  @override
  String get videoSubtitleLangEn => 'English';

  @override
  String get videoSubtitleLangJa => '日本語';

  @override
  String get videoSubtitleLangKo => '한국어';

  @override
  String get videoSubtitleLangUnd => '未确定';

  @override
  String get coreChooseDate => '选择日期';

  @override
  String get corePlay => '播放';

  @override
  String get corePause => '暂停';

  @override
  String get corePrevious => '上一个';

  @override
  String get coreNext => '下一个';

  @override
  String get coreShowPassword => '显示密码';

  @override
  String get coreHidePassword => '隐藏密码';

  @override
  String get coreSearchHint => '搜索…';

  @override
  String get coreProfile => '个人中心';

  @override
  String get coreStorage => '存储空间';

  @override
  String get coreAdmin => '管理后台';

  @override
  String get coreSignOut => '退出登录';

  @override
  String get coreMenu => '菜单';

  @override
  String get coreMore => '更多操作';

  @override
  String get coreTheme => '主题';

  @override
  String get coreThemeLight => '浅色';

  @override
  String get coreThemeDark => '深色';

  @override
  String get coreLanguage => '语言';

  @override
  String get coreRoleSuperAdmin => '管理员';

  @override
  String get coreRoleAdmin => '管理';

  @override
  String get coreRoleMember => '成员';

  @override
  String get filesAllFiles => '全部文件';

  @override
  String get filesRecent => '最近使用';

  @override
  String get filesFavorites => '我的收藏';

  @override
  String get filesRecycleBin => '回收站';

  @override
  String get filesSharedWithMe => '共享给我';

  @override
  String get filesMyShares => '我的分享';

  @override
  String get filesShareManagement => '分享链接管理';

  @override
  String get filesStorageStats => '存储统计';

  @override
  String get filesUploadQueue => '上传队列';

  @override
  String get filesExternalStorage => '外部存储';

  @override
  String get filesImportTasks => '导入任务';

  @override
  String get filesAllFilesDesc => '浏览根目录或指定目录，完成文件夹、文件和路径管理。';

  @override
  String get filesRecentDesc => '按访问时间倒序查看最近打开或下载过的文件。';

  @override
  String get filesFavoritesDesc => '集中查看星标文件，适合固定常用资料。';

  @override
  String get filesRecycleBinDesc => '查看软删除文件，支持恢复或彻底删除。';

  @override
  String get filesSharedWithMeDesc => '查看其他用户定向分享给当前账号的文件。';

  @override
  String get filesMySharesDesc => '查看当前用户创建的分享链接。';

  @override
  String get filesShareManagementDesc => '管理有效、过期或已撤销分享链接。';

  @override
  String get filesStorageStatsDesc => '查看容量、配额、文件类型分布和空间使用情况。';

  @override
  String get filesUploadQueueDesc => '查看分片上传会话、断点续传进度和上传状态。';

  @override
  String get filesUploadQueueEmptyTitle => '没有正在上传的文件';

  @override
  String get filesUploadQueueEmptyMessage => '从任意文件夹点加号开始上传，进度与失败原因会保留在这里。';

  @override
  String get filesUploadQueueSummaryActive => '进行中';

  @override
  String get filesUploadQueueSummaryCompleted => '已完成';

  @override
  String get filesUploadQueueSummaryFailed => '失败';

  @override
  String get filesSharesEmptyTitle => '还没有创建分享链接';

  @override
  String get filesSharesEmptyMessage => '在文件长按选择分享，创建后的链接与访问状态会列在这里。';

  @override
  String get filesStorageEmptyTitle => '暂时取不到存储统计';

  @override
  String get filesStorageEmptyMessage => '统计由服务端汇总，恢复网络后可重试。';

  @override
  String get filesStorageRetry => '重新加载';

  @override
  String get filesStorageQuotaTitle => '配额占用';

  @override
  String get filesStorageQuotaUnlimited => '配额未限制';

  @override
  String get filesStorageSummaryFiles => '文件';

  @override
  String get filesStorageSummaryFolders => '文件夹';

  @override
  String get filesStorageSummaryUsed => '已用';

  @override
  String get filesStorageTypeDistribution => '类型分布';

  @override
  String filesUploadQueueLoadMore(String loaded, String total) {
    return '加载更多（已加载 $loaded / 共 $total）';
  }

  @override
  String get filesExternalStorageDesc => '管理 OneDrive、WebDAV 等第三方存储挂载。';

  @override
  String get filesImportTasksDesc => '查看外部存储文件导入进度，支持取消排队中的任务。';

  @override
  String filesHostedItemCount(int count) {
    return '共 $count 项';
  }

  @override
  String get filesSharedWithMeEmptyTitle => '还没有人分享文件给你';

  @override
  String get filesSharedWithMeEmptyMessage => '其他用户定向分享后，文件会列在这里并可直接预览。';

  @override
  String get filesExternalEmptyTitle => '还没有挂载存储';

  @override
  String get filesExternalEmptyMessage =>
      '添加 OneDrive、WebDAV 等来源后，可在这里浏览并导入文件。';

  @override
  String get filesExternalCredentialsMissing => '未配置凭据';

  @override
  String get filesExternalOAuthSuccess => '外部存储授权完成。';

  @override
  String get filesExternalOAuthFailed => '外部存储授权失败，请重试。';

  @override
  String get filesExternalBrowseFailedTitle => '读取挂载目录失败';

  @override
  String get filesExternalBrowseEmptyMessage => '这个目录里没有可浏览的文件。';

  @override
  String get filesImportEmptyTitle => '还没有导入任务';

  @override
  String get filesImportEmptyMessage => '在外部存储选择文件导入后，进度会列在这里。';

  @override
  String get filesHomeWorkspaceTools => '工作区工具';

  @override
  String filesHomeShortcutMountsOnline(int online, int total) {
    return '$online / $total 个挂载在线';
  }

  @override
  String filesHomeShortcutTasksActive(int count) {
    return '$count 个任务进行中';
  }

  @override
  String filesHomeShortcutUploadRemaining(String size) {
    return '还有 $size 待上传';
  }

  @override
  String filesShareExpiryDays(int days) {
    return '$days 天';
  }

  @override
  String get filesSharedSpace => '共享空间';

  @override
  String get filesSharedSpaceDesc => '所有用户共享的文件空间';

  @override
  String get filesSharedSpaceUsage => '共享空间用量';

  @override
  String get filesSharedSpaceEmpty => '共享空间暂无文件';

  @override
  String get filesSharedSpaceInfoTitle => '家庭共享空间';

  @override
  String filesSharedSpaceInfo(String used, String capacity, int items) {
    return '已用 $used / $capacity · $items 个项目';
  }

  @override
  String get filesSharedSpaceUnlimited => '不设上限';

  @override
  String get filesSharedSpaceMember => '成员';

  @override
  String get filesMoveToShared => '移到共享空间';

  @override
  String get filesMoveToSharedConfirm => '移到共享空间';

  @override
  String filesMoveToSharedMessage(Object name) {
    return '将 \"$name\" 移到共享空间？所有用户将可见。';
  }

  @override
  String get filesMoveToSharedSuccess => '已移到共享空间';

  @override
  String get filesMoveToPersonal => '移回个人空间';

  @override
  String get filesMoveToPersonalConfirm => '移回个人空间';

  @override
  String filesMoveToPersonalMessage(Object name) {
    return '将 \"$name\" 移回个人空间？';
  }

  @override
  String get filesMoveToPersonalLabel => '移回';

  @override
  String get filesMoveToPersonalSuccess => '已移回个人空间';

  @override
  String get filesMoveSpaceFailed => '空间迁移失败，请稍后重试';

  @override
  String get filesCount => '个文件';

  @override
  String get filesCategoryAll => '全部';

  @override
  String get filesCategoryFolder => '文件夹';

  @override
  String get filesCategoryImage => '图片';

  @override
  String get filesCategoryVideo => '视频';

  @override
  String get filesCategoryAudio => '音频';

  @override
  String get filesCategoryDocument => '文档';

  @override
  String get filesCategoryNovel => '小说';

  @override
  String get filesCategoryComic => '漫画';

  @override
  String get filesCategoryArchive => '压缩包';

  @override
  String get filesCategoryOther => '其他';

  @override
  String get filesGroupFiles => '文件';

  @override
  String get filesGroupSharing => '协作分享';

  @override
  String get filesGroupTransfer => '传输任务';

  @override
  String get filesGroupStorage => '存储';

  @override
  String get filesNavFiles => '文件';

  @override
  String get filesNavRecent => '最近';

  @override
  String get filesNavShared => '共享';

  @override
  String get filesNavRecycleBin => '回收站';

  @override
  String get filesOpenFileMenu => '打开文件菜单';

  @override
  String get filesSearch => '搜索';

  @override
  String get filesRefresh => '刷新';

  @override
  String get filesSearchFiles => '搜索文件';

  @override
  String get filesSearchHint => '输入文件名、路径或类型';

  @override
  String get filesStorageUsage => '存储用量';

  @override
  String get filesWaitingStats => '等待统计数据';

  @override
  String get filesUnlimited => '无限制';

  @override
  String get filesUnlimitedQuota => '无限制配额';

  @override
  String filesUsedPercent(Object percent, Object remaining) {
    return '$percent% 已使用 · $remaining 剩余';
  }

  @override
  String filesUsedOf(Object used, Object total) {
    return '$used / $total';
  }

  @override
  String get filesStorageSpace => '存储空间';

  @override
  String get filesFolders => '文件夹';

  @override
  String get filesFiles => '文件';

  @override
  String get filesCapacity => '容量';

  @override
  String get filesCurrentView => '当前视图';

  @override
  String get filesCurrentViewTotal => '当前视图合计';

  @override
  String get filesSoftDeleted => '软删除文件';

  @override
  String get filesColumnName => '名称';

  @override
  String get filesColumnModified => '修改时间';

  @override
  String get filesColumnSharedAt => '分享时间';

  @override
  String get filesColumnExpiresAt => '有效期';

  @override
  String paginationTotal(Object count) {
    return '共 $count 条';
  }

  @override
  String paginationRange(Object start, Object end) {
    return '第 $start-$end 条';
  }

  @override
  String get paginationFirst => '首页';

  @override
  String get paginationPrev => '上一页';

  @override
  String get paginationNext => '下一页';

  @override
  String get paginationLast => '末页';

  @override
  String get paginationJumpTo => '跳至';

  @override
  String get paginationRows => '行数';

  @override
  String get paginationRowsPerPage => '每页条数';

  @override
  String get filesColumnSize => '大小';

  @override
  String get filesColumnUpdatedAt => '更新时间';

  @override
  String get filesColumnCreatedAt => '创建时间';

  @override
  String get filesImportFileCount => '文件数';

  @override
  String get filesColumnType => '类型';

  @override
  String get filesColumnFormat => '格式';

  @override
  String get filesColumnStatus => '状态';

  @override
  String get filesTaskCancel => '取消任务';

  @override
  String get filesImportSpeed => '速率';

  @override
  String get filesStatusRunning => '执行中';

  @override
  String get filesStatusCompleted => '已完成';

  @override
  String get filesImportCancelConfirm => '取消导入任务？';

  @override
  String get filesImportCancelMessage => '进行中的导入流水线将被中止。';

  @override
  String get filesShareLink => '分享直链';

  @override
  String get filesShareAccess => '访问范围';

  @override
  String get filesShareRemaining => '剩余有效';

  @override
  String get filesShareExpires => '到期时间';

  @override
  String get filesShareCreated => '创建于';

  @override
  String get filesShareExtract => '提取码';

  @override
  String get filesMetricSharedOwners => '共享来源所有者';

  @override
  String get filesMetricSharedItems => '接收共享文件';

  @override
  String get filesMetricSharedSize => '累计占用';

  @override
  String get filesMetricTotalShares => '分享总数';

  @override
  String get filesMetricActiveShares => '生效外链';

  @override
  String get filesMetricExpiredShares => '已过期';

  @override
  String get filesMetricRevokedShares => '已撤销';

  @override
  String get filesSharePublic => '公开无密';

  @override
  String get filesSharePermanent => '永久有效';

  @override
  String get filesShareExpiredShort => '已失效';

  @override
  String get filesOpViewShare => '查看分享';

  @override
  String get filesOpRevoke => '撤销';

  @override
  String get filesMetricUploading => '进行中任务';

  @override
  String get filesMetricQueued => '队列中';

  @override
  String get filesMetricCompleted => '已完成';

  @override
  String get filesMetricFailed => '失败';

  @override
  String get filesMetricMounts => '挂载点';

  @override
  String get filesMetricReady => '凭据就绪';

  @override
  String get filesMetricAbnormal => '异常';

  @override
  String get filesOpBrowse => '进入目录浏览';

  @override
  String get filesOpUnmount => '卸载';

  @override
  String get filesOpConfig => '挂载配置';

  @override
  String get filesTaskSource => '任务来源';

  @override
  String get filesProgress => '进度';

  @override
  String get filesStatusFilterAll => '全部';

  @override
  String get filesInspectorTitle => '文件属性详情';

  @override
  String get filesColumnUploader => '上传者';

  @override
  String get filesNewFolderDefault => '新建文件夹';

  @override
  String get filesToolbarTableView => '表格视图';

  @override
  String get filesToolbarGridView => '卡片视图';

  @override
  String get filesToggleInspector => '详情栏';

  @override
  String get filesInspectorTabOverview => '概览';

  @override
  String get filesInspectorTabVersions => '版本';

  @override
  String get filesInspectorTabActivity => '活动';

  @override
  String get filesInspectorEmptyHint => '在列表中选择一个条目查看技术规格';

  @override
  String get filesInspectorPath => '路径';

  @override
  String get filesInspectorNode => '节点';

  @override
  String get filesInspectorExactBytes => '精确字节';

  @override
  String get filesInspectorResolution => '分辨率';

  @override
  String get filesInspectorDuration => '时长';

  @override
  String get filesInspectorMime => 'MIME';

  @override
  String get filesInspectorSpace => '所属空间';

  @override
  String get filesInspectorNoVersions => '暂无版本记录';

  @override
  String get filesEmpty => '暂无文件';

  @override
  String get filesRecycleBinEmpty => '回收站为空';

  @override
  String get filesCameraTakePhoto => '拍照上传';

  @override
  String get filesCameraRecordVideo => '录像上传';

  @override
  String filesCameraCaptureFailed(Object error) {
    return '无法使用相机：$error';
  }

  @override
  String get filesUploadFile => '上传文件';

  @override
  String get filesDropToUpload => '拖放文件到此处上传';

  @override
  String filesUploadProcessing(Object count, Object progress) {
    return '正在处理 $count 个文件 · 总进度 $progress';
  }

  @override
  String get filesViewAll => '查看全部';

  @override
  String get filesCollapseQueue => '收起上传队列';

  @override
  String get filesExpandQueue => '展开上传队列';

  @override
  String filesMoreInQueue(Object count) {
    return '还有 $count 个任务在上传队列中';
  }

  @override
  String get filesSortBy => '排序方式';

  @override
  String get filesSortName => '名称';

  @override
  String get filesSortTime => '时间';

  @override
  String get filesSortSize => '大小';

  @override
  String get filesNewFolder => '新建文件夹';

  @override
  String get filesCreate => '创建';

  @override
  String get filesFolderName => '文件夹名称';

  @override
  String get filesRename => '重命名';

  @override
  String get filesSave => '保存';

  @override
  String get filesFileName => '文件名';

  @override
  String get filesFolder => '文件夹';

  @override
  String get filesMoveToRecycleBin => '移入回收站';

  @override
  String get filesPurge => '彻底删除';

  @override
  String get filesCopyToEllipsis => '复制到…';

  @override
  String filesCopiedFile(Object name) {
    return '已复制 \"$name\"';
  }

  @override
  String get filesCopyFailed => '复制失败';

  @override
  String get filesMoveToEllipsis => '移动到…';

  @override
  String get filesDownload => '下载';

  @override
  String get filesShare => '分享';

  @override
  String get filesOpen => '打开';

  @override
  String get filesPreview => '预览';

  @override
  String get filesPreviewFullscreen => '全屏';

  @override
  String get filesPreviewExitFullscreen => '退出全屏';

  @override
  String get filesRestore => '恢复';

  @override
  String get filesMoreActions => '更多操作';

  @override
  String get filesMoreSections => '更多分区';

  @override
  String get filesFilterSort => '排序与筛选';

  @override
  String get filesSwitchView => '切换视图';

  @override
  String get filesFileActions => '文件操作';

  @override
  String filesDeleteConfirmTitle(Object name) {
    return '移入回收站？';
  }

  @override
  String filesDeleteConfirmMessage(Object name) {
    return '\"$name\" 会从文件列表中移除，并同步清理影视、音乐等模块中的关联记录。';
  }

  @override
  String get filesRemoveSharedConfirmTitle => '从共享空间移除？';

  @override
  String get filesRemoveSharedConfirmMessage => '其他成员将无法再看到这些项目。';

  @override
  String get filesRemoveSharedConfirmAction => '移除';

  @override
  String filesPurgeConfirmTitle(Object name) {
    return '彻底删除？';
  }

  @override
  String filesPurgeConfirmMessage(Object name) {
    return '\"$name\" 将从回收站永久删除，此操作不可撤销。';
  }

  @override
  String filesFolderItemCount(Object count) {
    return '$count 项';
  }

  @override
  String get filesShareManageEntry => '管理分享链接';

  @override
  String filesSelectedCount(Object count) {
    return '已选择 $count 项';
  }

  @override
  String get filesSelectAll => '全选';

  @override
  String get filesDeselect => '取消选择';

  @override
  String get filesBatchRestore => '批量恢复';

  @override
  String get filesBatchPurge => '批量彻底删除';

  @override
  String get filesBatchMove => '批量移动';

  @override
  String get filesBatchDelete => '批量删除';

  @override
  String get filesBatchAddFavorite => '批量收藏';

  @override
  String get filesBatchRemoveFavorite => '批量取消收藏';

  @override
  String get filesAddFavorite => '收藏';

  @override
  String get filesRemoveFavorite => '取消收藏';

  @override
  String get filesBatchRestoreTitle => '批量恢复？';

  @override
  String filesBatchRestoreMessage(Object count) {
    return '将恢复选中的 $count 个文件。';
  }

  @override
  String get filesBatchPurgeTitle => '批量彻底删除？';

  @override
  String filesBatchPurgeMessage(Object count) {
    return '选中的 $count 个文件将永久删除，此操作不可撤销。';
  }

  @override
  String get filesBatchDeleteTitle => '批量移入回收站？';

  @override
  String filesBatchDeleteMessage(Object count) {
    return '选中的 $count 个文件将移入回收站。';
  }

  @override
  String get filesDownloadLinkCopied => '下载链接已复制到剪贴板';

  @override
  String get filesDownloadOpened => '已在新标签页打开下载';

  @override
  String get filesDownloadSaved => '文件已保存到本地';

  @override
  String get filesDownloadFailed => '获取下载链接失败';

  @override
  String filesMovedFile(Object name) {
    return '已移动 \"$name\"';
  }

  @override
  String filesMovedCount(Object count) {
    return '已移动 $count 个文件';
  }

  @override
  String filesUploadComplete(Object count) {
    return '已完成 $count 个文件上传';
  }

  @override
  String filesUploadBatchSummary(
    Object completed,
    Object conflicts,
    Object failed,
    Object paused,
  ) {
    return '上传完成 $completed 个，冲突 $conflicts 个，失败 $failed 个，暂停 $paused 个';
  }

  @override
  String get filesSelectTargetFolder => '选择目标文件夹';

  @override
  String get filesRootDirectory => '根目录';

  @override
  String get filesGoToParent => '返回上级目录';

  @override
  String get filesFolderEmpty => '此文件夹为空';

  @override
  String filesShareItemCount(Object count) {
    return '共 $count 项';
  }

  @override
  String get filesSharedFolderRoot => '分享根目录';

  @override
  String filesMoveToFolder(Object name) {
    return '移动到「$name」';
  }

  @override
  String get filesStatusQueued => '等待中';

  @override
  String get filesStatusUploading => '上传中';

  @override
  String get filesStatusPaused => '已暂停';

  @override
  String get filesStatusFailed => '失败';

  @override
  String get filesStatusCancelled => '已取消';

  @override
  String get filesStatusCancelling => '取消中';

  @override
  String get filesNewTask => '新建任务';

  @override
  String get filesCancelTask => '取消任务';

  @override
  String get filesTaskEnded => '任务已结束';

  @override
  String get filesNoExternalStorage => '暂无外部存储';

  @override
  String get filesAddMount => '添加挂载';

  @override
  String get filesEdit => '编辑';

  @override
  String get filesBrowseRemote => '浏览远程文件';

  @override
  String get filesDisableMount => '禁用挂载';

  @override
  String get filesDisableMountConfirm => '禁用外部挂载？';

  @override
  String filesDisableMountMessage(Object name) {
    return '\"$name\" 将不再参与文件挂载和同步。';
  }

  @override
  String get filesDeleteMount => '删除挂载';

  @override
  String get filesDeleteMountConfirm => '删除外部挂载？';

  @override
  String filesDeleteMountMessage(Object name) {
    return '将永久删除 \"$name\" 及其 rclone 配置，此操作不可撤销。';
  }

  @override
  String get filesCloseBrowse => '关闭浏览';

  @override
  String get filesDirectoryEmpty => '此目录为空';

  @override
  String get filesEnterFolder => '进入文件夹';

  @override
  String get filesImportFile => '导入此文件';

  @override
  String get filesImportFolder => '导入整个文件夹';

  @override
  String get filesImportConfirm => '导入外部内容？';

  @override
  String filesImportMessage(Object name) {
    return '将 \"$name\" 导入到当前文件目录。';
  }

  @override
  String get filesImportSizeGuardHint => '超大文件可能被拒绝导入；4K 等重片源请放入本地媒体目录。';

  @override
  String get filesTestConnection => '测试连接';

  @override
  String get filesAuthorizeAccount => '去授权';

  @override
  String get filesAuthorizeHint => '在浏览器中打开以下链接完成授权，完成后回到本页点击“我已完成授权”。';

  @override
  String get filesOAuthCompleted => '我已完成授权';

  @override
  String get filesImport => '导入';

  @override
  String get filesNoImportTasks => '暂无导入任务';

  @override
  String get filesCancelImportConfirm => '取消导入任务？';

  @override
  String filesCancelImportMessage(Object name) {
    return '\"$name\" 的导入将被取消。';
  }

  @override
  String get filesDeleteRecord => '删除记录';

  @override
  String get filesDeleteImportConfirm => '删除导入记录？';

  @override
  String filesDeleteImportMessage(Object name) {
    return '\"$name\" 的导入记录将被删除。';
  }

  @override
  String get filesNoSharedFiles => '暂无共享文件';

  @override
  String filesFromUser(Object userId) {
    return '来自 $userId';
  }

  @override
  String get filesLongTerm => '长期有效';

  @override
  String get filesHasExpiry => '有到期时间';

  @override
  String get filesShareMgmt => '分享管理';

  @override
  String get filesShareMgmtDesc => '管理我创建的分享链接，可撤销已分享的链接。';

  @override
  String get filesNoShareLinks => '暂无分享链接';

  @override
  String filesLoadFailed(Object error) {
    return '加载失败：$error';
  }

  @override
  String get filesAccessUnlimited => '不限';

  @override
  String get filesShareActive => '有效';

  @override
  String get filesShareScopeMine => '我的创建';

  @override
  String get filesShareScopeAll => '全部链接';

  @override
  String get filesShareRevoked => '已撤销';

  @override
  String get filesShareExpired => '已过期';

  @override
  String get filesShareExhausted => '已达上限';

  @override
  String get filesRevokeShare => '撤销分享';

  @override
  String get filesRevokeShareConfirm => '撤销分享？';

  @override
  String filesRevokeShareMessage(Object name) {
    return '\"$name\" 的分享链接将失效，已获得链接的人无法继续访问。';
  }

  @override
  String get filesClose => '关闭';

  @override
  String get filesWaitingUpload => '等待上传';

  @override
  String get filesDirectUploading => '直传上传中';

  @override
  String get filesMultipartUploading => '分片上传中';

  @override
  String get filesUploadPausedMsg => '已暂停，可继续上传';

  @override
  String get filesUploadPausePending => '正在暂停当前传输';

  @override
  String get filesResumingUpload => '继续上传中';

  @override
  String get filesUploadPurgingConflict => '正在清理回收站同名文件';

  @override
  String get filesUploadRetrying => '清理完成，正在重新上传';

  @override
  String get filesUploadDone => '上传完成';

  @override
  String get filesUploadScanPending => '上传完成，安全扫描中，文件通过后自动显示';

  @override
  String filesUploadedParts(Object current, Object total) {
    return '已上传 $current/$total 分片';
  }

  @override
  String get filesCleanupConflict => '清理回收站中的同名文件？';

  @override
  String get filesCleanupMessage => '回收站中存在同名文件，清理后将自动重新上传。';

  @override
  String get filesCleanupAndRetry => '清理并重试';

  @override
  String get filesDeleteUploadTask => '删除上传任务？';

  @override
  String get filesDeleteUploadTaskMessage => '该上传任务会从队列中移除，未完成的服务器会话也会被取消。';

  @override
  String get filesCancelUploadSessionTitle => '取消上传会话？';

  @override
  String get filesCancelUploadSessionMessage => '服务端分片上传会被取消，未完成分片将被丢弃。';

  @override
  String get filesRebindUpload => '选择原文件续传';

  @override
  String get filesRebindUploadNameMismatch => '所选文件名与原任务不同，仍按该文件继续？';

  @override
  String get filesRebindUploadSizeMismatch => '所选文件大小与原上传会话不一致。';

  @override
  String get filesRebindUploadRestart => '重新上传';

  @override
  String get filesRebindUploadExpired =>
      '原上传会话已过期或已失败，无法续传。所选文件会按原任务的位置重新上传，旧会话同时释放。';

  @override
  String get filesRebindUploadRestartMismatch =>
      '所选文件的名称或大小与原任务不一致，仍要按原任务的位置重新上传？';

  @override
  String get filesDeleteTask => '删除任务';

  @override
  String get filesEditExternalStorage => '编辑外部存储';

  @override
  String get filesAddExternalStorage => '添加外部存储';

  @override
  String get externalStorageSpace => '空间用量';

  @override
  String get externalMkdir => '创建目录';

  @override
  String get externalMkdirHint => '输入目录路径，如 /photos/2024';

  @override
  String get externalDeleteFile => '删除';

  @override
  String get externalRenameFile => '重命名';

  @override
  String get externalDeleteConfirm => '确定要删除远程文件吗？此操作不可撤销。';

  @override
  String externalSpaceUsedOf(Object used, Object total) {
    return '$used / $total';
  }

  @override
  String get filesStorageType => '存储类型';

  @override
  String get filesDisplayName => '显示名称';

  @override
  String get filesDisplayNameHint => '如：我的坚果云';

  @override
  String get filesConnectionCredentials => '连接凭据';

  @override
  String get filesExistingSecretPreserved => '密码、密钥和令牌不会回传；保持为空将继续使用已保存的值。';

  @override
  String get filesKeepExistingSecretHint => '留空以保留已保存的值';

  @override
  String get filesOAuthAppMissing =>
      '该类型需要管理员先在管理后台的外部存储页面配置 OAuth 应用，当前尚未配置，暂不能创建。';

  @override
  String get filesS3Provider => 'S3 提供商';

  @override
  String get filesEndpointRequired => '端点地址（必填）';

  @override
  String get filesEndpoint => '端点地址';

  @override
  String get filesEndpointHint => '如 http://omninest-seaweedfs:8333';

  @override
  String get filesRegion => '区域';

  @override
  String get filesRegionHint => '如 us-east-1（可选）';

  @override
  String get filesS3Bucket => '默认存储桶（可选）';

  @override
  String get filesS3BucketHint => '固定单桶推荐填写；留空则以桶名作为首段路径';

  @override
  String get filesS3PathStyle => '访问风格';

  @override
  String get filesS3PathStyleAuto => '自动判断（推荐）';

  @override
  String get filesS3PathStylePath => 'Path-Style（MinIO / RustFS / 自建 S3）';

  @override
  String get filesS3PathStyleVirtualHost =>
      'Virtual-Hosted（OSS / COS / AWS S3）';

  @override
  String get filesServiceType => '服务类型';

  @override
  String get filesWebdavUrl => 'WebDAV 地址';

  @override
  String get filesUsername => '用户名';

  @override
  String get filesPasswordOrApp => '密码 / 应用密码';

  @override
  String get filesDirectoryPath => '目录路径';

  @override
  String get filesClientIdOptional => 'Client ID（可选）';

  @override
  String get filesClientSecretOptional => 'Client Secret（可选）';

  @override
  String get filesUnknownStorageType => '未知存储类型';

  @override
  String get filesAdvancedOptions => '高级选项';

  @override
  String get filesMaxAccessCount => '最大访问次数';

  @override
  String get filesNoLimit => '不限制';

  @override
  String get filesExpiryTime => '过期时间';

  @override
  String get filesNeverExpire => '永不过期';

  @override
  String get filesCreateShareLink => '创建分享链接';

  @override
  String get filesCreateFailed => '创建失败';

  @override
  String get filesShareAccessOff => '已关闭';

  @override
  String get filesShareAccessAnyone => '任何人可访问';

  @override
  String get filesShareAccessPasscode => '口令访问';

  @override
  String get filesSetPassword => '设置密码';

  @override
  String get filesPasswordRequired => '访问时需要输入密码';

  @override
  String get filesNoPasswordAnyone => '无密码，任何人可访问';

  @override
  String get filesRandomGenerate => '随机生成';

  @override
  String get filesCustomPassword => '自定义密码';

  @override
  String get filesEnterPassword => '输入密码';

  @override
  String get filesEnterCustomPassword => '请输入自定义密码';

  @override
  String get filesCopiedClipboard => '已复制到剪贴板';

  @override
  String get clipboardCopyFailed => '复制失败，请手动选择复制';

  @override
  String get filesPasswordLabel => '密码';

  @override
  String filesSharePasswordLabel(Object password) {
    return '密码: $password';
  }

  @override
  String get filesShareCopyLink => '复制分享链接';

  @override
  String get filesShareCopyPassword => '复制提取码';

  @override
  String get filesCopyLinkWithPassword => '复制链接（含密码）';

  @override
  String get filesShareLinkUnrecoverable => '该分享的链接地址无法再显示，请撤销后重新创建';

  @override
  String get filesShareEditSettings => '分享设置';

  @override
  String get filesAllowDownloads => '允许下载';

  @override
  String get filesAllowDownloadsSubtitle => '访客可以保存此文件';

  @override
  String get filesOriginalQuality => '原始画质';

  @override
  String get filesOriginalQualitySubtitle => '关闭后提供适合网页浏览的版本';

  @override
  String get filesIncludeLocation => '包含位置信息';

  @override
  String get filesIncludeLocationSubtitle => '在分享副本中保留 GPS 信息';

  @override
  String get filesDownloadsDisabled => '分享者已关闭下载和保存';

  @override
  String get filesShareSaveSettings => '保存设置';

  @override
  String get filesShareSettingsSaved => '分享设置已更新';

  @override
  String get filesSharePasswordKeepHint => '留空表示不修改密码';

  @override
  String get filesSharePasswordClear => '清除密码';

  @override
  String get filesCopyLinkOnly => '仅复制链接';

  @override
  String get filesCopyLink => '复制链接';

  @override
  String get filesCannotLoadImage => '无法加载图片';

  @override
  String get filesImageLoadFailed => '图片加载失败';

  @override
  String get filesCannotGetImageUrl => '无法获取图片地址';

  @override
  String get filesCannotLoadVideo => '无法加载视频';

  @override
  String get filesCannotGetVideoUrl => '无法获取视频地址';

  @override
  String get filesCannotLoadAudio => '无法加载音频';

  @override
  String get filesCannotGetAudioUrl => '无法获取音频地址';

  @override
  String get filesCannotLoadFile => '无法加载文件';

  @override
  String get filesCannotGetFileUrl => '无法获取文件地址';

  @override
  String get filesPdfDownloadHint => '无法在线打开这份 PDF，请下载后查看';

  @override
  String get filesAccessKeyId => '访问密钥 ID';

  @override
  String get filesSecretAccessKey => '访问密钥';

  @override
  String get filesOauthTokenJson => 'OAuth 令牌 JSON';

  @override
  String get filesType => '类型';

  @override
  String get filesUnknown => '未知';

  @override
  String get filesSizeLabel => '大小';

  @override
  String get filesPath => '路径';

  @override
  String get filesShareAccessError => '无法访问分享链接';

  @override
  String get filesRetry => '重试';

  @override
  String get filesSavedToMyFiles => '文件已保存到我的文件';

  @override
  String get filesFileExists => '文件已存在';

  @override
  String get filesGotIt => '知道了';

  @override
  String filesSaveFailed(Object message) {
    return '保存失败：$message';
  }

  @override
  String get filesPasswordAccess => '此分享需要密码访问';

  @override
  String get filesEnterSharePassword => '请输入分享密码以查看文件';

  @override
  String get filesAccess => '访问';

  @override
  String get filesSaveToMyFiles => '保存到我的文件';

  @override
  String get filesSaveWholeSharedFolder => '保存整个分享文件夹';

  @override
  String get filesDelete => '删除';

  @override
  String get filesCancel => '取消';

  @override
  String get filesConfirm => '确认';

  @override
  String get filesOpenTooltip => '打开';

  @override
  String filesConflictMsg(Object name) {
    return '回收站存在同名文件\"$name\"，需清理后重试';
  }

  @override
  String get filesStatusConflict => '冲突';

  @override
  String get filesStatusPending => '排队中';

  @override
  String get filesUploadOrigin => '来源';

  @override
  String get filesUploadOriginLocal => '本地';

  @override
  String get filesUploadOriginServer => '服务器';

  @override
  String get filesUploadPartsUnit => '分片';

  @override
  String get filesStatusCreated => '已创建';

  @override
  String get filesLocalUpload => '本地上传';

  @override
  String filesUploadTaskCount(Object count) {
    return '$count 个任务';
  }

  @override
  String get filesNoLocalUpload => '暂无本地上传';

  @override
  String get filesFailedTasks => '失败任务';

  @override
  String get filesNoFailedTasks => '暂无失败任务';

  @override
  String get filesNoUploadTasks => '暂无上传任务';

  @override
  String get filesPauseUpload => '暂停上传';

  @override
  String get filesResumeUpload => '继续上传';

  @override
  String get filesCleanAndRetry => '清理并重试';

  @override
  String get filesImportQueued => '排队中';

  @override
  String get filesImportScanning => '正在扫描源内容';

  @override
  String get filesImportTransferring => '正在从外部存储传输';

  @override
  String get filesImportWriting => '正在写入文件库';

  @override
  String get filesImportWaitingWorker => '等待后台 Worker 处理';

  @override
  String filesImportFileProgress(int completed, int total) {
    return '已完成 $completed/$total 个文件';
  }

  @override
  String filesImportCurrentFile(Object name) {
    return '当前：$name';
  }

  @override
  String get filesImportRunning => '导入中';

  @override
  String get filesImportCancelling => '取消中';

  @override
  String get filesImportCancelled => '已取消';

  @override
  String get filesS3Compatible => 'S3 兼容存储';

  @override
  String get filesAliyunDrive => '阿里云盘';

  @override
  String get filesLocalStorage => '本地目录';

  @override
  String get portalSearch => '搜索';

  @override
  String get portalOpenReadingItem => '打开阅读';

  @override
  String get portalOpenPhoto => '查看照片';

  @override
  String get portalEnterSystem => '进入系统';

  @override
  String get portalVisualCompactTitle => '桌面首页已切换为单列';

  @override
  String get portalVisualCompactBody => '当前窗口较窄，内容封面与状态信息以单列排列。';

  @override
  String get portalVisualEyebrowRecentContent => '最近内容';

  @override
  String get portalVisualEyebrowCompact => 'OmniNest 首页';

  @override
  String get portalVisualStatusTitle => '需要关注';

  @override
  String get portalVisualLastReadingLocation => '上次阅读位置';

  @override
  String get portalVisualSync => '同步';

  @override
  String get portalFileManager => '文件管理';

  @override
  String get portalFileManagerSubtitle => '网络存储、文件夹、回收站与对象预览。';

  @override
  String get portalMovieCenter => '媒体库';

  @override
  String get portalMovieCenterSubtitle => '集中管理电影、剧集与动漫，支持元数据同步和直接播放。';

  @override
  String get portalReaderCenter => '阅读中心';

  @override
  String get portalReaderCenterSubtitle => '图书、漫画与阅读进度续接。';

  @override
  String get portalMusic => '音乐';

  @override
  String get portalMusicSubtitle => '无损音乐、播放队列和歌单管理。';

  @override
  String get portalPhotos => '照片';

  @override
  String get portalPhotosSubtitle => '相册、自动备份和回忆时间线。';

  @override
  String get portalAdmin => '管理';

  @override
  String get portalAdminSubtitle => '用户权限、系统配置、任务与运行状态。';

  @override
  String get portalDescriptionAdmin => '从一个入口切换媒体、阅读、文件和系统管理；每个子系统进入后拥有独立工作台。';

  @override
  String get portalDescriptionMember => '从一个入口切换媒体、阅读和文件管理；每个子系统进入后拥有独立工作台。';

  @override
  String get portalNoFiles => '暂无文件';

  @override
  String get portalNoPlayHistory => '暂无播放记录';

  @override
  String get portalNoReadingHistory => '暂无阅读记录';

  @override
  String get portalNoPhotos => '暂无照片';

  @override
  String photosSlideshowPosition(Object index, Object total) {
    return '第 $index / 共 $total 张';
  }

  @override
  String portalPhotoCount(Object count) {
    return '$count 张照片';
  }

  @override
  String portalAlbumCount(Object count) {
    return '$count 个相册';
  }

  @override
  String portalMovieBadge(Object count) {
    return '$count 部';
  }

  @override
  String portalReaderBadge(Object count) {
    return '$count 续读';
  }

  @override
  String portalMusicBadge(Object count) {
    return '$count 首';
  }

  @override
  String portalPhotoBadge(Object count) {
    return '$count 张';
  }

  @override
  String get portalRelativeNow => '刚刚';

  @override
  String portalRelativeMinutes(Object n) {
    return '$n 分钟前';
  }

  @override
  String portalRelativeHours(Object n) {
    return '$n 小时前';
  }

  @override
  String get portalRelativeYesterday => '昨天';

  @override
  String portalRelativeDays(Object n) {
    return '$n 天前';
  }

  @override
  String portalRelativeMonths(Object n) {
    return '$n 个月前';
  }

  @override
  String portalRelativeYears(Object n) {
    return '$n 年前';
  }

  @override
  String get portalStorageTitle => '存储空间';

  @override
  String portalStorageUnlimited(Object used) {
    return '$used GiB / 无限制';
  }

  @override
  String get portalTaskRunning => '运行中';

  @override
  String get portalTaskQueued => '队列中';

  @override
  String get portalTaskFailed => '失败';

  @override
  String get portalNowPlaying => '正在播放';

  @override
  String get portalNoPlayRecord => '暂无播放记录';

  @override
  String get portalImmersivePlayback => '沉浸播放';

  @override
  String get portalExitImmersivePlayback => '退出沉浸播放';

  @override
  String get portalMusicVisualizerSeek => '播放进度';

  @override
  String get portalMusicVisualizerVolume => '音量';

  @override
  String get portalMusicVisualizerEdit => '编辑视觉';

  @override
  String get portalMusicVisualizerSave => '保存视觉';

  @override
  String get portalMusicVisualizerResetDefault => '恢复默认';

  @override
  String get portalMusicVisualizerLyrics => '歌词';

  @override
  String get musicVisualizerLyricMode => '歌词显示模式';

  @override
  String get musicVisualizerLyricModeScroll => '滚动歌词';

  @override
  String get musicVisualizerLyricModeMultiline => '多行歌词';

  @override
  String get portalMusicVisualizerPlayer => '播放器';

  @override
  String get portalMusicVisualizerCurrentFont => '当前句字号';

  @override
  String get portalMusicVisualizerInactiveOpacity => '非当前句透明度';

  @override
  String get portalMusicVisualizerVisibleLines => '可见行数';

  @override
  String get musicVisualizerLyricCurrentColor => '在读歌词颜色';

  @override
  String get musicVisualizerLyricInactiveColor => '非当前句歌词颜色';

  @override
  String get musicVisualizerLyricFontSize => '歌词字号';

  @override
  String get musicVisualizerUnitLines => '行';

  @override
  String musicLyricSemanticsCurrent(Object text) {
    return '当前歌词：$text';
  }

  @override
  String get musicVisualizerLyricTranslation => '显示译文';

  @override
  String get musicVisualizerLyricKaraokeFill => '逐字填充';

  @override
  String get musicVisualizerLyricFocusAnchor => '焦点行位置';

  @override
  String get musicVisualizerLyricFocusBand => '焦点带高亮';

  @override
  String get musicVisualizerActiveBackground => '在读行背景';

  @override
  String get musicVisualizerLyricTimeTag => '在读行时间标签';

  @override
  String get musicVisualizerActiveFontScale => '在读歌词字号';

  @override
  String get musicVisualizerInactiveFontScale => '未读歌词字号';

  @override
  String get musicLyricBackToCurrent => '回到当前播放';

  @override
  String get musicLyricCopied => '已复制该行歌词';

  @override
  String get musicLyricCopyLine => '复制歌词';

  @override
  String get musicLyricDelayLater => '歌词延后 0.1 秒';

  @override
  String get musicLyricAdvanceEarlier => '歌词提前 0.1 秒';

  @override
  String get musicLyricOffsetLater => '歌词延后 0.2 秒';

  @override
  String get musicLyricOffsetEarlier => '歌词提前 0.2 秒';

  @override
  String get musicLyricOffsetReset => '重置歌词偏移';

  @override
  String musicLyricOffsetDelayed(Object seconds) {
    return '延后 $seconds 秒';
  }

  @override
  String musicLyricOffsetAdvanced(Object seconds) {
    return '提前 $seconds 秒';
  }

  @override
  String get musicVisualizerDeckToggle => '显示堆叠卡片';

  @override
  String get musicLyricSyncBadge => '同步歌词';

  @override
  String get musicSeekBack10 => '后退 10 秒';

  @override
  String get musicSeekForward10 => '前进 10 秒';

  @override
  String get musicVisualizerLyricStyle => '歌词样式';

  @override
  String get musicVisualizerLyricBreathing => '歌词呼吸效果';

  @override
  String get musicVisualizerLyricLineSpacing => '歌词行距';

  @override
  String get musicVisualizerLayout => '桌面布局';

  @override
  String get musicVisualizerLayoutLyricsLeft => '歌词居左';

  @override
  String get musicVisualizerLayoutLyricsCenter => '歌词居中';

  @override
  String get musicVisualizerLayoutLyricsRight => '歌词居右';

  @override
  String get musicVisualizerColorHue => '色相';

  @override
  String get musicVisualizerColorPreset => '预设颜色';

  @override
  String get musicVisualizerColorTheme => '主题配色';

  @override
  String get musicVisualizerColorCustom => '自定义颜色';

  @override
  String musicVisualizerColorCustomStop(Object stop) {
    return '自定义颜色 · $stop';
  }

  @override
  String get musicVisualizerColorHex => 'HEX 色值';

  @override
  String get musicVisualizerColorResetDefault => '恢复默认色';

  @override
  String get musicVisualizerColorPaintMode => '颜色画法';

  @override
  String get musicVisualizerColorPaintSolid => '纯色';

  @override
  String get musicVisualizerColorPaintGradient => '上下渐变';

  @override
  String get musicVisualizerColorPaintStops => '渐变两端';

  @override
  String get musicVisualizerColorPaintTop => '上色';

  @override
  String get musicVisualizerColorPaintBottom => '下色';

  @override
  String get portalMusicVisualizerProgressControl => '进度条';

  @override
  String get musicVisualizerPlayerVisible => '显示底部播放器';

  @override
  String get musicVisualizerGroupDesktop => '桌面沉浸';

  @override
  String get musicVisualizerGroupMobileLyrics => '移动端歌词样式';

  @override
  String get musicVisualizerScopeDesktop => '桌面';

  @override
  String get musicVisualizerScopeMobile => '移动端';

  @override
  String get musicVisualizerScopeAll => '通用';

  @override
  String get portalReading => '在读';

  @override
  String get portalNoReadingBook => '暂无在读书籍';

  @override
  String get portalRecentPhotos => '最近照片';

  @override
  String portalNewPhotoCount(Object count) {
    return '$count 张新照片';
  }

  @override
  String get portalQuickUpload => '上传';

  @override
  String get portalQuickDownload => '下载';

  @override
  String get portalQuickNew => '新建';

  @override
  String get portalQuickActions => '快捷操作';

  @override
  String get portalQuickSearch => '搜索';

  @override
  String get portalQuickScan => '扫描';

  @override
  String get portalQuickPlay => '播放';

  @override
  String get portalMobileGreetingMorning => '早上好';

  @override
  String get portalMobileGreetingAfternoon => '下午好';

  @override
  String get portalMobileGreetingEvening => '晚上好';

  @override
  String get portalMobileContinueUsing => '继续使用';

  @override
  String get portalMobileNoContinue => '暂无未完成内容';

  @override
  String get portalMobileSystemSummary => '系统摘要';

  @override
  String get portalMobileSyncOnline => '同步服务在线';

  @override
  String get portalMobileSyncOffline => '离线，等待恢复同步';

  @override
  String portalMobileStorageUsed(Object used) {
    return '已使用 $used';
  }

  @override
  String get portalMobileViewAll => '查看全部';

  @override
  String get portalContinueWatching => '最近观看';

  @override
  String get portalNoWatchingContent => '暂无在看内容';

  @override
  String get portalPressBackAgain => '再按一次退出';

  @override
  String get portalLoadMovieFailed => '加载媒体库信息失败';

  @override
  String get portalLoadMusicFailed => '加载音乐信息失败';

  @override
  String get portalLoadStorageFailed => '加载存储信息失败';

  @override
  String get portalLoadReadingFailed => '加载阅读信息失败';

  @override
  String get portalLoadPhotoFailed => '加载照片信息失败';

  @override
  String get portalDockFiles => '文件';

  @override
  String get portalDockMovies => '媒体';

  @override
  String get portalDockMusic => '音乐';

  @override
  String get portalDockPhotos => '照片';

  @override
  String get portalDockReading => '阅读';

  @override
  String get portalWeatherTitle => '天气';

  @override
  String get portalWeatherUpdated => '已更新';

  @override
  String get portalWeatherDisconnected => '未连接';

  @override
  String portalWeatherFeelsLike(Object text, Object feelsLike) {
    return '$text · 体感$feelsLike°';
  }

  @override
  String portalWeatherSunrise(Object time) {
    return '日出 $time';
  }

  @override
  String portalWeatherSunset(Object time) {
    return '日落 $time';
  }

  @override
  String get portalWeatherConfigApiKey => '请配置 API Key';

  @override
  String get portalWeatherWeeklyStats => '本周统计';

  @override
  String get portalWeatherStatReading => '在读';

  @override
  String get portalWeatherStatPlaying => '播放';

  @override
  String get portalWeatherStatPhotos => '照片';

  @override
  String get portalWeatherUnknown => '未知';

  @override
  String get portalWeatherLoading => '加载中';

  @override
  String get portalWeatherDefaultLocation => '北京';

  @override
  String get portalWeatherTipMask => '空气质量较差，建议佩戴口罩';

  @override
  String get portalWeatherTipRain => '有雨，出门记得带伞';

  @override
  String get portalWeatherTipIce => '路面可能湿滑，注意防滑';

  @override
  String get portalWeatherTipUV => '紫外线较强，注意防晒';

  @override
  String get portalWeatherTipCold => '体感较冷，注意添衣保暖';

  @override
  String get portalWeatherTipHot => '天气炎热，注意防暑补水';

  @override
  String get portalWeatherTipFog => '有雾，出行注意安全';

  @override
  String get portalWeatherTipNice => '天气不错，适合户外活动';

  @override
  String get portalWeatherHumidity => '湿度';

  @override
  String get portalWeatherWind => '风向';

  @override
  String get portalWeatherVisibility => '能见度';

  @override
  String get portalWeatherPressure => '气压';

  @override
  String get portalWeatherUV => '紫外线';

  @override
  String get portalWeatherPrecip => '降水';

  @override
  String get portalWeatherAdvice => '建议';

  @override
  String get portalWeatherSunriseLabel => '日出';

  @override
  String get portalWeatherSunsetLabel => '日落';

  @override
  String get portalWeatherForecastHourly => '逐小时';

  @override
  String get portalWeatherForecastWeekly => '一周预报';

  @override
  String get portalWeatherForecastToday => '今天';

  @override
  String get portalWeatherForecastNow => '现在';

  @override
  String get portalWeatherForecastEmpty => '暂无预报数据';

  @override
  String get portalWeatherDebugTooltip => '调试天气视觉';

  @override
  String get portalWeatherDebugLive => '实时天气';

  @override
  String get portalWeatherDebugDawn => '清晨';

  @override
  String get portalWeatherDebugSunny => '晴天';

  @override
  String get portalWeatherDebugSunnyNight => '夜间晴天';

  @override
  String get portalWeatherDebugDusk => '日暮';

  @override
  String get portalWeatherDebugPartlyCloudy => '多云';

  @override
  String get portalWeatherDebugPartlyCloudyNight => '夜间多云';

  @override
  String get portalWeatherDebugCloudy => '阴天';

  @override
  String get portalWeatherDebugCloudyNight => '夜间阴天';

  @override
  String get portalWeatherDebugLightRain => '小雨';

  @override
  String get portalWeatherDebugLightRainLeft => '小雨左斜';

  @override
  String get portalWeatherDebugHeavyRain => '大雨';

  @override
  String get portalWeatherDebugHeavyRainRight => '大雨右斜';

  @override
  String get portalWeatherDebugRainNight => '夜间小雨';

  @override
  String get portalWeatherDebugStorm => '雷雨';

  @override
  String get portalWeatherDebugLightSnow => '小雪';

  @override
  String get portalWeatherDebugHeavySnow => '大雪';

  @override
  String get portalWeatherDebugSnowNight => '夜间小雪';

  @override
  String get portalWeatherDebugFog => '雾';

  @override
  String get portalWeatherDebugHaze => '霾';

  @override
  String get portalWeatherDebugDust => '沙尘';

  @override
  String get portalWeatherDebugHeat => '高温';

  @override
  String get portalWeatherDebugCold => '低温';

  @override
  String get portalWeatherDebugTimeDawn => '清晨';

  @override
  String get portalWeatherDebugTimeDay => '白天';

  @override
  String get portalWeatherDebugTimeDusk => '日暮';

  @override
  String get portalWeatherDebugTimeNight => '夜晚';

  @override
  String get portalLocalBackdropShort => '背景库';

  @override
  String get portalLocalBackdropTitle => '背景库';

  @override
  String get portalLocalBackdropSubtitle =>
      '背景素材库随账号同步，Web、桌面与移动端共用；内置壁纸离线同样可用。';

  @override
  String get portalLocalBackdropLoadFailed => '背景库加载失败';

  @override
  String get portalLocalBackdropAddFiles => '添加背景';

  @override
  String get portalLocalBackdropScanDirectory => '扫描目录';

  @override
  String get portalLocalBackdropUploading => '正在上传…';

  @override
  String get portalLocalBackdropDropHint => '松开即可上传背景素材';

  @override
  String portalLocalBackdropUploadFailedNames(Object titles) {
    return '上传失败：$titles';
  }

  @override
  String get portalLocalBackdropDeleteFailed => '删除失败，请稍后重试';

  @override
  String get portalLocalBackdropQuotaExceeded => '背景素材数量或存储空间配额不足';

  @override
  String get portalLocalBackdropUnsupportedFormat =>
      '仅支持 JPG、PNG、WebP、GIF 图片或 MP4、WebM、MOV、M4V 视频';

  @override
  String get portalLocalBackdropWebUnsupportedBadge => 'Web 不可播';

  @override
  String portalLocalBackdropWebUnsupportedNotice(Object title) {
    return '「$title」的视频编码浏览器可能无法播放，桌面端不受影响';
  }

  @override
  String get portalLocalBackdropFileTooLarge => '背景素材文件过大';

  @override
  String get portalLocalBackdropScanUnavailable => '安全扫描服务不可用，暂无法上传';

  @override
  String get portalLocalBackdropMalwareDetected => '文件检测到安全威胁，已拒绝';

  @override
  String get portalLocalBackdropRateLimited => '上传过于频繁，请稍后再试';

  @override
  String get portalLocalBackdropClearAll => '全部清理';

  @override
  String get portalLocalBackdropClearAllTitle => '移除全部背景？';

  @override
  String get portalLocalBackdropClearAllMessage =>
      '背景素材将从服务端素材库移除并在所有设备上消失；内置壁纸离线仍可用。';

  @override
  String get portalLocalBackdropClearAllConfirm => '移除';

  @override
  String portalLocalBackdropCount(Object count) {
    return '$count 个背景';
  }

  @override
  String get portalLocalBackdropEmpty =>
      '还没有背景素材。添加视频壁纸、GIF 或图片后，会自动同步到你的所有设备。';

  @override
  String get portalLocalBackdropFilterEmpty => '当前分类没有可用背景';

  @override
  String get portalLocalBackdropEmptyScan =>
      '未发现可用背景文件。当前支持 MP4、WEBM、MOV、M4V、GIF、JPG、PNG、WEBP。';

  @override
  String get portalLocalBackdropScanFailed => '扫描失败，请检查目录权限';

  @override
  String get portalLocalBackdropMissing => '文件已缺失';

  @override
  String get portalLocalBackdropProcessing => '处理中';

  @override
  String get portalLocalBackdropProcessingVideo => '处理中（视频约需 1-2 分钟）';

  @override
  String get portalLocalBackdropFailed => '已失效';

  @override
  String get portalLocalBackdropRemoveConfirmTitle => '移除该背景？';

  @override
  String get portalLocalBackdropRemoveConfirmMessage =>
      '素材将从服务端背景库删除，并在所有设备上消失。';

  @override
  String portalLocalBackdropClearPartial(int removed, int failed) {
    return '已清理 $removed 项，失败 $failed 项。';
  }

  @override
  String get portalLocalBackdropRemove => '移除背景';

  @override
  String get portalLocalBackdropEnable => '启用背景';

  @override
  String get portalLocalBackdropEnableHint => '用于 Portal 和音乐空间；内置壁纸离线仍可用。';

  @override
  String get portalLocalBackdropSeparateDevices => '分别设置桌面与移动端';

  @override
  String get portalLocalBackdropSeparateDevicesHint =>
      '关闭时共用同一选择，开启后分别保留两端的壁纸。';

  @override
  String get portalLocalBackdropCurrentDesktop => '当前正在设置桌面端壁纸';

  @override
  String get portalLocalBackdropCurrentMobile => '当前正在设置移动端壁纸';

  @override
  String get portalLocalBackdropFit => '显示方式';

  @override
  String get portalLocalBackdropFitCover => '填充';

  @override
  String get portalLocalBackdropFitContain => '完整显示';

  @override
  String get portalLocalBackdropFitFill => '拉伸铺满';

  @override
  String get portalLocalBackdropAlignment => '裁切对齐';

  @override
  String get portalLocalBackdropAlignTop => '顶部';

  @override
  String get portalLocalBackdropAlignCenter => '居中';

  @override
  String get portalLocalBackdropAlignBottom => '底部';

  @override
  String get portalLocalBackdropClearVideoCache => '清除视频缓存';

  @override
  String get portalLocalBackdropFilterAll => '全部';

  @override
  String get portalLocalBackdropFilterJpeg => 'JPG';

  @override
  String get portalLocalBackdropFilterPng => 'PNG';

  @override
  String get portalLocalBackdropFilterWebp => 'WEBP';

  @override
  String get portalLocalBackdropFilterGif => 'GIF';

  @override
  String get portalLocalBackdropFilterMp4 => 'MP4';

  @override
  String get portalLocalBackdropFilterWebm => 'WEBM';

  @override
  String get portalLocalBackdropFilterMov => 'MOV';

  @override
  String get portalLocalBackdropFilterM4v => 'M4V';

  @override
  String get portalLocalBackdropDim => '暗化';

  @override
  String get portalLocalBackdropBlur => '模糊';

  @override
  String get portalLocalBackdropVideoMuted => '视频静音';

  @override
  String get portalLocalBackdropRetryPlayback => '重试播放';

  @override
  String get portalLocalBackdropLocalOnly =>
      '背景路径只保存在当前设备的 SQLite 中。动态背景建议使用短循环和常见编码；系统会在页面隐藏或进入后台时暂停播放。Web 使用默认主题背景。';

  @override
  String get adminOpenMenu => '打开管理菜单';

  @override
  String get adminStorageOverview => '存储概览';

  @override
  String get adminStorageUsageTitle => '用量';

  @override
  String adminPercentUsed(Object percent) {
    return '$percent% 已使用';
  }

  @override
  String get adminTopBarPortal => '门户';

  @override
  String get adminShellTitle => 'OmniNest 管理台';

  @override
  String get adminShellSubtitle => '集中管控中枢';

  @override
  String get adminRolePillLabel => '管理';

  @override
  String get adminRoleSuperAdmin => '超级管理员';

  @override
  String get adminRoleAdmin => '管理员';

  @override
  String get adminRoleMember => '成员';

  @override
  String get adminRoleGuest => '访客';

  @override
  String get adminUserStatusActive => '启用';

  @override
  String get adminUserStatusDisabled => '禁用';

  @override
  String adminStorageUsed(Object size) {
    return '已用 $size';
  }

  @override
  String adminStorageFileCount(Object count) {
    return '$count 个文件';
  }

  @override
  String adminStorageFolderCount(Object count) {
    return '$count 个文件夹';
  }

  @override
  String adminStorageObjectCount(Object count) {
    return '$count 个对象';
  }

  @override
  String get adminStorageUsageTotal => '总已用空间';

  @override
  String adminOverviewTasksTotal(Object count) {
    return '$count 个任务';
  }

  @override
  String get adminLoadMemory => '内存';

  @override
  String get adminLoadDisk => '磁盘';

  @override
  String get adminLoadJvm => 'JVM';

  @override
  String adminMonitoringStepMinutes(Object minutes) {
    return '$minutes 分钟粒度';
  }

  @override
  String get adminSystemMonitoring => '系统监控';

  @override
  String get adminMonitoringSubtitle => '查看服务状态、资源使用率、组件健康、告警和管理员操作记录。';

  @override
  String get adminRunning => '运行正常';

  @override
  String adminAttentionItems(Object count) {
    return '$count 个关注项';
  }

  @override
  String get adminServiceStatus => '服务状态';

  @override
  String adminUptime(Object uptime) {
    return '运行时长 $uptime';
  }

  @override
  String get adminComponents => '组件';

  @override
  String get adminAlerts => '告警';

  @override
  String get adminSystemCpu => '系统 CPU';

  @override
  String get adminMemory => '内存';

  @override
  String get adminDiskUsage => '磁盘使用率';

  @override
  String get adminDataDirectoryDisk => '数据目录所在磁盘';

  @override
  String get adminRequests => '请求';

  @override
  String get adminComponentHealth => '组件健康状态';

  @override
  String get adminComponentHealthSubtitle =>
      '数据库、Redis、RabbitMQ、对象存储和索引组件的当前快照。';

  @override
  String get adminMiddlewareTopologyTitle => '中间件与底层连接拓扑';

  @override
  String adminChartTipCompleted(Object count) {
    return '完成 $count';
  }

  @override
  String adminChartTipFailed(Object count) {
    return '失败 $count';
  }

  @override
  String adminChartTipRunning(Object count) {
    return '运行 $count';
  }

  @override
  String get adminNoComponentHealth => '当前没有组件健康数据。';

  @override
  String get adminRecentAlerts => '最近系统告警';

  @override
  String get adminRecentAlertsSubtitle => '按快照规则生成，后续可接入真实告警表。';

  @override
  String get adminNoAlerts => '当前没有系统告警。';

  @override
  String get adminRecentOperations => '最近操作记录';

  @override
  String get adminRecentOperationsSubtitle => '来自审计日志，便于排查配置和管理动作。';

  @override
  String get adminNoOperations => '当前没有管理员操作记录。';

  @override
  String get adminTrendCharts => '实时趋势图';

  @override
  String get adminTrendChartsSubtitle => '当前阶段展示过去 55 分钟的采样趋势，后续可替换为真实时序存储。';

  @override
  String get adminNoTrendData => '当前没有趋势数据。';

  @override
  String get adminLogCenter => '日志中心';

  @override
  String get adminLogCenterSubtitle => '统一查看操作审计和登录日志。';

  @override
  String adminAuditCount(Object count) {
    return '$count 条审计';
  }

  @override
  String get adminTabAudit => '操作审计';

  @override
  String get adminTabLoginLog => '登录日志';

  @override
  String get adminRecentAudit => '最近审计';

  @override
  String get adminRecentAuditSubtitle => '来自 audit_logs，按创建时间倒序展示。';

  @override
  String get adminServiceInspect => '检查';

  @override
  String get adminUserColumn => '用户主体';

  @override
  String get adminUserQuotaUsageColumn => '配额使用';

  @override
  String get adminUserCreatedAtColumn => '创建时间';

  @override
  String get adminUserTwoFactorColumn => '两步验证';

  @override
  String adminUserPermissionsCount(int count) {
    return '权限 $count 项';
  }

  @override
  String get adminUserProtected => '受保护';

  @override
  String get adminUserProtectedTooltip => '超级管理员账户受策略保护，不可禁用、删除或批量操作。';

  @override
  String get adminUserDisableConfirmTitle => '禁用账号';

  @override
  String adminUserDisableConfirmMessage(Object name) {
    return '确定禁用 $name？禁用后该账号将被强制下线并拒绝登录，直至重新启用。';
  }

  @override
  String get adminUserEnableConfirmTitle => '启用账号';

  @override
  String adminUserEnableConfirmMessage(Object name) {
    return '确定启用 $name？启用后该账号可重新登录。';
  }

  @override
  String get adminDeleteUser => '删除用户';

  @override
  String adminDeleteUserConfirmMessage(Object name) {
    return '永久删除 $name。仅未持有任何内容归属的空账户可删除；请键入该用户名确认。';
  }

  @override
  String get adminResetTwoFactor => '重置两步验证';

  @override
  String get adminResetTwoFactorSuccess => '已重置两步验证，并结束该用户的全部会话。';

  @override
  String adminResetTwoFactorConfirmMessage(Object name) {
    return '清除 $name 的动态口令秘钥与备份码，并退出其全部会话。用于认证器丢失或凭据加密密钥轮换后的恢复；该用户之后可用密码登录并重新开启两步验证。';
  }

  @override
  String get adminResetPassword => '重置密码';

  @override
  String adminResetPasswordConfirmMessage(Object name) {
    return '重置 $name 密码将立即撤销其全部会话，请私下告知新密码。';
  }

  @override
  String adminResetPasswordSuccess(Object name) {
    return '已重置 $name 密码并撤销其全部会话。';
  }

  @override
  String get adminRequirePasswordChangeLabel => '首次登录时要求修改密码';

  @override
  String get adminRequirePasswordChangeHint =>
      '用户必须先替换管理员生成的临时密码，才能访问 OmniNest。';

  @override
  String get adminEditRolesHint => '可多选分配系统角色。变更角色将立即调整该用户的权限策略与可见菜单。';

  @override
  String get adminCreateRole => '新增自定义角色';

  @override
  String get adminRolePermissionsSaved => '角色权限已更新';

  @override
  String get adminRoleCode => '角色编码';

  @override
  String get adminRoleCodeRule => '必须以 ROLE_ 开头，仅含大写字母、数字与下划线（总长 7-66 字符）。';

  @override
  String get adminRoleDisplayName => '显示名称';

  @override
  String get adminRoleDescription => '职责描述';

  @override
  String get adminRoleBaseTemplate => '初始权限模板';

  @override
  String get adminRoleTemplateNone => '空白权限集合（稍后手动配置）';

  @override
  String get adminRoleTemplateMember => '克隆普通成员 (ROLE_MEMBER) 基线';

  @override
  String get adminRoleTemplateAdmin => '克隆系统管理员 (ROLE_ADMIN) 基线';

  @override
  String get adminRoleNameRequired => '显示名称必填';

  @override
  String get adminRoleDelete => '删除角色';

  @override
  String adminRoleDeleteConfirmMessage(Object name, Object code) {
    return '确定删除角色 $name（$code）？仍有用户绑定的角色不可删除。';
  }

  @override
  String get adminRoleSuperAdminLocked => 'SUPER_ADMIN 包含全部权限绑定，设计上只读锁定。';

  @override
  String adminRolePermissionSummary(Object count, Object modules) {
    return '已授予 $count 项权限，覆盖 $modules 个业务模块';
  }

  @override
  String get adminRoleBuiltinTag => '系统预置';

  @override
  String get adminRoleCustomTag => '自定义';

  @override
  String get adminPermissionMatrixTitle => '业务模块权限矩阵';

  @override
  String get adminPermissionMatrixSubtitle => '由权限目录按模块分组派生；打开角色即可编辑其权限绑定。';

  @override
  String adminPermissionSelectedCount(Object selected, Object total) {
    return '已选 $selected / $total 项权限';
  }

  @override
  String get adminPermissionSelectAll => '全选所有';

  @override
  String get adminPermissionClear => '清空勾选';

  @override
  String get adminPermissionGroupToggle => '全选/反选';

  @override
  String get adminPermissionToggleModule => '收起 / 展开模块';

  @override
  String get adminModuleActivity => '本人活动';

  @override
  String get adminModulePreference => '本人偏好';

  @override
  String get adminModuleProfile => '个人资料';

  @override
  String get adminModuleFile => '文件';

  @override
  String get adminModuleMedia => '媒体';

  @override
  String get adminModulePhoto => '照片';

  @override
  String get adminModuleBackdrop => '背景库';

  @override
  String get adminModuleTask => '任务';

  @override
  String get adminModuleSystem => '系统';

  @override
  String get adminServiceColumn => '服务';

  @override
  String get adminStatusColumn => '状态';

  @override
  String get adminLatencyColumn => '延迟';

  @override
  String get adminViewAllAuditLogs => '查看全部审计日志';

  @override
  String get adminAutoRefresh => '实时刷新';

  @override
  String get adminThroughputTrend => '任务吞吐趋势';

  @override
  String get adminThroughputTrendSubtitle => '本周（周一至周日）的完成任务与失败任务吞吐量。';

  @override
  String get adminLoadStateNormal => '正常';

  @override
  String get adminLoadStateWarning => '注意';

  @override
  String get adminLoadStateCritical => '偏高';

  @override
  String get adminFailedCount => '失败';

  @override
  String get adminNoAuditLogs => '当前没有审计日志。';

  @override
  String get adminNoLoginLogs => '当前没有登录日志。';

  @override
  String adminLoadFailed(Object error) {
    return '加载失败: $error';
  }

  @override
  String get adminLoginLog => '登录日志';

  @override
  String get adminLoginLogSubtitle => '来自 auth_login_audit，记录所有登录尝试。';

  @override
  String get adminLoginSuccess => '成功';

  @override
  String get adminLoginFailed => '失败';

  @override
  String get adminLoginPendingTwoFactor => '待完成两步验证';

  @override
  String get adminFilterAction => '操作类型';

  @override
  String get adminFilterStatus => '状态';

  @override
  String get adminFilterPlatform => '平台';

  @override
  String get adminFilterRetention => '留存周期';

  @override
  String get adminCleanup => '清理';

  @override
  String adminRetentionDays(Object days) {
    return '保留 $days 天';
  }

  @override
  String get adminCleanupConfirmTitle => '确认清理记录';

  @override
  String get adminCleanupConfirmMessage => '将删除保留期之外的记录。此操作不可撤销。';

  @override
  String adminCleanupCompleted(Object count) {
    return '已清理 $count 条记录';
  }

  @override
  String get adminBackgroundTasks => '后台任务';

  @override
  String get adminBackgroundTasksSubtitle => '跟踪索引、转码、同步、备份和清理任务。';

  @override
  String get adminTotalTasks => '任务总数';

  @override
  String get adminRecentTasks => '最近任务';

  @override
  String get adminRunningTasks => '运行中';

  @override
  String get adminRunningTasksStat => '运行任务';

  @override
  String get adminExecuting => '正在执行';

  @override
  String get adminFailedTasks => '失败';

  @override
  String get adminRetryable => '可重试';

  @override
  String get adminTaskList => '任务列表';

  @override
  String get adminTaskStatusRunning => '运行中';

  @override
  String get adminTaskStatusCompleted => '成功';

  @override
  String get adminTaskStatusDlq => '死信';

  @override
  String get adminTaskErrorSummary => '错误摘要';

  @override
  String get adminTaskUpdatedAt => '更新时间';

  @override
  String get adminTaskCreatedAt => '创建时间';

  @override
  String get adminTaskRetryCount => '重试';

  @override
  String get adminTaskIdColumn => '任务 ID';

  @override
  String get adminTaskName => '任务名称';

  @override
  String get adminTaskOwner => '归属人';

  @override
  String get adminTaskExecutionStatus => '执行状态';

  @override
  String get adminTaskListSubtitle => '失败、取消、死信状态支持重新入队。';

  @override
  String get adminTaskSearchHint => '搜索任务标题、类型、所有者或错误';

  @override
  String get adminDlqSearchHint => '搜索任务标题、类型或错误';

  @override
  String get adminDlqDiscardAll => '全部丢弃';

  @override
  String get adminTaskFilterSucceeded => '成功';

  @override
  String get adminLoginAuditSearchHint => '搜索用户、设备、IP 或原因';

  @override
  String get adminSessionSearchHint => '搜索用户、设备或 IP';

  @override
  String get adminNoBackgroundTasks => '当前没有后台任务。';

  @override
  String get adminNotSet => '未设置';

  @override
  String get adminProgress => '进度';

  @override
  String get adminRetry => '重试';

  @override
  String get adminRoleManagement => '角色管理';

  @override
  String get adminRoleManagementSubtitle => '维护角色、权限集合和资源访问边界。';

  @override
  String adminPermissionCount(Object count) {
    return '$count 个权限';
  }

  @override
  String get adminRoles => '角色';

  @override
  String get adminSystemRoles => '系统角色';

  @override
  String get adminPermissionBindings => '权限绑定';

  @override
  String get adminRolePermissions => '角色权限项';

  @override
  String get adminPermissionModules => '权限模块';

  @override
  String get adminBusinessDomains => '业务域';

  @override
  String get adminRolePermissionsTitle => '角色权限';

  @override
  String get adminRolePermissionsSubtitle => '内置角色不允许删除，SUPER_ADMIN 权限由系统维护。';

  @override
  String get adminNoRoles => '当前没有角色数据。';

  @override
  String adminPermissionCountInline(Object count) {
    return '$count 个权限';
  }

  @override
  String get adminConfigurePermissions => '配置权限';

  @override
  String adminConfigureRolePermissions(Object name) {
    return '配置 $name 权限';
  }

  @override
  String get adminSecurityWarning => '安全提示';

  @override
  String get adminSecurityWarningMessage =>
      '请仅授予实际需要的权限，过度授权可能导致越权访问数据或滥用系统功能。';

  @override
  String get adminConfigCenter => '配置中心';

  @override
  String get adminConfigCenterSubtitle => '管理业务策略与外部服务集成。';

  @override
  String get adminConfigRefresh => '刷新配置';

  @override
  String adminConfigGroupItemCount(int count) {
    return '$count 项设置';
  }

  @override
  String get adminConfigGroupMedia => '媒体导入';

  @override
  String get adminConfigGroupReader => '阅读';

  @override
  String get adminConfigGroupMusic => '音乐';

  @override
  String get adminConfigGroupPhotos => '照片与备份';

  @override
  String get adminConfigGroupStorage => '存储与共享空间';

  @override
  String get adminConfigGroupUpload => '上传';

  @override
  String get adminConfigGroupSecurity => '安全';

  @override
  String get adminConfigGroupAuth => '认证';

  @override
  String get adminConfigGroupWeather => '天气服务';

  @override
  String get adminConfigGroupBackdrop => '背景库';

  @override
  String get adminConfigGroupSystem => '系统';

  @override
  String get adminConfigGroupOther => '其他设置';

  @override
  String get adminConfigProviderPhotoAi => '图像分析';

  @override
  String get adminConfigProviderMusicBrainz => 'MusicBrainz';

  @override
  String get adminConfigProviderTmdb => 'TMDB';

  @override
  String get adminConfigProviderGoogleBooks => 'Google Books';

  @override
  String get adminConfigProviderOpenLibrary => 'Open Library';

  @override
  String get adminConfigProviderNetease => '网易云音乐';

  @override
  String get adminConfigProviderQWeather => '和风天气';

  @override
  String get adminConfigManage => '管理设置';

  @override
  String get adminConfigSecretConfigured => '敏感凭据已配置，原值不会回显';

  @override
  String get adminConfigNeedsSetup => '尚未配置';

  @override
  String adminConfigCurrentValue(Object value) {
    return '当前值：$value';
  }

  @override
  String get adminConfigClearCredential => '清除凭据';

  @override
  String get adminConfigClearCredentialConfirm => '清除后相关集成功能将无法使用，确定继续吗？';

  @override
  String get adminConfigCredentialClearedReason => '管理员清除集成凭据';

  @override
  String get adminConfigMediaAutoImport => '自动导入已发现的媒体';

  @override
  String get adminConfigDefaultQuota => '新用户默认配额';

  @override
  String get adminConfigQuotaWarning => '配额预警阈值';

  @override
  String get adminConfigSharedSpace => '共享空间';

  @override
  String get adminConfigSharedSpaceLimit => '共享空间容量上限';

  @override
  String get adminConfigLocalMedia => '本地只读媒体';

  @override
  String get adminConfigWeather => '天气功能';

  @override
  String get adminConfigMusicBrainzEnabled => '启用 MusicBrainz';

  @override
  String get adminConfigTmdbEnabled => '启用 TMDB';

  @override
  String get adminConfigTmdbApiKey => 'TMDB API Key';

  @override
  String get adminConfigTmdbAccessToken => 'TMDB Access Token';

  @override
  String get adminConfigTmdbLanguage => '元数据语言';

  @override
  String get adminConfigTmdbAdult => '包含成人内容';

  @override
  String get adminConfigPhotoAiEnabled => '启用图像分析';

  @override
  String get adminConfigNeteaseEnabled => '启用网易云音乐';

  @override
  String get adminConfigQWeatherProjectId => '项目 ID';

  @override
  String get adminConfigQWeatherCredentialId => '凭据 ID';

  @override
  String get adminConfigQWeatherPrivateKey => 'Ed25519 私钥';

  @override
  String get adminConfigTmdbTimeout => 'TMDB 请求超时';

  @override
  String get adminConfigTmdbStrategy => 'TMDB 搜索策略';

  @override
  String get adminConfigTmdbLimit => 'TMDB 结果上限';

  @override
  String get adminConfigMediaTranscode => '启用媒体转码';

  @override
  String get adminConfigReaderGoogleBooksEnabled => '启用 Google Books';

  @override
  String get adminConfigReaderGoogleBooksUrl => 'Google Books 服务地址';

  @override
  String get adminConfigReaderGoogleBooksLanguage => 'Google Books 语言';

  @override
  String get adminConfigReaderGoogleBooksLimit => 'Google Books 结果上限';

  @override
  String get adminConfigReaderGoogleBooksTimeout => 'Google Books 请求超时';

  @override
  String get adminConfigReaderGoogleBooksApiKey => 'Google Books API Key';

  @override
  String get adminConfigReaderOpenLibraryEnabled => '启用 Open Library';

  @override
  String get adminConfigReaderOpenLibraryUrl => 'Open Library 服务地址';

  @override
  String get adminConfigReaderOpenLibraryLanguage => 'Open Library 语言';

  @override
  String get adminConfigReaderAutoImport => '启用阅读自动导入';

  @override
  String get adminConfigMusicBrainzBaseUrl => 'MusicBrainz 服务地址';

  @override
  String get adminConfigMusicAutoImport => '启用音乐自动导入';

  @override
  String get adminConfigMusicBrainzUserAgent => 'MusicBrainz User-Agent';

  @override
  String get adminConfigMusicBrainzCoverUrl => 'MusicBrainz 封面服务地址';

  @override
  String get adminConfigMusicOnlineEnabled => '启用在线音乐';

  @override
  String get adminConfigTmdbBaseUrl => 'TMDB 服务地址';

  @override
  String get adminConfigTmdbImageUrl => 'TMDB 图床地址';

  @override
  String get adminConfigTmdbProxyUrl => 'TMDB 出站代理';

  @override
  String get adminConfigPhotoAiEndpoint => '图像分析服务地址';

  @override
  String get adminConfigNeteaseBaseUrl => '网易云音乐服务地址';

  @override
  String get adminConfigNeteaseHosts => '网易云播放域名';

  @override
  String get adminConfigQWeatherBaseUrl => '和风天气服务地址';

  @override
  String get adminConfigWeatherLocation => '天气位置';

  @override
  String get adminConfigPhotoAiTimeout => '图像分析请求超时';

  @override
  String get adminConfigPhotoGeoRate => '照片地理编码速率';

  @override
  String get adminConfigUploadRateEnabled => '启用上传限速';

  @override
  String get adminConfigSecurityRateLimit => '默认安全限流';

  @override
  String get adminConfigClamavEnabled => '启用 ClamAV';

  @override
  String get adminConfigClamavHost => 'ClamAV 主机';

  @override
  String get adminConfigClamavPort => 'ClamAV 端口';

  @override
  String get adminConfigUnlimited => '无限制';

  @override
  String get adminConfigUnlimitedDescription => '设为无限制后不执行该项容量上限校验。';

  @override
  String get adminConfigQuotaUnlimitedDescription =>
      '支持直接输入容量；将滑块拖到最右侧或开启无限制即可取消上限。';

  @override
  String get adminConfigQuotaSliderUnlimited => '最右侧：无限制';

  @override
  String get adminConfigQuotaSliderMinimum => '1 GB';

  @override
  String get adminConfigQuotaInvalid => '请输入大于 0 GB 的配额，或明确开启无限制。';

  @override
  String get adminConfigQuotaWholeGb => '新用户默认配额必须填写整数 GB。';

  @override
  String get adminConfigEndpointDescription => '服务端请求使用的基础地址，可按部署环境调整。';

  @override
  String get adminConfigWeatherLocationDescription => '用于天气查询的城市、坐标或服务支持的位置编码。';

  @override
  String get adminConfigUnknownItem => '未知配置项';

  @override
  String get adminConfigLogRetentionEnabled => '日志保留清理';

  @override
  String get adminConfigLogRetentionDays => '日志保留天数';

  @override
  String get adminConfigLogRetentionPaths => '日志清理扫描目录';

  @override
  String get adminConfigLogRetentionEnabledDescription =>
      '启用后按保留天数自动清理日志归档与临时文件。';

  @override
  String get adminConfigLogRetentionDaysDescription => '日志归档与临时文件的最长保留天数。';

  @override
  String get adminConfigLogRetentionPathsDescription =>
      '逗号分隔的运行目录相对路径，仅这些目录参与保留清理。';

  @override
  String get adminConfigPhotoGeoOffline => '离线逆地理编码';

  @override
  String get adminConfigPhotoGeoOfflineDescription =>
      '启用后使用本地 GeoNames 数据把照片坐标解析为地名。';

  @override
  String get adminConfigPhotoGeoNominatim => '在线地理编码回退';

  @override
  String get adminConfigPhotoGeoNominatimDescription =>
      '离线未命中时是否回退到 Nominatim 在线服务。';

  @override
  String get adminConfigPhotoGeoMaxDistance => '最近城市最大距离';

  @override
  String get adminConfigPhotoGeoMaxDistanceDescription =>
      '离线匹配最近城市的可信距离上限（公里，0 表示不限制）。';

  @override
  String get adminConfigPhotoGeoImportBatchSize => 'GeoNames 导入批量';

  @override
  String get adminConfigPhotoGeoImportBatchSizeDescription =>
      'GeoNames 离线数据导入时每批写入的行数。';

  @override
  String get adminConfigPhotoGeoImportAuto => 'GeoNames 自动导入';

  @override
  String get adminConfigPhotoGeoImportAutoDescription =>
      '启动时无已发布数据集且文件齐全时自动触发 GeoNames 导入。';

  @override
  String get adminConfigQuarantineRetentionDays => '隔离区保留天数';

  @override
  String get adminConfigQuarantineRetentionDaysDescription =>
      '病毒扫描隔离对象的保留天数，到期后自动清理。';

  @override
  String get adminConfigClamavTimeout => '扫描超时';

  @override
  String get adminConfigClamavTimeoutDescription => '单文件安全扫描时限（毫秒），超时视为无法完成扫描。';

  @override
  String get adminConfigTwoFactorRequiredRoles => '强制两步验证角色';

  @override
  String get adminConfigTwoFactorRequiredRolesDescription =>
      '逗号分隔的角色编码列表，这些角色必须开启两步验证；留空表示全员自愿。';

  @override
  String get adminConfigBackdropMaxImageBytes => '背景图片大小上限';

  @override
  String get adminConfigBackdropMaxImageBytesDescription =>
      '背景图片单文件大小上限，按 MB 填写，保存为字节。';

  @override
  String get adminConfigBackdropMaxVideoBytes => '背景视频大小上限';

  @override
  String get adminConfigBackdropMaxVideoBytesDescription =>
      '背景视频单文件大小上限，按 MB 填写，保存为字节。';

  @override
  String get adminConfigMbInvalid => '请输入不小于 1 MB 的大小上限。';

  @override
  String get adminConfigBackdropMaxAssets => '背景素材数量上限';

  @override
  String get adminConfigBackdropMaxAssetsDescription => '每用户可保留的背景素材数量上限。';

  @override
  String get adminConfigBackdropUploadRate => '背景上传频率上限';

  @override
  String get adminConfigBackdropUploadRateDescription => '每用户每小时允许的背景素材上传次数。';

  @override
  String get adminConfigAppVersionLatest => '客户端最新版本号';

  @override
  String get adminConfigAppVersionLatestDescription =>
      '客户端最新版本号，留空表示所有客户端已是最新。';

  @override
  String get adminConfigAppVersionReleaseNotes => '发布说明地址';

  @override
  String get adminConfigAppVersionReleaseNotesDescription => '当前版本发布说明页面的链接。';

  @override
  String get adminConfigAppVersionDownloadUrl => '安装包下载地址';

  @override
  String get adminConfigAppVersionDownloadUrlDescription => '客户端安装包下载页面的链接。';

  @override
  String get adminConfigMediaAutoImportDescription => '启用后可按媒体模块规则自动接收已发现的影片。';

  @override
  String get adminConfigDefaultQuotaDescription => '创建新用户时采用的默认存储容量，单位为 GB。';

  @override
  String get adminConfigQuotaWarningDescription => '达到该使用比例时向用户显示容量预警。';

  @override
  String get adminConfigSharedSpaceDescription => '控制所有用户是否可以使用共享空间。';

  @override
  String get adminConfigSharedSpaceLimitDescription => '限制共享空间可使用的总容量。';

  @override
  String get adminConfigLocalMediaDescription => '只能关闭部署层已授权的本地媒体能力，不能扩大挂载范围。';

  @override
  String get adminConfigWeatherDescription => '控制客户端是否可以请求天气数据。';

  @override
  String get adminConfigProviderToggleDescription => '控制是否允许使用此集成服务。';

  @override
  String get adminConfigCredentialDescription => '用于服务端认证；保存后不会再次回显。';

  @override
  String get adminConfigProviderIdentifierDescription => '由外部服务控制台提供的项目或凭据标识。';

  @override
  String get adminConfigTmdbLanguageDescription => 'TMDB 返回标题、简介和图片信息时优先使用的语言。';

  @override
  String get adminConfigTmdbAdultDescription => '启用后搜索结果可能包含成人内容。';

  @override
  String get adminConfigInternalNumericDescription => '该服务使用的内部请求或结果边界。';

  @override
  String get adminConfigTmdbStrategyDescription => '控制 TMDB 匹配时使用的标准化及回退查询。';

  @override
  String get adminConfigMediaTranscodeDescription => '允许媒体流程生成播放派生文件。';

  @override
  String get adminConfigReaderAutoImportDescription => '允许识别出的阅读文件自动进入导入流程。';

  @override
  String get adminConfigMusicAutoImportDescription => '允许识别出的音乐文件自动进入导入流程。';

  @override
  String get adminConfigPhotoGeoRateDescription => '每秒允许发起的地理编码请求上限。';

  @override
  String get adminConfigUploadRateDescription => '控制上传流量是否受服务器限速策略约束。';

  @override
  String get adminConfigSecurityRateLimitDescription => '安全控制默认应用的请求限流上限。';

  @override
  String get adminConfigMusicBrainzUserAgentDescription =>
      '随 MusicBrainz 请求发送的客户端标识。';

  @override
  String get adminConfigHostSuffixesDescription => '以逗号分隔的服务媒体请求允许域名后缀。';

  @override
  String get adminConfigItems => '配置项';

  @override
  String get adminAllConfigs => '全部配置';

  @override
  String get adminHotUpdate => '热更新';

  @override
  String get adminEffectiveImmediately => '立即生效';

  @override
  String get adminRestartRequired => '需重启';

  @override
  String get adminEffectiveAfterRestart => '重启后生效';

  @override
  String get adminConfigItemList => '配置项';

  @override
  String get adminConfigItemListSubtitle => '配置按热更新、下次任务或重启范围生效。';

  @override
  String get adminNoConfigItems => '当前没有配置项。';

  @override
  String get adminAllCategories => '全部分类';

  @override
  String get adminAllScopes => '全部范围';

  @override
  String get adminHotReload => '热更新';

  @override
  String get adminNextTask => '下次任务';

  @override
  String get adminNeedsRestart => '需重启';

  @override
  String get adminEdit => '编辑';

  @override
  String get adminConfigValue => '配置值';

  @override
  String get adminSensitiveValuePlaceholder => '请输入新的敏感配置值，原值不会回显';

  @override
  String get adminShowValue => '显示明文';

  @override
  String get adminHideValue => '隐藏明文';

  @override
  String get adminChangeReason => '变更原因';

  @override
  String get adminTrue => '是';

  @override
  String get adminFalse => '否';

  @override
  String get adminConfigHistory => '变更历史';

  @override
  String get adminNoConfigHistory => '暂无变更记录';

  @override
  String get adminRollback => '回滚';

  @override
  String get adminNoReason => '无备注';

  @override
  String get adminDlq => '死信队列';

  @override
  String get adminDlqSubtitle => '重试耗尽的失败任务，可手动重新入队';

  @override
  String get adminDlqMetricHint => '重试耗尽，需人工介入';

  @override
  String get adminDlqEmptyHealthy => '暂无死信任务，队列运行健康';

  @override
  String get adminNoDlqTasks => '暂无死信任务';

  @override
  String get adminNoErrorSummary => '无错误摘要';

  @override
  String get adminStorageManagement => '存储管理';

  @override
  String get adminListEmpty => '暂无数据，可调整筛选条件';

  @override
  String adminListPageOf(String current, Object total) {
    return '第 $current/$total 页';
  }

  @override
  String get adminListActions => '操作';

  @override
  String get adminListIndex => '序号';

  @override
  String adminListSelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get adminListSelectAll => '全选';

  @override
  String get adminListExpandFilters => '展开筛选';

  @override
  String get adminListCollapseFilters => '收起筛选';

  @override
  String get adminListSortAsc => '升序';

  @override
  String get adminListSortDesc => '降序';

  @override
  String get adminListExportCsv => '导出 CSV';

  @override
  String get adminLibrarySourcesSection => '视频库源';

  @override
  String get statusHealthHealthy => '健康';

  @override
  String get statusHealthAvailable => '可用';

  @override
  String get statusHealthUnavailable => '不可达';

  @override
  String get statusScopePersonal => '个人空间';

  @override
  String get statusScopeShared => '共享空间';

  @override
  String get statusProviderLocalFilesystem => '本机文件系统';

  @override
  String get statusProviderObjectStorage => '对象存储';

  @override
  String get statusManagementManaged => '托管';

  @override
  String get statusScanReady => '就绪';

  @override
  String get statusScanDiscovering => '发现中';

  @override
  String get statusScanApplying => '应用中';

  @override
  String get statusScanFailed => '失败';

  @override
  String get statusScanCancelled => '已取消';

  @override
  String get statusScanPaused => '已暂停';

  @override
  String get statusScanPartial => '部分完成';

  @override
  String get statusScanQueued => '排队中';

  @override
  String get statusPhaseDiscovery => '发现阶段';

  @override
  String get statusPhaseReview => '审阅阶段';

  @override
  String get statusPhaseApply => '应用阶段';

  @override
  String get adminLibrarySourceAdd => '新建库源';

  @override
  String get adminLibrarySourcesEmpty => '尚无媒体库源。可初始化默认媒体库，或从可信的服务器存储位置添加库源。';

  @override
  String get adminLibrarySetupDefault => '初始化默认媒体库';

  @override
  String get adminLibraryDefaultMountUnavailable =>
      '没有可用的可信媒体挂载点。请先在「管理 → 存储」中添加或启用挂载点，再回到这里选择。';

  @override
  String get adminLibrarySourcesSubtitle =>
      '启用挂载媒体库后自动出现的三类库源；也可在高级设置中手动新建自定义库源。';

  @override
  String get adminLibraryMetricSources => '库源';

  @override
  String get adminLibraryMetricSourcesHint => '已配置的视频根目录';

  @override
  String get adminLibraryMetricIndexedTitles => '已索引片目';

  @override
  String get adminLibraryMetricIndexedTitlesHint => '当前归属这些库源的条目';

  @override
  String get adminLibraryMetricAwaitingReview => '等待审阅';

  @override
  String get adminLibraryMetricAwaitingReviewHint => '可选择并入库的扫描结果';

  @override
  String get adminLibraryMetricScansRunning => '扫描进行中';

  @override
  String get adminLibraryMetricScansRunningHint => '排队、发现或应用中的扫描';

  @override
  String get adminLibraryMetricStorageIssues => '存储异常';

  @override
  String get adminLibraryMetricStorageIssuesHint => '已启用且需要处理的库源';

  @override
  String get adminLibraryIndexedUnit => '已索引';

  @override
  String get adminLibraryPolicyManualReview => '人工审阅';

  @override
  String get adminLibraryPolicyAutomaticImport => '自动入库';

  @override
  String get adminLibraryReviewCandidates => '审阅候选项';

  @override
  String get adminLibraryPauseScan => '暂停扫描';

  @override
  String get adminLibraryCancelScan => '取消扫描';

  @override
  String adminLibraryScanProgress(String phase, int count) {
    return '$phase · 已发现 $count';
  }

  @override
  String get adminLibraryOtherMediaTitle => '其他媒体库';

  @override
  String get adminLibraryOtherMediaSubtitle => '音乐、照片与阅读器沿用其模块内的既有流程。';

  @override
  String get adminLibraryOtherMediaUnavailable =>
      '这些模块提供真实的服务端库源与扫描契约后，统一管理控件将在此处开放。';

  @override
  String get adminMountLibraryScanAll => '扫描全部';

  @override
  String adminMountLibraryScanAllSuccess(int count) {
    return '已对 $count 个库源发起发现扫描';
  }

  @override
  String adminMountLibraryScanAllPartial(int success, int failed) {
    return '已发起 $success 个扫描，$failed 个失败';
  }

  @override
  String get adminLibraryAdvancedAdd => '高级：新建库源';

  @override
  String get adminMountLibraryScanAllHint => '对电影、剧集、动漫三个库源一并发起发现扫描';

  @override
  String get adminMountLibraryProvisionSuccess =>
      '媒体库已启用。资源放入 Movie / TV / Anime 目录后，点击「扫描全部」即可入库。';

  @override
  String adminLibrarySourceCountLabel(int count) {
    return '共 $count 条';
  }

  @override
  String get adminLibrarySourceManaged => '挂载约定';

  @override
  String get adminLibrarySourceCustom => '自定义';

  @override
  String adminListRangeLabel(Object start, Object end, Object total) {
    return '第 $start–$end 条 / 共 $total 条';
  }

  @override
  String get adminLibraryReviewSubtitle => '选择库源后审阅扫描结果并应用入库。';

  @override
  String get adminStorageStatusHealthy => '健康';

  @override
  String get adminStorageFilterAll => '全部';

  @override
  String get adminStorageFilterEnabled => '已启用';

  @override
  String get adminStorageFilterDisabled => '已停用';

  @override
  String get adminStorageFilterUnhealthy => '异常';

  @override
  String get adminStorageEmptyList => '没有符合条件的存储位置';

  @override
  String get adminStorageDetailHint => '选择左侧存储位置查看详情';

  @override
  String get adminStorageStatusDisabled => '已停用';

  @override
  String get adminStorageDisableConfirmTitle => '停用存储位置';

  @override
  String adminStorageDisableConfirmBody(String name) {
    return '停用后\"$name\"将不再参与扫描与媒体读取，可随时重新启用。';
  }

  @override
  String get adminStorageDisableAction => '停用';

  @override
  String get adminStorageEnableAction => '启用';

  @override
  String get adminStorageDeleteConfirmTitle => '删除存储位置';

  @override
  String adminStorageDeleteConfirmBody(String name) {
    return '将永久移除\"$name\"的登记信息，已入库内容不受影响。';
  }

  @override
  String get adminStorageDeleteAction => '删除';

  @override
  String get adminStorageFieldPath => '路径';

  @override
  String get adminStorageFieldScope => '空间';

  @override
  String get adminStorageFieldProvider => '提供方';

  @override
  String get adminStorageFieldManagement => '管理模式';

  @override
  String get adminStorageFieldNode => '节点';

  @override
  String get adminStorageParentDir => '上一级';

  @override
  String get adminStorageManagementSubtitle =>
      '管理对象存储桶与本地媒体位置；4K 等重片源使用本地位置直连播放。';

  @override
  String get adminStorageAddAction => '添加';

  @override
  String get adminStorageAddLocation => '添加存储位置';

  @override
  String get adminStorageAddLocationHint => '挂载键来自部署允许列表。';

  @override
  String get adminStorageDisplayName => '显示名称';

  @override
  String get adminStorageSectionLabel => '存储';

  @override
  String get adminStorageVisibleTo => '可见范围';

  @override
  String get adminStorageScopeEveryone => '所有人（系统级）';

  @override
  String get adminStorageScopeOneUser => '单个用户';

  @override
  String get adminStorageMountAction => '挂载';

  @override
  String get adminStorageNameHint => '例如：家庭媒体';

  @override
  String get adminStorageMountRoot => '挂载根目录';

  @override
  String get adminStorageBrowseFailed => '无法读取目录列表。';

  @override
  String get adminStorageCreated => '已添加存储位置。';

  @override
  String get adminStorageAdvancedLibraries => '媒体库源与挂载控制';

  @override
  String get adminBucketConfig => '桶配置';

  @override
  String get adminObjectStorageBuckets => '对象存储桶';

  @override
  String get adminRecentRecords => '最近记录';

  @override
  String get adminWaitingToExecute => '等待执行';

  @override
  String get adminObjectBuckets => '对象桶';

  @override
  String get adminObjectBucketsSubtitle => '来自后端对象存储配置。';

  @override
  String get adminNoBucketConfig => '当前没有桶配置。';

  @override
  String get adminExternalStorageIntegration => '外部存储';

  @override
  String get adminExternalStorageSubtitle =>
      '监管全部用户的外部存储连接并配置实例级 OAuth 应用；连接的创建与导入由用户在文件 → 外部存储完成。';

  @override
  String get adminOAuthAppsTitle => 'OAuth 应用';

  @override
  String get adminOAuthAppsSubtitle =>
      '实例级集成配置：为 OneDrive / Google 等连接器登记应用凭据，用户连接的 OAuth 授权依赖此项。';

  @override
  String adminOAuthProviderAccountTitle(String provider) {
    return '$provider 账户';
  }

  @override
  String get adminOAuthSecretStorageHint => '密钥会加密保存，之后不会再次显示。';

  @override
  String get adminOAuthNotConfigured => '尚未配置';

  @override
  String get adminConfigure => '配置';

  @override
  String get adminOAuthRedirectHint => '需与提供方控制台注册的重定向 URI 完全一致，通常为本站回调地址。';

  @override
  String get adminNoOAuthApps => '尚未配置 OAuth 应用。';

  @override
  String get adminNewConnection => '新增连接';

  @override
  String get adminType => '类型';

  @override
  String get adminExternalStorageClientId => '客户端 ID';

  @override
  String get adminExternalStorageClientSecret => '客户端密钥';

  @override
  String get adminExternalStorageRedirectUri => '重定向 URI';

  @override
  String get adminLocalMount => '本地(rclone) 账号';

  @override
  String get adminDisplayNameLabel => '展示名称';

  @override
  String get adminCredentialsJson => '凭据 JSON';

  @override
  String get adminEnterDisplayName => '请输入展示名称';

  @override
  String get adminCreatingLabel => '创建中';

  @override
  String get adminConnections => '连接';

  @override
  String get adminExternalSources => '外部源';

  @override
  String get adminEnabled => '启用';

  @override
  String get adminSyncable => '可同步';

  @override
  String get adminDisabled => '停用';

  @override
  String get adminPausedSync => '暂停同步';

  @override
  String get adminConnectionList => '连接列表';

  @override
  String get adminConnectionListSubtitle =>
      '仅监管：启用或停用任意用户的连接。创建与管理入口在文件 → 外部存储。';

  @override
  String get adminExternalStorageOwner => '所有者';

  @override
  String get adminNoExternalStorage => '当前没有外部存储连接。';

  @override
  String get adminDeactivate => '停用';

  @override
  String get adminActivate => '启用';

  @override
  String get adminSessionManagement => '会话管理';

  @override
  String get adminSessionStatusActive => '有效';

  @override
  String get adminSessionStatusRevoked => '已强制下线';

  @override
  String get adminSessionStatusExpired => '已过期';

  @override
  String get adminSessionDetailTitle => '会话详情';

  @override
  String get adminSessionFieldDeviceId => '设备 ID';

  @override
  String get adminSessionDeviceName => '设备名称';

  @override
  String get adminSessionLoginTime => '登录时间';

  @override
  String get adminSessionExpiresAt => '过期时间';

  @override
  String get adminSessionLastActive => '最后活跃时间';

  @override
  String get adminSessionIp => 'IP 地址';

  @override
  String get adminAuditActorColumn => '操作人';

  @override
  String get adminAuditActorIdColumn => '账号 ID';

  @override
  String get adminLoginClientColumn => '客户端';

  @override
  String get adminResourceType => '资源类型';

  @override
  String get adminLogContent => '操作内容';

  @override
  String get adminLogTime => '时间';

  @override
  String get adminConfigDescription => '说明';

  @override
  String get adminStorageOpenDetail => '详情';

  @override
  String get adminStorageColumnType => '类型';

  @override
  String get adminStorageMountsSection => '底层存储位置（只读）';

  @override
  String get adminTrustedMountsTitle => '可信挂载点';

  @override
  String get adminTrustedMountsSubtitle =>
      '部署配置登记的挂载键及其在当前节点的可用状态。启用后按 Movie / TV / Anime 约定目录自动建立三类影视库源。';

  @override
  String get adminTrustedMountsEmpty => '未在部署配置中登记挂载';

  @override
  String get adminMountLibraryEnable => '启用媒体库';

  @override
  String get adminMountLibraryEnableHint =>
      '开启后在挂载根下建立三类影视库：电影 / 剧集 / 动漫。资源放入对应目录即可被扫描归类。';

  @override
  String get adminMountLibraryEnableHintOff =>
      '尚未启用。开启后按 Movie、TV、Anime 目录自动建库，无需再手动新建库源。';

  @override
  String get adminMountLibraryAutoImport => '扫描后自动入库';

  @override
  String get adminMountLibraryAutoImportHint =>
      '开启：扫描到匹配文件后自动加入媒体库。关闭：先到「库源」审阅再入库。';

  @override
  String get adminMountLibraryStatusOff => '未启用';

  @override
  String get adminMountLibraryStatusOn => '已启用';

  @override
  String get adminMountLibraryStatusPartial => '库不完整';

  @override
  String get adminMountLibraryCatalogLabel => '约定目录';

  @override
  String get adminMountLibraryCatalogMovie => '电影';

  @override
  String get adminMountLibraryCatalogTv => '剧集';

  @override
  String get adminMountLibraryCatalogAnime => '动漫';

  @override
  String adminMountLibraryPartialHint(int count) {
    return '当前仅有 $count/3 个类型库。打开「启用媒体库」会补齐缺失目录并统一启用。';
  }

  @override
  String get adminMountLibraryProvisionFailed => '挂载媒体库配置失败';

  @override
  String adminLibraryOrphanLocation(Object count) {
    return '有 $count 个挂载位置已无库源引用，可在上方列表中清理';
  }

  @override
  String get adminLibraryCleanupOrphan => '清理挂载位置';

  @override
  String get adminLibraryColumnName => '库名称';

  @override
  String get adminLibraryColumnLocation => '存储位置 · 根目录';

  @override
  String get adminLibraryColumnVisibility => '可见性';

  @override
  String get adminLibraryColumnHealth => '健康';

  @override
  String get adminLibraryColumnScanStatus => '扫描状态';

  @override
  String get adminLibraryColumnLastScan => '上次扫描';

  @override
  String get adminLibraryManageInfoSection => '库源信息';

  @override
  String get adminLibraryManageReviewSection => '发现与审阅';

  @override
  String adminLibraryLastScanSummary(
    Object found,
    Object created,
    Object missing,
  ) {
    return '发现 $found · 入库 $created · 缺失 $missing';
  }

  @override
  String get adminLibraryScanNever => '未扫描';

  @override
  String get adminLibraryDeleteSourceTitle => '删除库源';

  @override
  String adminLibraryDeleteSourceBody(Object name) {
    return '确定删除库源「$name」吗？该操作不可撤销。';
  }

  @override
  String get adminLibraryAccessTitle => '访问管理';

  @override
  String get adminStorageColumnName => '名称';

  @override
  String get adminStorageColumnMountKey => '挂载键';

  @override
  String get adminStorageColumnRoot => '根目录';

  @override
  String get adminStorageColumnHealth => '健康状态';

  @override
  String get adminLibraryDiscoverUpdates => '发现更新';

  @override
  String get adminConfigGroupColumn => '分组';

  @override
  String get adminBatchRevokeSessions => '批量强制下线';

  @override
  String get adminBatchRetryTasks => '批量重试';

  @override
  String get adminBatchCancelTasks => '批量取消';

  @override
  String adminBatchCancelConfirmMessage(Object count) {
    return '将取消 $count 个排队或等待重试的任务，执行中的任务不受影响。失败项会跳过。';
  }

  @override
  String adminBatchDiscardConfirmMessage(Object count) {
    return '将永久丢弃 $count 条死信任务，丢弃后不可再重试。失败项会跳过。';
  }

  @override
  String get adminBatchClearSelection => '取消选择';

  @override
  String adminBatchCompleted(Object success, Object failed) {
    return '批量操作完成：成功 $success 项，失败 $failed 项';
  }

  @override
  String get adminBatchConfirmTitle => '确认批量操作';

  @override
  String adminBatchConfirmMessage(Object count) {
    return '将对选中的 $count 项逐条执行该操作，失败项会跳过。';
  }

  @override
  String get adminCsvExported => '已导出当前页';

  @override
  String get adminLoginFailureReason => '失败原因';

  @override
  String get adminSessionRevokeReason => '强制下线原因';

  @override
  String get adminSessionManagementSubtitle => '查看所有用户活跃会话，支持强制踢出。';

  @override
  String get adminActiveSessions => '活跃';

  @override
  String get adminRevokedSessions => '已撤销';

  @override
  String get adminActiveSessionCount => '活跃会话';

  @override
  String get adminCurrentOnlineDevices => '当前在线设备';

  @override
  String get adminRevokedCount => '已撤销';

  @override
  String get adminBeenKicked => '已被踢出';

  @override
  String get adminSessionList => '会话列表';

  @override
  String get adminSessionListSubtitle => '按创建时间倒序展示。';

  @override
  String get adminNoSessions => '暂无会话记录。';

  @override
  String get adminConfirmKick => '确认踢出';

  @override
  String adminConfirmKickMessage(Object device) {
    return '确定要撤销该会话吗？设备: $device';
  }

  @override
  String get adminRevokeSession => '踢出会话';

  @override
  String get adminRevokedLabel => '已撤销';

  @override
  String get adminSessionAllStatuses => '全部状态';

  @override
  String get adminSessionActiveOnly => '仅活跃';

  @override
  String get adminSessionRevokedOnly => '仅已撤销';

  @override
  String get adminSessionExpiredOnly => '仅过期';

  @override
  String get adminExpiredLabel => '已过期';

  @override
  String get adminCurrentPage => '当前页';

  @override
  String get adminFilterTaskType => '任务类型';

  @override
  String adminPageIndicator(Object page, Object totalPages) {
    return '第 $page / $totalPages 页';
  }

  @override
  String adminTotalCount(Object count) {
    return '共 $count 条';
  }

  @override
  String get adminPreviousPage => '上一页';

  @override
  String get adminNextPage => '下一页';

  @override
  String get adminUserManagement => '用户管理';

  @override
  String get adminUserManagementSubtitle => '管理账号、状态、配额和角色分配。';

  @override
  String get adminAccountList => '账号列表';

  @override
  String get adminAccountListSubtitle => '按用户名、昵称、邮箱和角色筛选账号。';

  @override
  String get adminCreateUser => '创建用户';

  @override
  String get adminCreateAccountEyebrow => '创建账户';

  @override
  String get adminSearchUsers => '搜索用户名、昵称或邮箱';

  @override
  String get adminAll => '全部';

  @override
  String get adminNoMatchingUsers => '当前没有匹配用户。';

  @override
  String get adminNoUsers => '暂无用户。';

  @override
  String adminLoadMore(Object loaded, Object total) {
    return '加载更多（已加载 $loaded / $total）';
  }

  @override
  String get adminTotalUsers => '用户总数';

  @override
  String get adminDatabaseAccounts => '数据库账号';

  @override
  String get adminSuperAdmin => '超级管理员';

  @override
  String get adminHighestPrivilege => '最高权限';

  @override
  String get adminSystemMaintenance => '系统维护';

  @override
  String get adminMemberGuest => '成员 / 访客';

  @override
  String get adminBusinessAccess => '业务访问';

  @override
  String get adminSuperAdminDisableNote => '不可禁用';

  @override
  String get adminAssignableRoles => '可分配角色';

  @override
  String adminQuotaUsedBytes(Object size) {
    return '已用 $size';
  }

  @override
  String get adminNotSetEmail => '未设置邮箱';

  @override
  String get adminDisable => '禁用';

  @override
  String get adminRole => '角色';

  @override
  String get adminQuota => '配额';

  @override
  String get adminUnlimited => '无限制';

  @override
  String get adminBatchQuota => '批量设置配额';

  @override
  String get adminDeselect => '取消选择';

  @override
  String adminSelectedUsers(Object count) {
    return '已选择 $count 个用户';
  }

  @override
  String adminBatchSetStorageQuota(Object count) {
    return '批量设置存储配额（$count 个用户）';
  }

  @override
  String get adminBatchDisableUsers => '批量禁用';

  @override
  String get adminBatchEnableUsers => '批量启用';

  @override
  String adminBatchDisableConfirmMessage(Object count) {
    return '将禁用 $count 个用户：其全部会话立即失效且无法登录，直至重新启用。失败项会跳过。';
  }

  @override
  String adminBatchEnableConfirmMessage(Object count) {
    return '将启用 $count 个用户，恢复其登录能力。失败项会跳过。';
  }

  @override
  String get adminBatchQuotaHint => '将为所有选中的用户设置相同的存储配额。超级管理员和空间不足的用户将被跳过。';

  @override
  String get adminQuotaGib => '配额 (GiB)';

  @override
  String get adminQuotaHint => '例如：50';

  @override
  String get adminQuotaDefaultHint => '留空时使用系统配置的默认值；自定义范围为 1–10000 GiB。';

  @override
  String get adminQuotaRangeError => '请输入 1–10000 GiB 范围内的配额';

  @override
  String get adminPasswordShareHint => '请通过私密渠道将初始密码告知用户。';

  @override
  String get adminSaving => '保存中';

  @override
  String get adminSave => '保存';

  @override
  String get adminValidQuotaRequired => '请输入有效的配额值';

  @override
  String get adminNoUsersSelected => '未选择任何用户';

  @override
  String adminUsersQuotaUpdated(Object count) {
    return '已更新 $count 个用户的存储配额';
  }

  @override
  String adminEditQuota(Object name) {
    return '调整 $name 的存储配额';
  }

  @override
  String adminCurrentUsage(Object used, Object quota) {
    return '当前使用：$used / $quota';
  }

  @override
  String get adminNewQuotaGib => '新配额 (GiB)';

  @override
  String adminQuotaMinError(Object used) {
    return '新配额不能小于当前已使用空间（$used GiB）';
  }

  @override
  String adminEditRoles(Object name) {
    return '调整 $name 的角色';
  }

  @override
  String get adminSelectAtLeastOneRole => '请至少选择一个角色';

  @override
  String get adminCreating => '创建中';

  @override
  String get adminCreate => '创建';

  @override
  String get adminUsername => '用户名';

  @override
  String get adminAccount => '账户';

  @override
  String get adminAccountFormatError =>
      '使用 3–24 个字符：以小写字母开头，后续可使用小写字母、数字、点、短横线或下划线。';

  @override
  String get adminEnterUsername => '请输入用户名';

  @override
  String get adminDisplayName => '展示名称';

  @override
  String get adminEmail => '邮箱';

  @override
  String get adminInitialPassword => '初始密码';

  @override
  String get adminEnterInitialPassword => '请输入初始密码';

  @override
  String get adminPasswordMinChars => '密码至少 8 个字符';

  @override
  String get adminPasswordMaxChars => '密码不能超过 24 个字符';

  @override
  String get adminRoleLabel => '角色';

  @override
  String get adminConsole => '管理控制台';

  @override
  String get adminConsoleSubtitle => '汇总用户、权限、运行状态和存储能力的关键指标。';

  @override
  String get adminAccountOverview => '账号概况';

  @override
  String get adminActive => '活跃';

  @override
  String get adminPermissionModel => '权限模型';

  @override
  String adminPermissionBindingsCount(Object count) {
    return '$count 个权限绑定';
  }

  @override
  String get adminTasks => '后台任务';

  @override
  String get adminRunningLabel => '运行';

  @override
  String get adminQueued => '排队';

  @override
  String get adminCompleted => '已完成';

  @override
  String get adminNeedAttention => '需处理';

  @override
  String get adminStorageAssets => '存储资产';

  @override
  String adminFilesFolders(Object files, Object folders) {
    return '$files 文件 · $folders 文件夹';
  }

  @override
  String get adminObjects => '对象';

  @override
  String get adminTaskThroughput7d => '任务吞吐（近 7 日）';

  @override
  String get adminOverviewThroughputTrend => '任务吞吐趋势（近 7 日）';

  @override
  String get adminGrowthPanelTitle => '活动与存储增长';

  @override
  String get adminGrowthPanelSubtitle => '基于分析数据的用户与存储增长走势。';

  @override
  String get adminUserGrowthLabel => '用户增长';

  @override
  String get adminStorageGrowthLabel => '存储增长';

  @override
  String adminFilesFoldersObjects(
    Object files,
    Object folders,
    Object objects,
  ) {
    return '$files 文件 · $folders 文件夹 · $objects 对象';
  }

  @override
  String get adminHealthy => '健康';

  @override
  String get adminFiles => '文件';

  @override
  String get adminFolders => '文件夹';

  @override
  String get adminExternalStorageLabel => '外部存储';

  @override
  String get adminWarning => '告警';

  @override
  String get adminActivityChart => '系统活动';

  @override
  String get adminActivityChartSubtitle => '根据当前系统统计生成的管理端趋势视图。';

  @override
  String get adminHealthStatus => '服务状态';

  @override
  String get adminHealthStatusSubtitle => '来自管理端聚合接口的健康状态。';

  @override
  String get adminUserLabel => '用户';

  @override
  String get adminTaskLabel => '任务';

  @override
  String get adminStorageLabel => '存储';

  @override
  String get adminObjectsLabel => '对象';

  @override
  String get adminSystemLoad => '系统负载';

  @override
  String get adminHotConfig => '热配置';

  @override
  String get adminRestartItems => '重启项';

  @override
  String get adminStatusEnabled => '启用';

  @override
  String get adminStatusDisabled => '禁用';

  @override
  String get adminGroupOverview => '总览';

  @override
  String get adminGroupOperations => '运维';

  @override
  String get adminGroupIdentity => '身份与权限';

  @override
  String get adminGroupConfiguration => '系统配置';

  @override
  String get adminGroupStorage => '存储';

  @override
  String get adminNavOverview => '控制台首页';

  @override
  String get adminNavMonitoring => '系统监控';

  @override
  String get adminNavLogs => '日志中心';

  @override
  String get adminNavTasks => '后台任务';

  @override
  String get adminNavSessions => '会话管理';

  @override
  String get adminNavUsers => '用户管理';

  @override
  String get adminNavRoles => '角色管理';

  @override
  String get adminNavConfig => '配置中心';

  @override
  String get adminNavStorage => '存储管理';

  @override
  String get adminNavExternalStorage => '外部存储';

  @override
  String get adminNavMaintenance => '维护与审计';

  @override
  String get adminMaintenanceTitle => '维护与审计';

  @override
  String get adminMaintenanceSubtitle => '全站分享、照片地理数据与不可用媒体源的集中维护入口。';

  @override
  String get adminMaintenanceNoPermission => '当前角色没有可用的维护面板。';

  @override
  String get adminMaintenanceConfirm => '执行';

  @override
  String get adminMaintenanceSharesTitle => '全站分享审计';

  @override
  String get adminMaintenanceSharesSubtitle => '查看全部用户创建的未撤销分享链接及其访问情况。';

  @override
  String get adminMaintenanceSharesEmpty => '暂无分享链接。';

  @override
  String get adminMaintenanceSharesResource => '资源';

  @override
  String get adminMaintenanceSharesOwner => '所有者';

  @override
  String get adminMaintenanceSharesStatus => '状态';

  @override
  String get adminMaintenanceSharesAccess => '访问次数';

  @override
  String get adminMaintenanceSharesCreated => '创建时间';

  @override
  String get adminMaintenanceSharesExpires => '过期时间';

  @override
  String get adminMaintenanceShareStatusActive => '生效中';

  @override
  String get adminMaintenanceShareStatusDisabled => '已停用';

  @override
  String get adminMaintenanceShareStatusExpired => '已过期';

  @override
  String get adminMaintenancePhotoTitle => '照片地理库维护';

  @override
  String get adminMaintenancePhotoSubtitle =>
      '导入 GeoNames 数据集、重载索引、回填照片位置与回扫动态照片。';

  @override
  String get adminMaintenanceGeoImport => '导入数据集';

  @override
  String get adminMaintenanceGeoReload => '重载索引';

  @override
  String get adminMaintenanceGeoBackfill => '回填位置';

  @override
  String get adminMaintenanceMotionRescan => '回扫动态照片';

  @override
  String get adminMaintenanceGeoImportDescription =>
      '从服务端共享目录读取 GeoNames 数据转储，并创建后台导入任务。';

  @override
  String get adminMaintenanceGeoReloadDescription => '将当前已发布的数据集重新载入本实例的内存索引。';

  @override
  String get adminMaintenanceGeoBackfillDescription => '为已有坐标但缺少位置名称的照片补齐地名。';

  @override
  String get adminMaintenanceMotionDescription =>
      '重新扫描可解码 JPEG 的动态照片标记，并提取内嵌视频。';

  @override
  String get adminMaintenanceViewTask => '查看任务';

  @override
  String get adminMaintenanceGeoConfirmImport =>
      '将从服务端共享目录读取 dump 文件并创建后台导入任务，继续？';

  @override
  String get adminMaintenanceGeoConfirmReload => '将本实例内存索引重载到当前已发布数据集，继续？';

  @override
  String get adminMaintenanceGeoConfirmBackfill => '为有坐标但缺地名的照片创建后台回填任务，继续？';

  @override
  String get adminMaintenanceMotionConfirm =>
      '为历史导入的可解码 JPEG 回扫动态照片标记并提取运动视频，继续？';

  @override
  String get adminMaintenanceGeoDumpDate => '数据日期';

  @override
  String get adminMaintenanceGeoDumpDateHint => '例如 2026-01-01';

  @override
  String get adminMaintenanceGeoDumpDateRequired => '请填写数据日期';

  @override
  String get adminMaintenanceGeoSourceHash => '来源校验值（可选）';

  @override
  String get adminMaintenanceGeoBatchSize => '每批条数（可选）';

  @override
  String adminMaintenanceGeoTaskCreated(String taskId) {
    return '任务已创建：$taskId';
  }

  @override
  String adminMaintenanceMotionTaskCreated(String taskId) {
    return '动态照片重扫任务已创建：$taskId';
  }

  @override
  String adminMaintenanceGeoTaskReused(String taskId) {
    return '已复用现有回填任务：$taskId';
  }

  @override
  String adminMaintenanceGeoReloaded(String version) {
    return '已重载数据集：$version';
  }

  @override
  String get adminMaintenanceGeoReloadedEmpty => '已重载（当前没有已发布数据集）';

  @override
  String get adminMaintenanceUnavailableTitle => '不可用影视源';

  @override
  String get adminMaintenanceUnavailableSubtitle => '本地影视库中已缺失或不可读的条目。';

  @override
  String get adminMaintenanceUnavailableEmpty => '没有不可用条目。';

  @override
  String get adminMaintenanceUnavailableName => '标题';

  @override
  String get adminMaintenanceUnavailableSource => '库源';

  @override
  String get adminMaintenanceUnavailableStatus => '状态';

  @override
  String get adminMaintenanceUnavailableSince => '缺失起始';

  @override
  String get adminMaintenanceUnavailableConfirmations => '确认次数';

  @override
  String get adminSharedSpaceMatrixTitle => '共享空间能力矩阵';

  @override
  String get adminSharedSpaceMatrixSubtitle =>
      '按角色配置浏览、上传、下载、删除、移动与建目录能力；保存后立即生效。';

  @override
  String get adminSharedSpaceMatrixSave => '保存矩阵';

  @override
  String adminSharedSpaceMatrixConfirm(String count) {
    return '将更新 $count 个角色的共享空间能力，继续？';
  }

  @override
  String get adminSharedSpaceMatrixSaved => '共享空间能力已更新';

  @override
  String get adminSharedSpaceMatrixEmpty => '暂无角色可配置。';

  @override
  String get adminSharedSpaceRole => '角色';

  @override
  String get adminSharedSpaceCapabilityBrowse => '浏览';

  @override
  String get adminSharedSpaceCapabilityUpload => '上传';

  @override
  String get adminSharedSpaceCapabilityDownload => '下载';

  @override
  String get adminSharedSpaceCapabilityDeleteOwn => '删自己的';

  @override
  String get adminSharedSpaceCapabilityDeleteAny => '删任意';

  @override
  String get adminSharedSpaceCapabilityMoveTo => '移入';

  @override
  String get adminSharedSpaceCapabilityMoveFrom => '移出';

  @override
  String get adminSharedSpaceCapabilityCreateFolder => '建目录';

  @override
  String get adminOverviewTitle => '管理控制台';

  @override
  String get adminOverviewSubtitle => '汇总用户、权限、运行状态和存储能力的关键指标。';

  @override
  String get adminMonitoringTitle => '系统监控';

  @override
  String get adminMonitoringSubtitle2 => '查看健康检查、服务指标、节点状态和告警。';

  @override
  String get adminLogsTitle => '日志中心';

  @override
  String get adminLogsSubtitle => '统一查看应用日志、异常日志和登录审计。';

  @override
  String get adminTasksTitle => '后台任务';

  @override
  String get adminTasksSubtitle => '跟踪索引、转码、同步、备份和清理任务。';

  @override
  String get adminSectionForbidden => '当前账号无权打开该管理分区。';

  @override
  String get adminSessionsTitle => '会话管理';

  @override
  String get adminSessionsSubtitle => '查看和管理用户活跃会话，支持强制踢出。';

  @override
  String get adminUsersTitle => '用户管理';

  @override
  String get adminUsersSubtitle => '管理账号、状态、配额和角色分配。';

  @override
  String get adminRolesTitle => '角色管理';

  @override
  String get adminRolesSubtitle => '维护角色、权限集合和资源访问边界。';

  @override
  String get adminConfigTitle => '配置中心';

  @override
  String get adminConfigSubtitle => '管理系统配置项、功能开关和热更新发布状态。';

  @override
  String get adminStorageTitle => '存储管理';

  @override
  String get adminGroupLibrary => '媒体库';

  @override
  String get adminMediaLibraryTitle => '媒体库';

  @override
  String get adminMediaLibrarySubtitle => '库源、发现扫描与最近一次匹配结果。';

  @override
  String get adminStorageSubtitle => '管理对象存储桶、容量与索引维护。';

  @override
  String get adminExternalStorageTitle => '外部存储';

  @override
  String get adminRefresh => '刷新';

  @override
  String get adminOverviewAutoRefresh => '自动刷新';

  @override
  String get adminOverviewRefreshOff => '关闭';

  @override
  String get adminOverviewRefresh30s => '30秒';

  @override
  String get adminOverviewRefresh5m => '5分钟';

  @override
  String get adminRecalculate => '重算用量';

  @override
  String adminRecalculateDone(Object count) {
    return '已更新 $count 位用户的存储用量';
  }

  @override
  String get adminUploads14Days => '最近 14 天上传量';

  @override
  String get adminRecalculateStorageTitle => '重新计算存储';

  @override
  String get adminRecalculateStorageSubtitle => '根据对象存储重新计算每位用户的用量。';

  @override
  String get adminApiResponseFormat => 'Admin 响应格式不正确';

  @override
  String get adminNoResponse => '服务端没有返回 Admin 结果';

  @override
  String get adminUserListFormat => '用户列表格式不正确';

  @override
  String get adminUserResponseFormat => '用户响应格式不正确';

  @override
  String get adminNoUserResult => '服务端没有返回用户结果';

  @override
  String get adminUserOperationFailed => '用户操作失败';

  @override
  String get adminConsoleResponseFormat => '管理控制台响应格式不正确';

  @override
  String get adminNoConsoleResult => '服务端没有返回管理控制台结果';

  @override
  String get adminConsoleLoadFailed => '管理控制台加载失败';

  @override
  String get adminNoDetailDiagnostics => '暂无详细诊断信息';

  @override
  String get readerNavBookshelf => '书架';

  @override
  String get readerNavLibrary => '书库';

  @override
  String get readerNavStats => '统计';

  @override
  String get readerNavManage => '管理';

  @override
  String get readerAdminModuleTitle => '阅读管理';

  @override
  String get readerAdminModuleSubtitle => '导入、待导入文件与元数据管理';

  @override
  String get toolsReaderAdminDetail => '导入队列与元数据管理';

  @override
  String get readerShelfEmpty => '书架为空，请在书库中添加书籍。';

  @override
  String get readerShelfEmptyHint => '去书库挑选喜欢的书加入书架吧。';

  @override
  String get readerStatsActivity => '阅读记录';

  @override
  String get readerStatsTitle => '阅读统计';

  @override
  String get adminHistoryEmpty => '暂无阅读记录。';

  @override
  String get readerStatsLast14 => '最近 14 天';

  @override
  String get readerStatsCompleted => '已完成';

  @override
  String get readerStatsInProgress => '进行中';

  @override
  String get readerStatsInLibrary => '书库';

  @override
  String get readerStatsBooksRead => '已读书籍';

  @override
  String get readerStatsDayUnit => '天';

  @override
  String get readerDetailInfo => '简介';

  @override
  String get readerDetailChapters => '章节';

  @override
  String get readerDetailAnnotations => '批注';

  @override
  String get readerDetailBookmarks => '书签';

  @override
  String get readerDetailProgress => '进度';

  @override
  String get readerDetailComplete => '已读完';

  @override
  String get readerDetailType => '类型';

  @override
  String get readerDetailLanguage => '语言';

  @override
  String get readerDetailAdded => '添加时间';

  @override
  String get readerDetailLastRead => '上次阅读';

  @override
  String get readerDetailWords => '字数';

  @override
  String get readerDetailMinRead => '分钟';

  @override
  String get readerDetailEditMeta => '编辑元数据';

  @override
  String get readerDetailReparse => '重新解析';

  @override
  String get readerDetailNoAnn => '暂无批注。';

  @override
  String get readerDetailNoBm => '暂无书签。';

  @override
  String get readerNavComics => '漫画';

  @override
  String get readerSegmentAll => '全部';

  @override
  String get readerSegmentBooks => '图书';

  @override
  String get readerSegmentComics => '漫画';

  @override
  String get readerNavBookmarks => '书签';

  @override
  String get readerNavFavorites => '收藏';

  @override
  String get readerManageHint => '管理工具仅超级管理员可见';

  @override
  String get readerSearchHint => '搜索书名、作者…';

  @override
  String get readerSearch => '搜索';

  @override
  String get readerThemeLight => '浅色';

  @override
  String get readerThemeEyeCare => '护眼';

  @override
  String get readerThemeDusk => '暮色';

  @override
  String get readerThemeDark => '深色';

  @override
  String get readerThemeGreen => '绿色';

  @override
  String get readerSettingsTitle => '阅读设置';

  @override
  String get readerBrightness => '亮度';

  @override
  String get readerWarmth => '护眼暖色';

  @override
  String get readerAutoNight => '自动夜间 (20:00–06:00)';

  @override
  String get readerAutoNightHint => '夜间自动切换深色纸面';

  @override
  String get readerReadingMode => '阅读模式';

  @override
  String get readerModeScroll => '滚动';

  @override
  String get readerModePage => '左右滑动';

  @override
  String get readerModeBook => '图书';

  @override
  String get readerModeSwipe => '滑动';

  @override
  String readerChapterPagePosition(int current, int total) {
    return '本章第 $current/$total 页';
  }

  @override
  String readerProgressPercent(int percent) {
    return '$percent%';
  }

  @override
  String get readerFontSize => '字号';

  @override
  String get readerLineHeight => '行高';

  @override
  String get readerFontFamily => '字体';

  @override
  String get readerFontSerif => '宋体';

  @override
  String get readerFontSans => '黑体';

  @override
  String get readerFontBook => '书刊';

  @override
  String get readerFontKai => '楷体';

  @override
  String get readerFontMono => '等宽';

  @override
  String get readerFontSystem => '跟随系统';

  @override
  String get readerTypographyPreview => '排版预览';

  @override
  String get readerTypographyPreviewSample => '清晨微光穿过窗格，纸页间留白舒展，字行排布从容而清晰。';

  @override
  String get readerTypographyReset => '恢复默认';

  @override
  String get readerComicDirection => '阅读方向';

  @override
  String get readerComicCanvasTheme => '画布外观';

  @override
  String get readerComicThemeAuto => '跟随应用';

  @override
  String get readerComicThemeLight => '浅色纸底';

  @override
  String get readerComicThemeDark => '深色影院';

  @override
  String get readerComicDirectionLtr => '左 → 右';

  @override
  String get readerComicDirectionRtl => '右 → 左 · 日漫';

  @override
  String get readerComicDualPage => '双页跨页显示';

  @override
  String get readerComicDualPageHint => '宽屏并排显示两页，跨页宽图自动独占整屏';

  @override
  String get readerComicImageFit => '图片适应';

  @override
  String get readerComicFitContain => '适应屏幕';

  @override
  String get readerComicFitWidth => '适应宽度';

  @override
  String get readerComicFitHeight => '适应高度';

  @override
  String get readerComicFitOriginal => '原图';

  @override
  String get readerComicZoom => '画面缩放';

  @override
  String get readerComicZoomReset => '复位';

  @override
  String get readerComicZoomPagedOnly => '仅翻页模式可用';

  @override
  String get readerComicRotatePage => '旋转页面';

  @override
  String get readerComicSwipeHint => '双击画面可缩放，放大后拖动平移，轻点边缘或左右滑动翻页。';

  @override
  String get readerComicBookHint => '双页仿真翻页，拖动页角或左右滑动即可翻页。';

  @override
  String get readerComicScrollHint => '上下连续浏览漫画，轻点画面中央呼出或隐藏控制栏。';

  @override
  String get readerTheme => '主题';

  @override
  String get readerImmersiveMode => '沉浸模式';

  @override
  String get readerVolumeKeyPaging => '音量键翻页';

  @override
  String get readerFollowBookTypesetting => '跟随原书排版';

  @override
  String get readerFollowBookTypesettingHint =>
      '打开后采用这本书的首行缩进、段间留白与对齐方式；字号、字体与行距始终按你的设置。';

  @override
  String get readerPreviousPage => '上一页';

  @override
  String get readerNextPage => '下一页';

  @override
  String get readerPreviousChapter => '上一章';

  @override
  String get readerReadAloud => '朗读';

  @override
  String get readerShortcutsTitle => '快捷键';

  @override
  String get readerShortcutNavigation => '阅读导航';

  @override
  String get readerShortcutTurnPage => '翻页或移动一个视口';

  @override
  String get readerShortcutContents => '打开或关闭目录';

  @override
  String get readerShortcutBookmark => '添加或取消书签';

  @override
  String get readerShortcutSearch => '搜索当前章节';

  @override
  String get readerShortcutAnnotations => '打开批注与笔记';

  @override
  String get readerShortcutSelectionHighlight => '选中文本时：1–5 设置高亮色，N 取消重叠高亮';

  @override
  String get readerShortcutImmersive => '切换沉浸模式';

  @override
  String get readerShortcutFullscreen => '切换全屏';

  @override
  String get readerShortcutTypography => '调整或重置排版';

  @override
  String get readerShortcutClose => '关闭当前面板或返回';

  @override
  String get readerShortcutMode => '切换漫画阅读模式';

  @override
  String get readerSearchCurrentChapter => '搜索当前章节';

  @override
  String get readerSearchInBook => '搜索全书';

  @override
  String get readerSearchInBookHint => '至少输入 2 个字符';

  @override
  String get readerSearchIncomplete => '部分章节无法搜索';

  @override
  String get readerNoSearchResults => '没有找到匹配内容';

  @override
  String readerSearchResultCount(int count) {
    return '找到 $count 处';
  }

  @override
  String readerImagesNotLoaded(int count) {
    return '$count 张图片未加载';
  }

  @override
  String get readerImagesNotLoadedHint => '本章图片超出单章容量上限，正文不受影响';

  @override
  String readerReadingProgress(int percent) {
    return '阅读进度 $percent%';
  }

  @override
  String readerSessionSaved(int minutes) {
    return '阅读时长已记录 · $minutes 分钟';
  }

  @override
  String readerBookmarksTab(int count) {
    return '书签 ($count)';
  }

  @override
  String readerBookmarkFallback(int index) {
    return '书签 $index';
  }

  @override
  String get readerFilterChaptersHint => '筛选章节…';

  @override
  String get readerInlineNoteHint => '写下批注…（Ctrl+Enter 保存）';

  @override
  String get readerSaveAnnotation => '保存批注';

  @override
  String get readerJustifyLabel => '两端对齐';

  @override
  String get readerJustifyHint => '正文段落两端对齐';

  @override
  String get readerMarginLabel => '页边距';

  @override
  String get readerMarginNarrow => '窄';

  @override
  String get readerMarginStandard => '标准';

  @override
  String get readerMarginWide => '宽';

  @override
  String get readerParagraphSpacing => '段间距';

  @override
  String get readerColumnLayout => '分栏';

  @override
  String get readerColumnSingle => '单栏';

  @override
  String get readerColumnDouble => '双栏';

  @override
  String readerPageRange(int start, int end, int total) {
    return '第 $start–$end / $total 页';
  }

  @override
  String readerPageOf(int page, int total) {
    return '第 $page / $total 页';
  }

  @override
  String readerMinutesLeft(int minutes) {
    return '约 $minutes 分钟';
  }

  @override
  String readerBookChapterPosition(int current, int total, int percent) {
    return '第 $current/$total 章 · $percent%';
  }

  @override
  String get readerResetTypography => '恢复默认排版';

  @override
  String get readerComicModePage => '翻页模式';

  @override
  String get readerComicModeScroll => '卷轴模式';

  @override
  String get readerComicFullWidth => '连续阅读使用全部可用宽度';

  @override
  String get readerComicFullWidthHint => '关闭后限制桌面端页面宽度，避免图片被过度放大';

  @override
  String readerComicContentWidth(int width) {
    return '内容宽度 $width 像素';
  }

  @override
  String readerComicPageGap(int gap) {
    return '页面间距 $gap 像素';
  }

  @override
  String get readerComicImageLoadFailed => '漫画页面加载失败';

  @override
  String get readerComicImageDecodeFailed => '漫画页面解码失败';

  @override
  String get readerStatsToday => '今日';

  @override
  String get readerStatsWeek => '本周';

  @override
  String get readerStatsStreak => '连续';

  @override
  String get readerStatsThisWeek => '本周';

  @override
  String get readerStatsCurrent => '当前';

  @override
  String readerStatsDayCount(int days) {
    return '$days天';
  }

  @override
  String get readerStatsBooks => '书籍';

  @override
  String get readerStatsHoursTitle => '小时';

  @override
  String readerStatsMinutes(Object count) {
    return '$count分钟';
  }

  @override
  String readerStatsHoursMinutes(Object hours, Object minutes) {
    return '$hours小时$minutes分';
  }

  @override
  String readerStatsHours(Object hours) {
    return '$hours小时';
  }

  @override
  String readerStatsDays(Object count) {
    return '$count天';
  }

  @override
  String get readerNoContent => '暂无内容';

  @override
  String get readerTtsPlay => '播放';

  @override
  String get readerTtsPause => '暂停';

  @override
  String get readerTtsStop => '停止';

  @override
  String get readerAlreadyFirstChapter => '已经是第一章了';

  @override
  String get readerChapterSwitching => '正在切换章节，请稍候';

  @override
  String readerSyncRemoteProgress(String percent) {
    return '其他设备停在本章 $percent，点击前往';
  }

  @override
  String get readerAlreadyLastChapter => '已经是最后一章了';

  @override
  String get readerRestoringProgress => '正在恢复阅读位置…';

  @override
  String get readerReturnToProgress => '回到上次阅读位置';

  @override
  String get readerReturn => '返回';

  @override
  String get readerBookmarkRemoved => '书签已取消';

  @override
  String get readerBookmarkAdded => '书签已添加';

  @override
  String get readerBookmarkFailed => '书签操作失败';

  @override
  String get readerHighlightAdded => '高亮已添加';

  @override
  String get readerAddAnnotation => '添加批注';

  @override
  String get readerAnnotationHint => '输入你的笔记...';

  @override
  String get readerAddBookmark => '添加书签';

  @override
  String get readerRemoveBookmark => '取消书签';

  @override
  String get readerChapterList => '章节列表';

  @override
  String get readerOperationFailed => '操作失败，请稍后重试';

  @override
  String get readerOperationSubmitted => '操作已提交';

  @override
  String get readerChapterLoadFailed => '章节内容加载失败，请重试';

  @override
  String get readerLibraryLoadFailed => '书库加载失败，请重试';

  @override
  String get readerChapterNeedsNetwork => '本章未缓存到本地，需要联网后才能阅读';

  @override
  String get readerChapterNeedsReparse => '本章正文与书籍内容不一致，请在书籍详情中重新解析后重试';

  @override
  String get readerChapterUnsupportedEncoding =>
      '本章使用了无法解码的字符集，请把书籍转为 UTF-8 后重新导入';

  @override
  String get readerRemoveFavorite => '取消收藏';

  @override
  String get readerAddFavorite => '加入收藏';

  @override
  String get readerReadComic => '阅读漫画';

  @override
  String get readerNoPages => '暂无页面';

  @override
  String get readerContinueReading => '继续阅读';

  @override
  String get readerNavNotes => '笔记';

  @override
  String get readerStartReading => '开始阅读';

  @override
  String get readerAddedToBookshelf => '已加入书架';

  @override
  String get readerAddToBookshelf => '加入书架';

  @override
  String get readerNoDescription => '暂无简介';

  @override
  String get readerNoChapters => '暂无章节，请等待解析完成或重新解析';

  @override
  String get readerDescription => '简介';

  @override
  String get readerCollapse => '收起';

  @override
  String get readerExpand => '展开';

  @override
  String get readerExpandFull => '展开全文';

  @override
  String readerChapterListCount(Object count) {
    return '章节列表 ($count 章)';
  }

  @override
  String readerTotalPages(Object count) {
    return '共 $count 页';
  }

  @override
  String readerPageCount(Object count) {
    return '$count 页';
  }

  @override
  String readerViewAllChapters(Object count) {
    return '查看全部 $count 章';
  }

  @override
  String get readerPageInfo => '页面信息';

  @override
  String get readerTableOfContents => '目录';

  @override
  String readerTotalChapters(Object count) {
    return '共 $count 章';
  }

  @override
  String readerChapterPosition(int current, int total) {
    return '第 $current/$total 章';
  }

  @override
  String get readerNowReading => '正在阅读';

  @override
  String get readerDeleteCollection => '删除合集';

  @override
  String readerCollectionCount(Object count) {
    return '$count 本';
  }

  @override
  String get readerCollectionEmpty => '合集里还没有书籍';

  @override
  String get readerCollectionEmptyHint => '在书架中长按书籍，可以将它添加到合集。';

  @override
  String get readerConfirmDeleteCollection => '删除合集';

  @override
  String readerConfirmDeleteCollectionMsg(Object name) {
    return '确定要删除「$name」吗？合集内的书籍不会被删除。';
  }

  @override
  String readerDeletedCollection(Object name) {
    return '已删除「$name」';
  }

  @override
  String readerDeleteFailed(Object error) {
    return '删除失败: $error';
  }

  @override
  String get readerNoChanges => '未修改任何字段';

  @override
  String get readerMetadataSaved => '元数据已保存';

  @override
  String readerSaveFailed(Object error) {
    return '保存失败: $error';
  }

  @override
  String get readerEditMetadata => '编辑元数据';

  @override
  String get readerSave => '保存';

  @override
  String get readerLabelTitle => '标题';

  @override
  String get readerLabelAuthor => '作者';

  @override
  String get readerLabelType => '类型';

  @override
  String get readerTypeBook => '书籍';

  @override
  String get readerTypeComic => '漫画';

  @override
  String get readerTypeManga => '日漫';

  @override
  String get readerLabelSeries => '系列名称';

  @override
  String get readerLabelVolume => '卷号';

  @override
  String get readerVolumeNumberInvalid => '请输入 1 到 999 之间的卷号';

  @override
  String get readerLabelCoverUrl => '封面图片地址';

  @override
  String get readerLabelCoverUrlHint => '留空时使用书库封面';

  @override
  String get readerInvalidCoverUrl => '请输入有效的 HTTP 或 HTTPS 地址';

  @override
  String get readerRestoreOriginalMetadata => '恢复原始元数据';

  @override
  String get readerMetadataRestored => '已恢复原始元数据';

  @override
  String get readerLabelDescription => '简介';

  @override
  String get readerLabelPublisher => '出版社';

  @override
  String get readerLabelReleaseDate => '发行日期';

  @override
  String get readerLabelRating => '评分 (0-10)';

  @override
  String get readerLabelGenres => '类型标签（逗号分隔）';

  @override
  String get readerLabelSerialStatus => '连载状态';

  @override
  String get readerStatusOngoing => '连载中';

  @override
  String get readerStatusCompleted => '已完结';

  @override
  String get readerStatusUnknown => '未知';

  @override
  String get readerSelectFromFile => '从文件选择';

  @override
  String get readerUploadCover => '上传新封面';

  @override
  String get readerNoImageFiles => '文件系统中没有可用的图片文件';

  @override
  String get readerSelectCoverImage => '选择封面图片';

  @override
  String get readerUnknownFile => '未知文件';

  @override
  String get readerCoverUpdated => '封面已更新';

  @override
  String get readerCoverTooLarge => '封面图片不能超过 12 MB';

  @override
  String readerOperationFailedError(Object error) {
    return '操作失败: $error';
  }

  @override
  String get readerCoverUploaded => '封面已上传';

  @override
  String readerUploadFailed(Object error) {
    return '上传失败: $error';
  }

  @override
  String readerPageInfoFormat(Object current, Object total) {
    return '第 $current 页 / 共 $total 页';
  }

  @override
  String readerPageNumber(Object page) {
    return '第 $page 页';
  }

  @override
  String readerWordCount(Object count) {
    return '$count 字';
  }

  @override
  String readerWordCountWan(Object count) {
    return '$count 万';
  }

  @override
  String get readerRetry => '重试';

  @override
  String get readerRtl => '右到左 (RTL)';

  @override
  String get readerLtr => '左到右 (LTR)';

  @override
  String get readerChapterListBtn => '章节列表';

  @override
  String get readerPrevChapter => '上一章';

  @override
  String get readerNextChapter => '下一章';

  @override
  String get readerClose => '关闭';

  @override
  String readerDeletedItem(Object name) {
    return '已删除「$name」';
  }

  @override
  String get readerDeleteItemFailed => '删除失败，请稍后重试';

  @override
  String get readerRemovedFromBookshelf => '已从书架移除';

  @override
  String get readerSearchBooksHint => '搜索书名、作者…';

  @override
  String readerCollectionCreated(Object name) {
    return '合集「$name」已创建';
  }

  @override
  String get readerCreateFailed => '创建失败，请稍后重试';

  @override
  String readerImportSuccess(Object name) {
    return '「$name」导入成功';
  }

  @override
  String get readerImportFailed => '导入失败，请稍后重试';

  @override
  String readerImportFailedWithReason(Object name, Object reason) {
    return '《$name》导入失败：$reason';
  }

  @override
  String get readerImportNoReadableFiles => '没有可读取的文件';

  @override
  String get readerImportFromFile => '从设备导入';

  @override
  String get readerImporting => '导入中...';

  @override
  String get readerImportTypeTitle => '选择 EPUB 导入方式';

  @override
  String get readerImportTypeDesc =>
      '固定版式或图片型 EPUB 可作为漫画导入，普通文本 EPUB 建议作为图书导入。';

  @override
  String get readerImportNovel => '图书';

  @override
  String get readerImportLiterature => '文学';

  @override
  String get readerImportAcademic => '学术';

  @override
  String get readerImportTechnical => '技术';

  @override
  String get readerImportPoetry => '诗歌';

  @override
  String get readerImportEssay => '散文';

  @override
  String get readerImportComic => '漫画';

  @override
  String get readerPendingImport => '待导入文件';

  @override
  String get readerImportCandidatesTruncated => '可导入文件过多，仅显示部分结果';

  @override
  String readerPendingImportCount(Object count) {
    return '$count 个';
  }

  @override
  String get readerPendingImportDesc =>
      '以下是已上传但尚未导入到阅读中心的文件。EPUB 文件可选择作为图书或漫画导入。';

  @override
  String get readerNoPendingImport => '没有待导入的文件';

  @override
  String get readerNoPendingImportHint =>
      '上传 EPUB、CBZ 等阅读文件后，它们会出现在这里。已导入的文件不会重复显示。';

  @override
  String get readerReparse => '重新解析';

  @override
  String get readerReparseDesc => '对已导入的内容重新解析封面、元数据和章节。适用于解析结果不完整或新增了解析能力的场景。';

  @override
  String get readerNoImportedContent => '暂无已导入的内容';

  @override
  String get readerNoImportedContentHint => '导入书籍后，可以在这里重新解析。';

  @override
  String get readerNoFileNode => '该条目无文件节点，无法重新解析';

  @override
  String readerReparseSuccess(Object name) {
    return '「$name」重新解析成功';
  }

  @override
  String readerComicReparseStarted(Object name) {
    return '「$name」已开始重新解析，稍后可刷新查看状态';
  }

  @override
  String get readerReparseFailed => '重新解析失败，请稍后重试';

  @override
  String get readerComicImportStatusTitle => '漫画解析状态';

  @override
  String readerComicImportStatusValue(Object status) {
    return '当前状态：$status';
  }

  @override
  String readerComicSourceCount(Object count) {
    return '$count 个来源';
  }

  @override
  String readerComicCatalogCount(Object count) {
    return '$count 个目录';
  }

  @override
  String get readerComicCatalogPreview => '目录结构';

  @override
  String get readerComicPagePreview => '页面预览';

  @override
  String get readerComicCatalogPending => '目录仍在解析中，稍后刷新可查看结果。';

  @override
  String get readerComicPagesPending => '页面仍在解析中，稍后刷新可查看预览。';

  @override
  String get readerComicImportPending => '等待解析';

  @override
  String get readerComicImportParsing => '解析中';

  @override
  String get readerComicImportReady => '可阅读';

  @override
  String get readerComicImportPartialFailed => '部分失败';

  @override
  String get readerComicImportFailed => '解析失败';

  @override
  String get readerComicEmptyTitle => '还没有漫画';

  @override
  String get readerComicEmptyHint => '导入 CBZ、ZIP 或图片型 EPUB 后即可开始阅读。';

  @override
  String get readerComicParsingMessage => '正在解析漫画文件…';

  @override
  String get readerComicPartialFailedMessage => '部分来源解析失败，可重试或删除失败来源。';

  @override
  String get readerComicFailedMessage => '解析失败，请重试失败来源。';

  @override
  String get readerComicSources => '来源';

  @override
  String readerComicRetryCount(Object count) {
    return '已重试 $count 次';
  }

  @override
  String get readerRefreshFailed => '刷新失败，请稍后重试';

  @override
  String get readerCoverBadgeComic => '漫';

  @override
  String get readerCoverBadgeText => '文';

  @override
  String get readerDone => '完成';

  @override
  String get readerUnsupportedLink => '暂不支持打开该链接';

  @override
  String get readerUnknownAuthor => '未知作者';

  @override
  String get readerUnknownBook => '未知书籍';

  @override
  String get readerReadingReport => '阅读报告';

  @override
  String readerWeeklyHours(Object hours) {
    return '本周阅读 $hours 小时';
  }

  @override
  String get readerContinueBtn => '继续阅读';

  @override
  String get readerBookshelfSection => '书架';

  @override
  String get readerViewAll => '查看全部';

  @override
  String readerBookCount(Object count) {
    return '$count 本';
  }

  @override
  String readerContinueCount(Object count) {
    return '$count 继续';
  }

  @override
  String get readerRefresh => '刷新';

  @override
  String get readerAddBook => '添加图书';

  @override
  String get readerImportQueued => '文件已上传，正在后台导入...';

  @override
  String get readerImportQueuedShort => '等待上传';

  @override
  String get readerImportRegistering => '正在加入书库';

  @override
  String get readerCancelImport => '中断导入';

  @override
  String get readerImportCancelled => '导入已取消';

  @override
  String get readerMetadataManagement => '元数据管理';

  @override
  String get readerMetadataDesc => '手动编辑书籍/漫画的元数据信息，包括标题、作者、简介、封面等。仅超级管理员可见。';

  @override
  String get readerNoBookEntries => '暂无书籍条目';

  @override
  String get readerNoBookEntriesHint => '导入书籍后即可在此管理元数据。';

  @override
  String get readerStatusPending => '待刮削';

  @override
  String get readerStatusFailed => '失败';

  @override
  String get readerStatusManual => '手动';

  @override
  String get readerStatusMatched => '已匹配';

  @override
  String get readerEdit => '编辑';

  @override
  String get readerScrapeQueue => '刮削队列';

  @override
  String get readerScrapeQueueDesc =>
      '以下条目缺少元数据（简介、评分、类型等），可手动触发刮削补全。仅超级管理员可见。';

  @override
  String get readerAllMetadataComplete => '所有条目元数据已齐全';

  @override
  String get readerScrapeHint => '新导入的书籍会自动触发刮削，也可在详情页手动重试。';

  @override
  String readerScrapeSubmitted(Object id) {
    return '刮削任务已提交: $id…';
  }

  @override
  String get readerScrapeSubmitFailed => '刮削任务提交失败，请稍后重试';

  @override
  String get readerSubmitting => '提交中…';

  @override
  String get readerBatchScrape => '全量刮削';

  @override
  String readerBatchScrapeResult(Object success, Object total) {
    return '已提交 $success / $total 个刮削任务';
  }

  @override
  String get readerSubmittingLabel => '提交中';

  @override
  String get readerScrapeLabel => '刮削';

  @override
  String get readerRemoveFromBookshelf => '从书架移除';

  @override
  String get readerDeleteBook => '删除书籍';

  @override
  String get readerDeleteBookHint => '永久删除书籍及其源文件';

  @override
  String get readerDeleteSource => '删除来源';

  @override
  String readerConfirmDeleteSource(Object name) {
    return '确定删除来源「$name」吗？该来源解析出的页面会从漫画中移除，文件模块中的原始文件将保留。';
  }

  @override
  String get readerConfirmDelete => '确认永久删除';

  @override
  String readerConfirmDeleteMsg(Object name) {
    return '确定要永久删除「$name」吗？书库记录与源文件都会删除，此操作不可撤销。';
  }

  @override
  String readerFieldRequired(Object field) {
    return '$field不能为空';
  }

  @override
  String get readerInvalidRating => '评分须为 0-10 的数字';

  @override
  String get readerInvalidReleaseDate => '出版日期格式应为 YYYY-MM-DD';

  @override
  String get readerHistory => '历史';

  @override
  String get readerImports => '导入';

  @override
  String get readerGroupPersonal => '个人';

  @override
  String get readerGroupTools => '工具';

  @override
  String get readerGroupManagement => '管理';

  @override
  String readerPercentRead(Object percent) {
    return '$percent% 已读';
  }

  @override
  String readerSectionNotAvailable(Object section) {
    return '$section 暂未接入';
  }

  @override
  String get readerSectionNotAvailableHint => '这个入口已经预留好了，后续会接入独立内容页。';

  @override
  String get readerNoBookmarks => '还没有书签';

  @override
  String get readerNoBookmarksHint => '在阅读时添加书签，下次可以从这里快速跳转。';

  @override
  String get readerEmptyHint => '这里还没有内容';

  @override
  String get readerEmptyHintDesc => '支持 EPUB、TXT、CBZ、ZIP、PDF，导入后会自动出现在书架里。';

  @override
  String get readerImportBooks => '导入书籍';

  @override
  String get readerHighlight => '高亮';

  @override
  String get readerHighlightColor => '高亮颜色';

  @override
  String get readerHighlightColorYellow => '黄色高亮';

  @override
  String get readerHighlightColorGreen => '绿色高亮';

  @override
  String get readerHighlightColorBlue => '蓝色高亮';

  @override
  String get readerHighlightColorPink => '粉色高亮';

  @override
  String get readerHighlightColorPurple => '紫色高亮';

  @override
  String get readerAnnotationStyleHighlight => '高亮';

  @override
  String get readerAnnotationStyleUnderline => '直线';

  @override
  String get readerAnnotationStyleWavy => '波浪线';

  @override
  String get readerInlineNotesToggle => '正文旁批';

  @override
  String get readerInlineNotesToggleEnableTooltip => '开启正文旁批与想法标示';

  @override
  String get readerInlineNotesToggleDisableTooltip => '关闭正文旁批与想法标示';

  @override
  String get readerInlineAnnotationOff => '关闭';

  @override
  String get readerInlineAnnotationMargin => '页边旁批';

  @override
  String get readerInlineAnnotationInterlinear => '段间夹批';

  @override
  String readerInlineAnnotationOverflowCount(int count) {
    return '+$count 条本页旁批';
  }

  @override
  String get readerHighlightColorGray => '灰色高亮';

  @override
  String get readerAnnotate => '批注';

  @override
  String get readerRemoveHighlight => '取消高亮';

  @override
  String get readerRemoveAnnotation => '取消批注';

  @override
  String get readerCopy => '复制';

  @override
  String get readerAnnotations => '批注';

  @override
  String readerAnnotationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '共 $count 条批注',
      zero: '暂无批注',
    );
    return '$_temp0';
  }

  @override
  String get readerNoAnnotations => '暂无批注';

  @override
  String get readerEditAnnotation => '编辑批注';

  @override
  String get readerDeleteAnnotation => '删除批注';

  @override
  String get readerAnnotationDeleted => '批注已删除';

  @override
  String get readerUndo => '撤销';

  @override
  String get readerDeleteAnnotationNoteConfirm => '该批注包含笔记，确认删除？';

  @override
  String get readerSearchAnnotations => '搜索批注';

  @override
  String get readerSearchAnnotationsHint => '搜索批注...';

  @override
  String get readerThisChapter => '本章';

  @override
  String get readerAllChapters => '全书';

  @override
  String get readerPageTransition => '翻页动画';

  @override
  String get readerTransitionSlide => '滑动';

  @override
  String get readerTransitionCover => '覆盖';

  @override
  String get readerTransitionFade => '淡入';

  @override
  String get readerTransitionScroll => '上下';

  @override
  String get videoSectionMovies => '电影';

  @override
  String get videoSectionTvShows => '剧集';

  @override
  String get videoSectionAnime => '动漫';

  @override
  String get videoSectionCollections => '合集';

  @override
  String get videoSectionRecent => '最近添加';

  @override
  String get videoSectionForYou => '为你推荐';

  @override
  String get videoSectionFilms => '电影';

  @override
  String get videoSectionSeries => '剧集';

  @override
  String get videoMobileSortRecent => '最新';

  @override
  String get videoToggleOrientation => '旋转画面';

  @override
  String get videoMobileStatusFilter => '状态筛选';

  @override
  String get videoHostedFilmsEyebrow => '最近添加';

  @override
  String get videoHostedContinueEyebrow => '接着上次的进度';

  @override
  String videoHeroMinutesLeft(Object minutes) {
    return '剩余 $minutes 分钟';
  }

  @override
  String get videoHeroResume => '续播';

  @override
  String get videoHeroInfo => '详情';

  @override
  String get videoSectionContinueWatching => '继续观看';

  @override
  String get videoSectionFavorites => '我的收藏';

  @override
  String get videoSectionHistory => '观看历史';

  @override
  String get videoSeriesFeatured => '精选';

  @override
  String get videoSectionMetadataManagement => '元数据管理';

  @override
  String get videoSectionLibraryScan => '媒体库管理';

  @override
  String get videoSidebarGroupLibrary => '媒体库';

  @override
  String get videoSidebarGroupMine => '我的媒体';

  @override
  String get videoSidebarGroupManagement => '管理工具';

  @override
  String get videoRefreshTooltip => '刷新';

  @override
  String get videoBackToPortal => 'Portal 首页';

  @override
  String get videoBackToLibrary => '返回影库';

  @override
  String get videoSearchMovies => '搜索影片';

  @override
  String get videoSearchMovieHint => '输入影片名称…';

  @override
  String get videoCancel => '取消';

  @override
  String get videoSearch => '搜索';

  @override
  String get videoManageAdminOnly => '管理工具仅管理员可见';

  @override
  String get videoBrowse => '浏览';

  @override
  String get videoMore => '更多';

  @override
  String get videoClose => '关闭';

  @override
  String get videoSearchLibraryHint => '搜索影视库…';

  @override
  String get videoMovieLibrary => '媒体库';

  @override
  String get videoMovieLibrarySubtitle => '浏览电影、剧集与动漫，支持筛选和分类浏览。';

  @override
  String get videoAnimeLibrary => '动漫库';

  @override
  String get videoAnimeLibrarySubtitle => '日本动画按系列组织，点击可查看详情、季集列表和直接播放。';

  @override
  String get videoRecentSubtitle => '最近 30 天新增的内容集中显示在此。';

  @override
  String get videoFavoritesSubtitle => '当前用户标记星标的影片和剧集会集中显示在这里。';

  @override
  String videoSeasonProgress(Object season, Object current, Object total) {
    return '第 $season 季 · $current/$total 集';
  }

  @override
  String get videoDefaultVersion => '默认版本';

  @override
  String get videoSelectVersion => '选择版本';

  @override
  String get videoPlay => '播放';

  @override
  String get videoFavorited => '已收藏';

  @override
  String get videoFavorite => '收藏';

  @override
  String get videoSubtitle => '字幕';

  @override
  String get videoAudio => '音频';

  @override
  String get videoItemPermanentlyDeleted => '影片及源文件已永久删除';

  @override
  String get videoMetadataStatusComplete => '信息完整';

  @override
  String get videoMetadataStatusNeedsWork => '待整理';

  @override
  String get videoMetadataStatusIssue => '有问题';

  @override
  String get videoDelete => '删除';

  @override
  String get videoDeleteItemTitle => '删除影视条目？';

  @override
  String videoDeleteItemMessage(Object title) {
    return '\"$title\" 及其源文件将被永久删除，此操作无法撤销。';
  }

  @override
  String get videoSubtitleManagement => '字幕管理';

  @override
  String get videoNoSubtitles => '暂无可用字幕';

  @override
  String get videoSubtitleLoadFailed => '加载字幕信息失败';

  @override
  String get videoSubtitleDisplayFailed => '字幕加载失败';

  @override
  String get videoUploading => '上传中...';

  @override
  String get videoUploadSubtitle => '上传字幕文件';

  @override
  String get videoSubtitleUploaded => '字幕上传成功';

  @override
  String get videoDeleteSubtitleTitle => '删除字幕？';

  @override
  String videoDeleteSubtitleMessage(Object label) {
    return '确定删除字幕 \"$label\" 吗？';
  }

  @override
  String get videoSubtitleDeleted => '字幕已删除';

  @override
  String get videoSubtitleLanguage => '字幕语言';

  @override
  String get videoSubtitleLanguageHint => '例如: chi, eng, jpn';

  @override
  String get videoConfirm => '确定';

  @override
  String get videoEmbedded => '内嵌';

  @override
  String get videoExternal => '外挂';

  @override
  String get videoDeleteSubtitleTooltip => '删除字幕';

  @override
  String get videoAudioManagement => '音频管理';

  @override
  String get videoOriginalAudio => '原始音频';

  @override
  String get videoUnknown => '未知';

  @override
  String get videoCompatibleAudioCache => '兼容音频缓存';

  @override
  String get videoNotExtracted => '未提取';

  @override
  String get videoLoadFailed => '加载失败';

  @override
  String videoAudioIncompatibleNotice(Object codec) {
    return '当前音频编码 $codec 不兼容 Web 浏览器。提取兼容音频后，Web 端将使用缓存音频播放。';
  }

  @override
  String get videoCompatibleAudioReady => '兼容音频已就绪';

  @override
  String get videoExtracting => '提取中...';

  @override
  String get videoExtractCompatibleAudio => '提取兼容音频';

  @override
  String get videoAudioExtractCreated => '音频提取任务已创建';

  @override
  String get videoCached => '已缓存';

  @override
  String get videoIncompatible => '不兼容';

  @override
  String get videoCompatible => '兼容';

  @override
  String get videoCast => '演员';

  @override
  String get videoCrew => '剧组';

  @override
  String get videoMediaGallery => '媒体库';

  @override
  String get videoTrailer => '预告片';

  @override
  String get videoTechnicalInfo => '技术信息';

  @override
  String get videoScrapeStatus => '刮削状态';

  @override
  String get videoNfoExport => 'NFO 导出';

  @override
  String get videoExported => '已导出';

  @override
  String get videoNotExported => '未导出';

  @override
  String get videoDetecting => '检测中...';

  @override
  String get videoContainerFormat => '容器格式';

  @override
  String get videoDuration => '时长';

  @override
  String get videoType => '类型';

  @override
  String get videoMatched => '已匹配';

  @override
  String get videoPendingScrape => '待刮削';

  @override
  String get videoSectionMovieAdmin => '影片管理';

  @override
  String get videoMovieAdminSubtitle => '统一管理影片的元数据、刮削与转码操作。';

  @override
  String get videoMovieAdminEmpty => '没有符合条件的影片。';

  @override
  String videoAdminLoadMore(Object loaded, Object total) {
    return '加载更多（已加载 $loaded / $total）';
  }

  @override
  String get videoLibraryFilterAll => '全部';

  @override
  String get videoPreviousPage => '上一页';

  @override
  String get videoNextPage => '下一页';

  @override
  String get videoTaskProgressDialog => '任务进度';

  @override
  String get videoSnackViewProgress => '查看进度';

  @override
  String get videoAdminLibrarySources => '库源配置';

  @override
  String videoSeriesEpisodeCount(Object count) {
    return '$count 集';
  }

  @override
  String get videoMatchFailed => '匹配失败';

  @override
  String get videoManualEdit => '手动编辑';

  @override
  String get videoOverview => '剧情简介';

  @override
  String get videoCollapse => '收起';

  @override
  String get videoExpandAll => '展开全部';

  @override
  String get videoRecommendations => '推荐';

  @override
  String get videoWatchRecord => '观看记录';

  @override
  String get videoWatched => '已看完';

  @override
  String get videoWatching => '观看中';

  @override
  String get videoNoWatchRecord => '暂无观看记录';

  @override
  String videoLastPlayed(Object time) {
    return '上次播放: $time';
  }

  @override
  String get videoJustNow => '刚刚';

  @override
  String videoMinutesAgo(Object n) {
    return '$n 分钟前';
  }

  @override
  String videoHoursAgo(Object n) {
    return '$n 小时前';
  }

  @override
  String videoDaysAgo(Object n) {
    return '$n 天前';
  }

  @override
  String get videoHighRated => '高分推荐';

  @override
  String get videoNewest => '最新上映';

  @override
  String get videoViewMore => '查看更多';

  @override
  String get videoContinueSubtitle => '展示未看完的电影和剧集，点击卡片可直接续播。';

  @override
  String get videoNoContinueRecord => '暂无继续观看记录。';

  @override
  String get videoCollectionsSubtitle => '支持用户自定义或自动生成合集，例如电影宇宙、导演作品集和家庭收藏。';

  @override
  String videoCollectionItemCount(Object count) {
    return '$count 项';
  }

  @override
  String get videoNewCollection => '新建合集';

  @override
  String get videoAllMedia => '全部媒体';

  @override
  String get videoCustomCollection => '自定义合集';

  @override
  String get videoCollectionName => '合集名称';

  @override
  String get videoDescription => '描述';

  @override
  String get videoCreate => '创建';

  @override
  String get videoCollectionNameEmpty => '合集名称不能为空';

  @override
  String get videoCollectionCreated => '合集已创建';

  @override
  String get videoCollectionEmpty => '合集为空';

  @override
  String get videoCollectionAddMovies => '添加影片';

  @override
  String get videoCollectionPickerTitle => '选择影片';

  @override
  String get videoCollectionPickerSearchHint => '搜索标题';

  @override
  String get videoCollectionAlreadyAdded => '已在合集中';

  @override
  String get videoCollectionPickerEmpty => '没有匹配的影片';

  @override
  String videoLoadFailedWith(Object error) {
    return '加载失败: $error';
  }

  @override
  String get videoRequestTimeout => '请求超时，请稍后重试';

  @override
  String get videoConnectionError => '无法连接后端服务，请确认服务已启动';

  @override
  String get videoOperationCancelled => '操作已取消';

  @override
  String get videoServerError => '服务端响应异常，请稍后重试';

  @override
  String get videoCertificateError => '证书校验失败，请检查服务配置';

  @override
  String get videoRequestFailed => '请求失败，请稍后重试';

  @override
  String get videoOperationFailed => '操作失败，请稍后重试';

  @override
  String get videoProcessing => '处理中';

  @override
  String get videoHistorySubtitle => '完整播放记录。';

  @override
  String get videoClearHistory => '清空历史';

  @override
  String get videoRemoveHistoryEntry => '从观看历史移除';

  @override
  String get videoNoWatchHistory => '暂无观看历史。';

  @override
  String get videoMoreFilters => '更多筛选';

  @override
  String get videoGenre => '类型';

  @override
  String get videoYear => '年份';

  @override
  String get videoRating => '评分';

  @override
  String get videoContentRating => '内容分级';

  @override
  String get videoSort => '排序';

  @override
  String get videoClear => '清除';

  @override
  String get videoSortDateAdded => '添加时间';

  @override
  String get videoSortReleaseDate => '上映日期';

  @override
  String get videoSortTitle => '标题';

  @override
  String get videoNoMediaItems => '这里还没有媒体条目。';

  @override
  String get videoTaskSubmitted => '任务已提交';

  @override
  String get videoRetry => '重试';

  @override
  String get videoSubmitting => '提交中';

  @override
  String get videoEdit => '编辑';

  @override
  String get videoNfo => 'NFO';

  @override
  String videoEpisodeStatus(Object count, Object status) {
    return '剧集 · $count 集 · $status';
  }

  @override
  String get videoParse => '解析';

  @override
  String get videoTranscode => '视频转码';

  @override
  String get videoAudioExtract => '音频提取';

  @override
  String get videoNoTasks => '当前没有任务。';

  @override
  String get videoMetadataScrape => '元数据抓取';

  @override
  String get videoMediaScan => '媒体扫描';

  @override
  String get videoQueued => '排队中';

  @override
  String get videoRunning => '执行中';

  @override
  String get videoCompleted => '已完成';

  @override
  String get videoFailed => '失败';

  @override
  String get videoCancelled => '已取消';

  @override
  String get videoDeadLetterQueue => '死信队列';

  @override
  String get videoIncrementalScan => '增量扫描';

  @override
  String get videoScanning => '扫描中';

  @override
  String get videoIncrementalScanComplete => '增量扫描已完成';

  @override
  String get videoFullScan => '全量扫描';

  @override
  String get videoFullScanComplete => '全量扫描已完成';

  @override
  String videoNfoPreviewTitle(Object title) {
    return 'NFO - $title';
  }

  @override
  String get videoSeriesLibrary => '剧集库';

  @override
  String get videoSeriesLibrarySubtitle => '剧集按系列组织，点击可查看详情、季集列表和直接播放。';

  @override
  String get videoNoSeries => '还没有剧集系列。';

  @override
  String get videoNoSeasonInfo => '暂无季信息';

  @override
  String get videoEpisodeList => '剧集列表';

  @override
  String videoSeasonTab(Object number) {
    return '第$number季';
  }

  @override
  String get videoNoEpisodesInSeason => '该季暂无单集信息';

  @override
  String get videoMediaCenter => '媒体库';

  @override
  String videoSeasonLabel(Object number) {
    return '第 $number 季';
  }

  @override
  String videoEpisodeLabel(Object number) {
    return '第 $number 集';
  }

  @override
  String get videoPreviousEpisode => '上一集';

  @override
  String get videoNextEpisode => '下一集';

  @override
  String get videoTitleRequired => '标题不能为空';

  @override
  String get videoMetadataSaved => '元数据已保存';

  @override
  String get videoEditMetadataDesc => '在这里编辑用于展示的标题、简介、封面和背景图，保存后会锁定为手动元数据。';

  @override
  String get videoCoverAssets => '封面资产';

  @override
  String get videoPosterFileId => '封面文件 ID';

  @override
  String get videoBackdropFileId => '背景图文件 ID';

  @override
  String get videoCoverIdHint => '使用文件节点 ID 绑定封面和背景图；保存后会立即更新媒体库展示资源。';

  @override
  String get videoBrandVersion => '媒体库 v1.0';

  @override
  String get videoMetadataStatus => '元数据状态';

  @override
  String get videoManualLock => '手动锁定';

  @override
  String get videoPendingRecognition => '待识别';

  @override
  String get videoRecognitionFailed => '识别失败';

  @override
  String get videoOriginalTitle => '原始标题';

  @override
  String get videoReleaseDate => '上映日期';

  @override
  String get videoRuntimeMinutes => '时长（分钟）';

  @override
  String get videoOverviewLabel => '简介';

  @override
  String get videoSaveChanges => '保存修改';

  @override
  String get videoBackdrop => '背景图';

  @override
  String get videoFillScreen => '铺满';

  @override
  String get videoOriginalAspectRatio => '原始比例';

  @override
  String get videoCompatibleAudioNotice => '已使用兼容音频流播放。点击底部音频按钮可切换音频源。';

  @override
  String get videoGotIt => '知道了';

  @override
  String get videoSubtitleTrack => '字幕轨道';

  @override
  String get videoNoSubtitlesAvailable => '当前视频无可用字幕';

  @override
  String get videoDisableSubtitles => '关闭字幕';

  @override
  String get videoAudioTrack => '音频轨道';

  @override
  String get videoCompatibleAudioAac => '兼容音频（AAC 缓存）';

  @override
  String get videoCompatibleAudioDesc => '预处理的 AAC 音频流，兼容所有 Web 浏览器';

  @override
  String videoOriginalAudioLabel(Object codec) {
    return '原始音频（$codec）';
  }

  @override
  String get videoOriginalAudioDesc => '实时转码原始音频，可能需要更多处理时间';

  @override
  String get videoPlaybackSpeed => '播放速度';

  @override
  String get videoAspectRatio => '画面比例';

  @override
  String get videoPlaybackSettings => '播放设置';

  @override
  String get videoSubtitlesEnabled => '字幕已开启';

  @override
  String get videoSubtitlesOff => '关闭';

  @override
  String get videoSubtitlesOn => '已开启';

  @override
  String get videoPlaybackInfo => '播放信息';

  @override
  String get videoInfoMode => '模式';

  @override
  String get videoInfoContainer => '容器';

  @override
  String get videoInfoVideoCodec => '视频编码';

  @override
  String get videoInfoAudioCodec => '音频编码';

  @override
  String get videoInfoAudioSource => '音频源';

  @override
  String videoInfoSubtitleCount(Object count) {
    return '$count 条';
  }

  @override
  String get videoInfoVolume => '音量';

  @override
  String get videoBackToDetail => '返回详情';

  @override
  String videoStatusSubtitle(Object container, Object video, Object audio) {
    return '当前视频为 $container/$video/$audio，浏览器不支持直接播放，正在通过服务端转码流式播放。跳转精度有限，如需精准 Seek 请使用桌面客户端。';
  }

  @override
  String videoLastPlayedTime(Object time) {
    return '上次播放: $time';
  }

  @override
  String get photosLoading => '加载中...';

  @override
  String get photoThumbnailLoading => '正在加载缩略图';

  @override
  String get photosTaskFailed => '任务执行失败';

  @override
  String get photosTaskStatusRefreshFailed => '任务状态更新失败，正在自动重试';

  @override
  String photosProcessedItems(Object count) {
    return '已完成 $count 项';
  }

  @override
  String photosHostedToolbarCount(Object count) {
    return '$count 张照片';
  }

  @override
  String get photosHostedRecentTitle => '最近';

  @override
  String get photosHostedAlbumsEyebrow => '由你创建';

  @override
  String get photosHostedMomentsEyebrow => '本周';

  @override
  String get photosHostedMomentsTitle => '值得留存的时刻';

  @override
  String get photosDone => '完成';

  @override
  String get photosRunInBackground => '后台运行';

  @override
  String get photosSlideshow3s => '3秒';

  @override
  String get photosSlideshow5s => '5秒';

  @override
  String get photosSlideshow10s => '10秒';

  @override
  String get photosTabHome => '首页';

  @override
  String get photosTabFavorites => '收藏';

  @override
  String get photosTabTimeline => '时间线';

  @override
  String get photosTabAlbums => '相册';

  @override
  String get photosTabGroups => '分组';

  @override
  String get photosTabGraph => '关系图谱';

  @override
  String get photosSurfaceLibrary => '照片库';

  @override
  String get photosSurfaceExplore => '探索';

  @override
  String get photosGraphKindAlbum => '相册';

  @override
  String get photosGraphKindTime => '时间';

  @override
  String get photosGraphKindLocation => '地点';

  @override
  String get photosGraphEmpty => '暂时没有可展示的照片关系。';

  @override
  String get photosGraphViewPhoto => '查看照片';

  @override
  String photosGraphPhotoCount(Object count) {
    return '$count 张照片';
  }

  @override
  String get photosGroupByDate => '时间';

  @override
  String get photosGroupByLocation => '位置';

  @override
  String get photosGroupByFormat => '格式';

  @override
  String get photosGroupByTag => '标签';

  @override
  String get photosEditTypeRotate => '旋转';

  @override
  String get photosEditTypeCrop => '裁剪';

  @override
  String get photosEditTypeBrightness => '亮度';

  @override
  String get photosEditTypeContrast => '对比度';

  @override
  String get photosEditTypeFilter => '滤镜';

  @override
  String get photosImportCompletedNotVisible => '照片导入任务已完成，但照片尚未出现在当前列表中';

  @override
  String get photosImportStillProcessing => '照片仍在后台导入，请稍后刷新查看';

  @override
  String get photosImportBackendFailed => '照片后台导入任务失败，请在任务中心查看详情';

  @override
  String get photosSharedPoweredBy => '由 OmniNest 提供';

  @override
  String get photosTabMemories => '回忆';

  @override
  String get photosClose => '关闭';

  @override
  String get photosDeletePhotoTitle => '永久删除照片';

  @override
  String photosDeletePhotoConfirm(Object title) {
    return '「$title」及其源文件将被永久删除，此操作无法撤销。';
  }

  @override
  String get photosCancel => '取消';

  @override
  String get photosDelete => '删除';

  @override
  String get photosDeletePermanently => '永久删除';

  @override
  String photosDeletedPhoto(Object title) {
    return '已永久删除「$title」及其源文件';
  }

  @override
  String get photosDeleteFailed => '删除失败，请稍后重试';

  @override
  String get photosDeleteAlbumTitle => '删除相册';

  @override
  String photosDeleteAlbumConfirm(Object name) {
    return '确定要删除相册「$name」吗？相册内的照片不会被删除。';
  }

  @override
  String photosDeletedAlbum(Object name) {
    return '已删除相册「$name」';
  }

  @override
  String get photosNewAlbum => '新建相册';

  @override
  String get photosAlbumName => '相册名称';

  @override
  String get photosAlbumNameHint => '例如：旅行照片';

  @override
  String get photosAlbumDescription => '描述（可选）';

  @override
  String get photosAlbumDescriptionHint => '简要描述这个相册';

  @override
  String photosAlbumCreated(Object name) {
    return '相册「$name」已创建';
  }

  @override
  String get photosCreateFailed => '创建失败，请稍后重试';

  @override
  String get photosCreate => '创建';

  @override
  String get photosBackToPortal => '返回 Portal';

  @override
  String get photosSearchPhotos => '搜索照片';

  @override
  String get photosSearchHint => '搜索照片…';

  @override
  String get photosClear => '清除';

  @override
  String get photosSearch => '搜索';

  @override
  String get photosAll => '全部';

  @override
  String get photosNoFavorites => '还没有收藏的照片';

  @override
  String get photosNoFavoritesHint => '点击照片详情中的收藏按钮来收藏照片。';

  @override
  String get photosRecentPhotos => '最近照片';

  @override
  String get photosNoPhotos => '还没有照片';

  @override
  String get photosNoPhotosHint => '上传照片后，它们会自动出现在这里。';

  @override
  String get photosAlbums => '影集';

  @override
  String get photosNoAlbums => '还没有影集';

  @override
  String photosAlbumPhotoCount(Object count) {
    return '$count';
  }

  @override
  String get photosViewAll => '查看全部';

  @override
  String photosViewAllMonth(Object count) {
    return '查看全部 $count 张';
  }

  @override
  String photosLoadMore(Object loaded, Object total) {
    return '加载更多（已加载 $loaded / $total）';
  }

  @override
  String photosSelectedCount(Object count) {
    return '已选 $count 张';
  }

  @override
  String get photosTag => '标签';

  @override
  String get photosMove => '移动';

  @override
  String get photosExportZip => '导出 ZIP';

  @override
  String get photosUpdateDate => '更新拍摄时间';

  @override
  String get photosSaveZip => '保存 ZIP';

  @override
  String get photosDownloadStarted => '已交由浏览器下载';

  @override
  String photosArchiveSaved(Object path) {
    return 'ZIP 已保存至 $path';
  }

  @override
  String get photosArchiveDownloadFailed => 'ZIP 下载失败，可重新选择同一路径继续下载';

  @override
  String get photosDownloadPhoto => '下载原片';

  @override
  String get photosDownloadFailed => '下载失败，请稍后重试';

  @override
  String photosDownloadSaved(Object path) {
    return '已保存至 $path';
  }

  @override
  String get photosExportShared => '已打开系统分享，可保存到相册或其它应用';

  @override
  String get photosDownloadSourceUnavailable => '原图暂不可用，无法下载';

  @override
  String photosSlideshowBadge(int current, int total) {
    return '幻灯片 · $current / $total';
  }

  @override
  String get photosBatchAddTag => '批量添加标签';

  @override
  String get photosTagName => '标签名称';

  @override
  String get photosTagNameHint => '例如：旅行';

  @override
  String get photosAdd => '添加';

  @override
  String get photosTaskCreateFailed => '任务创建失败';

  @override
  String get photosSelectPhotos => '选择';

  @override
  String get photosMomentsSection => '值得留存的时刻';

  @override
  String get photosSelectAlbum => '选择相册';

  @override
  String get photosBatchDelete => '批量删除';

  @override
  String photosBatchDeleteConfirm(Object count) {
    return '选中的 $count 张照片及其源文件将被永久删除，此操作无法撤销。';
  }

  @override
  String photosBatchDeleted(Object count) {
    return '已永久删除 $count 张照片及其源文件';
  }

  @override
  String get photosDeselect => '取消选择';

  @override
  String get photosNoTimelineData => '暂无时间线数据';

  @override
  String get photosNoTimelineHint => '照片需要包含拍摄时间信息才能显示时间线';

  @override
  String photosYear(Object year) {
    return '$year年';
  }

  @override
  String get photosOperationFailed => '操作失败，请稍后重试';

  @override
  String get photosImageLoadFailed => '图片加载失败';

  @override
  String get photosBack => '返回';

  @override
  String get photosUnfavorite => '取消收藏';

  @override
  String get photosFavorite => '收藏';

  @override
  String get photosHideInfo => '隐藏信息';

  @override
  String get photosShowInfo => '显示信息';

  @override
  String get photosEdit => '编辑';

  @override
  String get photosSlideshow => '幻灯片';

  @override
  String get photosSlideshowUnavailable => '当前没有可连续播放的照片';

  @override
  String get photosAddToAlbum => '加入相册';

  @override
  String get photosPhotoInfo => '照片信息';

  @override
  String get photosBasicInfo => '基本信息';

  @override
  String get photosFormat => '格式';

  @override
  String get photosFileSize => '文件大小';

  @override
  String get photosResolution => '分辨率';

  @override
  String get photosDateTaken => '拍摄日期';

  @override
  String get photosCameraInfo => '相机信息';

  @override
  String get photosBrand => '品牌';

  @override
  String get photosModel => '型号';

  @override
  String get photosLens => '镜头';

  @override
  String get photosAperture => '光圈';

  @override
  String get photosShutterSpeed => '快门速度';

  @override
  String get photosFocalLength => '焦距';

  @override
  String get photosShootingParams => '拍摄参数';

  @override
  String get photosFlash => '闪光灯';

  @override
  String get photosWhiteBalance => '白平衡';

  @override
  String get photosMeteringMode => '测光模式';

  @override
  String get photosLocationInfo => '位置信息';

  @override
  String get photosPlace => '地点';

  @override
  String get photosCoordinates => '坐标';

  @override
  String get photosAIRecognition => '图像分析';

  @override
  String get photosAnalysisSubject => '主体';

  @override
  String get photosAnalysisScene => '场景';

  @override
  String get photosAnalysisStyle => '风格';

  @override
  String get photosOcrText => '图中文字 (OCR)';

  @override
  String get photosCopyOcrText => '复制图中文字';

  @override
  String get photosOcrTextCopied => '已复制图中文字';

  @override
  String get photosAiCategoryPerson => '人物';

  @override
  String get photosAiCategoryCat => '猫';

  @override
  String get photosAiCategoryDog => '狗';

  @override
  String get photosAiCategoryAnimal => '动物';

  @override
  String get photosAiCategoryNature => '自然风景';

  @override
  String get photosAiCategoryArchitecture => '城市建筑';

  @override
  String get photosAiCategoryIndoor => '室内';

  @override
  String get photosAiCategoryFood => '食物';

  @override
  String get photosAiCategoryVehicle => '交通工具';

  @override
  String get photosAiCategoryPlant => '植物';

  @override
  String get photosAiCategorySport => '运动';

  @override
  String get photosAiCategoryNight => '夜景';

  @override
  String get photosAiCategoryArt => '艺术';

  @override
  String get photosAiCategoryDocument => '文档与屏幕';

  @override
  String get photosDescription => '描述';

  @override
  String get photosDeleteTagFailed => '删除标签失败';

  @override
  String get photosAddTag => '添加标签';

  @override
  String get photosTagNameInput => '输入标签名称';

  @override
  String get photosAddTagFailed => '添加标签失败';

  @override
  String get photosNoAlbumsCreateFirst => '暂无相册，请先创建相册';

  @override
  String get photosAddedToAlbum => '已添加到相册';

  @override
  String get photosAddFailed => '添加失败，请稍后重试';

  @override
  String get photosNoChanges => '未做任何修改';

  @override
  String get photosEditSaved => '编辑已保存';

  @override
  String get photosRevertOriginal => '恢复原图';

  @override
  String get photosRevertOriginalTitle => '恢复原始照片？';

  @override
  String get photosRevertOriginalBody => '将清除当前编辑效果；之后仍可从版本历史重新应用编辑。';

  @override
  String get photosRevertOriginalDone => '已恢复原图';

  @override
  String get photosSaveFailed => '保存失败，请稍后重试';

  @override
  String get photosEditSourceUnavailable => '原图暂不可用，无法编辑';

  @override
  String get photosEditorCancel => '取消';

  @override
  String get photosEditorUndo => '撤销';

  @override
  String get photosEditorRedo => '重做';

  @override
  String get photosEditorDone => '完成';

  @override
  String get photosEditorRemove => '移除';

  @override
  String get photosEditorBack => '返回';

  @override
  String get photosEditorMore => '更多';

  @override
  String get photosEditorDoneLoadingMsg => '正在应用更改';

  @override
  String get photosEditorImportStateHistoryMsg => '正在载入编辑内容';

  @override
  String get photosEditorLoadingDialogMsg => '请稍候…';

  @override
  String get photosEditorCloseWarningTitle => '关闭图片编辑器？';

  @override
  String get photosEditorCloseWarningMessage => '确定要关闭图片编辑器吗？未保存的更改将丢失。';

  @override
  String get photosEditorCloseWarningConfirm => '确定';

  @override
  String get photosEditorPaintBottomNav => '绘画';

  @override
  String get photosEditorPaintMoveAndZoom => '移动与缩放';

  @override
  String get photosEditorPaintFreestyle => '自由绘制';

  @override
  String get photosEditorPaintArrow => '箭头';

  @override
  String get photosEditorPaintLine => '直线';

  @override
  String get photosEditorPaintRectangle => '矩形';

  @override
  String get photosEditorPaintCircle => '圆形';

  @override
  String get photosEditorPaintDashLine => '虚线';

  @override
  String get photosEditorPaintDashDotLine => '点划线';

  @override
  String get photosEditorPaintHexagon => '六边形';

  @override
  String get photosEditorPaintPolygon => '多边形';

  @override
  String get photosEditorPaintBlur => '模糊';

  @override
  String get photosEditorPaintPixelate => '像素化';

  @override
  String get photosEditorLineWidth => '线条粗细';

  @override
  String get photosEditorEraser => '橡皮擦';

  @override
  String get photosEditorToggleFill => '切换填充';

  @override
  String get photosEditorChangeOpacity => '更改不透明度';

  @override
  String get photosEditorOpacity => '不透明度';

  @override
  String get photosEditorColor => '颜色';

  @override
  String get photosEditorStrokeWidth => '描边宽度';

  @override
  String get photosEditorFill => '填充';

  @override
  String get photosEditorTextInputHint => '输入文字';

  @override
  String get photosEditorTextBottomNav => '文字';

  @override
  String get photosEditorTextAlign => '文字对齐';

  @override
  String get photosEditorFontScale => '字号';

  @override
  String get photosEditorTextBackgroundMode => '背景色';

  @override
  String get photosEditorCropBottomNav => '裁剪旋转';

  @override
  String get photosEditorCropRotate => '旋转';

  @override
  String get photosEditorCropFlip => '翻转';

  @override
  String get photosEditorCropTilt => '矫正';

  @override
  String get photosEditorCropTiltHorizontal => '水平';

  @override
  String get photosEditorCropTiltVertical => '垂直';

  @override
  String get photosEditorCropRatio => '比例';

  @override
  String get photosEditorCropReset => '重置';

  @override
  String get photosEditorRatioFree => '自由';

  @override
  String get photosEditorRatioOriginal => '原始';

  @override
  String get photosEditorTuneBottomNav => '调节';

  @override
  String get photosEditorTuneBrightness => '亮度';

  @override
  String get photosEditorTuneContrast => '对比度';

  @override
  String get photosEditorTuneSaturation => '饱和度';

  @override
  String get photosEditorTuneExposure => '曝光';

  @override
  String get photosEditorTuneHue => '色相';

  @override
  String get photosEditorTuneTemperature => '色温';

  @override
  String get photosEditorTuneFade => '褪色';

  @override
  String get photosEditorTuneTint => '色调';

  @override
  String get photosEditorFilterBottomNav => '滤镜';

  @override
  String get photosEditorFilterNone => '无滤镜';

  @override
  String get photosEditorBlurBottomNav => '模糊';

  @override
  String get photosEditorEmojiBottomNav => '表情';

  @override
  String get photosEditorEmojiSearch => '搜索';

  @override
  String get photosEditorEmojiRecent => '最近';

  @override
  String get photosEditorEmojiSmileys => '笑脸与人物';

  @override
  String get photosEditorEmojiAnimals => '动物与自然';

  @override
  String get photosEditorEmojiFood => '食物与饮品';

  @override
  String get photosEditorEmojiActivities => '活动';

  @override
  String get photosEditorEmojiTravel => '旅行与地点';

  @override
  String get photosEditorEmojiObjects => '物品';

  @override
  String get photosEditorEmojiSymbols => '符号';

  @override
  String get photosEditorEmojiFlags => '旗帜';

  @override
  String get photosEditorStickerBottomNav => '贴纸';

  @override
  String get photosEditorLayerEdit => '编辑';

  @override
  String get photosEditorLayerRotateScale => '旋转与缩放';

  @override
  String get photosRolledBack => '已回滚到指定版本';

  @override
  String get photosRollbackFailed => '回滚失败';

  @override
  String photosEditTitle(Object title) {
    return '编辑 - $title';
  }

  @override
  String get photosVersionHistory => '版本历史';

  @override
  String get photosSave => '保存';

  @override
  String get photosCropDragHint => '拖拽选择裁剪区域';

  @override
  String get photosConfirmCrop => '确认裁剪';

  @override
  String get photosEditVersionHistory => '编辑版本历史';

  @override
  String get photosNoEditHistory => '暂无编辑历史';

  @override
  String get photosRollback => '回滚';

  @override
  String get photosConfirm => '确定';

  @override
  String photosPhotoCount(Object count) {
    return '$count 张照片';
  }

  @override
  String get photosOpenPhotoPreview => '查看大图';

  @override
  String photosSharedAlbumAccessError(Object error) {
    return '无法访问共享相册：$error';
  }

  @override
  String photosSharedAlbumLoadMoreFailed(Object message) {
    return '加载更多照片失败：$message';
  }

  @override
  String get photosSharedAlbumPasswordRequired => '此相册需要密码访问';

  @override
  String get photosSharedAlbumPasswordHint => '请输入分享密码以查看相册内容';

  @override
  String get photosEnterPassword => '输入密码';

  @override
  String get photosAccess => '访问';

  @override
  String get photosAlbumEmpty => '相册中还没有照片';

  @override
  String get photosAlbumEmptyHint => '从照片库中选择照片加入当前相册。';

  @override
  String get photosAddPhotos => '添加照片';

  @override
  String photosPickerAddCount(Object count) {
    return '添加 $count 张';
  }

  @override
  String photosPickerAddSuccess(Object count) {
    return '已添加 $count 张照片';
  }

  @override
  String get photosPickerNoCandidates => '没有可添加的照片';

  @override
  String get photosSharePhoto => '分享照片';

  @override
  String get photosSharedItemPasswordRequired => '此分享需要访问密码';

  @override
  String get photosLiveBadge => '实况';

  @override
  String get photosLiveBadgeTooltip => '点击播放动态效果，长按照片可快速预览';

  @override
  String get photosMotionPlayFailed => '动态视频播放失败';

  @override
  String get photosShareEyebrow => '分享';

  @override
  String get photosShareLinkEyebrow => '链接';

  @override
  String get photosShareCopy => '复制';

  @override
  String get photosShareCopied => '✓ 已复制';

  @override
  String get photosShareToEyebrow => '分享至';

  @override
  String get photosShareToMessages => '信息';

  @override
  String get photosShareToMail => '邮件';

  @override
  String get photosShareToInstagram => 'Instagram';

  @override
  String get photosShareToWeChat => '微信';

  @override
  String get photosShareToQr => '二维码';

  @override
  String get photosShareWeChatCopiedFallback => '已复制链接，请粘贴到微信发送';

  @override
  String get photosShareOptionLocation => '包含位置信息';

  @override
  String get photosShareOptionOriginal => '原图画质';

  @override
  String get photosShareOptionOriginalFull => '原始分辨率';

  @override
  String get photosShareLocationHidesOriginal =>
      '为防止原图内嵌的 EXIF 泄露拍摄位置，关闭位置信息时仅提供脱敏预览图。';

  @override
  String get photosShareManage => '管理已有链接';

  @override
  String get photosShareDone => '完成';

  @override
  String get photosShareSettingsEyebrow => '链接设置';

  @override
  String get photosShareExpiryOption => '有效期';

  @override
  String get photosSharePasswordOption => '密码保护';

  @override
  String get photosSharePasswordNone => '未设置';

  @override
  String get photosSharePasswordOn => '已启用';

  @override
  String get photosShareCreatedHint => '链接已创建并复制到剪贴板';

  @override
  String get photosShareAlbum => '分享相册';

  @override
  String get photosSharePassword => '访问密码（可选）';

  @override
  String get photosSharePasswordHint => '留空则无需密码';

  @override
  String get photosShareExpiry => '有效期';

  @override
  String get photosShareExpiry1d => '1天';

  @override
  String get photosShareExpiry7d => '7天';

  @override
  String get photosShareExpiry30d => '30天';

  @override
  String get photosShareExpiryNever => '永不过期';

  @override
  String get photosExistingShareLinks => '现有分享链接';

  @override
  String get photosShareRevokeAll => '清空全部';

  @override
  String get photosShareRevokeAllConfirmTitle => '清空分享链接';

  @override
  String get photosShareRevokeAllConfirmBody => '将撤销该内容当前全部有效分享链接，已发出的链接会立即失效。';

  @override
  String photosShareRevokeAllDone(Object count) {
    return '已撤销 $count 条链接';
  }

  @override
  String photosShareAccessCount(Object count) {
    return '访问 $count 次';
  }

  @override
  String get photosShareLinkNoExpiry => '永久有效';

  @override
  String get photosShareLinkExpired => '已过期';

  @override
  String photosShareLinkExpiresOn(Object date) {
    return '到期 $date';
  }

  @override
  String get photosShareCreating => '创建中';

  @override
  String get photosCreateLink => '创建链接';

  @override
  String get photosShareNoLinkYet => '尚未创建链接';

  @override
  String photosShareOtherLinksHint(Object count) {
    return '另有 $count 条链接';
  }

  @override
  String get photosShareSummaryPassword => '已设密码';

  @override
  String photosShareLinkCreated(Object link) {
    return '分享链接已创建: $link';
  }

  @override
  String get photosShareLinkFailed => '创建分享链接失败';

  @override
  String get photosShareUpdateFailed => '更新分享链接失败';

  @override
  String get photosRemoveFromAlbum => '从相册移除';

  @override
  String photosRemoveFromAlbumConfirm(Object title) {
    return '确定要将「$title」从相册中移除吗？照片本身不会被删除。';
  }

  @override
  String get photosRemove => '移除';

  @override
  String photosRemovedFromAlbum(Object title) {
    return '已将「$title」从相册移除';
  }

  @override
  String photosAlbumPhotoCountLabel(Object count) {
    return '$count 张照片';
  }

  @override
  String get photosDeleteAlbumTooltip => '删除相册';

  @override
  String get photosAllPhotos => '全部照片';

  @override
  String get photosNoGroupData => '暂无分组数据';

  @override
  String get photosBrightness => '亮度';

  @override
  String get photosContrast => '对比度';

  @override
  String get photosCrop => '裁剪';

  @override
  String get photosRotate => '旋转';

  @override
  String get photosFilter => '滤镜';

  @override
  String get photosFilterOriginal => '原图';

  @override
  String get photosFilterGrayscale => '黑白';

  @override
  String get photosFilterSepia => '复古';

  @override
  String get photosFilterBlur => '模糊';

  @override
  String get photosFilterSharpen => '锐化';

  @override
  String get musicDeckTitle => '音乐空间';

  @override
  String get musicDeckHome => '首页';

  @override
  String get musicDeckLibrary => '曲库';

  @override
  String get musicDeckPlaylists => '歌单';

  @override
  String get musicDeckFavorites => '收藏';

  @override
  String get musicMute => '静音';

  @override
  String get musicUnmute => '取消静音';

  @override
  String get musicDeckRecent => '最近播放';

  @override
  String get musicDeckLocalManagement => '本地资源';

  @override
  String get musicDeckMore => '更多';

  @override
  String get musicDeckSources => '来源';

  @override
  String get musicDeckSourceLocal => '本地';

  @override
  String get musicDeckSourceNetease => '网易云';

  @override
  String get musicDailyRecommendationSection => '今日推荐';

  @override
  String get musicDailyRecommendationTitle => '每日推荐歌曲';

  @override
  String musicDailyRecommendationTrackCount(Object count) {
    return '共 $count 首 · 每日更新';
  }

  @override
  String get musicLibraryAlbumsEmptyTitle => '还没有专辑';

  @override
  String get musicLibraryAlbumsEmptyMessage => '导入本地音乐或连接在线平台后，专辑会出现在这里。';

  @override
  String get musicLibraryArtistsEmptyTitle => '还没有艺人';

  @override
  String get musicLibraryArtistsEmptyMessage => '导入本地音乐或连接在线平台后，艺人会出现在这里。';

  @override
  String get musicDailyRecommendationEmpty => '今日推荐暂不可用，请稍后再试';

  @override
  String get musicDailyRecommendationLoadFailed => '加载每日推荐失败，请稍后重试';

  @override
  String get musicDeckAccounts => '平台账号';

  @override
  String get musicDeckManageAccounts => '管理平台账号';

  @override
  String get musicDeckManage => '管理';

  @override
  String get musicLocalManagementSubtitle => '管理本地歌曲信息、封面、歌词和存储扫描。';

  @override
  String get musicStartScan => '扫描存储';

  @override
  String get musicCreatePlaylist => '新建歌单';

  @override
  String get musicPlaylistName => '歌单名称';

  @override
  String get musicPlaylistNameDuplicate => '已存在同名歌单。';

  @override
  String get musicPlaylistDescription => '描述';

  @override
  String get musicCreate => '创建';

  @override
  String get musicEditPlaylist => '编辑歌单';

  @override
  String get musicDeletePlaylist => '删除歌单';

  @override
  String get musicDeleteLocalTrack => '删除本地歌曲';

  @override
  String get musicDeleteLocalTrackTitle => '永久删除本地歌曲？';

  @override
  String musicDeleteLocalTrackMessage(Object title) {
    return '「$title」及其源文件将被永久删除，此操作无法撤销。';
  }

  @override
  String get musicDeleteLocalTrackSuccess => '本地歌曲已永久删除';

  @override
  String get musicDeleteLocalTrackFailed => '删除失败，请稍后重试';

  @override
  String get musicRemoveFromPlaylistSuccess => '已从歌单移除';

  @override
  String get musicRemoveFromPlaylistFailed => '移除失败，请稍后重试';

  @override
  String get musicDeletePlaylistTitle => '删除这个歌单？';

  @override
  String musicDeletePlaylistMessage(Object name) {
    return '确定要删除「$name」吗？歌单内的歌曲不会被删除。';
  }

  @override
  String get musicPlaylistCoverPick => '选择封面';

  @override
  String get musicPlaylistCoverChange => '更换封面';

  @override
  String get musicPlaylistCoverHint => '未选择时使用第一首歌曲的封面';

  @override
  String get musicPlaylistCoverTooLarge => '封面图片不能超过 8 MB';

  @override
  String musicPlaylistSaveFailed(Object error) {
    return '歌单保存失败：$error';
  }

  @override
  String musicPlaylistDeleteFailed(Object error) {
    return '歌单删除失败：$error';
  }

  @override
  String get musicDeckConnectedSources => '已连接来源';

  @override
  String get musicDeckSearchPrompt => '输入至少两个字符，按歌曲、歌手或专辑筛选';

  @override
  String get musicDeckNoSearchResults => '没有匹配的歌曲';

  @override
  String get musicDeckSelectTrack => '选择一首歌曲开始播放';

  @override
  String get musicDeckPrevious => '上一首';

  @override
  String get musicDeckNext => '下一首';

  @override
  String get musicDeckNowPlaying => '正在播放';

  @override
  String get musicDeckLibraryReady => '曲库已就绪';

  @override
  String musicDeckLibrarySummary(Object trackCount, Object albumCount) {
    return '$trackCount 首歌曲 · $albumCount 张专辑';
  }

  @override
  String musicDeckTrackCount(Object count) {
    return '$count 首歌曲';
  }

  @override
  String get musicDeckContinueListening => '继续聆听';

  @override
  String get musicDeckYourCollections => '你的歌单';

  @override
  String get musicDeckRecentEmpty => '播放歌曲后，最近内容会显示在这里。';

  @override
  String get musicDeckPartialSourceFailure => '部分在线来源暂时不可用，本地曲库和其他来源仍可继续使用。';

  @override
  String get musicDeckLibrarySubtitle => '浏览本地曲库与账号范围内已知的在线歌曲。';

  @override
  String get musicDeckPlaylistsSubtitle => '本地歌单与已连接平台歌单在同一空间中分区呈现。';

  @override
  String get musicDeckFavoritesSubtitle => '汇总本地收藏与已连接平台的喜欢歌曲。';

  @override
  String get musicDeckRecentSubtitle => '继续播放最近访问的本地内容。';

  @override
  String get musicDeckLocalPlaylist => '本地歌单';

  @override
  String get musicDeckRetry => '重试';

  @override
  String get musicNavSongs => '歌曲';

  @override
  String get musicNavAlbums => '专辑';

  @override
  String get musicNavArtists => '艺人';

  @override
  String get musicNavPlaylists => '歌单';

  @override
  String get musicNavFavorites => '收藏';

  @override
  String get musicSearch => '搜索';

  @override
  String get musicSearchTitle => '搜索音乐';

  @override
  String get musicSearchHint => '输入歌曲名、歌手或专辑';

  @override
  String get musicClose => '关闭';

  @override
  String get musicGotIt => '知道了';

  @override
  String get musicPlaybackError => '音频播放失败，可能不支持该音频编码格式';

  @override
  String get musicCancel => '取消';

  @override
  String get musicSave => '保存';

  @override
  String get musicSaving => '保存中...';

  @override
  String get musicEdit => '编辑';

  @override
  String get musicApply => '应用';

  @override
  String get musicApplying => '应用中';

  @override
  String get musicNoLyrics => '暂无歌词';

  @override
  String get musicNowPlayingArtwork => '封面';

  @override
  String get musicNowPlayingLyrics => '歌词';

  @override
  String get musicNowPlayingAbout => '关于';

  @override
  String get musicEditDetailsLyrics => '编辑';

  @override
  String get musicEditMetadata => '编辑';

  @override
  String get musicTrackInfo => '曲目信息';

  @override
  String get musicViewAlbum => '查看专辑';

  @override
  String get musicViewArtist => '查看艺人';

  @override
  String get musicOnlineTrackScrapeUnsupported => '在线平台曲目不支持在线匹配，仅本地曲库曲目可匹配';

  @override
  String get musicEditTrack => '编辑歌曲';

  @override
  String get musicMetadataEyebrow => '元数据';

  @override
  String get musicTitleRequired => '标题不能为空';

  @override
  String get musicMetadataSaved => '元数据已保存';

  @override
  String get musicMetadataRestored => '已恢复原始元数据';

  @override
  String get musicRestoreOriginal => '恢复原始数据';

  @override
  String get musicCoverUrlInvalid => '请输入有效的 HTTP 或 HTTPS 图片地址';

  @override
  String get musicMetadataScopeNote => '修改仅应用于此曲库，不会修改原始文件。';

  @override
  String musicSaveFailed(Object error) {
    return '保存失败: $error';
  }

  @override
  String get musicFieldTitle => '标题';

  @override
  String get musicFieldArtist => '艺术家';

  @override
  String get musicFieldAlbum => '专辑';

  @override
  String get musicCoverImageUrl => '封面图片 URL';

  @override
  String get musicFieldDuration => '时长';

  @override
  String get musicFieldFormat => '格式';

  @override
  String get musicFieldBitrate => '比特率';

  @override
  String get musicFieldSampleRate => '采样率';

  @override
  String get musicFieldFileSize => '文件大小';

  @override
  String get musicFieldGenre => '风格';

  @override
  String get musicCoverImage => '封面图片';

  @override
  String musicCoverSelected(Object name) {
    return '已选择: $name';
  }

  @override
  String get musicCoverPick => '选择封面图片';

  @override
  String get musicCoverRemove => '移除封面';

  @override
  String get musicLyricsClear => '清空歌词';

  @override
  String get musicLyricsFile => '歌词文件';

  @override
  String get musicLyricsPick => '选择歌词文件（LRC / TXT / SRT / VTT）';

  @override
  String get musicLyricsSheetTitle => '编辑歌词';

  @override
  String get musicLyricsUpload => '上传歌词文件';

  @override
  String get musicLyricsReplace => '替换歌词文件';

  @override
  String get musicLyricsSupportHint => '支持 .lrc / .txt，自动去除时间标签';

  @override
  String get musicLyricsPreview => '预览';

  @override
  String get musicLyricsNoLinesFound => '文件中没有找到歌词';

  @override
  String get musicLyricsSaved => '歌词已保存';

  @override
  String get musicLyricsRemoved => '歌词已移除';

  @override
  String get musicLyricsEditHint => '每行输入一句歌词。歌词行会均匀分布在曲目时长内。';

  @override
  String musicLyricsLineCount(Object count) {
    return '$count 行';
  }

  @override
  String get musicLyricsEdited => '歌词修改尚未保存';

  @override
  String get musicCoverReadFailed => '无法读取所选封面图片';

  @override
  String get musicLyricsTooLarge => '歌词文件不能超过 2 MB';

  @override
  String get musicLyricsReadFailed => '无法读取所选歌词文件';

  @override
  String musicAddToPlaylistSuccess(Object name) {
    return '已加入「$name」';
  }

  @override
  String get musicAddToPlaylistFailed => '加入歌单失败';

  @override
  String get musicScrapeMatch => '在线匹配';

  @override
  String get musicScrapeCandidatesTitle => '匹配候选';

  @override
  String get musicScrapeNoCandidates => '未找到匹配候选';

  @override
  String get musicScrapeApply => '应用';

  @override
  String get musicScrapeApplied => '已应用匹配元数据';

  @override
  String get musicScrapeLibrary => '全库重刮';

  @override
  String get musicScrapeLibraryConfirmTitle => '确认全库重刮';

  @override
  String get musicScrapeLibraryConfirmMessage =>
      '将对所有本地曲目重新匹配在线元数据，包括已刮削的曲目。是否继续？';

  @override
  String get musicQualityHint => '按已连接平台支持的档位自动降级播放';

  @override
  String get musicQualityUnsupported => '当前平台不支持';

  @override
  String get musicQualityTitle => '播放音质';

  @override
  String get musicQualityJymaster => '超清母带';

  @override
  String get musicQualityJyeffect => '高清环绕声';

  @override
  String get musicQualitySky => '沉浸环绕声';

  @override
  String get musicQualityDolby => '杜比全景声';

  @override
  String get musicQualityHires => 'Hi-Res';

  @override
  String get musicQualityLossless => '无损';

  @override
  String get musicQualityExhigh => '极高';

  @override
  String get musicQualityHigher => '较高';

  @override
  String get musicQualityStandard => '标准';

  @override
  String get musicPlatformLoginTitle => '平台账号';

  @override
  String get musicPlatformNeteaseName => '网易云音乐';

  @override
  String get musicPlatformNeteaseQrHint => '使用网易云音乐 App 扫码登录';

  @override
  String get musicPlatformQrGenerating => '正在生成二维码…';

  @override
  String get musicPlatformQrPreparing => '正在准备二维码…';

  @override
  String get musicPlatformQrAction => '扫码登录';

  @override
  String get musicPlatformAnonymousUser => '用户';

  @override
  String get musicPlatformVipBadge => 'VIP';

  @override
  String musicPlatformUserId(Object userId) {
    return 'ID: $userId';
  }

  @override
  String get musicPlatformLogout => '退出登录';

  @override
  String get musicPlatformLogoutBusy => '正在退出…';

  @override
  String get musicPlatformLogoutConfirmTitle => '确认断开该账号？';

  @override
  String get musicPlatformLogoutConfirmMessage =>
      '将删除平台连接与已缓存的歌单，并移除播放队列中来自该平台的曲目。';

  @override
  String get musicPlatformLogoutSuccess => '已断开连接';

  @override
  String musicPlatformLogoutQueuePurged(num count) {
    return '已移除播放队列中 $count 首来自该平台的曲目';
  }

  @override
  String get musicHistoryTitle => '播放历史';

  @override
  String get musicHistoryTrackUnavailable => '曲目已不在曲库中，无法播放';

  @override
  String get musicHistoryEmpty => '最近 7 天没有播放记录';

  @override
  String get musicHistoryLoadMore => '加载更多';

  @override
  String get musicHistoryToday => '今天';

  @override
  String get musicHistoryYesterday => '昨天';

  @override
  String get musicHistoryViewAll => '查看全部';

  @override
  String get musicLyricsSearch => '搜索歌词';

  @override
  String get musicLyricsApply => '应用歌词';

  @override
  String get musicLyricsNoResult => '未找到匹配歌词';

  @override
  String get musicLyricsOnlineSource => '在线歌词';

  @override
  String get musicLyricsExisting => '已有歌词（可替换）';

  @override
  String get musicLyricsLoadFailed => '歌词加载失败';

  @override
  String musicLyricsApplied(Object title) {
    return '歌词已应用到「$title」';
  }

  @override
  String get musicScanConfirmMessage => '将扫描音乐目录中的音频文件并入库，已有文件会被跳过或更新。';

  @override
  String get musicScanPollTimeout => '任务仍在后台执行，进度展示已停止，可稍后刷新查看。';

  @override
  String musicSelectionCount(Object count) {
    return '已选 $count 项';
  }

  @override
  String get musicSelectionSelectAll => '全选';

  @override
  String get musicSelectionExit => '退出多选';

  @override
  String musicBatchAddedToPlaylist(Object count, Object name) {
    return '已将 $count 首曲目加入「$name」';
  }

  @override
  String musicBatchPartial(Object success, Object failed) {
    return '$success 首成功，$failed 首失败';
  }

  @override
  String musicBatchEnqueued(Object count) {
    return '已将 $count 首曲目加入播放队列';
  }

  @override
  String get musicPlaybackSettings => '播放设置';

  @override
  String get musicNpSheetAppearanceHint => '背景与歌词样式';

  @override
  String get musicNpSheetLyricsEditHint => '输入、粘贴或载入 .lrc 文件';

  @override
  String get musicNpSheetMetadataHint => '标题 · 艺人 · 专辑 · 歌词';

  @override
  String get musicNpSheetPlaybackHint => '定时关闭 · 倍速 · 音质';

  @override
  String musicNpSheetQueueHint(Object count) {
    return '$count 首曲目';
  }

  @override
  String get musicNpSheetFavoriteHint => '加入你的收藏';

  @override
  String get musicNpSheetShareHint => '复制分享链接';

  @override
  String get musicSleepTimer => '定时关闭';

  @override
  String musicSleepMinutes(Object minutes) {
    return '$minutes 分钟';
  }

  @override
  String get musicSleepAfterCurrentTrack => '播完当前曲';

  @override
  String get musicSleepOff => '关闭定时';

  @override
  String musicSleepRemaining(Object minutes, Object seconds) {
    return '剩余 $minutes:$seconds 后暂停播放';
  }

  @override
  String get musicPlaybackSpeed => '播放倍速';

  @override
  String get musicSpeedApplyHint => '切换档位对当前曲目立即生效';

  @override
  String get musicNavGenres => '流派';

  @override
  String get musicGenresEmpty => '本地曲目暂无流派信息，可在元数据编辑中补充';

  @override
  String get musicGenresPickHint => '选择一个流派查看曲目';

  @override
  String get taskNotifyTitleCompleted => '任务完成';

  @override
  String get taskNotifyTitleFailed => '任务失败';

  @override
  String get profileTaskSystemNotifications => '系统通知';

  @override
  String get profileTaskSystemNotificationsHint => '任务完成或失败时发送系统通知';

  @override
  String get settingsCheckUpdate => '检查更新';

  @override
  String settingsCheckUpdateFailed(Object error) {
    return '检查更新失败：$error';
  }

  @override
  String get settingsAlreadyLatest => '已是最新版本';

  @override
  String settingsNewVersionFound(Object version) {
    return '发现新版本 $version';
  }

  @override
  String get settingsOpenDownloadPage => '打开下载页';

  @override
  String get filesOpRefresh => '刷新文件列表';

  @override
  String get filesOpSwitchSpace => '切换空间';

  @override
  String get filesOpLoadRecent => '加载最近文件';

  @override
  String get filesOpLoadFavorites => '加载收藏文件';

  @override
  String get filesOpLoadRecycleBin => '加载回收站';

  @override
  String get filesOpLoadShared => '加载共享文件';

  @override
  String get filesOpLoadSharedSpace => '加载共享空间';

  @override
  String get filesOpOpenSharedFolder => '打开共享空间文件夹';

  @override
  String get filesOpNavigateSharedUp => '返回共享空间上级';

  @override
  String get filesOpMoveToSharedSpace => '移到共享空间';

  @override
  String get filesOpMoveToPersonalSpace => '移到个人空间';

  @override
  String get filesOpCreateSharedFolder => '创建共享空间文件夹';

  @override
  String get filesOpDeleteSharedFile => '删除共享空间文件';

  @override
  String get filesOpLoadMyShares => '加载我的分享';

  @override
  String get filesOpLoadShareLinks => '加载分享链接';

  @override
  String get filesOpLoadStorageStats => '加载存储统计';

  @override
  String get filesOpLoadUploadQueue => '加载上传队列';

  @override
  String get filesOpLoadExternalStorage => '加载外部存储';

  @override
  String get filesOpOpenFolder => '打开文件夹';

  @override
  String get filesOpNavigateToRoot => '返回根目录';

  @override
  String get filesOpChangeDirectory => '切换目录';

  @override
  String get filesOpFilterFileType => '筛选文件类型';

  @override
  String get filesOpCreateFolder => '新建文件夹';

  @override
  String get filesOpRename => '重命名文件';

  @override
  String get filesOpCopy => '复制文件';

  @override
  String get filesOpMove => '移动文件';

  @override
  String get filesOpMoveToRecycleBin => '移入回收站';

  @override
  String get filesOpRestore => '恢复文件';

  @override
  String get filesOpPurge => '彻底删除';

  @override
  String get filesOpAddFavorite => '添加收藏';

  @override
  String get filesOpRemoveFavorite => '取消收藏';

  @override
  String get filesOpBatchMoveToRecycleBin => '批量移入回收站';

  @override
  String get filesOpBatchRestore => '批量恢复';

  @override
  String get filesOpBatchPurge => '批量彻底删除';

  @override
  String get filesOpBatchMove => '批量移动';

  @override
  String get filesOpBatchAddFavorite => '批量添加收藏';

  @override
  String get filesOpBatchRemoveFavorite => '批量取消收藏';

  @override
  String get filesOpCreateShareLink => '创建分享链接';

  @override
  String get filesOpRevokeShare => '撤销分享';

  @override
  String get filesOpUpload => '上传文件';

  @override
  String get filesOpResumeUpload => '继续上传';

  @override
  String get filesOpDeleteUploadTask => '删除上传任务';

  @override
  String get filesOpAddExternalStorage => '添加外部存储';

  @override
  String get filesOpDisableExternalStorage => '禁用外部存储';

  @override
  String get filesOpDeleteMount => '删除挂载';

  @override
  String get filesOpUpdateExternalStorage => '更新外部存储';

  @override
  String get filesOpBrowseRemoteDirectory => '浏览远程目录';

  @override
  String get filesOpOpenRemoteSubdirectory => '打开远程子目录';

  @override
  String get filesOpMkdirExternalStorage => '创建远程目录';

  @override
  String get filesOpDeleteExternalFile => '删除远程文件';

  @override
  String get filesOpRenameExternalFile => '重命名远程文件';

  @override
  String get filesOpCreateImportTask => '创建导入任务';

  @override
  String get filesOpLoadImportTasks => '加载导入任务';

  @override
  String get filesOpCancelImportTask => '取消导入任务';

  @override
  String get filesOpDeleteImportTask => '删除导入任务';

  @override
  String get filesOpImportMedia => '导入媒体';

  @override
  String get filesOpDeleteFile => '删除文件';

  @override
  String get musicQueueTitle => '播放队列';

  @override
  String get musicQueueEmpty => '播放队列为空';

  @override
  String get musicQueueSourceLibrary => '本地曲库';

  @override
  String get musicQueueClear => '清空队列';

  @override
  String get musicPlayNext => '下一首播放';

  @override
  String get musicQueueReorderHint => '拖动调整播放顺序';

  @override
  String get musicPlayNextAdded => '已加入播放队列';

  @override
  String get musicShuffle => '随机播放';

  @override
  String get musicPlayModeSequential => '顺序播放';

  @override
  String get musicRepeatAll => '循环播放';

  @override
  String get musicRepeatOne => '单曲循环';

  @override
  String get musicPlaylistsSubtitle => '管理你创建的本地播放列表。';

  @override
  String get musicPlaylistsEmptyHint => '创建歌单后可在这里集中管理。';

  @override
  String get musicOpenPlaylist => '打开歌单';

  @override
  String get musicPlaylistEmptyHint => '从歌曲列表中添加歌曲后会显示在这里。';

  @override
  String get musicAlbumNoTracks => '该专辑下暂无歌曲。';

  @override
  String get musicArtistNoTracks => '该艺术家下暂无歌曲。';

  @override
  String get musicRemoveFromPlaylist => '移出歌单';

  @override
  String musicViewAll(Object count) {
    return '查看全部 ($count)';
  }

  @override
  String get musicPause => '暂停';

  @override
  String get musicPlay => '播放';

  @override
  String get musicNotPlaying => '未播放';

  @override
  String get musicRecommendedArtist => '推荐艺术家';

  @override
  String get musicExploreMusic => '探索音乐';

  @override
  String get musicPlayNow => '立即播放';

  @override
  String get musicTrendingArtists => '热门艺术家';

  @override
  String get musicViewAllSimple => '查看全部';

  @override
  String get musicNoTracks => '暂无曲目';

  @override
  String get musicTracksHint => '音乐扫描完成后，歌曲会出现在这里。';

  @override
  String get musicAddToPlaylist => '加入歌单';

  @override
  String get musicUnfavorite => '取消收藏';

  @override
  String get musicFavorite => '收藏';

  @override
  String get musicNoAlbums => '暂无专辑';

  @override
  String get musicAlbumsHint => '扫描音乐后会自动按专辑聚合。';

  @override
  String get musicAlbumsSubtitle => '按专辑浏览你的本地音乐库。';

  @override
  String get musicArtistsSubtitle => '按艺术家聚合歌曲与专辑。';

  @override
  String get musicNoArtists => '暂无艺术家';

  @override
  String get musicArtistsHint => '歌曲标签解析后会显示艺术家。';

  @override
  String musicSidebarViewAll(Object count) {
    return '查看全部 ($count)';
  }

  @override
  String get musicScanSubtitle => '扫描文件库中的音频文件，解析标签、专辑、艺术家和封面。';

  @override
  String get musicNoScanTask => '当前没有新扫描任务。';

  @override
  String musicScanScannedFiles(Object count) {
    return '已扫描 $count 个文件';
  }

  @override
  String get musicScanIdleHint => '还没有扫描记录。';

  @override
  String get musicScanStartConfirmMessage => '将重新扫描本地音乐目录并更新曲库。';

  @override
  String musicScanStatus(
    Object id,
    Object status,
    Object progress,
    Object files,
  ) {
    return '任务 $id · $status · $progress% · 已扫描 $files 个文件';
  }

  @override
  String get musicMetadataSubtitle => '集中检查歌曲标题、艺术家、专辑和音质标签。';

  @override
  String get musicNoMetadataHint => '音乐扫描完成后，可以在这里补全 MusicBrainz 元数据。';

  @override
  String get musicCandidate => '候选';

  @override
  String get musicBrainzCandidates => 'MusicBrainz 候选';

  @override
  String get musicCandidateFetchFailed => '候选获取失败';

  @override
  String get musicNoCandidates => '没有找到候选';

  @override
  String get musicNoCandidatesHint => '可以先完善本地标题、歌手或专辑，再重新尝试。';

  @override
  String get photoRegenerateThumbnails => '重建缩略图';

  @override
  String get photoRegenerateQueued => '缩略图重建任务已创建，可在任务中心查看进度';

  @override
  String get photosActionFailed => '操作失败，请稍后重试';

  @override
  String get photoImportCandidates => '导入候选';

  @override
  String get photoNoImportCandidates => '暂无待导入的图片';

  @override
  String get importFiles => '导入文件';

  @override
  String get importToPersonalSpace => '个人空间';

  @override
  String get importToSharedSpace => '共享空间';

  @override
  String get importSpaceSelectorTitle => '选择导入位置';

  @override
  String get importSpaceSelectorDesc => '选择文件导入到哪个空间';

  @override
  String get importPersonalSpaceDesc => '仅自己可见';

  @override
  String get importSharedSpaceDesc => '所有用户可见';

  @override
  String get importUploading => '导入中...';

  @override
  String importComplete(Object count) {
    return '已导入 $count 个文件';
  }

  @override
  String get importFailed => '导入失败';

  @override
  String get importRefreshFailed => '文件已导入，但列表刷新失败。';

  @override
  String importProcessing(Object count) {
    return '已上传 $count 个文件，仍在处理中，请稍后刷新。';
  }

  @override
  String importUnsupportedFormat(Object files, Object extensions) {
    return '不支持以下文件格式：$files。支持格式：$extensions。';
  }

  @override
  String get readerPortal => '门户';

  @override
  String get readerCenter => '阅读中心';

  @override
  String get readerSortRecent => '最近阅读';

  @override
  String get readerSortTitle => '标题';

  @override
  String get readerTypeNovel => '小说';

  @override
  String get readerTypeLiterature => '文学';

  @override
  String get readerTypeAcademic => '学术';

  @override
  String get readerTypeTechnical => '技术';

  @override
  String get readerTypePoetry => '诗歌';

  @override
  String get readerTypeEssay => '散文';

  @override
  String get readerNotStarted => '未开始';

  @override
  String get readerUnknownTime => '未知时间';

  @override
  String readerChapterNumber(Object number) {
    return '第 $number 章';
  }

  @override
  String readerProgressLabel(Object progress) {
    return '进度 $progress';
  }

  @override
  String get readerRestoreProgress => '恢复阅读进度';

  @override
  String get readerRestoreProgressConfirm => '确定要恢复到此版本的阅读进度吗？当前进度将被覆盖。';

  @override
  String get readerConfirmRestore => '确定恢复';

  @override
  String get readerProgressRestored => '阅读进度已恢复';

  @override
  String readerRestoreFailed(Object error) {
    return '恢复失败: $error';
  }

  @override
  String get readerVersionHistory => '版本历史';

  @override
  String get readerNoVersionHistory => '暂无版本记录';

  @override
  String get readerVersionHistoryHint => '阅读进度变更后会自动记录版本';

  @override
  String get readerRestoreThisVersion => '恢复此版本';

  @override
  String get videoImportSubtitle => '导入字幕文件';

  @override
  String get videoImportedSubtitle => '导入的字幕';

  @override
  String get videoLocalSubtitle => '本地字幕';

  @override
  String get videoSubtitleImportSuccess => '字幕已载入';

  @override
  String get videoSubtitleImportFailed => '无法读取字幕文件';

  @override
  String get videoSubtitleFileTooLarge => '字幕文件不能超过 2 MB';

  @override
  String get videoSubtitleNoCues => '字幕文件中没有可识别的时间轴内容';

  @override
  String videoAudioTrackNumber(int index) {
    return '音轨 $index';
  }

  @override
  String videoLanguageTrackNumber(int index) {
    return '语言 $index';
  }

  @override
  String videoSubtitleTrackNumber(int index) {
    return '字幕轨道 $index';
  }

  @override
  String get videoMute => '静音';

  @override
  String get videoUnmute => '取消静音';

  @override
  String get videoPause => '暂停';

  @override
  String get videoEnterFullscreen => '进入全屏';

  @override
  String get videoExitFullscreen => '退出全屏';

  @override
  String videoSeekBackwardSeconds(int seconds) {
    return '快退 $seconds 秒';
  }

  @override
  String videoSeekForwardSeconds(int seconds) {
    return '快进 $seconds 秒';
  }

  @override
  String get videoNoAudioTracks => '没有可用音轨';

  @override
  String get videoSelectAudioTrack => '选择音轨';

  @override
  String get videoNoLanguages => '没有可用语言';

  @override
  String get videoSelectLanguage => '选择语言';

  @override
  String videoVolumeValue(int volume) {
    return '音量 $volume%';
  }

  @override
  String videoVolumeMutedValue(int volume) {
    return '音量 $volume%（已静音）';
  }

  @override
  String videoSeasonEpisodeLabel(int season, int episode) {
    return '第 $season 季 · 第 $episode 集';
  }

  @override
  String get videoHeroFeatured => '精选';

  @override
  String get videoHeroMovie => '电影';

  @override
  String get videoHeroTv => '剧集';

  @override
  String get videoHeroWatchNow => '立即播放';

  @override
  String get videoHeroFallbackOverview => '本地影片已准备好播放。';

  @override
  String get videoHeroCenterTitle => '媒体库';

  @override
  String get videoHeroCenterSubtitle => '选择影片以查看详情并开始播放。';

  @override
  String get filePurgeDeleteTitle => '永久删除？';

  @override
  String filePurgeDeleteMessage(String name) {
    return '是否删除“$name”及其存储文件？此操作无法撤销。';
  }

  @override
  String get filePurgeImpactTitle => '文件仍被其他内容使用';

  @override
  String filePurgeImpactMessage(int fileCount, int referenceCount) {
    return '本次操作将影响 $fileCount 个文件节点和其他模块中的 $referenceCount 个引用。是否继续级联删除？';
  }

  @override
  String get filePurgeCascadeDelete => '删除全部引用';

  @override
  String get videoLocalLibrarySources => '本地直连媒体库';

  @override
  String get videoLocalLibrarySourcesSubtitle =>
      '直接引用部署白名单内的只读目录，原始影片不会复制到对象存储。';

  @override
  String get videoLibrarySourcesTitle => '媒体来源';

  @override
  String videoLibrarySourceCount(int count) {
    return '$count 个来源';
  }

  @override
  String get videoLibraryLoading => '正在加载媒体库';

  @override
  String get videoRefreshSources => '刷新媒体库来源';

  @override
  String get videoAddLibrarySource => '添加来源';

  @override
  String get videoEditLibrarySource => '编辑来源';

  @override
  String get videoStorageLocationUnavailable => '存储位置加载失败';

  @override
  String get videoNoStorageLocation => '没有可用的本地存储位置';

  @override
  String get videoNoStorageLocationHint => '请先由系统管理员在存储管理中配置并启用本地只读挂载。';

  @override
  String get videoLoadSourcesFailed => '影视库来源加载失败';

  @override
  String get videoNoLibrarySources => '尚未配置本地媒体库来源。';

  @override
  String get videoLibraryType => '媒体库类型';

  @override
  String get videoLibraryTypeHint => '类型决定扫描器和归类层级；已有来源不可直接更改。';

  @override
  String get videoLibraryTypeMovie => '电影';

  @override
  String get videoLibraryTypeTvSeries => '剧集';

  @override
  String get videoLibraryTypeAnime => '动漫';

  @override
  String get videoLibraryTypeRoot => '混合根目录';

  @override
  String get videoStorageAvailable => '可用';

  @override
  String get videoStorageUnavailable => '不可用';

  @override
  String get videoStorageDisabled => '已停用';

  @override
  String get videoDeleteLibrarySource => '删除媒体来源';

  @override
  String videoDeleteLibrarySourceConfirm(String name) {
    return '确定删除来源“$name”吗？已入库媒体不会被删除，存在媒体引用时操作会被拒绝。';
  }

  @override
  String get videoDeleteLibrarySourceDone => '媒体来源已删除';

  @override
  String get videoUnknownStorageLocation => '未知存储位置';

  @override
  String videoSourceScanSummary(int count, int created) {
    return '上次发现 $count 个视频，待审核 $created 项';
  }

  @override
  String videoSourceMissingCount(int count) {
    return '不可用 $count 项';
  }

  @override
  String get videoSourceDisabled => '已停用';

  @override
  String get videoScanThisSource => '发现更新';

  @override
  String get videoReviewLibrarySource => '查看发现结果并按需加入媒体库';

  @override
  String get videoBrowseRelativeDirectory => '浏览安全目录';

  @override
  String get videoChooseThisDirectory => '选择此目录';

  @override
  String get videoDirectoryRoot => '根目录';

  @override
  String get videoSourceFromMount => '从挂载点直达';

  @override
  String get videoTrustedMountLabel => '挂载点';

  @override
  String get videoNoTrustedMount => '暂无可用挂载点';

  @override
  String get videoNoTrustedMountHint => '请先在部署配置登记挂载并确认其可用，创建时会自动登记挂载根为存储位置。';

  @override
  String get videoBrowseMountDirectory => '浏览挂载目录';

  @override
  String get videoDiscoveryTitle => '发现与入库';

  @override
  String get videoReviewSelectionHint => '按系列、季度或单集选择，确认后才会写入正式媒体库。';

  @override
  String get videoLocalDiscoveryTask => '本地媒体发现';

  @override
  String get videoLocalImportTask => '所选媒体入库';

  @override
  String get videoAwaitingReview => '等待审核';

  @override
  String get videoDiscoveryEmpty => '尚无发现结果。先运行“发现更新”，系统只生成候选，不会立即入库。';

  @override
  String get videoDiscoveryRunning => '正在发现媒体文件，离开页面不会中断后台任务。';

  @override
  String get videoDiscoveryFailed => '发现任务失败，请检查来源健康状态后重试。';

  @override
  String get videoDiscoveryCancelled => '发现或入库任务已取消。';

  @override
  String videoDiscoveryCandidates(int count) {
    return '候选 $count 项';
  }

  @override
  String videoDiscoverySelected(int count) {
    return '已选择 $count 项';
  }

  @override
  String videoDiscoveryIssues(int count) {
    return '异常 $count 项';
  }

  @override
  String get videoSelectAllCandidates => '全选候选';

  @override
  String get videoClearCandidateSelection => '清除选择';

  @override
  String get videoAddSelectedToLibrary => '加入媒体库';

  @override
  String get videoPauseImport => '暂停入库';

  @override
  String get videoCancelDiscovery => '取消任务';

  @override
  String get videoBackToParentNode => '返回上一级';

  @override
  String get videoLoadTreeFailed => '候选树加载失败';

  @override
  String get videoNoCandidates => '当前层级没有候选项。';

  @override
  String get videoCandidateExisting => '已入库';

  @override
  String get videoCandidateChanged => '文件已变化';

  @override
  String get videoCandidateUnmatched => '无法识别';

  @override
  String get videoCandidateNew => '新候选';

  @override
  String get videoUnavailableTitle => '不可用项目';

  @override
  String get videoLibraryRecordsExpand => '展开更多记录';

  @override
  String get videoLibraryRecordsCollapse => '收起记录';

  @override
  String get photosPrevPhoto => '上一张';

  @override
  String get photosNextPhoto => '下一张';

  @override
  String photosViewerPosition(Object index, Object total) {
    return '第 $index / 共 $total 张';
  }

  @override
  String photosViewerPositionTime(Object index, Object total, Object taken) {
    return '第 $index / 共 $total 张 · $taken';
  }

  @override
  String get videoUnavailableEmpty => '当前没有缺失或不可读取的本地媒体。';

  @override
  String videoUnavailableCount(int count) {
    return '$count 项需要处理';
  }

  @override
  String get videoUnavailableLoadFailed => '不可用项目加载失败';

  @override
  String get videoMissingPending => '等待缺失确认';

  @override
  String get videoMissingConfirmed => '文件缺失';

  @override
  String get videoFileUnavailable => '文件不可用';

  @override
  String get videoSourceOffline => '来源离线';

  @override
  String get videoSourceDegraded => '部分异常';

  @override
  String get videoSourceName => '来源名称';

  @override
  String get videoStorageLocation => '存储位置';

  @override
  String get videoSelectLibrarySource => '选择库源';

  @override
  String get videoNoAvailableStorageLocation => '暂无可用存储位置';

  @override
  String get videoNoAvailableStorageLocationHint => '请先添加本地存储位置并确保已启用，再创建库源。';

  @override
  String get videoRelativeDirectory => '相对目录';

  @override
  String get videoRelativeDirectoryHint => '仅填写存储位置内的相对路径，例如 Movies/4K';

  @override
  String get videoSourceEnabled => '启用此来源';

  @override
  String get videoSourceRequiredFields => '请填写来源名称和相对目录';

  @override
  String get videoNeverScanned => '未扫描';

  @override
  String get adminAddLocalStorageLocation => '添加挂载位置';

  @override
  String get adminLocalStorageLocations => '存储位置';

  @override
  String get adminReadOnlyMediaMounts => '只读媒体挂载';

  @override
  String get adminLocalStorageLocationsSubtitle =>
      '统一管理本机只读挂载、外部 S3 对象存储与外部网盘位置；本地可信挂载也可在上方快捷开通。';

  @override
  String get adminNoLocalStorageLocations => '尚未配置本地只读存储位置。';

  @override
  String get adminDeleteLocalStorageLocation => '删除存储位置';

  @override
  String get adminMountKey => '挂载键';

  @override
  String get adminMountKeyHint =>
      '必须与 application.yml 中 file.local-media.mounts 的键一致';

  @override
  String get adminAutoCreateLibrarySource => '同时创建影视库源';

  @override
  String get adminAutoCreateLibrarySourceHint =>
      '创建挂载位置后自动建立对应的影视库来源，无需再单独配置一次';

  @override
  String get adminRelativeRoot => '相对根目录';

  @override
  String get adminRelativeRootHint => '填写挂载点内部目录，根目录使用 .';

  @override
  String get adminLocalStorageSecurityHint => '绝对路径由部署环境配置，界面只能选择受控挂载内的相对目录。';

  @override
  String get adminLocalStorageRequiredFields => '请填写名称、挂载键和相对根目录';

  @override
  String get adminCancel => '取消';

  @override
  String get photosTaskNotFound => '该任务已不存在或无权访问。';

  @override
  String get photosTaskMonitorTimedOut => '状态监控已超时，后台任务可能仍在运行。';

  @override
  String get photosRetryStatus => '重试状态';

  @override
  String get musicQrLoginTitle => '登录网易云音乐';

  @override
  String get musicQrLoginInstruction => '打开网易云音乐 App，扫描此二维码。';

  @override
  String get musicQrWaiting => '等待扫码…';

  @override
  String get musicQrScanned => '已扫码，请在手机上确认';

  @override
  String get musicQrConfirmedSyncing => '已确认，正在同步曲库…';

  @override
  String get musicQrExpired => '二维码已过期，请重新发起登录获取新二维码。';

  @override
  String get musicQrStatusFailed => '登录状态刷新失败，请检查网络后重试。';

  @override
  String get musicQrRetry => '重试';

  @override
  String get musicQrRegenerate => '重新生成二维码';

  @override
  String musicQrUnknownStatus(String status) {
    return '状态：$status';
  }

  @override
  String get videoLibraryOverviewTab => '概览';

  @override
  String get videoLibraryScanReviewTab => '扫描与审核';

  @override
  String get videoLibraryAccessTab => '访问权限';

  @override
  String get videoLibraryVisibilityPrivate => '私人';

  @override
  String get videoLibraryVisibilityPrivateHint => '仅创建者可在消费页面查看，管理员仍可在此管理。';

  @override
  String get videoLibraryVisibilitySelected => '指定用户';

  @override
  String get videoLibraryVisibilitySelectedHint => '只有下方选中的用户可以查看和播放。';

  @override
  String get videoLibraryVisibilityMembers => '全部成员';

  @override
  String get videoLibraryVisibilityMembersHint =>
      '具有媒体读取权限的成员和管理员可以访问，访客不自动包含。';

  @override
  String get videoLibraryAccessSearch => '搜索用户名或显示名称';

  @override
  String get videoLibraryAccessNoUsers => '没有符合条件的用户';

  @override
  String videoLibraryAccessSelectedCount(int count) {
    return '已选择 $count 位用户';
  }

  @override
  String get videoLibraryAccessSave => '保存访问权限';

  @override
  String get videoLibraryAccessSaved => '访问权限已保存';

  @override
  String get videoLibraryAccessLoadFailed => '无法加载访问权限';

  @override
  String get videoLibraryAccessUsersFailed => '无法加载用户列表';

  @override
  String get videoLibrarySourceVisibilityLabel => '可见性';

  @override
  String get videoLibrarySourceLocationLabel => '存储位置';

  @override
  String get videoLibrarySourcePathLabel => '相对目录';

  @override
  String get videoLibrarySourceTypeLabel => '媒体类型';

  @override
  String get adminTrustedMountUnavailable =>
      '没有可用的部署可信挂载，请先检查 application.yml 或环境变量并重启后端。';

  @override
  String get adminChooseRelativeFolder => '选择相对目录';

  @override
  String get adminUseCurrentFolder => '使用当前目录';

  @override
  String get adminOpenFolder => '打开目录';

  @override
  String get adminNoSubfolders => '当前目录没有可浏览的子目录';

  @override
  String readerComicCatalogItems(int count) {
    return '$count 项';
  }

  @override
  String get readerComicExpandAll => '全部展开';

  @override
  String get readerComicCollapseAll => '全部收起';

  @override
  String get photosViewSwitch => '切换视图';

  @override
  String get photosViewGridDay => '按日';

  @override
  String get photosViewGridMonth => '按月';

  @override
  String get photosViewTimeline => '时间线';

  @override
  String get photosGroupsTitle => '年·月';

  @override
  String get photosGroupsSubtitle => '按年月浏览照片时间线';

  @override
  String get photosGroupsEmptyHint => '有照片后这里会按年份列出月份与张数。';

  @override
  String get photosViewGroups => '分组';

  @override
  String get photosToggleSelection => '多选';

  @override
  String photosTrashSubtitle(Object count) {
    return '$count 个项目 · 保留 30 天后自动永久删除';
  }

  @override
  String get photosEmptyTrash => '清空回收站';

  @override
  String get photosRestore => '恢复';

  @override
  String get photosDeleteForever => '永久删除';

  @override
  String get photosEmptyTrashConfirmTitle => '清空回收站？';

  @override
  String photosEmptyTrashConfirmBody(Object count) {
    return '回收站中的 $count 张照片将被永久删除，且无法撤销。';
  }

  @override
  String get photosDeleteForeverConfirmTitle => '永久删除？';

  @override
  String get photosDeleteForeverConfirmBody => '该照片将被永久删除，且无法撤销。';

  @override
  String get photosMoveToTrashTitle => '移入回收站？';

  @override
  String photosMoveToTrashBody(Object count) {
    return '$count 张照片将移入回收站，30 天内可恢复。';
  }

  @override
  String get photosMoveToTrashBodyOne => '该照片将移入回收站，30 天内可恢复。';

  @override
  String get photosMoveToTrashAction => '移入回收站';

  @override
  String get photosTrashRestored => '照片已恢复';

  @override
  String get photosTrashPurged => '已永久删除';

  @override
  String get photosTrashMoved => '已移入回收站';

  @override
  String get photosBackToPhotos => '返回照片';

  @override
  String get photosPlay => '播放';

  @override
  String get photosPause => '暂停';

  @override
  String get photosFullscreen => '全屏';

  @override
  String get photosStripHide => '隐藏';

  @override
  String get photosStripShow => '缩略图';

  @override
  String get photosIso => 'ISO';

  @override
  String get photosTagsSelectHint => '选择一个标签查看对应照片';

  @override
  String photosTagsPhotoCount(int count) {
    return '$count 张照片';
  }

  @override
  String get photosLocationsBack => '返回地点列表';

  @override
  String get photosLocationsUnknown => '未知位置';

  @override
  String get photosGeocodeUnavailable => '未能解析拍摄地点，请检查离线地名库后重试';

  @override
  String get photosDeleteShort => '删除';

  @override
  String get photosSaturation => '饱和度';

  @override
  String get photosModuleDisplayName => '光影集';

  @override
  String get photosSelectAll => '全选';

  @override
  String get photosSelectDay => '选择这一天';

  @override
  String get photosDeselectDay => '取消选择这一天';

  @override
  String photosItemCount(Object count) {
    return '$count 项';
  }

  @override
  String photosGroupSelectedCount(Object selected, Object total) {
    return '已选 $selected / $total 项';
  }

  @override
  String get photosDeselectAll => '取消全选';

  @override
  String get photosFrameNavPhotos => '照片';

  @override
  String get photosFrameNavLocations => '地点';

  @override
  String get photosFrameNavTags => '标签';

  @override
  String get photosFrameNavTrash => '回收站';

  @override
  String get photosFrameLocationsEmpty => '暂无地点信息';

  @override
  String get photosFrameLocationsEmptyHint => '包含拍摄地点的照片会显示在这里';

  @override
  String get photosFrameTagsEmpty => '暂无标签';

  @override
  String get photosFrameTagsEmptyHint => '已打标签的照片会显示在这里';

  @override
  String get photosFrameTrashEmpty => '回收站为空';

  @override
  String get photosFrameTrashEmptyHint => '删除的照片会在这里保留 30 天';

  @override
  String photosFrameStatsPhotos(Object count) {
    return '$count 张照片';
  }

  @override
  String photosFrameStatsMeta(Object albums, Object trash) {
    return '$albums 个影集 · $trash 张在回收站';
  }

  @override
  String get photosInsightsTitle => '关联视图';

  @override
  String get photosAlbumsManage => '管理相册';

  @override
  String get photosExpandAlbums => '展开相册';

  @override
  String get photosScrollToTop => '回到顶部';

  @override
  String photosRelCooccur(Object count) {
    return '共现 $count 张';
  }

  @override
  String photosRelOthers(Object count) {
    return '其他 $count 项';
  }

  @override
  String photosRelRelated(Object name) {
    return '与「$name」关联';
  }

  @override
  String get photosRelCooccurTitle => '关联实体';

  @override
  String get photosRelHint => '点击实体查看关联；「查看全部」将按该实体筛选图库。';

  @override
  String videoRedesignItemsCount(int count) {
    return '$count 项';
  }

  @override
  String get videoRedesignStatusMatched => '已匹配';

  @override
  String get videoRedesignStatusPending => '待刮削';

  @override
  String get videoRedesignStatusFailed => '失败';

  @override
  String get videoRedesignFilterAll => '全部';

  @override
  String get videoRedesignFilterMatched => '信息完整';

  @override
  String get videoRedesignFilterPending => '待整理';

  @override
  String get videoRedesignFilterFailed => '有问题';

  @override
  String get videoRedesignDetail => '详情';

  @override
  String get videoRedesignPlayNow => '立即播放';

  @override
  String get videoRedesignNoMatches => '无匹配条目';

  @override
  String get videoRedesignAdjustFilters => '尝试调整筛选条件';

  @override
  String get videoRedesignSubMovies => 'Movies';

  @override
  String get videoRedesignSubTvShows => 'TV Series';

  @override
  String get videoRedesignSubAnime => 'Anime';

  @override
  String get videoRedesignSubCollections => 'Collections';

  @override
  String get videoRedesignSubRecent => 'Recently Added';

  @override
  String get videoRedesignSubContinue => 'Continue Watching';

  @override
  String get videoRedesignSubFavorites => 'Favorites';

  @override
  String get videoRedesignSubHistory => 'Watch History';

  @override
  String get videoRedesignSubAdmin => 'Library Management';

  @override
  String videoRedesignSearchHint(Object section) {
    return '搜索$section…';
  }

  @override
  String get videoRedesignNoFavorites => '暂无收藏';

  @override
  String get videoRedesignNoFavoritesHint => '播放时点击收藏按钮';

  @override
  String get videoRedesignNoHistoryHint => '开始观看后记录将在此显示';

  @override
  String get videoRedesignSubtitlesEn => 'Subtitles';

  @override
  String get videoRedesignUploadSubtitle => '上传字幕';

  @override
  String get videoRedesignNoSubtitles => '暂无字幕';

  @override
  String get videoRedesignSubtitleEmbedded => '内嵌';

  @override
  String get videoRedesignSubtitleExternal => '外挂';

  @override
  String get videoRedesignVersions => '版本';

  @override
  String get videoRedesignVersionsEn => 'Versions';

  @override
  String get videoRedesignOriginalVersion => '原版';

  @override
  String get videoRedesignLanguage => '语言';

  @override
  String get videoRedesignConfirmUpload => '确认上传';

  @override
  String get videoRedesignStatTotal => '总条目';

  @override
  String get videoRedesignStatTotalEn => 'Total';

  @override
  String get fontScaleTitle => '字体大小';

  @override
  String get fontScaleFollowSystem => '跟随系统';

  @override
  String get fontScaleCompact => '紧凑';

  @override
  String get fontScaleStandard => '标准';

  @override
  String get fontScaleComfortable => '舒适';

  @override
  String get fontScaleLarge => '大';

  @override
  String get fontScaleResetDefault => '恢复默认';

  @override
  String get fontScalePreviewSample => '你好，OmniNest';

  @override
  String get videoDetailBack => '返回';

  @override
  String get videoDetailEdit => '编辑';

  @override
  String get videoDetailSave => '保存';

  @override
  String get videoDetailPlay => '播放';

  @override
  String get videoDetailContinueWatching => '继续观看';

  @override
  String get videoDetailPlayNextEpisode => '播放下一集';

  @override
  String get videoDetailNoPlayableEpisode => '当前系列没有可播放的分集';

  @override
  String get videoEpisodeFileMissing => '文件缺失';

  @override
  String get videoEpisodeFileChanged => '文件已变更';

  @override
  String get videoEpisodeSourceUnavailable => '来源不可用';

  @override
  String get videoEpisodeAvailable => '可用';

  @override
  String get videoSubtitleEmbedded => '内嵌';

  @override
  String get videoSubtitleExternal => '外挂';

  @override
  String get videoEpisodeCheckLibrarySource => '检查库源';

  @override
  String get videoProgressSyncDeferred => '进度未同步，联网后将自动重试';

  @override
  String videoAutoplayCountdown(int seconds) {
    return '将在 $seconds 秒后播放下一集';
  }

  @override
  String get readerTtsUnavailable => '朗读不可用，请检查系统 TTS 或稍后重试';

  @override
  String get videoEmptyImportMedia => '导入媒体';

  @override
  String videoSearchScopeLoadedOnly(int count) {
    return '仅筛选已加载的 $count 部';
  }

  @override
  String get videoSearchNoHitsLoadMore => '未在已加载结果中找到，可继续加载更多或清空筛选';

  @override
  String get videoSeriesLoadMore => '加载更多剧集';

  @override
  String videoSeriesLoadedCount(Object loaded, Object total) {
    return '已加载 $loaded / 共 $total 部剧集';
  }

  @override
  String get readerGoToLibrary => '去书库';

  @override
  String get readerSearchTruncated => '仅显示前 60 条，请缩小范围';

  @override
  String get readerShortcutsTouchTitle => '触控手势';

  @override
  String get readerShortcutTapSides => '点击左右侧翻页';

  @override
  String get readerShortcutDragScroll => '拖动滚动正文';

  @override
  String get videoContinueViewAll => '查看全部';

  @override
  String videoEpisodeShortLabel(int season, int episode) {
    return 'S${season}E$episode';
  }

  @override
  String get videoDetailTabOverview => '简介';

  @override
  String get videoDetailTabVersions => '版本';

  @override
  String get videoDetailTabSubtitles => '字幕';

  @override
  String get videoDetailCast => '演员';

  @override
  String get videoDetailDirector => '导演';

  @override
  String get videoDetailNoVersions => '暂无可用版本';

  @override
  String get videoDetailUploadSubtitle => '上传字幕';

  @override
  String videoDetailSeasonCount(int count) {
    return '$count 季';
  }

  @override
  String get videoDetailEpisodesHeader => '剧集列表';

  @override
  String get videoMetaEditDetails => '编辑详情';

  @override
  String get videoMetaEyebrow => '元数据';

  @override
  String get videoMetaFieldTitle => '标题';

  @override
  String get videoMetaFieldOriginalTitle => '原名';

  @override
  String get videoMetaFieldYear => '年份';

  @override
  String get videoMetaFieldRuntimeMinutes => '时长（分钟）';

  @override
  String get videoMetaFieldRuntime => '时长';

  @override
  String get videoMetaFieldGenre => '类型';

  @override
  String get videoMetaFieldRating => '评分';

  @override
  String get videoMetaFieldCast => '演员';

  @override
  String get videoMetaCommaSeparated => '用逗号分隔';

  @override
  String get videoMetaFieldPosterUrl => '海报图片 URL';

  @override
  String get videoMetaPosterUrlInvalid => '请输入有效的 HTTP 或 HTTPS 海报地址';

  @override
  String get videoMetaRuntimeInvalid => '时长请输入分钟数或 2h 14m 格式';

  @override
  String get videoMetaFieldOverview => '简介';

  @override
  String get videoMetaFieldSynopsis => '简介';

  @override
  String get videoMetadataScopeNote => '修改仅应用于此曲库，不会修改原始文件。';

  @override
  String get readerComicManifestLoadFailed => '漫画清单加载失败，请稍后重试';

  @override
  String readerComicParseFailedWithReason(Object reason) {
    return '漫画解析失败：$reason';
  }

  @override
  String get readerComicParseFailed => '漫画解析失败，请在详情页重试来源';

  @override
  String readerComicPartialFailedWithReason(Object reason) {
    return '部分漫画来源解析失败：$reason';
  }

  @override
  String get readerComicPartialFailed => '部分漫画来源解析失败，请在详情页处理失败来源';

  @override
  String get readerComicEmptyManifest => '漫画内容为空或尚未生成清单';

  @override
  String get readerComicEmpty => '漫画内容为空';

  @override
  String get filesHomeLocations => '位置';

  @override
  String get filesHomeSections => '分区';

  @override
  String get filesHomePersonalSpaceHint => '我的私有文件';

  @override
  String get filesHomeAllFilesHint => '浏览全部文件与文件夹';

  @override
  String get filesHomeRecentHint => '最近上传与修改';

  @override
  String get filesHomeFavoritesHint => '收藏标记的文件';

  @override
  String get filesHomeTrashHint => '已删除的项目';

  @override
  String get errorInvalidResponse => '服务端返回的数据格式不正确';

  @override
  String get errorEmptyResponse => '服务端没有返回结果';

  @override
  String get errorOperationFailed => '操作失败';

  @override
  String commonFailureWithReason(String label, String reason) {
    return '$label：$reason';
  }

  @override
  String get errorNetworkTimeout => '请求超时，请检查网络后重试';

  @override
  String get errorNetworkError => '网络错误，请稍后重试';

  @override
  String get errorUnknown => '未知错误';

  @override
  String get errorPreferenceVersionConflict => '偏好已在其他位置更新，请刷新后重试';

  @override
  String get errorDownloadTicketInvalid => '下载链接无效，请重试';

  @override
  String get errorDownloadRangeInvalid => '服务器无法续传该文件，请重试';

  @override
  String get errorDownloadTicketChanged => '文件版本已变化，请重新下载';

  @override
  String get errorDownloadIncomplete => '下载未完成，请重试';

  @override
  String get errorDownloadSizeMismatch => '下载文件大小校验失败，请重试';

  @override
  String get errorDownloadDigestMismatch => '下载文件完整性校验失败，请重试';

  @override
  String get errorBookDownloadTimeout => '书籍下载超时，请重试';

  @override
  String get errorBookDownloadFailed => '书籍下载失败，请重试';

  @override
  String get errorNeedPassword => '请输入分享密码';

  @override
  String get errorPasswordInvalid => '密码错误';

  @override
  String get errorOldPasswordInvalid => '原密码错误';

  @override
  String get errorShareSessionInvalid => '分享会话无效';

  @override
  String get errorUnnamedFile => '未命名';

  @override
  String get errorUnnamedResource => '未命名资源';

  @override
  String get errorUploadUrlMissing => '上传地址无效';

  @override
  String get filesVersionUploadIncomplete => '新版本上传未完成';

  @override
  String get filesUploadNewVersion => '上传新版本';

  @override
  String get filesUploadNewVersionSuccess => '新版本已上传';

  @override
  String get errorSecurityScanFailed => '安全扫描未完成，文件已保留；请稍后在书库查看，或重新导入';

  @override
  String get errorOtherCategory => '其他';

  @override
  String musicBatchFailedTitles(Object titles) {
    return '失败：$titles';
  }

  @override
  String get readerPdfTitle => 'PDF 阅读';

  @override
  String get readerPdfLoadFailed => 'PDF 加载失败';

  @override
  String get readerPdfDataNotReady => 'PDF 数据未就绪';

  @override
  String readerPdfPageIndicator(Object page, Object total) {
    return '第 $page / $total 页';
  }

  @override
  String get errorServiceUnavailable => '服务暂时不可用，请稍后重试；文件仍处于安全隔离状态';

  @override
  String get errorCannotConnect => '无法连接后端服务，请确认服务已启动或网络可用';

  @override
  String get errorRequestCancelled => '请求已取消';

  @override
  String get errorBadCertificate => '后端证书校验失败，请检查服务配置';

  @override
  String errorServerCode(Object code) {
    return '服务端返回 $code 错误';
  }

  @override
  String get errorRequestFailedRetry => '请求失败，请稍后重试';

  @override
  String get errorWebPdfTooLarge => 'Web 阅读仅支持 128 MiB 以内的 PDF 文件';

  @override
  String get errorWebBookTooLarge => 'Web 阅读仅支持 32 MiB 以内的 EPUB 或 TXT 文件';

  @override
  String get errorFileNotFound => '文件不存在';

  @override
  String get errorConflict => '数据冲突，请刷新后重试';

  @override
  String get errorUnauthorized => '未登录或登录已过期';

  @override
  String get errorForbidden => '没有权限执行该操作';

  @override
  String get errorDownloadPermissionRequired => '该文件需要共享空间的下载权限';

  @override
  String get errorParamError => '请求参数不合法';

  @override
  String get errorBadRequest => '请求无法处理';

  @override
  String get errorRateLimited => '请求过于频繁，请稍后重试';

  @override
  String get errorDependencyUnavailable => '依赖服务不可用，请稍后重试';

  @override
  String get errorMediaProviderUnreachable => '无法连接元数据服务，请检查服务器网络或代理设置';

  @override
  String get errorMediaProviderAuthFailed => '元数据服务凭据无效或权限不足';

  @override
  String get errorMediaProviderRateLimited => '元数据服务请求过于频繁，请稍后重试';

  @override
  String get errorMediaProviderConfigInvalid => '元数据服务配置无效，请检查管理台配置';

  @override
  String get errorRegistrationDisabled => '当前服务器未开放注册';

  @override
  String get errorInternalError => '服务器内部错误，请稍后重试';

  @override
  String get errorTaskStatusIllegal => '任务当前状态不允许该操作';

  @override
  String get errorTaskAlreadyCompleted => '任务已完成，无法重复操作';

  @override
  String get errorTaskDependencyNotReady => '依赖任务尚未完成';

  @override
  String get errorConfigNotFound => '配置项不存在';

  @override
  String get errorConfigValueInvalid => '配置值不合法';

  @override
  String get errorFileUploadFailed => '文件上传失败，请重试';

  @override
  String get errorFileSizeExceeded => '文件大小超过限制';

  @override
  String get errorFileQuotaExceeded => '存储配额不足';

  @override
  String get errorFilePathInvalid => '文件路径不合法';

  @override
  String get errorFileObjectMissing => '文件内容缺失';

  @override
  String get errorFileSecurityRejected => '文件未通过安全扫描';

  @override
  String get errorMediaTranscodeFailed => '媒体转码失败';

  @override
  String get errorMusicRecommendationUnavailable => '推荐内容暂不可用';

  @override
  String get errorMediaFormatUnsupported => '不支持该媒体格式';

  @override
  String get errorReadingProgressInvalid => '阅读进度无效';

  @override
  String get errorChapterTextUnavailable => '章节内容不可用';

  @override
  String get errorBackdropUnsupportedFormat => '不支持该壁纸格式';

  @override
  String get errorBackdropQuotaExceeded => '壁纸配额已满';

  @override
  String get errorBackdropFileTooLarge => '壁纸文件过大';

  @override
  String get errorBackdropScanUnavailable => '安全扫描暂不可用，请稍后重试';

  @override
  String get errorBackdropMalwareDetected => '检测到恶意文件，已拒绝上传';

  @override
  String get errorBackdropScanFailed => '安全扫描未通过，已拒绝上传';

  @override
  String get errorTwoFactorInvalidCode => '验证码不正确';

  @override
  String get errorTwoFactorNotConfigured => '尚未开启两步验证';

  @override
  String get errorTwoFactorAlreadyEnabled => '两步验证已开启';

  @override
  String get filesOpListVersions => '查看版本';

  @override
  String get filesOpRestoreVersion => '恢复版本';

  @override
  String get filesOpSaveVersion => '保存新版本';

  @override
  String get filesVersionsTitle => '文件版本';

  @override
  String get filesVersionsEmpty => '暂无历史版本';

  @override
  String get filesVersionCurrent => '当前';

  @override
  String get filesVersionRestore => '恢复';

  @override
  String filesVersionRestoreConfirmTitle(Object version) {
    return '恢复到 v$version？';
  }

  @override
  String filesVersionRestoreConfirmMessage(Object name) {
    return '「$name」的当前内容将被该版本覆盖。';
  }

  @override
  String get filesVersionsRestore => '恢复';

  @override
  String get filesVersionsCurrent => '当前';

  @override
  String get filesVersionsRestored => '已恢复版本';

  @override
  String get desktopCloseDialogTitle => '关闭 OmniNest';

  @override
  String get desktopCloseDialogBody => '最小化到托盘后，程序将在后台继续运行，可随时从托盘恢复窗口。';

  @override
  String get desktopCloseDialogMinimize => '最小化到托盘';

  @override
  String get desktopCloseDialogExit => '退出程序';

  @override
  String get desktopCloseDialogRemember => '记住我的选择，下次不再询问';

  @override
  String get desktopCloseBehaviorTitle => '关闭窗口行为';

  @override
  String get desktopCloseBehaviorAsk => '每次询问';

  @override
  String get desktopCloseBehaviorExit => '直接退出';

  @override
  String get trayShowMainWindow => '显示主窗口';

  @override
  String get trayQuit => '退出';

  @override
  String get serverSetupTitle => '连接你的 OmniNest';

  @override
  String get serverSetupMobileTitle => '找到你的服务器';

  @override
  String get serverSetupMobileSubtitle => '把这台设备指向保存你媒体的那台机器。';

  @override
  String get serverSetupMobileAdvanced => '高级 · WebSocket 与网页地址';

  @override
  String get serverSetupMobileFooter => '先检查可达性，然后进入初始化';

  @override
  String get serverSetupSubtitle => '输入自托管服务器地址，首次安装将从这里开始';

  @override
  String get serverSetupAddressLabel => '服务器地址';

  @override
  String get serverSetupAddressHint =>
      '例如 192.168.1.10:8080 或 https://nest.example.com';

  @override
  String get serverSetupAdvanced => '高级选项';

  @override
  String get serverSetupWsLabel => '实时连接地址（可选）';

  @override
  String get serverSetupWsHint => '默认由服务器地址推导';

  @override
  String get serverSetupWebLabel => '分享页地址（可选）';

  @override
  String get serverSetupWebHint => '默认由服务器地址推导';

  @override
  String get serverSetupConnect => '连接';

  @override
  String get serverSetupConnecting => '正在连接…';

  @override
  String serverSetupWillConnect(String url) {
    return '将连接：$url';
  }

  @override
  String get serverSetupHttpWarning => '当前为明文 HTTP 连接，公网环境建议使用 HTTPS';

  @override
  String get serverSetupErrorInvalid => '地址无法解析，请检查后重试';

  @override
  String get serverSetupErrorHttpsOnly => '此构建仅允许 HTTPS 服务器地址';

  @override
  String get serverSetupErrorUnreachable => '无法连接到服务器，请确认地址与网络';

  @override
  String get serverSetupErrorTimeout => '连接超时，请确认服务器可达后重试';

  @override
  String get serverSetupErrorNotOmniNest => '目标不是 OmniNest 服务器';

  @override
  String get serverSetupErrorRejected => '服务器返回异常状态，请确认地址是否正确';

  @override
  String get profileSectionServer => '服务器配置 (Server)';

  @override
  String get serverPanelCurrent => '当前服务器';

  @override
  String get serverPanelBadgeCustom => '自定义';

  @override
  String get serverPanelBadgePreset => '预置（未修改）';

  @override
  String get serverPanelBadgeUnconfigured => '未配置';

  @override
  String get serverPanelChange => '更改服务器';

  @override
  String get serverPanelChangeTitle => '更改服务器？';

  @override
  String get serverPanelChangeBody => '将退出当前账号并清除本机会话，随后重新输入服务器地址。';

  @override
  String get serverPanelChangeConfirm => '退出并更改';

  @override
  String get serverPanelChangeCancel => '取消';

  @override
  String get adminAuditActionConfigUpdate => '配置更新';

  @override
  String get adminAuditActionExternalStorageCreate => '外部存储创建';

  @override
  String get adminAuditActionExternalStorageStatusUpdate => '外部存储状态更新';

  @override
  String get adminAuditActionExternalStorageDelete => '外部存储删除';

  @override
  String get adminAuditActionQuotaUpdate => '配额更新';

  @override
  String get adminAuditActionRolePermissionsUpdate => '角色权限更新';

  @override
  String get adminAuditActionTaskRetry => '任务重试';

  @override
  String get adminAuditActionUserCreate => '用户创建';

  @override
  String get adminAuditActionUserRolesUpdate => '用户角色更新';

  @override
  String get adminAuditActionUserRoleUpdate => '用户角色调整';

  @override
  String get adminAuditActionUserStatusUpdate => '用户状态更新';

  @override
  String get adminAuditActionUserDelete => '用户删除';

  @override
  String get adminAuditActionSessionRevoke => '会话吊销';

  @override
  String get adminAuditActionSessionCleanup => '会话清理';

  @override
  String get adminAuditActionAuditLogCleanup => '审计日志清理';

  @override
  String get adminAuditActionLoginAuditCleanup => '登录日志清理';

  @override
  String get adminAuditActionUnknown => '系统操作';

  @override
  String get adminAuditDetailTitle => '操作审计详情';

  @override
  String get adminAuditFieldAction => '操作行为';

  @override
  String get adminAuditFieldTime => '触发时间';

  @override
  String get adminAuditFieldActor => '操作账号';

  @override
  String get adminAuditFieldIp => '客户端 IP';

  @override
  String get adminAuditChangeSnapshot => '变更快照比对';

  @override
  String get adminAuditOldValue => '旧值';

  @override
  String get adminAuditNewValue => '新值';

  @override
  String get adminAuditPayload => '原始负载';

  @override
  String get adminAuditPayloadEmpty => '该记录没有扩展负载。';

  @override
  String get adminCleanupTarget => '目标类型';

  @override
  String get adminCleanupRetention => '保留期';

  @override
  String get adminCleanupPreviewCount => '预估清理';

  @override
  String get adminCleanupPhysicalWarning => '保留期之外的记录将被物理删除，不可恢复。';

  @override
  String get adminCleanupExportHint => '建议清理前先将当前页导出 CSV 留存。';

  @override
  String get adminCleanupSessionsHint => '仅清理过期与已吊销会话，在线会话不受影响。';

  @override
  String get adminCleanupTargetSessions => '过期与已吊销会话';

  @override
  String get adminTaskDetailTitle => '任务详情';

  @override
  String get adminTaskFieldHandler => '处理器';

  @override
  String get adminTaskFieldQueue => '队列';

  @override
  String get adminTaskFieldRetryCount => '重试轮次';

  @override
  String get adminTaskCancel => '取消任务';

  @override
  String get adminTaskCancelConfirmTitle => '确认取消任务';

  @override
  String get adminTaskCancelConfirmMessage => '任务将在执行前停止，且无法恢复。';

  @override
  String get adminTaskDiscard => '丢弃';

  @override
  String get adminTaskDiscardTitle => '丢弃死信任务';

  @override
  String get adminTaskDiscardMessage => '丢弃后任务进入终态，不可再重试。';

  @override
  String get adminTaskStatusDiscarded => '已丢弃';

  @override
  String get adminTaskStatusRetryWait => '等待重试';

  @override
  String get adminMetricQueuedReady => '排队 / 就绪';

  @override
  String get adminMetricDlq => '死信';

  @override
  String get adminSessionMetricRevoked => '已吊销';

  @override
  String get adminSessionClientMix => '客户端分布';

  @override
  String get adminSessionPlatformWeb => 'Web';

  @override
  String get adminSessionPlatformPc => 'PC';

  @override
  String get adminSessionPlatformMobile => '移动端';

  @override
  String notificationUnreadCount(Object count) {
    return '$count 未读';
  }

  @override
  String notificationFilterAll(Object count) {
    return '全部通知 ($count)';
  }

  @override
  String notificationFilterUnread(Object count) {
    return '未读消息 ($count)';
  }

  @override
  String get notificationFilterAllTooltip => '查看全部通知';

  @override
  String get notificationFilterUnreadTooltip => '仅查看未读通知';

  @override
  String notificationTotalSummary(Object count) {
    return '共 $count 条通知';
  }

  @override
  String get notificationPrevPage => '上一页';

  @override
  String get notificationNextPage => '下一页';

  @override
  String get moduleMusicTitle => '音乐';

  @override
  String get modulePhotosTitle => '照片';

  @override
  String get moduleMoviesTitle => '影视';

  @override
  String musicModuleSubtitle(Object trackCount, Object albumCount) {
    return '$trackCount 首曲目 · $albumCount 张专辑';
  }

  @override
  String photosModuleSubtitle(Object photoCount, Object albumCount) {
    return '$photoCount 张照片 · $albumCount 个相册';
  }

  @override
  String moviesModuleSubtitle(Object titleCount, Object continueCount) {
    return '$titleCount 部影片 · $continueCount 部在看';
  }

  @override
  String get notificationGroupToday => '今天';

  @override
  String get notificationGroupYesterday => '昨天';

  @override
  String get notificationGroupEarlier => '更早';

  @override
  String get notificationSubtitleAllRead => '暂无未读';

  @override
  String get notificationDeleteConfirmMessage => '删除这条通知？删除后不可恢复。';

  @override
  String get profileHeaderAccount => '账户资料与凭据';

  @override
  String get profileHeaderAppearance => '外观个性化';

  @override
  String get profileHeaderNotifications => '通知偏好';

  @override
  String get profileHeaderSecurity => '安全与会话';

  @override
  String get profileHeaderServer => '服务器配置';

  @override
  String get profileHeaderAbout => '关于系统';

  @override
  String get profileSectionAccountSubtitle => '管理个人基础信息、头像与账户状态。';

  @override
  String get profileSectionAppearanceSubtitle => '调整主题、语言、字号与本地壁纸。';

  @override
  String get profileSectionNotificationsSubtitle => '配置站内通知类型与前台提示行为。';

  @override
  String get profileSectionSecuritySubtitle => '管理登录密码、双因子认证与活跃登录会话。';

  @override
  String get profileSectionServerSubtitle => '查看与更换当前连接的服务器。';

  @override
  String get profileSectionAboutSubtitle => '查看系统版本与更新。';

  @override
  String get profileGeneralInfoTitle => '基本信息 (General Information)';

  @override
  String get profileDisplayNameLabel => '显示昵称';

  @override
  String get profileAvatarHint => '支持 JPG/PNG/WebP，最大 5MB';

  @override
  String get profileRoleLabel => '角色';

  @override
  String get profilePasswordRowTitle => '登录密码';

  @override
  String get profileCredentialsTitle => '安全凭证 (Credentials & 2FA)';

  @override
  String get profileTwoFactorManageAction => '管理 2FA';

  @override
  String get profileActiveSessionsTitle => '活跃登录会话 (Active Sessions)';

  @override
  String get profileSessionDeviceColumn => '设备 / 浏览器';

  @override
  String get profileSessionIpColumn => 'IP 地址';

  @override
  String get profileSessionLoginTimeColumn => '登录时间';

  @override
  String get profileSessionExpiresColumn => '有效期';

  @override
  String get profileSessionLastActiveColumn => '最后活跃';

  @override
  String get profileSessionStatusColumn => '状态';

  @override
  String get profileSessionActionColumn => '操作';

  @override
  String get profileSessionCurrent => '当前会话';

  @override
  String get notificationActionViewFiles => '查看文件';

  @override
  String get notificationActionOpenMedia => '进入媒体中心';

  @override
  String get notificationActionManageSessions => '立即管理会话';

  @override
  String get notificationActionViewShares => '查看分享';

  @override
  String get profileUpdateFailed => '资料保存失败';

  @override
  String get profileUpdateSuccess => '资料已更新';

  @override
  String get notificationCenterTitle => '通知 (Notifications)';

  @override
  String get profileBreadcrumbTitle => '个人设置 (Profile & Settings)';

  @override
  String get videoAutoImportStatusUnknown => '导入结果暂时无法确认，稍后可在通知与任务中心查看';

  @override
  String get readerAnnotationSaveFailed => '批注保存失败，请重试';

  @override
  String get readerAnnotationDeleteFailed => '批注删除失败，请重试';

  @override
  String get musicFavoriteToggleFailed => '收藏操作失败，请重试';

  @override
  String get readerImportCandidatesLoadFailed => '导入候选加载失败';

  @override
  String syncReplayPendingWarning(Object count) {
    return '有 $count 项离线操作暂未同步，恢复联网后将自动重试';
  }

  @override
  String get commonRetry => '重试';

  @override
  String get profileEditProfile => '编辑资料';

  @override
  String get profileEditProfileTitle => '编辑个人资料';

  @override
  String profileSessionLoginAt(Object time) {
    return '登录于 $time';
  }

  @override
  String get profileDisplayNameInvalid => '显示昵称长度须为 1-120 个字符';

  @override
  String get profileEmailInvalid => '邮箱格式不正确';

  @override
  String profileSessionExpiresAt(Object time) {
    return '有效期至 $time';
  }

  @override
  String get notificationTypeMediaImportCompleted => '媒体导入完成';

  @override
  String get notificationTypeMediaImportCompletedDesc => '上传文件已自动导入媒体库';

  @override
  String get notificationTypeMediaImportFailed => '媒体导入失败';

  @override
  String get notificationTypeMediaImportFailedDesc => '上传文件自动导入未完成';

  @override
  String get notificationMediaImportCompleted => '媒体已自动导入媒体库';

  @override
  String notificationMediaImportCompletedWithName(Object fileName) {
    return '文件 $fileName 已自动导入媒体库';
  }

  @override
  String get notificationMediaImportFailed => '媒体自动导入失败，请检查文件后重新上传或手动导入';

  @override
  String notificationMediaImportFailedWithName(Object fileName) {
    return '文件 $fileName 自动导入失败，请检查文件后重新上传或手动导入';
  }

  @override
  String get favoriteAdded => '已收藏';

  @override
  String get favoriteRemoved => '已取消收藏';

  @override
  String get mobileNavLibrary => '媒体库';

  @override
  String get mobileSpaceLibrarySubtitle => '你的媒体，都在这里';

  @override
  String get mobileSpaceReaderSubtitle => '更安静的空间';

  @override
  String get mobileSpaceFilesSubtitle => '你的数字工作区';

  @override
  String get toolsEntryLabel => '工作区工具';

  @override
  String get toolsEntrySub => '低频管理入口';

  @override
  String get toolsTitle => '工作区工具';

  @override
  String get toolsSubtitle => '模块内没有一级入口的页面，都收在这里';

  @override
  String get toolsIntroEyebrow => '补充清单';

  @override
  String get toolsIntroTitle => '不常用的入口，收在一处。';

  @override
  String get toolsIntroBody => '在不离开这套界面语言的前提下，管理文件、影视、音乐与这台服务器。';

  @override
  String get toolsGroupFiles => '文件';

  @override
  String get toolsGroupMedia => '影视与音乐';

  @override
  String get toolsGroupPhotosReader => '相册与阅读';

  @override
  String get toolsVideoCollectionsDetail => '自定义与自动生成的合集';

  @override
  String get toolsMusicScanDetail => '来源、扫描与匹配';

  @override
  String get toolsScraperDetail => '已匹配、待处理与失败';

  @override
  String get accountSheetTitle => '账户';

  @override
  String get accountEntryNotifications => '通知中心';

  @override
  String get accountEntryDevices => '设备与会话';

  @override
  String get accountEntryEnvironment => '背景库';

  @override
  String get accountEntrySettings => '设置';

  @override
  String get accountManageAccount => '管理账户';

  @override
  String get accountStatusHealthy => 'OmniNest 运行正常';

  @override
  String get accountStatusOffline => 'OmniNest 当前离线';

  @override
  String get librarySegmentAll => '全部';

  @override
  String get libraryBannerEyebrow => '最近相册';

  @override
  String libraryBannerPhotoCount(int count) {
    return '$count 张照片';
  }

  @override
  String get libraryOpenAlbum => '查看相册';

  @override
  String get libraryRecentPhotosTitle => '最新照片';

  @override
  String get libraryJustInEyebrow => '刚刚上新';

  @override
  String get libraryCollectionEyebrow => '你的收藏';

  @override
  String get librarySectionFavorites => '收藏的照片';

  @override
  String get libraryNoFavorites => '还没有收藏照片';

  @override
  String libraryPhotosMore(int count) {
    return '+$count';
  }

  @override
  String get libraryPickUpEyebrow => '从上次中断处继续';

  @override
  String get libraryContinueEyebrow => '继续';

  @override
  String get libraryContinueWatchingTitle => '继续观看';

  @override
  String get libraryNoMovies => '还没有可看的影片';

  @override
  String libraryMinutesLeft(int minutes) {
    return '剩 $minutes 分钟';
  }

  @override
  String get libraryMadeForNowEyebrow => '为此刻而选';

  @override
  String get libraryRecentListeningTitle => '最近聆听';

  @override
  String get libraryEveningListeningTitle => '夜间聆听';

  @override
  String get libraryNoMusic => '曲库还没有内容';

  @override
  String get searchMobilePlaceholder => '搜索一切';

  @override
  String get searchScopesTitle => '跨 OmniNest 搜索';

  @override
  String get searchRecentQueries => '最近搜索';

  @override
  String get searchLoadFailed => '搜索暂时不可用';

  @override
  String get searchCommandHome => '前往首页';

  @override
  String get searchCommandLibrary => '前往媒体库';

  @override
  String get searchCommandReader => '前往阅读';

  @override
  String get searchCommandFiles => '前往文件';

  @override
  String get searchCommandPhotos => '打开照片';

  @override
  String get searchCommandMovies => '打开影视';

  @override
  String get searchCommandMusic => '打开音乐';

  @override
  String get spatialFocusEyebrow => '继续上次的内容';

  @override
  String get spatialNowPlaying => '正在播放';

  @override
  String get spatialResume => '继续';

  @override
  String get spatialPlay => '播放';

  @override
  String get spatialRecentlyEyebrow => '最近';

  @override
  String get spatialRecentlyTitle => '最近动态';

  @override
  String get spatialActionFind => '查找任何内容';

  @override
  String get spatialActionAddMedia => '添加媒体';

  @override
  String get spatialViewLibrary => '进入媒体库';

  @override
  String spatialFocusReadingSub(String chapter, int percent) {
    return '第 $chapter 章 · $percent%';
  }

  @override
  String spatialFocusWatchingSub(int percent) {
    return '已看 $percent%';
  }

  @override
  String get spatialRecentPhotos => '新照片';

  @override
  String get spatialRecentFiles => '最近文件';

  @override
  String get readerSpaceContinueEyebrow => '继续阅读';

  @override
  String get readerSpaceInsightEyebrow => '本周';

  @override
  String get readerInsightFocus => '阅读动态';

  @override
  String readerInsightInProgressCount(int count) {
    return '$count 在读';
  }

  @override
  String readerInsightFinishedCount(int count) {
    return '$count 已读完';
  }

  @override
  String readerInsightStreak(int count) {
    return '连续阅读 $count 天';
  }

  @override
  String readerInsightBooksFinished(int count) {
    return '累计读完 $count 本';
  }

  @override
  String get readerReadNextEyebrow => '你的书架';

  @override
  String get readerReadNextTitle => '接下来读';

  @override
  String get readerSpaceFreshEyebrow => '刚刚导入';

  @override
  String get readerSpaceFreshTitle => '新入库';

  @override
  String get readerSpaceRecentEyebrow => '接着上次继续';

  @override
  String get readerSpaceLibraryEyebrow => '全部藏书';

  @override
  String get readerSpaceRecentEmpty => '打开过的书籍会显示在这里。';

  @override
  String get readerSpaceAllBooks => '全部书目';

  @override
  String filesStorageQuotaLine(String used, String total) {
    return '已用 $used，共 $total';
  }

  @override
  String get spatialFocusMorning => '继续你的早晨';

  @override
  String get spatialFocusAfternoon => '继续你的午后';

  @override
  String get spatialFocusEvening => '继续你的夜晚';

  @override
  String spatialPlayingFrom(String source) {
    return '正在播放 $source';
  }

  @override
  String get filesHomeTabMyFiles => '我的文件';

  @override
  String get filesViewList => '列表视图';

  @override
  String get filesViewGrid => '网格视图';

  @override
  String weatherSheetLocationEyebrow(String city) {
    return '$city · 本地天气';
  }

  @override
  String weatherSheetHourRange(int count, int low, int high) {
    return '未来 $count 小时 $low° 到 $high°。';
  }

  @override
  String get weatherHumidityDry => '干燥';

  @override
  String get weatherHumidityComfortable => '舒适';

  @override
  String get weatherHumidityHumid => '潮湿';

  @override
  String get weatherHourNow => '现在';

  @override
  String get weatherMetricWind => '风力';

  @override
  String get weatherMetricHumidity => '湿度';

  @override
  String get weatherMetricAirQuality => '空气质量';

  @override
  String get weatherMetricSunset => '日落';

  @override
  String weatherSunsetIn(int minutes) {
    return '$minutes 分钟后';
  }

  @override
  String get weatherForecastTitle => '未来三天';

  @override
  String get weatherSettingsAction => '视觉环境';

  @override
  String get weatherDayTomorrow => '明天';

  @override
  String get weatherSheetEnvironmentNote => '视觉环境正跟随本地光线与天气。';

  @override
  String get bookDetailInLibrary => '在你的书库';

  @override
  String get bookDetailHeader => '书籍详情';

  @override
  String get readerDetailActionMetadataDesc => '标题、作者、封面与简介';

  @override
  String get readerDetailActionReparseDesc => '重解封面、元数据与章节';

  @override
  String bookDetailMeta(String type, int year) {
    return '$type · $year 年添加';
  }

  @override
  String get bookDetailContinue => '继续阅读';

  @override
  String get bookDetailStart => '开始阅读';

  @override
  String get bookDetailMetadata => '编辑元数据';

  @override
  String get bookDetailProgressLabel => '阅读进度';

  @override
  String bookDetailLastOpened(String date) {
    return '最近打开 $date';
  }

  @override
  String get bookDetailAbout => '关于本书';

  @override
  String get bookDetailShowMore => '展开更多';

  @override
  String get bookDetailShowLess => '收起';

  @override
  String get bookDetailContents => '目录';

  @override
  String get bookDetailChapters => '章节';

  @override
  String get readerComicVolumesAndPages => '卷与页面';

  @override
  String readerSeriesVolumeCount(int count) {
    return '$count 卷';
  }

  @override
  String bookDetailChapterCount(int count) {
    return '共 $count 章';
  }

  @override
  String bookDetailChapterPages(int count) {
    return '$count 页';
  }

  @override
  String get accountStatusSyncNote => '刚刚同步完成';

  @override
  String get accountStatusOfflineNote => '网络恢复后自动重连';

  @override
  String accountEntryNotificationsSub(int count) {
    return '$count 条新动态';
  }

  @override
  String get accountEntryNotificationsNone => '暂无新动态';

  @override
  String accountEntryDevicesSub(int count) {
    return '$count 台设备在线';
  }

  @override
  String get accountEntryEnvironmentDefault => '默认环境';

  @override
  String get accountEntrySettingsSub => '外观、隐私、存储';

  @override
  String get libraryEmptyPhotosTitle => '还没有照片';

  @override
  String get libraryEmptyPhotosMessage => '导入或上传后，你的瞬间会出现在这里。';

  @override
  String get libraryEmptyFavoritesTitle => '还没有收藏';

  @override
  String get libraryEmptyFavoritesMessage => '长按任意照片即可加入收藏。';

  @override
  String get libraryEmptyMoviesTitle => '还没有可看的影片';

  @override
  String get libraryEmptyMoviesMessage => '登记媒体库来源并扫描，即可组建你的影院。';

  @override
  String get libraryEmptyMusicTitle => '曲库还没有内容';

  @override
  String get libraryEmptyMusicMessage => '导入音乐后就会在这里出现。';

  @override
  String get searchEmptyTitle => '暂无匹配结果';

  @override
  String get searchEmptyMessage => '换个更宽泛的关键词，跨 OmniNest 再找一次。';

  @override
  String filesPaginationTotal(Object count) {
    return '共 $count 项';
  }

  @override
  String filesLoadMore(Object loaded, Object total) {
    return '加载更多';
  }

  @override
  String get filesPaginationEnd => '已到底部';

  @override
  String get filesLoadMoreAction => '加载更多';

  @override
  String get readerContinueChapter => '继续';

  @override
  String get libraryEmptyBooksTitle => '书库还没有书目';

  @override
  String get libraryEmptyBooksMessage => '导入 EPUB 或漫画，填满你的书架。';

  @override
  String get readerRecentTitle => '最近阅读';

  @override
  String get readerNotesEyebrow => '最近笔记';

  @override
  String get readerNotesTitle => '值得重温的想法';

  @override
  String get weatherSheetLocalFallback => '本地天气';

  @override
  String get weatherStatusDisabled => '天气服务未启用，请联系管理员在配置中心开启';

  @override
  String get weatherSettingsTitle => '天气';

  @override
  String get weatherSettingsSubtitle => '设置本地天气城市，或使用此设备的位置。';

  @override
  String get weatherSettingsLocation => '偏好城市';

  @override
  String get weatherSettingsLocationHint => '城市或地区名称';

  @override
  String get weatherSettingsSaveLocation => '保存位置';

  @override
  String get weatherSettingsUseDevice => '使用设备位置';

  @override
  String get weatherSettingsSaved => '天气位置已保存';

  @override
  String get weatherSettingsCurrentConditions => '当前天气';

  @override
  String get weatherSettingsLoading => '正在加载天气…';

  @override
  String get weatherStatusLocationMissing => '未找到对应城市位置，请在偏好设置中修改';

  @override
  String get weatherStatusUpstreamFailed => '天气数据请求失败，请稍后重试';

  @override
  String get weatherStatusRetry => '立即重试';

  @override
  String weatherSheetFeelsLike(int temp) {
    return '体感 $temp°';
  }

  @override
  String get musicNowPlayingMoreActions => '更多操作';

  @override
  String get musicSourceSyncError => '平台同步异常，本地曲库仍可播放。';

  @override
  String get musicImmersiveEyebrow => '音乐 · 沉浸';

  @override
  String get musicNowPlayingEyebrow => '正在播放';

  @override
  String get musicLiveLyrics => '实时歌词';

  @override
  String get musicFullLyrics => '完整歌词';

  @override
  String get spatialStartListening => '还没有正在播放的内容';

  @override
  String get spatialStartTitle => '开始聆听';

  @override
  String get spatialStartSubtitle => '从上次的地方继续，或开始一段新的';

  @override
  String searchResultCount(int count) {
    return '共 $count 条结果';
  }

  @override
  String get desktopToggleSidebar => '切换侧栏';

  @override
  String get desktopBack => '后退';

  @override
  String get desktopForward => '前进';

  @override
  String get desktopSearchPill => '搜索媒体库、文件，或执行命令';

  @override
  String get desktopToggleTheme => '切换主题';

  @override
  String get desktopBackgroundTasks => '后台任务';

  @override
  String get desktopNotifications => '通知';

  @override
  String get desktopDetailsPanel => '详情面板';

  @override
  String get desktopAccount => '账户';

  @override
  String get desktopMinimize => '最小化';

  @override
  String get desktopMaximize => '最大化';

  @override
  String get desktopRestoreWindow => '还原';

  @override
  String get desktopCloseWindow => '关闭';

  @override
  String get desktopRoleOwner => '所有者';

  @override
  String get desktopRoleAdmin => '管理员';

  @override
  String get desktopRoleMember => '成员';

  @override
  String get desktopNavHome => '首页';

  @override
  String get desktopNavMovies => '影视';

  @override
  String get desktopNavPhotos => '照片';

  @override
  String get desktopNavMusic => '音乐';

  @override
  String get desktopNavReader => '阅读';

  @override
  String get desktopNavFiles => '文件';

  @override
  String get desktopNavAdmin => '管理';

  @override
  String get desktopNavSettings => '设置';

  @override
  String get desktopPinned => '固定';

  @override
  String get desktopPinnedEveningDrift => '暮色漂流';

  @override
  String get desktopPinnedGoldenHour => '黄金时刻';

  @override
  String get desktopPinnedContinue => '继续观看';

  @override
  String get desktopPinnedFavorites => '我的收藏';

  @override
  String get desktopPinnedRecent => '最近添加';

  @override
  String get desktopStorage => '存储';

  @override
  String get desktopStorageCloudTitle => 'OmniCloud';

  @override
  String desktopStorageUsage(String used, String total) {
    return '$used / $total';
  }

  @override
  String desktopStorageUnlimited(String used) {
    return '已用 $used · 无配额';
  }

  @override
  String get desktopStorageNoQuota => '无配额';

  @override
  String get desktopStorageVideo => '视频';

  @override
  String get desktopStoragePhotos => '照片';

  @override
  String get desktopStorageMusic => '音乐';

  @override
  String get desktopStorageDocuments => '文档';

  @override
  String get desktopStorageFindDuplicates => '查找重复文件';

  @override
  String get desktopStorageDuplicatesUnavailable => '当前版本暂不支持重复文件扫描。';

  @override
  String desktopStorageDuplicateScanFound(String size) {
    return '重复文件可释放 $size';
  }

  @override
  String get desktopStorageDuplicateScanNone => '没有发现重复文件。';

  @override
  String get desktopStorageDuplicateScanNonePartial => '在已验证摘要的文件中没有发现重复项。';

  @override
  String desktopStorageDuplicateScanSkipped(String count) {
    return '$count 个文件缺少已验证的内容摘要，未参与扫描。';
  }

  @override
  String get desktopStorageNoBreakdown => '暂无文件类别统计。';

  @override
  String get desktopOfflineBar => '当前离线。播放进度与阅读位置会先存本地，恢复连接后自动同步。';

  @override
  String get desktopDockDetails => '详情';

  @override
  String get desktopDockQueue => '队列';

  @override
  String get desktopDockEmpty => '选择影片、曲目或文件，详情会显示在这里。';

  @override
  String get desktopDockNowPlaying => '正在播放';

  @override
  String get desktopDockClear => '清空';

  @override
  String get desktopDockQueueEmpty => '队列为空。';

  @override
  String get desktopDockQueueClearConfirm => '确定清空当前播放队列？';

  @override
  String get desktopClosePanel => '关闭面板';

  @override
  String get desktopCast => '演职人员';

  @override
  String get desktopFileSection => '文件';

  @override
  String get desktopPlayNext => '下一首播放';

  @override
  String get desktopAddToQueue => '加入队列';

  @override
  String get desktopStartReading => '开始阅读';

  @override
  String get desktopWatchlist => '想看';

  @override
  String get desktopPlay => '播放';

  @override
  String get desktopPause => '暂停';

  @override
  String get desktopPrevious => '上一首';

  @override
  String get desktopNext => '下一首';

  @override
  String get desktopFavorite => '收藏';

  @override
  String get desktopMute => '静音';

  @override
  String get desktopVolume => '音量';

  @override
  String get desktopOpenNowPlaying => '打开播放详情';

  @override
  String get desktopExpand => '展开';

  @override
  String get desktopPlayInOrder => '顺序播放';

  @override
  String get desktopShuffle => '随机播放';

  @override
  String get desktopRepeatAll => '列表循环';

  @override
  String get desktopRepeatOne => '单曲循环';

  @override
  String get desktopClickToSwitch => '点击切换';

  @override
  String get desktopNothingPlaying => '尚未播放';

  @override
  String get desktopNothingPlayingHint => '到音乐模块挑一首开始播放。';

  @override
  String get desktopMarkAllRead => '全部标为已读';

  @override
  String desktopUnreadSummary(int n) {
    return '$n 条未读';
  }

  @override
  String get desktopFilterAll => '全部';

  @override
  String get desktopFilterUnread => '未读';

  @override
  String get desktopGroupToday => '今天';

  @override
  String get desktopGroupEarlier => '更早';

  @override
  String get desktopNothingUnread => '没有未读通知，安静挺好。';

  @override
  String get desktopNotificationSettings => '选择要接收的通知类型';

  @override
  String get desktopClearAll => '全部清除';

  @override
  String get desktopAllTasks => '全部任务';

  @override
  String desktopTasksSummary(int active, int failed) {
    return '$active 个进行中 · $failed 个失败';
  }

  @override
  String get desktopNothingRunning => '当前没有任务。';

  @override
  String get desktopRetry => '重试';

  @override
  String get desktopKeyboardShortcuts => '键盘快捷键';

  @override
  String get desktopBackdropLibrary => '背景库';

  @override
  String get desktopSecuritySessions => '安全与会话';

  @override
  String get desktopAdminConsole => '管理控制台';

  @override
  String get desktopSignOut => '退出登录';

  @override
  String get desktopReference => '参考';

  @override
  String get desktopTaskStatusRunning => '进行中';

  @override
  String get desktopTaskStatusQueued => '排队中';

  @override
  String get desktopTaskStatusPending => '等待中';

  @override
  String get desktopTaskStatusCompleted => '已完成';

  @override
  String get desktopTaskStatusFailed => '失败';

  @override
  String get desktopTaskStatusCancelled => '已取消';

  @override
  String get desktopCommandPalette => '命令面板';

  @override
  String get desktopPaletteHint => '搜索或输入命令…';

  @override
  String get desktopSearchScope => '搜索范围';

  @override
  String get desktopScopeAll => '全部';

  @override
  String get desktopScopeMovies => '影视';

  @override
  String get desktopScopePhotos => '照片';

  @override
  String get desktopScopeMusic => '音乐';

  @override
  String get desktopScopeFiles => '文件';

  @override
  String get desktopScopeReader => '阅读';

  @override
  String get desktopGroupGoTo => '前往';

  @override
  String get desktopGroupActions => '操作';

  @override
  String desktopPaletteEmpty(String query) {
    return '没有匹配「$query」的结果';
  }

  @override
  String get desktopPaletteIdleEmpty => '这个范围里还没有内容。';

  @override
  String get desktopSearchEverything => '搜索全部内容';

  @override
  String get desktopPaletteNavigate => '移动';

  @override
  String get desktopPaletteOpen => '打开';

  @override
  String get desktopPaletteClose => '关闭';

  @override
  String get desktopActionToggleSidebar => '切换侧栏';

  @override
  String get desktopActionToggleDetails => '切换详情面板';

  @override
  String get desktopActionSwitchToLight => '切换到浅色主题';

  @override
  String get desktopActionSwitchToDark => '切换到深色主题';

  @override
  String get desktopActionOpenAppearance => '外观设置';

  @override
  String get desktopActionPlaybackToggle => '播放 / 暂停';

  @override
  String get desktopActionNextTrack => '下一首';

  @override
  String get desktopActionOpenNowPlaying => '打开播放详情';

  @override
  String get desktopActionShortcuts => '键盘快捷键';

  @override
  String get desktopActionSignOut => '退出登录';

  @override
  String get desktopShortcutsNavigation => '导航';

  @override
  String get desktopShortcutsInterface => '界面';

  @override
  String get desktopShortcutsPlayback => '播放';

  @override
  String get desktopShortcutsFiles => '文件';

  @override
  String get desktopShortcutPalette => '命令面板';

  @override
  String get desktopShortcutGoTo => '跳转到首页 … 文件';

  @override
  String get desktopShortcutSettings => '设置';

  @override
  String get desktopShortcutBackForward => '后退 / 前进';

  @override
  String get desktopShortcutSidebar => '切换侧栏';

  @override
  String get desktopShortcutDetails => '切换详情面板';

  @override
  String get desktopShortcutThisSheet => '打开本表';

  @override
  String get desktopShortcutCloseOverlay => '关闭浮层';

  @override
  String get desktopShortcutPlayPause => '播放 / 暂停';

  @override
  String get desktopShortcutNextPrev => '下一首 / 上一首';

  @override
  String get desktopShortcutFullscreen => '全屏';

  @override
  String get desktopShortcutSelectAll => '全选';

  @override
  String get desktopShortcutRename => '重命名';

  @override
  String get desktopShortcutDelete => '移入回收站';

  @override
  String get desktopShortcutOpenItem => '打开';

  @override
  String get desktopGreetingMorning => '早上好';

  @override
  String get desktopGreetingAfternoon => '下午好';

  @override
  String get desktopGreetingEvening => '晚上好';

  @override
  String get desktopGreetingNight => '还没睡';

  @override
  String desktopGreeting(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String desktopHomeLeadResume(int count, String title) {
    return '媒体库里有 $count 项内容，《$title》可以接着看。';
  }

  @override
  String desktopHomeLeadQuiet(int count) {
    return '媒体库里有 $count 项内容，一切安静有序。';
  }

  @override
  String desktopResumeTitle(String title) {
    return '继续播放 $title';
  }

  @override
  String desktopHeroResumeMeta(int percent) {
    return '继续观看 · 还剩 $percent%';
  }

  @override
  String desktopHeroPlayMeta(String artist) {
    return '播放 · $artist';
  }

  @override
  String get desktopStartListening => '开始聆听';

  @override
  String get desktopStatLibrary => '媒体库';

  @override
  String get desktopStatListening => '聆听';

  @override
  String get desktopStatReading => '连续阅读';

  @override
  String get desktopStatDays => '天';

  @override
  String desktopStatLongestStreakCaption(int days) {
    return '最长：$days天';
  }

  @override
  String get desktopStatStorage => '存储';

  @override
  String desktopStatItems(int n) {
    return '$n 项';
  }

  @override
  String get desktopStatThisWeek => '本周';

  @override
  String desktopStatInProgress(int n) {
    return '$n 本在读';
  }

  @override
  String desktopStatOfTotal(String total) {
    return '共 $total';
  }

  @override
  String get desktopStatNoQuota => '无配额';

  @override
  String get desktopContinueWatching => '继续观看';

  @override
  String get desktopAllMovies => '全部影视';

  @override
  String get desktopEveningListening => '为此刻准备';

  @override
  String get desktopOpenMusic => '打开音乐';

  @override
  String get desktopCurrentlyReading => '正在阅读';

  @override
  String get desktopOpenReader => '阅读';

  @override
  String get desktopRecentPhotos => '最近照片';

  @override
  String get desktopOpenPhotos => '打开照片';

  @override
  String get desktopRecentFiles => '最近文件';

  @override
  String get desktopOpenFiles => '打开文件';

  @override
  String get desktopActivity => '动态';

  @override
  String get desktopFreshArrivals => '最新加入';

  @override
  String get desktopPickUpWhereYouLeft => '接着上次继续';

  @override
  String get desktopBooksEyebrow => '图书';

  @override
  String get desktopContinue => '继续';

  @override
  String desktopProgressPercent(int n) {
    return '$n%';
  }

  @override
  String desktopPercentLeft(int n) {
    return '剩余 $n%';
  }

  @override
  String desktopChapterLabel(String title) {
    return '章节 · $title';
  }

  @override
  String get desktopHomeEmptyContinue => '还没有观看记录，去影视模块开始吧。';

  @override
  String get desktopHomeEmptyPhotos => '还没有照片。';

  @override
  String get desktopHomeEmptyFiles => '最近没有文件。';

  @override
  String get desktopHomeEmptyActivity => '最近没有动态。';

  @override
  String get desktopHomeEmptyMusic => '还没有曲目，先扫描音乐库。';

  @override
  String get desktopHomeEmptyBook => '书架还是空的。';

  @override
  String get desktopWeatherUnavailable => '天气不可用';

  @override
  String get desktopWeatherReading => '正在读取天空…';

  @override
  String get desktopWeatherLive => '实时';

  @override
  String get desktopWeatherStale => '离线 · 缓存';

  @override
  String get desktopWeatherRefresh => '刷新天气';

  @override
  String desktopWeatherHighLow(int hi, int lo) {
    return '最高 $hi° · 最低 $lo°';
  }

  @override
  String desktopWeatherFeels(int n) {
    return '体感 $n°';
  }

  @override
  String get desktopWeatherDay => '白天';

  @override
  String get desktopWeatherNight => '夜间';

  @override
  String desktopWeatherWind(String value) {
    return '$value km/h';
  }

  @override
  String desktopWeatherHumidity(String value) {
    return '$value%';
  }

  @override
  String desktopItemCount(int n) {
    return '$n 项';
  }

  @override
  String desktopFolderItemCount(int n) {
    return '$n 项';
  }

  @override
  String desktopPlayTitle(String title) {
    return '播放 $title';
  }

  @override
  String get desktopOpenDetails => '详情';

  @override
  String get desktopQuickLook => '在侧栏快速查看';

  @override
  String get desktopMoreActions => '更多';

  @override
  String get desktopAppearance => '外观';

  @override
  String get desktopAppearanceHint => '这台设备上的主题、强调色与氛围。';

  @override
  String get mobileChromeAtmosphereLabel => '氛围';

  @override
  String get mobileChromeSurfaceLabel => '表面样式';

  @override
  String get mobileChromeSurfaceHint => '玻璃会模糊背景；实底保持不透明，视觉更沉稳。';

  @override
  String get mobileChromeSurfaceGlass => '玻璃';

  @override
  String get mobileChromeSurfaceSolid => '实底';

  @override
  String get desktopTheme => '主题';

  @override
  String get desktopThemeDark => '深色';

  @override
  String get desktopThemeLight => '浅色';

  @override
  String get desktopThemeSystem => '跟随系统';

  @override
  String get desktopAccent => '强调色';

  @override
  String get desktopAccentSage => '鼠尾草';

  @override
  String get desktopAccentMist => '雾蓝';

  @override
  String get desktopAccentCopper => '赤铜';

  @override
  String get desktopAccentIris => '鸢尾';

  @override
  String get desktopUndo => '撤销';

  @override
  String get desktopShortcutSeek => '快进/快退 5 秒';

  @override
  String get desktopAccentHint => '低饱和柔和色，适合长时间使用。';

  @override
  String get desktopAtmosphere => '氛围';

  @override
  String get desktopDynamicBackground => '随封面变色的背景';

  @override
  String get desktopDynamicBackgroundHint =>
      '首页、电影、照片、音乐和阅读器的背景会取自封面与图片的颜色。关闭后为简洁纯净的界面。';

  @override
  String get desktopAmbientLight => '环境光';

  @override
  String get desktopAmbientHint => '界面背后的模糊封面光晕';

  @override
  String get desktopReduceMotion => '减弱动效';

  @override
  String get desktopReduceMotionHint => '关闭视差与漂浮漂移';

  @override
  String get desktopCompactDensity => '紧凑密度';

  @override
  String get desktopCompactHint => '更紧的行高与更窄的侧栏';

  @override
  String get desktopLanguage => '语言';

  @override
  String get desktopLanguageHint => '立即生效，无需重启';

  @override
  String get desktopLanguageAndText => '语言与文字';

  @override
  String get desktopLanguageChinese => '简体中文';

  @override
  String get desktopLanguageChanged => '语言已切换';

  @override
  String get desktopProfileDisplayNameInvalid => '显示名称须为 1–40 个字符';

  @override
  String get desktopProfileAvatarSizeError => '头像文件须小于 2 MB';

  @override
  String get desktopTextSize => '文字大小';

  @override
  String get desktopTextSizeHint => '整体界面缩放';

  @override
  String get desktopDone => '完成';

  @override
  String get desktopCancel => '取消';

  @override
  String desktopPercentValue(int n) {
    return '$n%';
  }

  @override
  String get desktopWelcomeBack => '欢迎回来';

  @override
  String get desktopSignIn => '登录';

  @override
  String get desktopUsername => '用户名';

  @override
  String get desktopPassword => '密码';

  @override
  String get desktopAuthArtTitle => '你收藏的一切，安静地待在同一处。';

  @override
  String get desktopAuthArtSubtitle => '影视、照片、音乐、图书与文件，都来自你自己的服务器。';

  @override
  String get desktopSetUpNewServer => '设置新服务器';

  @override
  String get desktopTwoFactor => '两步验证';

  @override
  String get desktopEnterYourCode => '输入验证码';

  @override
  String get desktopAuthCodeHint => '打开验证器应用，输入 6 位验证码。';

  @override
  String get desktopBackToSignIn => '返回登录';

  @override
  String get desktopVerifying => '正在验证…';

  @override
  String get desktopRouteError => '这个页面出错了。';

  @override
  String get desktopRouteRetry => '重试';

  @override
  String get desktopQueueHint => '拖动排序 · 双击播放';

  @override
  String desktopStatLibrarySub(int photos, int movies) {
    return '$photos 张照片 · $movies 部影视';
  }

  @override
  String get desktopStatListeningSub => '本周聆听';

  @override
  String get desktopStatHours => '小时';

  @override
  String desktopStatLibraryAddedToday(int count) {
    return '今日新增 $count 项';
  }

  @override
  String get desktopForYou => '为你推荐';

  @override
  String get desktopSortRecent => '最近';

  @override
  String get desktopSortRating => '评分';

  @override
  String get desktopSortYear => '年份';

  @override
  String get desktopToastQueueCleared => '队列已清空';

  @override
  String get desktopToastAllRead => '都读完了';

  @override
  String get desktopToastNotificationsCleared => '通知已清空';

  @override
  String get desktopPhotosLibrary => '图库';

  @override
  String desktopPhotosCount(int photos, int videos) {
    return '$photos 张照片 · $videos 个视频';
  }

  @override
  String desktopPhotosAlbumDetailCaption(int count) {
    return '$count 张照片 · 相册只整理照片，删除相册不会删除照片。';
  }

  @override
  String get desktopPhotosAlbumDuplicate => '已存在同名相册';

  @override
  String desktopPhotosAlbumCreatedWithPhotos(String name, int count) {
    return '相册「$name」已创建并加入 $count 张照片';
  }

  @override
  String get desktopPhotosAlbumCollectionNote => '相册用于整理照片，删除相册不会删除照片。';

  @override
  String desktopMusicHeadline(int tracks, int albums) {
    return '$tracks 首 · $albums 个专辑';
  }

  @override
  String get desktopMusicTracks => '曲目';

  @override
  String get desktopRecentlyAdded => '最近添加';

  @override
  String get desktopMusicLibraryEyebrow => '你的曲库';

  @override
  String get desktopSeeAll => '查看全部';

  @override
  String get desktopMoviesFeatureFilms => '电影';

  @override
  String desktopMoviesTitlesCount(int count) {
    return '$count 部影片';
  }

  @override
  String get desktopUpNext => '接下来播放';

  @override
  String get desktopOpenQueue => '打开队列';

  @override
  String desktopSeeAllCount(int count) {
    return '查看全部（$count）';
  }

  @override
  String get musicNoFavoritesYet => '还没有收藏的曲目';

  @override
  String get musicNoFavoritesHint => '点亮曲目旁的爱心，就能将它收藏在这里。';

  @override
  String get desktopMusicPlaying => '正在播放';

  @override
  String get desktopMusicPlayingFrom => '正在播放';

  @override
  String get desktopMusicPaused => '已暂停';

  @override
  String get desktopColTitle => '标题';

  @override
  String get desktopColAlbum => '专辑';

  @override
  String get desktopMusicSearchHint => '筛选曲目、艺人、专辑';

  @override
  String get desktopMusicNoTracks => '没有匹配的曲目。';

  @override
  String desktopReaderHeadline(int titles, int reading) {
    return '$titles 本 · $reading 本在读';
  }

  @override
  String get desktopReaderSubtitle => '安静的时间，也值得被记住。';

  @override
  String get desktopReaderContinue => '继续阅读';

  @override
  String get desktopReaderContinueAction => '继续';

  @override
  String get desktopReaderBookPage => '书籍详情';

  @override
  String get desktopReaderLibrary => '藏书';

  @override
  String get desktopReaderEmpty => '书架还是空的。';

  @override
  String get desktopFilterInProgress => '在读';

  @override
  String get desktopFilterFinished => '已读完';

  @override
  String get desktopOwner => '所有者';

  @override
  String get desktopRole => '角色';

  @override
  String get desktopServer => '服务器';

  @override
  String get desktopSettingsSubtitle => '这台工作区的外观、账户与存储。';

  @override
  String desktopFilesHeadline(int files, String used) {
    return '$files 个文件 · 已用 $used';
  }

  @override
  String get desktopFilesListView => '列表视图';

  @override
  String get desktopFilesGridView => '网格视图';

  @override
  String get desktopFilesEmpty => '这个文件夹是空的。';

  @override
  String get desktopFilesRecent => '最近';

  @override
  String get desktopFilesFavorites => '收藏';

  @override
  String get desktopFilesRecycle => '回收站';

  @override
  String get desktopFilesAll => '我的文件';

  @override
  String get desktopFilesSharedByMe => '我分享的';

  @override
  String get desktopFilesModified => '修改时间';

  @override
  String get desktopFilesSize => '大小';

  @override
  String get desktopFilesUpload => '上传';

  @override
  String get desktopFilesClear => '清除';

  @override
  String get desktopFilesDeleteForever => '永久删除';

  @override
  String get desktopFilesPrivate => '私有';

  @override
  String get desktopFilesSharedBadge => '已分享';

  @override
  String get desktopFilesFilterAll => '全部';

  @override
  String get desktopFilesFilterFolders => '文件夹';

  @override
  String get desktopFilesFilterDocuments => '文档';

  @override
  String get desktopFilesFilterImages => '图片';

  @override
  String get desktopFilesFilterMedia => '音视频';

  @override
  String get desktopFilesSelectRow => '选择此行';

  @override
  String get desktopFilesClearSearch => '清除搜索';

  @override
  String desktopFilesSearchHint(String scope) {
    return '在$scope中搜索';
  }

  @override
  String get desktopFilesFilesGroup => '文件';

  @override
  String get desktopFilesItemsGroup => '项目';

  @override
  String get desktopFilesTransfers => '传输';

  @override
  String desktopFilesActiveTransfers(int count) {
    return '$count 个进行中';
  }

  @override
  String get desktopFilesDropToUpload => '松开即可上传';

  @override
  String desktopFilesDropTarget(String target) {
    return '到$target';
  }

  @override
  String get desktopFilesEmptyFolder => '这个文件夹是空的。可以直接拖入文件，或点上传。';

  @override
  String get desktopFilesEmptyFilter => '没有符合筛选条件的项目。';

  @override
  String get desktopFilesClearFilters => '清除筛选';

  @override
  String get desktopFilesRecycleNotice => '回收站内容将在 30 天后自动清除。';

  @override
  String get desktopFilesRecycleNoticeBody => '还原可以取回文件；永久删除会立刻释放空间。';

  @override
  String get desktopFilesShareDialogTitle => '分享链接';

  @override
  String get desktopFilesCreateLink => '创建链接';

  @override
  String get desktopFilesLinkCopied => '链接已复制到剪贴板';

  @override
  String get desktopFilesRevoke => '撤销';

  @override
  String desktopFilesOwner(String name) {
    return '来自$name';
  }

  @override
  String desktopFilesAddedBy(String name) {
    return '由$name添加';
  }

  @override
  String get desktopFilesDetails => '详情与版本';

  @override
  String get desktopFilesVersions => '版本';

  @override
  String get desktopFilesMoveToRecycle => '移到回收站';

  @override
  String get desktopFilesEmptyRecycle => '清空回收站';

  @override
  String get desktopFilesPaused => '已暂停';

  @override
  String get desktopFilesDisable => '停用';

  @override
  String desktopFilesItemCount(int count) {
    return '$count 个项目';
  }

  @override
  String get desktopFilesRenameHint => '新名称';

  @override
  String get desktopFilesFolderNameHint => '文件夹名称';

  @override
  String get desktopFilesSave => '保存';

  @override
  String get desktopFilesOpen => '打开';

  @override
  String desktopFilesUploadDone(int done, int total) {
    return '已上传 $done/$total';
  }

  @override
  String get desktopFilesMovedToRecycle => '已移到回收站';

  @override
  String get desktopFilesRemovedFromSharedSpace => '已从共享空间移除';

  @override
  String get desktopFilesRestored => '已还原';

  @override
  String get desktopFilesShareUnavailable => '服务端未配置 Web 访问基址，无法生成分享链接。';

  @override
  String desktopFilesLoadMore(int loaded, int total) {
    return '加载更多（$loaded/$total）';
  }

  @override
  String get desktopFilesGroupLibrary => '资料库';

  @override
  String get desktopFilesGroupSharing => '分享';

  @override
  String get desktopFilesGroupSources => '来源';

  @override
  String get desktopFilesGroupStorage => '存储';

  @override
  String desktopFilesStorageUsed(String used, String quota) {
    return '已用 $used / 共 $quota';
  }

  @override
  String desktopFilesShareVisits(int count) {
    return '$count 次访问';
  }

  @override
  String get desktopFilesKindFolder => '文件夹';

  @override
  String get desktopFilesKindDocument => '文档';

  @override
  String get desktopFilesKindImage => '图片';

  @override
  String get desktopFilesKindVideo => '视频';

  @override
  String get desktopFilesKindAudio => '音频';

  @override
  String get desktopFilesKindArchive => '压缩包';

  @override
  String get desktopFilesKindText => '文本';

  @override
  String get desktopFilesKindOther => '文件';

  @override
  String get desktopFilesDateToday => '今天';

  @override
  String get desktopFilesDateYesterday => '昨天';

  @override
  String desktopPhotosIndex(int index, int total) {
    return '第 $index / $total 张';
  }

  @override
  String get desktopPhotosSingleCapture => '单张拍摄';

  @override
  String get desktopPhotosInfo => '信息';

  @override
  String get desktopPhotosTaken => '拍摄时间';

  @override
  String get desktopPhotosLocation => '位置';

  @override
  String get desktopPhotosCamera => '相机';

  @override
  String get desktopPhotosExposure => '曝光';

  @override
  String get desktopPhotosDimensions => '尺寸';

  @override
  String get desktopPhotosZoom => '缩放';

  @override
  String get desktopPhotosPrevious => '上一张';

  @override
  String get desktopPhotosNext => '下一张';

  @override
  String get desktopPhotosDownload => '下载原图';

  @override
  String get desktopPhotosTags => '标签';

  @override
  String get desktopMoviesRuntime => '时长';

  @override
  String get desktopMoviesMoreLikeThis => '相似影片';

  @override
  String get desktopMoviesYouMayAlsoLike => '你可能也喜欢';

  @override
  String get desktopMoviesStory => '故事';

  @override
  String get desktopMoviesCastVoices => '演员与配音';

  @override
  String get desktopSeriesEpisodes => '剧集';

  @override
  String get desktopSeriesFiles => '文件';

  @override
  String get desktopSeriesSubtitles => '字幕';

  @override
  String desktopSeriesSeasonCount(Object count) {
    return '$count 季';
  }

  @override
  String get desktopSeriesSeasonCountLabel => '季数';

  @override
  String get desktopMoviesCastCrew => '演职人员';

  @override
  String get videoDetailTabFiles => '文件';

  @override
  String get desktopMoviesReadMore => '阅读更多';

  @override
  String get desktopMoviesShowLess => '收起';

  @override
  String get desktopMoviesNoCastCrew => '暂无演职人员元数据';

  @override
  String get desktopMoviesDirector => '导演';

  @override
  String get desktopMoviesWriter => '编剧';

  @override
  String get desktopMoviesLead => '主演';

  @override
  String get desktopMoviesCastMember => '演员';

  @override
  String get desktopMoviesPrimaryFile => '主版本';

  @override
  String get desktopMoviesAlternateFile => '其他版本';

  @override
  String get desktopMoviesTranscoding => '转码';

  @override
  String get desktopMoviesTranscodingEnabledDescription =>
      '管理员已启用，可为较慢的网络生成更小的副本。';

  @override
  String get desktopMoviesTranscodingDisabledDescription =>
      '服务器未启用转码，只能直接播放。管理员可在 Admin → 配置中启用。';

  @override
  String get desktopMoviesTranscodeQueued => '已加入转码队列';

  @override
  String get desktopMoviesFileUnavailable => '媒体文件详情暂不可用';

  @override
  String get desktopSeriesEpisodesEmpty => '暂无可用剧集';

  @override
  String get seriesUpNextEyebrow => '接下来看';

  @override
  String get seriesAllCaughtUp => '已全部看完';

  @override
  String get seriesEpisodesListView => '列表';

  @override
  String get seriesEpisodesGridView => '网格';

  @override
  String get seriesEpisodeAriaLabel => '第几集';

  @override
  String get seriesEpisodesEyebrow => '剧集';

  @override
  String seriesSeasonsCount(Object count) {
    return '$count 季';
  }

  @override
  String get seriesAllEpisodes => '全部剧集';

  @override
  String get seriesEpisodeWatched => '已看';

  @override
  String get seriesMarkAsWatched => '标为已看';

  @override
  String get seriesMarkAsUnwatched => '标记为未看';

  @override
  String get seriesSeasonPickerTitle => '选择季';

  @override
  String get seriesUpNextTag => '接下来';

  @override
  String seriesSeasonWatchedCount(Object watched, Object total) {
    return '$watched / $total 集';
  }

  @override
  String get desktopSeriesSpecials => '特别篇';

  @override
  String desktopSeriesSeasonTitle(Object season) {
    return '第 $season 季';
  }

  @override
  String get desktopSeriesFilesEmpty => '暂无媒体文件';

  @override
  String get desktopSeriesFileDetailsUnavailable => '媒体详情暂不可用';

  @override
  String get desktopSeriesNoSubtitles => '该剧集没有字幕';

  @override
  String get desktopMoviesNoOverview => '暂无简介。';

  @override
  String get desktopMoviesEditDetails => '编辑详情';

  @override
  String get desktopMoviesMatchMetadata => '匹配信息';

  @override
  String get desktopMoviesRematchMetadata => '重新匹配';

  @override
  String get desktopMoviesReprobe => '重新探测';

  @override
  String get desktopMoviesExportNfo => '导出 NFO';

  @override
  String get desktopMoviesGallery => '剧照与预览';

  @override
  String get desktopMoviesSpecsArchive => '媒体与规格';

  @override
  String get desktopMoviesSetDefaultVersion => '设为默认';

  @override
  String get desktopMoviesDefaultVersionUpdated => '已设为默认播放版本';

  @override
  String get desktopMoviesPlayVersion => '播放此版本';

  @override
  String get desktopMoviesMatchTitle => '选择正确的条目';

  @override
  String get desktopMoviesMatchLoading => '正在获取候选…';

  @override
  String get desktopMoviesMatchEmpty => '没有找到候选条目。';

  @override
  String get desktopMoviesMatchQueued => '正在按所选条目应用元数据…';

  @override
  String get desktopMoviesProbeDone => '媒体信息已更新';

  @override
  String get desktopMoviesNfoExported => 'NFO 已导出到媒体文件旁';

  @override
  String get desktopMoviesNotScraped => '未刮削';

  @override
  String get desktopMoviesNoMetadataHint => '暂无元数据。与 TMDB 匹配即可补全简介、演员和海报。';

  @override
  String desktopMoviesWatched(int percent) {
    return '已看 $percent%';
  }

  @override
  String get desktopMoviesFromStart => '从头播放';

  @override
  String get photosTabPlaces => '地点';

  @override
  String get photosNoPlaces => '还没有地点。带 GPS 的照片会出现在这里。';

  @override
  String desktopPhotosPlaceCount(int count) {
    return '$count 张照片';
  }

  @override
  String get desktopPhotosOrderSaved => '照片顺序已保存';

  @override
  String desktopPhotosMovedCount(int count) {
    return '已移动 $count 张照片';
  }

  @override
  String get desktopPhotosOrderReset => '照片顺序已重置';

  @override
  String get desktopPhotosResetOrder => '重置顺序';

  @override
  String get desktopPhotosOrderSaveFailed => '照片顺序保存失败，请重试。';

  @override
  String get desktopPhotosSelect => '选择照片';

  @override
  String get desktopPhotosClearSelection => '取消选择';

  @override
  String desktopPhotosFavorited(int count) {
    return '已收藏 $count 张照片';
  }

  @override
  String desktopPhotosMovedToTrash(int count) {
    return '已把 $count 张照片移到回收站';
  }

  @override
  String desktopPhotosRestoredFromTrash(int count) {
    return '已恢复 $count 张照片';
  }

  @override
  String get photosTabTrash => '回收站';

  @override
  String get photosTrashHint => '回收站里的照片会保留到你永久删除为止。';

  @override
  String get desktopHistory => '观看历史';

  @override
  String get desktopSettingsUpToDate => '当前已是最新版本。';

  @override
  String get desktopSettingsForegroundBanner => '前台横幅';

  @override
  String get desktopSettingsServerVersion => '服务器';

  @override
  String get desktopConnectedServices => '连接服务';

  @override
  String get desktopServicesRefresh => '刷新';

  @override
  String get desktopReaderOverview => '总览';

  @override
  String get desktopReaderLibraryView => '书库';

  @override
  String get desktopReaderSearchHint => '搜索书名、作者、系列或标签';

  @override
  String desktopReaderTitleCount(int count) {
    return '$count 本书';
  }

  @override
  String get desktopReaderClearFilters => '清除筛选';

  @override
  String get desktopSortProgress => '进度';

  @override
  String get desktopSortTitle => '书名';

  @override
  String get desktopSortAuthor => '作者';

  @override
  String get desktopSortAdded => '最近添加';

  @override
  String get desktopReaderSortLabel => '排序';

  @override
  String get desktopReaderSortRecent => '最近阅读';

  @override
  String get profileRemoveAvatar => '移除';

  @override
  String get profileAvatarRemoved => '头像已移除';

  @override
  String get weatherCitySearching => '正在搜索地点…';

  @override
  String get weatherCityNoMatches => '没有匹配的地点。';

  @override
  String get weatherCitySearchOffline => '地点搜索需要联网。';

  @override
  String get filesShareOff => '关闭';

  @override
  String get filesSharePasscode => '访问口令';

  @override
  String get filesSharePasscodeHint => '留空则自动生成口令';

  @override
  String get filesShareRecipients => '接收人';

  @override
  String get filesShareRecipientsHint => '按姓名或用户名搜索';

  @override
  String get filesSharingDisabled => '已关闭分享';

  @override
  String get videoHistoryRestored => '观看历史已恢复';

  @override
  String get setupStatusErrorTitle => '安装状态不可用';

  @override
  String get setupBrandFiles => '文件 · 多存储';

  @override
  String get setupBrandMedia => '影视 · 音乐 · 相册';

  @override
  String get setupBrandReading => '阅读 · 离线同步';

  @override
  String get twoFactorEnrollCopyAll => '复制全部备份码';

  @override
  String get desktopSetupTitle => '首次安装';

  @override
  String get desktopSetupSubtitle => '为这台 OmniNest 实例创建超级管理员。';

  @override
  String get adminUsers => '用户';

  @override
  String get adminItems => '条目';

  @override
  String get adminSystemHealth => '系统健康';

  @override
  String get adminViewLogs => '查看日志';

  @override
  String get adminStatus => '状态';

  @override
  String get adminAllRoles => '全部角色';

  @override
  String get adminQuotaUnlimited => '不限';

  @override
  String adminUsersTotal(int count) {
    return '共 $count 个用户';
  }

  @override
  String get desktopNpAppearance => '外观';

  @override
  String get desktopNpPresets => '预设';

  @override
  String get desktopNpBackground => '背景';

  @override
  String get desktopNpMask => '遮罩';

  @override
  String get desktopNpDarkness => '暗度';

  @override
  String get desktopNpBlur => '模糊';

  @override
  String get desktopNpLyrics => '歌词';

  @override
  String get desktopNpSize => '字号';

  @override
  String get desktopNpGlow => '发光';

  @override
  String get desktopNpReset => '恢复默认';

  @override
  String get desktopNpCover => '模糊封面';

  @override
  String get desktopNpAurora => '极光';

  @override
  String get desktopNpSpectrum => '频谱脉动';

  @override
  String get desktopNpGradient => '渐变';

  @override
  String get desktopNpPlain => '纯色';

  @override
  String get desktopNpLibrary => '壁纸库';

  @override
  String get desktopNpWallEmpty => '暂无壁纸，先上传一张。';

  @override
  String get desktopNpManageLibrary => '管理壁纸库';

  @override
  String get desktopNpPresetAuto => '自动';

  @override
  String get desktopNpPresetSunset => '日落';

  @override
  String get desktopNpPresetOcean => '海洋';

  @override
  String get desktopNpPresetForest => '森林';

  @override
  String get desktopNpPresetRose => '玫瑰';

  @override
  String get desktopNpPresetMono => '单色';

  @override
  String get desktopNotifToday => '今天';

  @override
  String get desktopNotifEarlier => '更早';

  @override
  String get desktopConfigDiscard => '放弃';

  @override
  String get desktopConfigSaveChanges => '保存修改';

  @override
  String desktopConfigUnsaved(int count) {
    return '$count 项未保存';
  }

  @override
  String desktopConfigOverview(int count, int modified) {
    return '$count 项参数 · $modified 项偏离默认值';
  }

  @override
  String get desktopConfigRestoreDefaults => '恢复默认值';

  @override
  String get desktopConfigSecretRollbackUnavailable => '旧密钥已隐藏，无法在此恢复。';

  @override
  String get adminConfigReadOnly => '只读';

  @override
  String get adminConfigOn => '开';

  @override
  String get adminConfigOff => '关';

  @override
  String adminConfigSaved(String count) {
    return '已保存 $count 项';
  }

  @override
  String get desktopBookProgress => '进度';

  @override
  String get desktopBookChapters => '章节';

  @override
  String get desktopBookAdded => '加入时间';

  @override
  String get desktopBookFormat => '格式';

  @override
  String desktopConfigReviewTitle(int count) {
    return '$count 项待应用';
  }

  @override
  String get desktopConfigReviewHint => '保存后以下取值会写入服务端。';

  @override
  String desktopConfigHistoryTotal(int count) {
    return '共 $count 条变更';
  }

  @override
  String get desktopConfigExport => '导出';

  @override
  String get desktopConfigExported => '配置已导出';

  @override
  String get desktopConfigSearchHint => '按名称、键或描述搜索';

  @override
  String get desktopConfigFilterModified => '已修改';

  @override
  String get desktopConfigFilterSecrets => '敏感项';

  @override
  String get desktopConfigNoMatch => '没有符合筛选条件的参数。';

  @override
  String get desktopConfigReview => '复核';

  @override
  String get desktopConfigHistory => '变更历史';

  @override
  String get desktopConfigHistoryScope => '本次会话';

  @override
  String get desktopConfigHistoryEmpty => '本次会话暂无变更。';

  @override
  String get desktopConfigRolledBack => '已回滚';

  @override
  String get desktopConfigResetRow => '恢复为服务端当前值';

  @override
  String get desktopConfigSensitiveTag => '敏感';

  @override
  String get desktopBookNotes => '笔记';

  @override
  String get desktopBookActivity => '活动';

  @override
  String get desktopBookEditMetadata => '编辑元数据';

  @override
  String get desktopBookTags => '标签';

  @override
  String get desktopBookTagsHint => '用逗号分隔';

  @override
  String get desktopBookType => '类型';

  @override
  String get desktopBookTypeBook => '书籍';

  @override
  String get desktopBookTypeComic => '漫画';

  @override
  String get desktopBookTypeManga => '日漫';

  @override
  String get desktopBookSeries => '系列名称';

  @override
  String get desktopBookVolume => '卷号';

  @override
  String get desktopBookVolumeHint => '1';

  @override
  String get desktopBookVolumeInvalid => '请输入 1 到 999 之间的卷号';

  @override
  String get desktopBookCoverUrl => '封面图片地址';

  @override
  String get desktopBookCoverUrlHint => '留空则使用书库封面';

  @override
  String get desktopBookRestoreOriginal => '恢复原始元数据';

  @override
  String get desktopBookMetadataRestored => '已恢复原始元数据';

  @override
  String get desktopBookReparse => '重新解析';

  @override
  String get desktopBookRemove => '移除';

  @override
  String get desktopBookDetails => '详情';

  @override
  String get desktopBookContent => '内容';

  @override
  String get desktopBookPublisher => '出版商';

  @override
  String get desktopBookLanguage => '语言';

  @override
  String get desktopBookParsing => '解析状态';

  @override
  String get desktopBookReadable => '可读';

  @override
  String get desktopBookNoChapters => '尚未解析出章节。';

  @override
  String get desktopBookNoNotes => '阅读时划的高亮、笔记与书签会出现在这里。';

  @override
  String get desktopBookNoActivity => '暂无阅读活动。';

  @override
  String get desktopBookActivityScope => '最近 7 天 · 全部书籍';

  @override
  String get desktopBookRelated => '书架上的其他书';

  @override
  String get desktopBookHighlight => '高亮';

  @override
  String get desktopBookBookmark => '书签';

  @override
  String get desktopBookTitle => '书名';

  @override
  String get desktopBookAuthor => '作者';

  @override
  String get desktopBookDescription => '简介';

  @override
  String get desktopBookTitleRequired => '书名不能为空';

  @override
  String desktopFieldChars(int count) {
    return '$count 字';
  }

  @override
  String get setupTokenRequired => '请输入安装令牌';

  @override
  String get setupTokenLabel => '安装令牌';

  @override
  String get setupPasswordHint => '至少 8 个字符，最长 64 个字符';

  @override
  String get setupEmailInvalid => '请输入有效的邮箱地址';

  @override
  String get setupFixHighlightedFields => '请先修正高亮字段再继续。';

  @override
  String get desktopBookMetadataSaved => '元数据已保存';

  @override
  String get desktopBookReparseConfirm => '将重建章节与解析缓存，阅读进度保留。';

  @override
  String get desktopBookReparsed => '已提交重新解析';

  @override
  String get desktopBookRemoveMessage => '会从书架移除并删除高亮、笔记与进度，源文件保留。';

  @override
  String get desktopBookRemoved => '已移除';

  @override
  String desktopBookActivitySummary(int done, int reading) {
    return '已读完 $done 本 · 在读 $reading 本';
  }

  @override
  String get filesShareUnlimited => '不限';

  @override
  String get videoStudio => '工作室';

  @override
  String get videoVideo => '视频';

  @override
  String get videoSubtitles => '字幕';

  @override
  String get musicAddToQueue => '加入队列';

  @override
  String get adminEditUser => '编辑用户';

  @override
  String get adminUserSaved => '用户已更新';

  @override
  String get desktopNpWordFill => '逐字填充';

  @override
  String get desktopNpBrush => '笔刷';

  @override
  String get desktopNpPaint => '歌词填充';

  @override
  String get desktopNpWholeLine => '整行';

  @override
  String get desktopNpHalves => '上下半区';

  @override
  String get desktopNpLowerBrush => '下半区';

  @override
  String get desktopNpSplitPos => '分界位置';

  @override
  String get desktopBackdropUse => '使用自定义背景';

  @override
  String get desktopBackdropUseOn => '壁纸会替换环境光与首页天象。';

  @override
  String get desktopBackdropUseOff => '关闭时保留默认环境光与实时天象。';

  @override
  String get desktopBackdropDefaultScene => '默认环境光场景';

  @override
  String get desktopBackdropBuiltin => '内置，可离线使用';

  @override
  String get desktopBackdropLibraryDesc =>
      '支持 JPG、PNG、WebP、GIF、MP4、WebM、MOV。随账号同步，多端共享。';

  @override
  String get desktopBackdropFilterStatic => '静态';

  @override
  String get desktopBackdropFilterMotion => '动态';

  @override
  String get desktopBackdropFilterMine => '我的';

  @override
  String get desktopBackdropClearUploads => '清空我的上传';

  @override
  String desktopBackdropClearUploadsBody(int count) {
    return '将从素材库删除 $count 个已上传背景，内置壁纸会保留。';
  }

  @override
  String get desktopBackdropNoUploads => '还没有上传。视频与 GIF 会作为动态壁纸播放。';

  @override
  String get desktopBackdropPresentation => '显示方式';

  @override
  String get desktopBackdropReset => '重置';

  @override
  String get desktopBackdropResetDone => '显示方式已重置';

  @override
  String get desktopBackdropApplyTo => '应用范围';

  @override
  String get desktopBackdropApplyDesc => '仅本机生效：壁纸允许出现的页面';

  @override
  String get desktopBackdropEverywhere => '全站';

  @override
  String get desktopBackdropHomeMusic => '首页与音乐';

  @override
  String get desktopBackdropHomeOnly => '仅首页';

  @override
  String get desktopBackdropKindImage => '图片';

  @override
  String get desktopBackdropKindVideo => '视频';

  @override
  String get desktopBackdropKindGif => 'GIF';

  @override
  String get desktopPhotosEmptyBody => '导入或上传的照片会出现在这里。';

  @override
  String get desktopMoviesEmptyFavoritesTitle => '还没有收藏';

  @override
  String get desktopMoviesEmptyFavoritesBody => '在详情页点心形即可收藏到这里。';

  @override
  String get desktopMoviesEmptyHistoryTitle => '这里还是空的';

  @override
  String get desktopMoviesEmptyHistoryBody => '开始观看的影片会出现在这里。';

  @override
  String get desktopMoviesEmptyLibraryTitle => '影视片库还是空的';

  @override
  String get desktopMoviesEmptyLibraryBody => '导入影片或剧集后就会出现在这里。';

  @override
  String get desktopMoviesWatchlist => '待看清单';

  @override
  String get desktopMoviesEmptyWatchlistTitle => '待看清单为空';

  @override
  String get desktopMoviesEmptyWatchlistBody => '在作品上选择“加入待看清单”，稍后再看。';

  @override
  String get desktopMoviesAddWatchlist => '加入待看清单';

  @override
  String get desktopMoviesRemoveWatchlist => '从待看清单移除';

  @override
  String get desktopMoviesAddedWatchlist => '已加入待看清单';

  @override
  String get desktopMoviesRemovedWatchlist => '已从待看清单移除';

  @override
  String get desktopMoviesMarkWatched => '标记为已看完';

  @override
  String get desktopMoviesMarkUnwatched => '标记为未看';

  @override
  String desktopMoviesMarkedWatched(String title) {
    return '已将“$title”标记为已看完';
  }

  @override
  String desktopMoviesMarkedUnwatched(String title) {
    return '已将“$title”标记为未看';
  }

  @override
  String get photosDownload => '下载';

  @override
  String photosSavedCount(int count) {
    return '已保存 $count 张';
  }

  @override
  String get photosDownloadNeedsOriginal => '请先打开照片——列表数据没有原图地址';

  @override
  String get adminSortLabel => '排序';

  @override
  String get adminSortName => '名称';

  @override
  String get adminSortStorageUsed => '存储用量';

  @override
  String get adminSortLastActive => '最近活跃';

  @override
  String get adminGeneratePassword => '生成密码';

  @override
  String get adminShowPassword => '显示密码';

  @override
  String get adminHidePassword => '隐藏密码';

  @override
  String get adminAccountEnabled => '账户启用';

  @override
  String get adminDisabledAccountsCannotSignIn => '停用的账户无法登录。';

  @override
  String get adminUserCreated => '用户已创建';

  @override
  String get adminRoleCreated => '角色已创建';

  @override
  String get desktopMoviesEmptySeriesTitle => '暂无剧集';

  @override
  String get desktopMoviesEmptySeriesBody => '添加到片库的剧集会显示在这里。';

  @override
  String get desktopMoviesEmptyAnimeTitle => '暂无动漫';

  @override
  String get desktopMoviesEmptyAnimeBody => '添加到片库的动漫剧集会显示在这里。';

  @override
  String get desktopMoviesQuality => '画质';

  @override
  String get desktopMoviesDetailLibrary => '媒体库';

  @override
  String get desktopMoviesDetailVisibility => '可见范围';

  @override
  String get desktopMoviesDetailDirectPlay => '直接播放';

  @override
  String get filesLocalLibrary => '本地曲库';

  @override
  String get musicScanStatusLabel => '扫描中';

  @override
  String get musicScanQueued => '已开始扫描音乐';

  @override
  String get desktopServicesOther => '其他服务';

  @override
  String get desktopLastFmScrobbling => 'Last.fm 收听记录同步';

  @override
  String get desktopLastFmUnavailable => '此服务器尚未提供 Last.fm 同步。';

  @override
  String get adminNotConfigured => '暂不可用';

  @override
  String get adminSystemLogs => '系统日志';

  @override
  String get adminSystemLogSource => '来源';

  @override
  String get adminSystemLogMessage => '消息';

  @override
  String get adminSystemLogsUnavailable => '此服务端尚未提供系统日志流接口。';

  @override
  String get desktopMediaImportMoviesTitle => '添加电影和剧集';

  @override
  String get desktopMediaImportMoviesHint =>
      '从我的文件中选择 MKV、MP4、MOV 和 AVI 文件，导入后可匹配影片元数据。';

  @override
  String get desktopMediaImportPhotosTitle => '添加照片和视频';

  @override
  String get desktopMediaImportPhotosHint =>
      '从我的文件中选择 JPG、HEIC、PNG、RAW 或视频文件，导入时会识别重复文件。';

  @override
  String get desktopMediaImportMusicTitle => '添加音乐';

  @override
  String get desktopMediaImportMusicHint =>
      '从我的文件中选择 FLAC、MP3、AAC 和 WAV 文件，导入时会读取标签和封面。';

  @override
  String get desktopMediaImportFromFiles => '从我的文件';

  @override
  String get desktopMediaImportFromDevice => '从此设备';

  @override
  String get desktopMediaImportDeviceHint => '选择此电脑中的文件。文件会先上传到我的文件，再加入媒体库。';

  @override
  String get desktopMediaImportChooseFiles => '选择文件';

  @override
  String get desktopMediaImportTaskMovies => '读取媒体信息';

  @override
  String get desktopMediaImportTaskPhotos => '生成缩略图';

  @override
  String get desktopMediaImportTaskMusic => '扫描音频';

  @override
  String get desktopViewTasks => '查看任务';

  @override
  String desktopSessionSignedOut(String device) {
    return '已退出设备 $device';
  }

  @override
  String desktopMediaImportQueued(int count) {
    return '已加入后台导入队列：$count 个文件';
  }

  @override
  String get desktopMediaImportNoFiles => '尚未选择文件。';

  @override
  String get desktopMediaImportNoCompatibleFiles => '此文件夹中没有兼容的文件。';

  @override
  String get desktopMediaImportMatchMetadata => '导入后匹配元数据';

  @override
  String get desktopMediaImportMetadataHint => '导入后获取海报、简介和演职人员信息。';

  @override
  String get desktopMediaImportBooksTitle => '添加图书与漫画';

  @override
  String get desktopMediaImportBooksHint =>
      '我的文件中的 EPUB、TXT、CBZ、PDF 与 ZIP 文件。按内容检测重复并跳过。';

  @override
  String get desktopMediaImportTaskBooks => '解析中';

  @override
  String get desktopMediaImportImportTo => '导入到';

  @override
  String get desktopMediaImportPersonalDesc => '仅你可见，并计入你的存储配额。';

  @override
  String get desktopMediaImportSharedDesc => '家庭中所有成员都可以浏览。';

  @override
  String get desktopMediaImportSelectAll => '全选';

  @override
  String get desktopMediaImportClearSelection => '清除选择';

  @override
  String get desktopMediaImportFilter => '筛选文件';

  @override
  String get desktopMediaImportNoMatches => '没有匹配的文件。';

  @override
  String get desktopMediaImportSharedTaskSuffix => ' → 共享空间';

  @override
  String get desktopSidebarWorkspace => '我的空间';

  @override
  String get desktopHomeQuietSubtitle => '给所有热爱，留一方天地。\n放慢脚步，回到自己的节奏。';

  @override
  String get desktopHomeQuietResumeTitle => '从上次停下的地方继续';

  @override
  String get desktopHomeQuietFromMovies => '来自你的电影库';

  @override
  String get desktopHomeQuietMoment => '此刻宁静';

  @override
  String get desktopHomeQuietUnitTitles => '部影视';

  @override
  String get desktopHomeQuietUnitTracks => '首曲目';

  @override
  String get desktopHomeQuietUnitPhotos => '张照片';

  @override
  String get desktopHomeQuietUnitBooks => '本书';

  @override
  String desktopHomeQuietMoviesDetail(int count) {
    return '$count 部在看 · 值得为之停留的故事';
  }

  @override
  String desktopHomeQuietMusicDetail(String hours) {
    return '本周 $hours 小时 · 找到属于你的频率';
  }

  @override
  String desktopHomeQuietPhotosDetail(int count) {
    return '今日 +$count · 收藏转瞬即逝的美好';
  }

  @override
  String desktopHomeQuietReaderDetail(int days) {
    return '连续阅读 $days 天 · 字里行间，自有天地';
  }

  @override
  String get desktopHomeQuietInProgress => '继续观看';

  @override
  String get desktopHomeQuietMadeForMoment => '此刻聆听';

  @override
  String get desktopWeatherFeelsLabel => '体感';

  @override
  String get desktopWeatherHighLowLabel => '最高 / 最低';

  @override
  String get desktopWeatherHumidityLabel => '湿度';

  @override
  String get desktopWeatherWindLabel => '风速';

  @override
  String get desktopHoverPreviewTag => '预览';

  @override
  String get desktopSlideshowStarted => '幻灯片已开始 · 空格暂停 · Esc 退出';

  @override
  String get desktopSlideshowPaused => '已暂停';

  @override
  String get desktopPhotosMoveToFront => '移至最前';

  @override
  String get desktopPhotosRemoveFromAlbum => '从此相册移除';

  @override
  String get desktopPhotosShareLink => '分享链接';

  @override
  String get desktopPhotosNoMatchingPlaces => '没有匹配的地点';

  @override
  String get desktopPhotosSearchPlaces => '搜索地点…';

  @override
  String get desktopGlobeAutoRotate => '自动旋转';

  @override
  String get desktopGlobeRoute => '路线';

  @override
  String get desktopGlobeFlyRoute => '巡航路线';

  @override
  String get desktopGlobeStopFlight => '停止';

  @override
  String desktopReaderSessionSaved(int minutes) {
    return '已保存阅读记录 · $minutes 分钟';
  }

  @override
  String get desktopSettingsUnits => '温度单位';

  @override
  String get desktopSettingsAboutDesktopTitle => 'OmniNest 桌面端';

  @override
  String get desktopMusicAddToPlaylist => '添加到歌单…';

  @override
  String get desktopMusicRemoveFromPlaylist => '从歌单移除';

  @override
  String get desktopMusicBrowseTracks => '浏览曲目';

  @override
  String get desktopMusicPlaylistEmptyTitle => '该歌单为空';

  @override
  String get desktopFilesSaveToMyFiles => '保存到我的文件';

  @override
  String get desktopMetaLocalOnlyNote => '修改仅作用于当前媒体库，原始文件不会被改动。';

  @override
  String desktopSeriesSeasonWatched(int watched, int total) {
    return '$watched/$total 集已看';
  }

  @override
  String desktopSeriesEpisodesCount(int count) {
    return '$count 集';
  }

  @override
  String get adminLibraryAdjustReviewMode => '调整审阅模式';

  @override
  String get adminLibraryReviewManualTitle => '人工审阅入库';

  @override
  String get adminLibraryReviewManualHint => '扫描后先进入待确认清单，由管理员审核刮削结果后再入库。';

  @override
  String get adminLibraryReviewAutoTitle => '自动匹配并入库';

  @override
  String get adminLibraryReviewAutoHint => '自动采纳高置信度刮削结果并直接发布到媒体库。';

  @override
  String get adminLibraryReviewMetadataOnlyTitle => '全部识别即入库';

  @override
  String get adminLibraryReviewMetadataOnlyHint =>
      '只要在线刮削命中候选结果即自动入库，无需逐条人工确认。';

  @override
  String get desktopMusicEmptyAlbums => '暂无专辑';

  @override
  String get desktopMusicEmptyAlbumsHint => '扫描或导入带专辑标签的音乐文件后将展示在这里。';

  @override
  String get desktopMusicEmptyPlaylists => '暂无歌单';

  @override
  String get desktopMusicEmptyPlaylistsHint => '点击上方新建歌单，把常听曲目收拢到一起。';

  @override
  String get desktopMusicEmptyQueue => '播放队列为空';

  @override
  String get desktopMusicEmptyQueueHint => '双击任意曲目或点击播放专辑，接下来要播的歌曲会列在这里。';

  @override
  String get readerPdfNoOutline => '此 PDF 未包含目录';

  @override
  String get readerPdfSearching => '正在搜索…';

  @override
  String get desktopDockFolderOverview => '当前目录概览';

  @override
  String desktopDockFolderCounts(int folders, int files) {
    return '$folders 个文件夹 · $files 个文件';
  }

  @override
  String get desktopDockSpace => '所属空间';

  @override
  String get desktopDockPath => '当前路径';

  @override
  String get desktopDockFilesHint => '单击任意文件或文件夹可在此查看缩略图、属性、共享状态与版本记录。';

  @override
  String get desktopDockLibraryOverview => '图库概览';

  @override
  String get desktopDockOpenLatestPhoto => '查看最新照片';

  @override
  String get desktopDockLibraryStats => '图库统计';

  @override
  String get desktopDockPhotoCount => '照片数量';

  @override
  String get desktopDockVideoCount => '视频数量';

  @override
  String get desktopDockDateRange => '拍摄时间范围';

  @override
  String get desktopDockLoadedSize => '已加载占用';

  @override
  String get desktopDockPhotosHint =>
      '勾选照片、点击卡片右上角 i 或右键「检查信息」可查看完整 EXIF 拍摄参数。';

  @override
  String get desktopDockAudioQuality => '音质参数';

  @override
  String get desktopDockMusicHint => '单击曲目行可在此查看音质参数与快捷操作，双击立即播放。';

  @override
  String get desktopDockMoviesHint => '单击影片直达详情页；右键卡片「快速查看」可在此预览简介与参数。';

  @override
  String get desktopDockReaderHint => '单击书籍直接开始阅读；右键书籍可在此查看进度与出版信息。';

  @override
  String get desktopDockInspectorTitle => '智能检查器';

  @override
  String get desktopDockInspectorHint => '选中文件、照片或曲目后，这里会实时展示缩略图、元信息与快捷操作。';

  @override
  String get desktopDockContextInspector => '上下文检查器';

  @override
  String get desktopDockQuickJump => '快速前往';

  @override
  String get desktopFilesSharedFolders => '共享目录';

  @override
  String get desktopFilesAllShared => '全部共享文件';

  @override
  String get desktopFilesQuickViews => '快捷视图';

  @override
  String get desktopFilesRecentlyUpdated => '最近更新';

  @override
  String get desktopFilesUploadedByMe => '我上传的';

  @override
  String get desktopFilesCollaboration => '协作分享';

  @override
  String get desktopFilesManage => '管理';

  @override
  String get desktopFilesNoSubfolders => '暂无子文件夹';

  @override
  String get desktopFilesNoMatchingFolders => '未找到匹配目录';

  @override
  String get desktopFilesFullPath => '完整路径';

  @override
  String desktopSelectedItemsCount(int count) {
    return '已选 $count 项';
  }

  @override
  String desktopSelectedTotalSize(String size) {
    return '总大小 $size';
  }

  @override
  String get desktopSelectionSummary => '批量汇总';

  @override
  String get desktopFilesLinkSharingHint => '外链与协作者共享';

  @override
  String get desktopFilesNoVersionHistory => '暂无历史版本记录';

  @override
  String get desktopMusicNoFavoritePermission => '当前账号暂无收藏权限';

  @override
  String get desktopMusicLocalFavoriteOnly => '暂仅支持收藏本地曲目';

  @override
  String get desktopMusicBrowseMusic => '浏览音乐';

  @override
  String get desktopMusicCurrentLyric => '回到当前';

  @override
  String get desktopMusicEmptyLyricsHint => '为这首曲目添加歌词后，它们将随播放进度同步滚动。';

  @override
  String get desktopMusicFieldBitrate => '码率';

  @override
  String get desktopMusicFieldSampleRate => '采样率';

  @override
  String get desktopMusicFieldGenre => '流派';

  @override
  String get desktopMusicOpenAlbum => '前往专辑';

  @override
  String get desktopPhotosExifMetadata => 'EXIF 拍摄信息';

  @override
  String get desktopPhotosCameraModel => '相机型号';

  @override
  String get desktopPhotosLens => '镜头';

  @override
  String get desktopPhotosResolution => '分辨率';

  @override
  String get desktopPhotosDateTaken => '拍摄时间';

  @override
  String get desktopPhotosPhotosLabel => '照片';

  @override
  String get desktopPhotosVideosLabel => '视频';

  @override
  String get desktopPhotosShowMore => '显示更多';

  @override
  String get desktopBookUnderOneMinute => '< 1 分钟';

  @override
  String desktopBookMinutesOnly(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String desktopBookHoursOnly(int hours) {
    return '$hours 小时';
  }

  @override
  String desktopBookHoursMinutes(int hours, int minutes) {
    return '$hours 小时 $minutes 分钟';
  }

  @override
  String get desktopBookFinished => '已读完';

  @override
  String desktopBookRemainingTime(String duration) {
    return '预计剩余 $duration';
  }

  @override
  String desktopBookWeeklyTotal(String duration) {
    return '本周累计 $duration';
  }

  @override
  String get desktopBookMarkedRead => '已标记为已读';

  @override
  String get desktopBookMarkedUnread => '已标记为未读';

  @override
  String get desktopBookMarkRead => '标为已读';

  @override
  String get desktopBookMarkUnread => '标为未读';

  @override
  String desktopPagerSummary(int from, int to, String total) {
    return '显示 $from–$to / 共 $total 项';
  }

  @override
  String get desktopPagerFirst => '首页';

  @override
  String get desktopPagerPrev => '上一页';

  @override
  String get desktopPagerNext => '下一页';

  @override
  String get desktopPagerLast => '末页';

  @override
  String get desktopPagerRows => '每页';

  @override
  String desktopSubtitleCount(int count) {
    return '共 $count 条字幕轨';
  }

  @override
  String desktopSubtitleDeleteConfirm(String label) {
    return '确认删除外挂字幕「$label」？此操作无法撤销。';
  }

  @override
  String get desktopSubtitleUnknownLang => '未知语言';

  @override
  String get desktopSubtitleLangZhHans => '简体中文';

  @override
  String get desktopSubtitleLangZhHant => '繁体中文';

  @override
  String get desktopColorRecent => '最近使用';

  @override
  String get desktopHomeNewBadge => '新入库';

  @override
  String get desktopMusicLoadMore => '加载更多';

  @override
  String get desktopMusicQueueEmptyHint => '从曲库中选择曲目加入队列，编排接下来要听的歌。';

  @override
  String get desktopNpHideTranslation => '隐藏歌词翻译';

  @override
  String get desktopNpShowTranslation => '显示歌词翻译';

  @override
  String get desktopNpTranslationBadge => '译';

  @override
  String desktopPhotosTripDays(String rangeText, int days) {
    return '$rangeText · $days 天';
  }

  @override
  String desktopPhotosShowingCount(int shown, int total) {
    return '已显示 $shown / $total';
  }

  @override
  String get desktopPhotosInspectInfo => '检查信息';

  @override
  String get desktopReaderNoReading => '无阅读';

  @override
  String get desktopSeriesContinue => '继续播放';

  @override
  String get desktopSeriesWatched => '已看完';

  @override
  String get desktopSeriesExportEpisodeNfo => '导出单集 NFO';

  @override
  String desktopMediaImportSkippedDuplicates(int count) {
    return '已跳过 $count 个重复文件';
  }

  @override
  String desktopMediaImportSupportedWithHidden(String types, int count) {
    return '仅支持 $types · 已隐藏 $count 个不支持或空文件';
  }

  @override
  String desktopMediaImportSupportedOnly(String types) {
    return '支持格式：$types';
  }

  @override
  String get desktopMediaImportImportableOnly => '仅看可导入';

  @override
  String get desktopMediaImportShowAll => '显示全部';

  @override
  String get desktopMediaImportScanningDropped => '正在扫描拖入的文件与文件夹…';

  @override
  String get desktopMediaImportDropFilesOrFolders => '拖拽文件或文件夹到此处';

  @override
  String desktopMediaImportRecursiveHint(String types) {
    return '支持递归扫描子文件夹 · 格式：$types';
  }

  @override
  String get desktopMediaImportChooseFolder => '选择文件夹';

  @override
  String desktopMediaImportFolderClickToOpen(String folderLabel) {
    return '$folderLabel · 单击进入';
  }

  @override
  String get desktopMediaImportEmptyFile => '空文件 (0 B)';

  @override
  String get desktopMediaImportUnsupported => '不支持的格式';

  @override
  String desktopMediaImportFilteredItems(int count) {
    return '已过滤 $count 个未添加项目';
  }

  @override
  String desktopMediaImportUnsupportedExt(String ext) {
    return '不支持的格式 .$ext';
  }

  @override
  String desktopMediaImportMoreItemsHidden(int count) {
    return '另有 $count 项未显示';
  }

  @override
  String get desktopNpBgNoteLibrary => '使用壁纸库中的壁纸，视频、动图与极光将保持动态流动，不会修改全局桌面壁纸。';

  @override
  String get desktopNpBgNoteDynamic => '动态壁纸已开启：色彩会随音乐流动并跟随播放状态。';

  @override
  String get desktopNpBgNoteStatic => '静态背景。选择极光或频谱脉动可启用动态壁纸。';

  @override
  String get desktopNpFollowCoverColor => '跟随封面色调';

  @override
  String get desktopNpTopColor => '起始色';

  @override
  String get desktopNpBottomColor => '结束色';

  @override
  String get desktopNpGradientDirection => '渐变方向';

  @override
  String get desktopNpDirectionTopToBottom => '从上到下';

  @override
  String get desktopNpDirectionBottomToTop => '从下到上';

  @override
  String get desktopNpDirectionDiagonal => '对角渐变';

  @override
  String get desktopNpWholeLineSubtitle => '整行纯色或渐变';

  @override
  String get desktopNpHalvesSubtitle => '上下各自独立配色';

  @override
  String get desktopNpUpperHalf => '上半区';

  @override
  String get desktopNpLowerHalf => '下半区';

  @override
  String get desktopNpWholeLyric => '整行歌词';

  @override
  String get desktopNpSolid => '纯色';

  @override
  String get desktopNpStartColor => '起始色';

  @override
  String get desktopNpColor => '颜色';

  @override
  String get desktopNpEndColor => '结束色';

  @override
  String get desktopNpSizeSmall => '小';

  @override
  String get desktopNpSizeMedium => '中';

  @override
  String get desktopNpSizeLarge => '大';

  @override
  String get desktopNpCurrentLine => '当前行';

  @override
  String get desktopNpOtherLines => '其他行';

  @override
  String get desktopNpOtherLinesOpacity => '其他行不透明度';

  @override
  String get desktopNpTopBottomFade => '上下边缘渐隐';

  @override
  String get desktopNpPreviewLine1 => '晨光里的微澜静静散开';

  @override
  String get desktopNpPreviewLine2 => '呼吸慢慢沉入温柔的宁静';

  @override
  String get desktopNpPreviewLine3 => '再也没有什么需要背负';

  @override
  String get desktopGlobeClickZoomIn => '点击放大';

  @override
  String get desktopGlobeControlsHint => '拖拽旋转 · 双击或 Ctrl + 滚轮缩放 · ← → 切换地点';

  @override
  String get desktopGlobePaused => '已暂停';

  @override
  String get desktopGlobeStop => '停止';

  @override
  String get desktopGlobeZoomOut => '缩小';

  @override
  String get desktopGlobeResetZoom => '重置为 1.0× 并居中';

  @override
  String get desktopGlobeZoomIn => '放大';

  @override
  String get tasksCancelledToast => '任务已取消';

  @override
  String get tasksCancelFailed => '取消任务失败';

  @override
  String get readerPdfOutline => '目录';

  @override
  String get readerPdfJumpToPage => '跳转页码';

  @override
  String get readerPdfFitWidth => '适应宽度';

  @override
  String get readerPdfFitPage => '适应整页';

  @override
  String get readerPdfResetZoom => '重置缩放';

  @override
  String get filesDuplicateGroupsTitle => '重复文件清理';

  @override
  String get filesDuplicateKeepOriginal => '保留原件';

  @override
  String filesDuplicateGroupSummary(int count, String size) {
    return '$count 份 · 可释放 $size';
  }

  @override
  String get filesDuplicateMoveToTrash => '移入回收站';

  @override
  String filesDuplicateTrashConfirmMessage(int count) {
    return '将选中的 $count 个重复副本移入回收站？每组原件将被保留。';
  }

  @override
  String get filesDuplicateMustKeepOne => '每组重复文件至少需保留 1 份';

  @override
  String get photosBatchFavorite => '批量收藏';

  @override
  String get photosBatchUnfavorite => '取消收藏';

  @override
  String photosBatchUnfavorited(int count) {
    return '已取消收藏 $count 张照片';
  }

  @override
  String videoBrightnessValue(int percent) {
    return '亮度 $percent%';
  }

  @override
  String videoGestureLongPressSpeed(String speed) {
    return '$speed× 倍速播放中';
  }

  @override
  String get videoScreenLocked => '屏幕已锁定';

  @override
  String get videoScreenUnlocked => '已解锁屏幕';

  @override
  String get settingsHapticsLabel => '触感反馈';

  @override
  String get settingsHapticsHint => '在关键交互时提供轻微震动反馈';

  @override
  String get settingsLowPerfLabel => '低开销渲染模式';

  @override
  String get coreEnabled => '开启';

  @override
  String get coreDisabled => '关闭';

  @override
  String get musicVisualizerGroupMobileBackground => '背景外观';

  @override
  String get musicBackdropStyle => '背景样式';

  @override
  String get musicBackdropAmbientGlow => '极光氛围';

  @override
  String get musicBackdropAlbumGradient => '专辑渐变';

  @override
  String get musicBackdropBlurCover => '封面模糊';

  @override
  String get musicBackdropBlurRadius => '模糊程度';

  @override
  String get musicBackdropDarkness => '暗度遮罩';

  @override
  String get musicNpSheetShare => '分享歌曲';

  @override
  String get musicNpSheetPlaylistHint => '加入本地歌单';

  @override
  String get musicSleepOffShort => '关闭';

  @override
  String get libraryPlacesEyebrow => '足迹';

  @override
  String get libraryMoviesTopPicksEyebrow => '评分最高';

  @override
  String get libraryMoviesTopPicks => '精选推荐';

  @override
  String get libraryYourCollectionsEyebrow => '我的合集';

  @override
  String get libraryListenNowEyebrow => '现在收听';

  @override
  String get libraryPeopleYouListenToEyebrow => '你常听的艺人';

  @override
  String get libraryMoviesBadgeHdr => '4K · HDR';

  @override
  String get videoDetailShare => '分享';

  @override
  String get videoAspectFit => '完整画面';

  @override
  String get videoAspectFill => '全屏铺满';

  @override
  String get videoMuteToggle => '静音';

  @override
  String get videoUnmuteToggle => '取消静音';

  @override
  String get photosPlacesRouteTitle => '旅途足迹';

  @override
  String get photosPlacesAutoRotate => '自动旋转';

  @override
  String get photosPlacesSlideshow => '幻灯片';

  @override
  String get photosPlacesZoomIn => '放大';

  @override
  String get photosPlacesZoomOut => '缩小';

  @override
  String get photosSelectDayAll => '全选当天';

  @override
  String get readerBadgeNew => '未读';

  @override
  String get readerComicGestureHint => '轻触左右翻页 · 轻触中间呼出控制栏';

  @override
  String get bookDetailNotesTitle => '你的笔记';

  @override
  String get bookDetailNotesEmpty => '在阅读时选中文字，即可在这里查看摘录和笔记。';

  @override
  String get bookDetailStatusLabel => '状态';

  @override
  String get filesInvertSelection => '反选';

  @override
  String get filesRestoreAll => '全部恢复';

  @override
  String get adminTasksActive => '进行中';

  @override
  String get adminTasksFailed => '失败';

  @override
  String get adminTasksHistory => '历史';

  @override
  String adminFailedTasksBanner(int count) {
    return '$count 个后台任务执行失败';
  }

  @override
  String get adminHideSensitive => '隐藏敏感项';

  @override
  String get adminRevokeOtherSessions => '注销其余会话';

  @override
  String get musicHomeMadeForThisMoment => '为此刻而选';

  @override
  String get musicHomeFromYourQueue => '来自你的队列';

  @override
  String get musicHomeUpNext => '接下来';

  @override
  String get musicNewPlaylistHint => '收藏你喜欢的歌曲';

  @override
  String get musicFavoritesHeadTitle => '我喜欢的音乐';

  @override
  String get musicHistoryThisWeek => '本周';

  @override
  String get musicCollectionEyebrowPlaylist => '播放列表';

  @override
  String get musicCollectionEyebrowAlbum => '专辑';

  @override
  String get musicSourcesAndAccounts => '音源与账号';

  @override
  String get musicVisualizerLyricGlow => '发光';

  @override
  String get musicBackdropWallpaperLibrary => '壁纸库';

  @override
  String get musicBackdropPlain => '纯色';

  @override
  String get musicNpSheetAppearanceTitle => '外观';

  @override
  String get musicNpTabBackground => '背景';

  @override
  String get musicNpTabLyrics => '歌词';

  @override
  String get musicNpPresetAuto => '自动';

  @override
  String get musicNpPresetSunset => '日落';

  @override
  String get musicNpPresetOcean => '海洋';

  @override
  String get musicNpPresetForest => '森林';

  @override
  String get musicNpPresetRose => '玫瑰';

  @override
  String get musicNpPresetMono => '黑白';

  @override
  String get musicNpPreviewLineBefore => '耙子在砾石上留下纹路';

  @override
  String get musicNpPreviewLine => '花园永远不会完工';

  @override
  String get musicNpPreviewLineAfter => '只是暂时停下';

  @override
  String get musicNpColourFor => '着色对象';

  @override
  String get musicNpCurrentLine => '当前句';

  @override
  String get musicNpOtherLines => '其他句子';

  @override
  String get musicNpSize => '字号';

  @override
  String get musicNpSizeSmall => '小';

  @override
  String get musicNpSizeMedium => '中';

  @override
  String get musicNpSizeLarge => '大';

  @override
  String get musicNpFade => '上下渐隐';

  @override
  String get musicNpFollowCover => '跟随封面颜色';

  @override
  String get musicNpOtherOpacity => '其他句子透明度';

  @override
  String get musicNpResetDefault => '恢复默认';

  @override
  String get musicNpActionQueue => '队列';

  @override
  String get musicNpActionAppearance => '外观';

  @override
  String get musicNpMask => '遮罩';

  @override
  String get musicPlaylistNameRequired => '给歌单起个名字';

  @override
  String get musicPlaylistNamePlaceholder => '例如：深夜';

  @override
  String get musicClear => '清除';

  @override
  String get libraryStatsMovies => '电影';

  @override
  String get libraryFeatureFilmsEyebrow => '院线大片';

  @override
  String get libraryTvSeriesEyebrow => '电视剧集';

  @override
  String get libraryFromYourShelfEyebrow => '来自你的书架';

  @override
  String get libraryNewMoviesTitle => '新增影片';

  @override
  String get libraryRecentlyAddedEyebrow => '最近新增';

  @override
  String get libraryHeartedEyebrow => '已收藏';

  @override
  String get libraryTimelineEyebrow => '时间线';

  @override
  String get libraryCollectionsEyebrow => '合集';

  @override
  String get libraryTravelEyebrow => '旅行';

  @override
  String libraryItemsCount(int count) {
    return '$count 项';
  }

  @override
  String get libraryCreateFirstPlaylist => '创建第一个歌单';

  @override
  String get libraryCollectYourFavourites => '把你喜欢的曲目收进来';

  @override
  String photosDayItemCount(int count) {
    return '$count 项';
  }

  @override
  String photosDaySelectedOf(int selected, int total) {
    return '已选 $selected / $total';
  }

  @override
  String get readerDetailReadAgain => '再读一遍';

  @override
  String readerDetailPageChip(int number) {
    return '第 $number 页';
  }

  @override
  String get readerDetailOnBookshelf => '已在书架';

  @override
  String get readerDetailShowAllChapters => '显示全部章节';

  @override
  String get readerDetailShowFewerChapters => '收起章节';

  @override
  String get readerDetailReadingChapter => '阅读中';

  @override
  String get readerDetailPlates => '图版';

  @override
  String readerDetailVolumeContents(int volume) {
    return '第 $volume 卷 · 目录';
  }

  @override
  String readerDetailChapterNumber(int number) {
    return '第 $number 章';
  }

  @override
  String readerDetailVolumeChip(int number) {
    return '第 $number 卷';
  }

  @override
  String get readerDetailDirectionRtl => '从右到左';

  @override
  String get readerDetailDirectionLtr => '从左到右';

  @override
  String get readerDetailRelatedSameSeries => '同一系列与作者';

  @override
  String get readerDetailRelatedSameAuthor => '该作者的更多作品';

  @override
  String get readerDetailYouMayAlsoLike => '你可能也喜欢';

  @override
  String get readerDetailManageBook => '管理书籍';

  @override
  String get readerDetailManageEditState => '标题、作者、简介、标签';

  @override
  String get readerDetailManageReparseState => '重新读取文件以获取页数与章节';

  @override
  String readerDetailManageFilesState(String format, int pages) {
    return '$format · $pages 页';
  }

  @override
  String get readerDetailFilesTitle => '文件';

  @override
  String get readerDetailFilePages => '页数';

  @override
  String get readerDetailFileSource => '来源';

  @override
  String get readerDetailParsingReadable => '可阅读';

  @override
  String get readerDetailComicArchiveFormat => '漫画压缩包（CBZ）';

  @override
  String get readerDetailExportNotes => '导出笔记';

  @override
  String get readerDetailNotesExported => '笔记已导出';

  @override
  String get readerDetailCopied => '已复制';

  @override
  String get readerDetailMarkFinished => '标为已读完';

  @override
  String get readerDetailMarkUnread => '标为未读';

  @override
  String get readerDetailMarkedFinished => '已标为读完';

  @override
  String get readerDetailResetToUnread => '已重置为未读';

  @override
  String get readerDetailRemoveFromLibrary => '从书库移除';

  @override
  String get readerDetailReparseQueued => '重新解析已入队';

  @override
  String get readerDetailViewTasks => '查看任务';

  @override
  String get readerDetailFavorite => '收藏';

  @override
  String get readerDetailHighlights => '摘录';

  @override
  String get desktopMoviesManageMedia => '管理媒体';

  @override
  String get desktopMoviesManageEditState => '标题、年份、简介、演员';

  @override
  String get desktopMoviesManageNotMatched => '尚未匹配';

  @override
  String get desktopMoviesManageMatched => '已与 TMDB 匹配';

  @override
  String desktopMoviesManageSubtitlesState(int count) {
    return '$count 条字幕';
  }

  @override
  String desktopMoviesManageFilesState(int count) {
    return '$count 个文件';
  }

  @override
  String get desktopMoviesManageExportNfoState => '将标题信息保存为 .nfo 文件';

  @override
  String get desktopSeriesManageSubtitlesState => '字幕按分集管理';

  @override
  String get desktopMoviesManageTranscodeOn => '为慢速网络生成更轻的副本';

  @override
  String get desktopMoviesTranscodeAdminManaged => '转码由管理员管理';

  @override
  String get desktopMoviesIssueNoMetadata => '尚无元数据';

  @override
  String get desktopMoviesIssueNoSubtitles => '没有字幕';

  @override
  String get desktopMoviesIssueNoSubtitlesHint => '上传 .srt 或 .vtt 文件即可带字幕观看。';

  @override
  String get desktopMoviesIssueMatchAction => '匹配';

  @override
  String get desktopMoviesIssueAddAction => '添加';

  @override
  String get desktopMoviesInWatchlist => '已在想看';

  @override
  String get desktopMoviesCopyLink => '复制链接';

  @override
  String get desktopMoviesRemovedFromHistory => '已从历史中移除';

  @override
  String get desktopMoviesUndo => '撤销';

  @override
  String get desktopMoviesProbeQueued => '探测已入队';

  @override
  String get desktopMoviesViewTasks => '查看任务';

  @override
  String get desktopMoviesMarkAllWatched => '全部标为已看';

  @override
  String get desktopMoviesMarkAllUnwatched => '全部标为未看';

  @override
  String get desktopMoviesMarkSeasonWatched => '本季全部标为已看';

  @override
  String get desktopMoviesMarkSeasonUnwatched => '本季全部标为未看';

  @override
  String desktopMoviesResumeAt(int percent) {
    return '继续 · $percent%';
  }

  @override
  String seriesEpisodesWatchedProgress(int watched, int total) {
    return '已看 $watched / $total 集';
  }

  @override
  String seriesEpisodesSeasonsSummary(int total, int seasons) {
    return '共 $total 集 · $seasons 季';
  }

  @override
  String get desktopMoviesSubtitleRemoveConfirm => '移除这条字幕？';

  @override
  String get desktopMoviesSubtitleRemoveConfirmHint => '外挂字幕文件将从此标题解除关联。';

  @override
  String get desktopMoviesSpecVideo => '视频';

  @override
  String get desktopMoviesSpecAudio => '音频';

  @override
  String accountStatusTasksAttention(int count) {
    return '$count 个任务需要关注';
  }

  @override
  String get videoExternalWebFallback =>
      '外部存储媒体不支持服务端转码，当前浏览器无法解码该音视频格式。请使用桌面端或移动端客户端播放，或先复制到 OmniNest。';

  @override
  String get statusProviderS3External => '外部 S3 存储';

  @override
  String get statusProviderRcloneExternal => '外部网盘 (Rclone)';

  @override
  String get statusManagementReadOnly => '只读引用';

  @override
  String get statusScopeSystem => '全站共享';

  @override
  String get statusScopeUser => '仅本人可见';

  @override
  String get statusHealthOffline => '离线';

  @override
  String get adminStorageProviderLabel => '存储来源类型';

  @override
  String get adminStorageExternalAccount => '外部存储账户';

  @override
  String get adminStorageExternalAccountEmpty =>
      '暂无可用的外部存储账户，请先在外部存储中绑定并激活对应账户。';

  @override
  String get adminStorageRelativeRootHint =>
      '相对根目录（默认为 . 表示根目录，例如 movies 或 media/4k）';

  @override
  String get adminStorageDirectAccessible => '允许客户端直连预签名 URL';

  @override
  String get adminStorageDirectAccessibleHint =>
      '开启后客户端直接向对象存储拉流以节省服务器带宽。请确保 Bucket 已配置 HTTPS 与 CORS（允许 GET/HEAD 与 Range/Content-Range），并留意公网下行流量费用。';

  @override
  String get adminStoragePresignTtlSeconds => '预签名有效期（秒）';

  @override
  String get adminStoragePresignTtlHint => '范围 300–21600 秒（默认 7200 秒 / 2 小时）';

  @override
  String get adminStorageDirectPlayTag => '直连';

  @override
  String get adminStorageProxyPlayTag => '代理';

  @override
  String get adminStorageSaveSettings => '保存设置';

  @override
  String get adminStorageUpdated => '存储位置已更新';

  @override
  String get videoSourceManaged => '托管存储';

  @override
  String get videoSourceLocalMount => '本机挂载';

  @override
  String get videoSourceExternalS3 => '外部 S3';

  @override
  String get videoSourceExternalRclone => '外部网盘';

  @override
  String get videoInfoStorageSource => '存储来源';

  @override
  String get videoPromoteToManaged => '复制到 OmniNest';

  @override
  String get videoSaveToPersonalDrive => '另存到个人网盘';

  @override
  String get videoPromoteQueued => '已提交复制任务，可在任务中心查看进度';

  @override
  String get videoExternalTranscodeHint =>
      '外部引用媒体默认流式播放，不支持直接服务端转码；如需转码请先复制到 OmniNest。';

  @override
  String get desktopBackdropTextOnWallpaper => '壁纸上文字色';

  @override
  String get desktopBackdropTextOnWallpaperDesc => '按壁纸明暗手动指定页面前景文字极性';

  @override
  String get desktopBackdropInkAuto => '自动';

  @override
  String get desktopBackdropInkLight => '浅色';

  @override
  String get desktopBackdropInkDark => '深色';

  @override
  String get adminRoleColorLabel => '角色标识色';

  @override
  String get videoMetadataStatusManual => '手动编辑';

  @override
  String get videoMetadataStatusFailed => '匹配失败';

  @override
  String get taskTypePhotoAiAnalysis => '照片 AI 分析';

  @override
  String get taskTypeThumbnail => '缩略图生成';

  @override
  String get taskTypeMediaAutoImport => '媒体自动导入';

  @override
  String get taskTypeFileSecurityScan => '文件安全扫描';

  @override
  String get taskTypeComicParse => '漫画解析';

  @override
  String get taskTypeMusicScan => '音乐库扫描';

  @override
  String get taskTypeVideoScan => '影视库扫描';

  @override
  String get taskTypeVideoTranscode => '视频转码';

  @override
  String get taskTypeBookParse => '电子书解析';

  @override
  String get taskTypeStorageRecalculate => '存储用量重算';

  @override
  String get taskTypeBackgroundDefault => '后台任务';

  @override
  String get weekdayShortMon => '一';

  @override
  String get weekdayShortTue => '二';

  @override
  String get weekdayShortWed => '三';

  @override
  String get weekdayShortThu => '四';

  @override
  String get weekdayShortFri => '五';

  @override
  String get weekdayShortSat => '六';

  @override
  String get weekdayShortSun => '日';

  @override
  String desktopPhraseConfirmPrompt(String phrase) {
    return '请输入“$phrase”以确认';
  }

  @override
  String get videoClearHistoryConfirm => '确定清空观看历史吗？清空后仍可在提示条中立即撤销。';

  @override
  String get adminRolePermissionAutoReadHint => '写入、管理类权限会自动包含同域读取访问能力。';

  @override
  String get adminRoleBuiltinEditHint => '内置角色保留原有标识，你可以在此微调其业务模块权限与共享空间能力。';

  @override
  String adminMatrixUnsavedCount(int count) {
    return '$count 项未保存';
  }

  @override
  String get adminMatrixRevert => '还原';

  @override
  String adminOtherLibraryMusicSummary(int tracks, int albums, int artists) {
    return '$tracks 首曲目 · $albums 张专辑 · $artists 位艺人';
  }

  @override
  String adminOtherLibraryPhotoSummary(int photos, int videos, int albums) {
    return '$photos 张照片 · $videos 段视频 · $albums 个相册';
  }

  @override
  String adminOtherLibraryReaderSummary(int total, int reading) {
    return '$total 项已索引 · $reading 本在读';
  }

  @override
  String get desktopBackdropPreview => '预览';

  @override
  String get desktopBackdropUseAsBackdrop => '设为壁纸';

  @override
  String desktopBackdropQuotaUsed(String used, String limit) {
    return '已用 $used / $limit';
  }

  @override
  String get desktopBackdropPlayVideoSound => '播放视频声音';

  @override
  String get desktopBackdropPlayVideoSoundDesc => '为动态视频壁纸开启环境音播放';

  @override
  String get desktopBackdropFitDesc => '铺满裁切填满画面，适应完整保留整张图像';

  @override
  String get desktopBackdropAlignDesc => '壁纸裁切铺满时的画面聚焦位置';

  @override
  String get desktopBackdropDimDesc => '调节遮罩浓度，保持前景文字清晰可读';

  @override
  String get desktopBackdropBlurDesc => '柔化底层壁纸细节，减少视觉干扰';

  @override
  String get weatherSettingsStopDeviceLocation => '停止定位';

  @override
  String get profileRemoveAvatarConfirmMessage => '将移除当前自定义头像，并恢复为姓名首字母头像。';

  @override
  String profileSessionRevokeConfirmMessage(String device) {
    return '确定将“$device”下线吗？该设备需要重新登录。';
  }

  @override
  String get adminConfigInvalidBanner => '保存前请先修正格式无效的数值或容量配置项。';

  @override
  String get adminConfigDependsOnParent => '所属总开关关闭时，此配置项不会生效。';

  @override
  String get adminRoleCreateCustomCard => '创建自定义角色';

  @override
  String get adminRoleRestoreDefaults => '恢复默认权限';

  @override
  String get adminLibraryViewLastScan => '查看最近扫描';

  @override
  String get adminLibraryDisableSource => '停用媒体源';

  @override
  String get adminLibraryEnableSource => '启用媒体源';

  @override
  String get adminStorageProbeAction => '探测状态';

  @override
  String get adminStorageProbeDone => '存储健康状态已刷新';

  @override
  String adminStorageProbeReachable(int latencyMs) {
    return '连通正常（$latencyMs ms）';
  }

  @override
  String adminStorageProbeUnreachable(String reason) {
    return '暂不可达：$reason';
  }

  @override
  String adminOAuthDeleteTitle(String provider) {
    return '移除 $provider OAuth 应用？';
  }

  @override
  String adminOAuthDeleteMessage(String provider) {
    return '将删除 $provider 的客户端凭据配置。重新配置前，用户无法发起新的 OAuth 授权。';
  }

  @override
  String adminOAuthDeleted(String provider) {
    return '已移除 $provider OAuth 应用';
  }

  @override
  String get desktopSetupDoneBanner => '初始化已完成，请使用新创建的管理员账号登录。';

  @override
  String get desktopBookFromStart => '从头阅读';

  @override
  String desktopComicPagePosition(int current, int total) {
    return '第 $current / $total 页';
  }

  @override
  String get desktopBookActivityLast7 => '近 7 天';

  @override
  String get desktopBookActivityLast14 => '近 14 天';

  @override
  String desktopBookActivityActiveDays(int active, int total) {
    return '$active/$total 天活跃';
  }

  @override
  String desktopBookActivityDailyAvg(String duration) {
    return '活跃日均 $duration';
  }

  @override
  String desktopBookActivityLongestStreak(int days) {
    return '最长连续 $days 天';
  }

  @override
  String get desktopBookActivityThisTitle => '本作阅读记录';

  @override
  String get desktopBookActivityCurrentPosition => '当前位置';

  @override
  String get desktopBookActivityReadingMode => '阅读方式';

  @override
  String get desktopBookActivityNotStarted => '尚未开始阅读';

  @override
  String get desktopBookActivityAlsoReading => '同时在读';

  @override
  String get desktopMoviesChannelSpotlight => '精选聚焦';

  @override
  String get desktopMoviesSurpriseMe => '随便看看';

  @override
  String get desktopMoviesFilterUnwatched => '未看';

  @override
  String get desktopMoviesFilterTopRated => '高分 8+';

  @override
  String get desktopMoviesFilter4k => '4K 超清';

  @override
  String get desktopMoviesFilterWatching => '追更中';

  @override
  String get desktopMoviesFilterOngoing => '连载中';

  @override
  String get desktopMoviesFilterEnded => '已完结';

  @override
  String get desktopMoviesDecadeAll => '全部年代';

  @override
  String get desktopMoviesDecade2020s => '2020 年代';

  @override
  String get desktopMoviesDecade2010s => '2010 年代';

  @override
  String get desktopMoviesDecadeClassic => '更早经典';

  @override
  String get desktopMoviesViewPoster => '海报墙';

  @override
  String get desktopMoviesViewShowcase => '剧照宽卡';

  @override
  String get desktopMoviesSortTitle => '名称';

  @override
  String get desktopMoviesContinueFilms => '继续观影';

  @override
  String get desktopMoviesContinueSeries => '正在追更';

  @override
  String get desktopMoviesContinueAnime => '正在追番';

  @override
  String desktopMoviesStatFilms(int count) {
    return '$count 部影片';
  }

  @override
  String desktopMoviesStatSeries(int count) {
    return '$count 部剧集';
  }

  @override
  String desktopMoviesStatAnime(int count) {
    return '$count 部番剧';
  }

  @override
  String desktopMoviesStat4k(int count) {
    return '$count 部 4K';
  }

  @override
  String desktopMoviesStatUnwatched(int count) {
    return '$count 部未看';
  }

  @override
  String desktopMoviesStatOngoing(int count) {
    return '$count 部连载';
  }

  @override
  String desktopMoviesStatWatching(int count) {
    return '$count 部在追';
  }

  @override
  String desktopMoviesStatAvgRating(String rating) {
    return '均分 ★ $rating';
  }

  @override
  String desktopMoviesAllLibraryCount(int count) {
    return '全部片库 · $count';
  }

  @override
  String get desktopMoviesFacetStatus => '状态';

  @override
  String get desktopMoviesFacetGenre => '类型';

  @override
  String get desktopReaderFacetCategory => '分类';

  @override
  String get desktopMoviesFacetRegion => '地区';

  @override
  String get desktopMoviesFacetYear => '年份';

  @override
  String get desktopMoviesDecade2000s => '2000 年代';

  @override
  String get desktopMoviesToggleFilters => '筛选';

  @override
  String get desktopBookChaptersSortAsc => '正序';

  @override
  String get desktopBookChaptersSortDesc => '倒序';

  @override
  String get desktopBookChaptersJumpCurrent => '定位当前';

  @override
  String desktopBookChaptersReadSummary(int read, int total) {
    return '已读 $read/$total';
  }

  @override
  String desktopBookChaptersSubCount(int count) {
    return '$count 节';
  }

  @override
  String desktopBookChaptersShowMore(int remaining) {
    return '显示更多（剩余 $remaining 项）';
  }

  @override
  String get desktopBookChaptersNoMatches => '没有匹配的章节';

  @override
  String get desktopBookChaptersStartHere => '从此处开始阅读';

  @override
  String get desktopComicCatalogViewTree => '目录树';

  @override
  String get desktopComicCatalogViewCards => '卡片';

  @override
  String get desktopComicNodeSeason => '季';

  @override
  String get desktopComicNodeVolume => '卷';

  @override
  String get desktopComicNodeChapter => '话';

  @override
  String get desktopComicNodeCollection => '合集';

  @override
  String get desktopComicNodeExtra => '番外';

  @override
  String get readerAnnotationsEmptyHint => '选中正文即可划线或添加想法';

  @override
  String get readerBookmarksEmptyHint => '点击顶部书签按钮可记录当前位置';

  @override
  String get readerSettingsGroupAppearance => '外观与光感';

  @override
  String get readerSettingsGroupTypography => '版式与字体';

  @override
  String get readerSettingsGroupExperience => '阅读体验';

  @override
  String get readerExtractLocalMetadata => '重新提取本地信息';

  @override
  String get readerExtractLocalSuccess => '已从本地文件重新提取元数据';

  @override
  String get readerMatchMetadata => '在线匹配';

  @override
  String get readerMatchMetadataTitle => '在线匹配书目';

  @override
  String get readerMatchMetadataSearchHint => '输入书名或作者关键词';

  @override
  String get readerMatchMetadataIsbnHint => 'ISBN（可选）';

  @override
  String get readerMatchMetadataAllProviders => '全部来源';

  @override
  String get readerMatchMetadataProviderCustom => '自定义网关';

  @override
  String get readerMatchMetadataSearching => '正在从已启用的书目源检索候选…';

  @override
  String get readerMatchMetadataNoResults =>
      '未找到匹配候选，请尝试精简书名、补充 ISBN 或在配置中心启用更多刮削源';

  @override
  String get readerMatchMetadataApply => '应用所选';

  @override
  String get readerMatchMetadataApplied => '已应用匹配的图书元数据';

  @override
  String get readerMatchMetadataFieldsTitle => '选择要写入的字段（默认仅勾选当前为空的项目）';

  @override
  String get readerMatchMetadataCover => '封面';

  @override
  String readerMatchMetadataScore(int score) {
    return '匹配度 $score%';
  }

  @override
  String get readerMatchMetadataSelectCandidateHint => '选择一条候选以预览并勾选要写入的字段';

  @override
  String get readerBackfillLocalMetadata => '补全本地元数据';

  @override
  String get readerBackfillLocalQueued => '已提交本地元数据批量补全任务';

  @override
  String get readerBatchScrapeMetadata => '批量在线刮削';

  @override
  String get readerBatchScrapeQueued => '已提交批量在线刮削任务';

  @override
  String get readerDetailManageExtractLocalState => '从本地文件重新提取简介、分类与出版社';

  @override
  String get readerDetailManageMatchState => '按书名或 ISBN 在线检索并按字段补全信息';

  @override
  String get adminConfigReaderLocalIntro => '扫描 EPUB 简介页兜底';

  @override
  String get adminConfigReaderLocalIntroDescription =>
      'EPUB OPF 缺失简介时，扫描前 3 节内明确题为“内容简介”等页面作为本地兜底。';

  @override
  String get adminConfigReaderScrapeEnabled => '启用图书在线元数据刮削';

  @override
  String get adminConfigReaderScrapeEnabledDescription =>
      '允许从 Bangumi、Google Books、Open Library 或自定义网关在线检索并补全图书元数据。';

  @override
  String get adminConfigReaderScrapeAutoOnImport => '导入时自动在线刮削';

  @override
  String get adminConfigReaderScrapeAutoOnImportDescription =>
      '导入并提取本地元数据后仍缺少简介时，自动排队执行在线刮削。';

  @override
  String get adminConfigReaderScrapeProxyUrl => '图书刮削出站代理';

  @override
  String get adminConfigReaderScrapeProxyUrlDescription =>
      '可选 HTTP 代理地址（如 http://127.0.0.1:7897），留空直连；便于国内访问海外书目源。';

  @override
  String get adminConfigReaderBangumiEnabled => '启用 Bangumi 刮削源';

  @override
  String get adminConfigReaderBangumiEnabledDescription =>
      '国内直连可用，适合漫画、轻小说、日系及部分中文出版图书元数据匹配。';

  @override
  String get adminConfigReaderBangumiUrl => 'Bangumi API 地址';

  @override
  String get adminConfigReaderCustomBaseUrl => '自定义图书元数据网关地址';

  @override
  String get adminConfigReaderCustomBaseUrlDescription =>
      '可选自建聚合或反代网关基础地址（兼容 /search 与 /isbn 接口规范）。';

  @override
  String get adminConfigReaderCustomApiKey => '自定义图书元数据网关密钥';

  @override
  String get readerStatusLocalExtracted => '本地已提取';

  @override
  String get readerStatusUnmatched => '未匹配';

  @override
  String get readerOverviewEmptyHint => '可从本地文件重新提取简介与标签，或通过在线书目源匹配补全。';

  @override
  String get readerMatchFieldFill => '补全';

  @override
  String get readerMatchFieldReplace => '覆盖';

  @override
  String get readerMatchSelectEmpty => '仅选空项';

  @override
  String get readerMatchSelectAll => '全选';

  @override
  String readerMatchResultsCount(int count) {
    return '匹配结果 · $count';
  }

  @override
  String readerMatchSelectedCount(int selected, int total) {
    return '已选 $selected / $total';
  }

  @override
  String get readerMatchFooterHint => '应用前自动保留本地快照，可随时恢复';

  @override
  String readerMatchTabCandidates(int count) {
    return '候选 ($count)';
  }

  @override
  String readerMatchTabFields(int selected, int total) {
    return '字段 ($selected/$total)';
  }

  @override
  String get metadataMatchBackToCandidates => '返回候选';

  @override
  String get metadataMatchTapToInspect => '点选任一候选以预览并确认写入';

  @override
  String metadataMatchLocalCurrent(String value) {
    return '本地：$value';
  }

  @override
  String get metadataMatchSearch => '搜索';

  @override
  String get metadataMatchAuxIsbn => 'ISBN';

  @override
  String get metadataMatchAuxYear => '年份';

  @override
  String get metadataMatchYearHint => '发行年份（可选，如 2017）';

  @override
  String get videoMatchSearchHint => '输入片名、原名或关键词';

  @override
  String get videoMatchTitleMovie => '在线匹配影片';

  @override
  String get videoMatchTitleSeries => '在线匹配剧集';

  @override
  String get videoMatchAllProviders => '全部来源';

  @override
  String get videoMatchConfirmScrape => '确认并开始刮削';

  @override
  String get videoMatchFooterHint => '确认后入队异步刮削，自动同步海报、背景图与演职员';

  @override
  String get videoMatchCompareHeading => '匹配映射对照';

  @override
  String get videoMatchOverviewHeading => '剧情简介';

  @override
  String get videoMatchScopePosters => '海报与背景图';

  @override
  String get videoMatchScopeCast => '演职员表';

  @override
  String get videoMatchScopeRatings => '评分与分级';

  @override
  String get videoMatchScopeEpisodes => '分季与分集信息';

  @override
  String get videoMatchSelectCandidateHint => '选择一条候选以预览海报、剧情与年份信息';

  @override
  String get videoMatchNoResultsHint => '未找到匹配候选，请尝试精简片名、改用原名或清空年份后重搜';

  @override
  String get musicMatchTitle => '在线匹配曲目';

  @override
  String get musicMatchSearchHint => '输入歌名、专辑名或关键词';

  @override
  String get musicMatchAuxArtist => '艺人';

  @override
  String get musicMatchArtistHint => '艺人名（可选）';

  @override
  String get musicMatchAllProviders => '全部来源';

  @override
  String get musicMatchFieldCover => '专辑封面';

  @override
  String get musicMatchFieldReleaseDate => '发行日期';

  @override
  String get musicMatchFieldTrackDisc => '轨号 / 碟号';

  @override
  String get musicMatchFieldLyrics => '同步歌词 (LRCLIB)';

  @override
  String musicMatchLyricsSynced(int lines) {
    return '已匹配同步 LRC · $lines 行';
  }

  @override
  String musicMatchLyricsPlain(int lines) {
    return '已匹配纯文本歌词 · $lines 行';
  }

  @override
  String get musicMatchLyricsLoading => '正在从 LRCLIB 检索同步歌词…';

  @override
  String get musicMatchLyricsNotFound => 'LRCLIB 未找到该版本歌词';

  @override
  String get musicMatchFooterHint => '应用前自动保留本地标签快照，可随时恢复';

  @override
  String get musicMatchSelectCandidateHint => '选择一条候选以核对高清封面、曲目信息与同步歌词';

  @override
  String get musicMatchNoResultsHint => '未找到匹配曲目，请尝试精简歌名、补充或清空艺人后重试';

  @override
  String get musicTrackSpecsHeading => '音频参数';

  @override
  String get musicScrapeLibraryForceLabel => '同时覆盖已匹配曲目（强制重刮）';

  @override
  String get musicScrapeLibraryConfirmIncremental =>
      '将优先使用 iTunes 与 MusicBrainz 为尚未匹配的本地曲目补全元数据、高清封面与 LRCLIB 同步歌词，不会覆盖你手动编辑过的内容。';

  @override
  String get musicMatchLyricsDisabled => 'LRCLIB 歌词源未在配置中心开启';

  @override
  String get metadataMatchConfigRequiredTitle => '刮削源尚未启用或配置';

  @override
  String get metadataMatchOpenConfigCenter => '前往配置中心';

  @override
  String get metadataMatchRecheck => '重新检测';

  @override
  String get metadataMatchContactAdmin => '请联系管理员在配置中心开启对应刮削源后再试';

  @override
  String get tasksBackgroundNotificationChannelDesc => '上传、下载、扫描等后台任务的完成与失败提醒';

  @override
  String get errorNotFound => '请求的资源不存在';

  @override
  String get errorTaskNotFound => '任务不存在或已被清理';

  @override
  String get errorResourceInUse => '资源当前正在使用中';

  @override
  String get errorFileLifecycleConflict => '文件正在删除或变更中，请稍后重试';

  @override
  String get errorMediaNotFound => '媒体条目不存在';

  @override
  String get errorMusicPlatformNotConnected => '尚未连接该音乐平台账号';

  @override
  String get errorMusicPlatformAuthExpired => '音乐平台授权已过期，请重新登录';

  @override
  String get errorBookNotFound => '阅读条目不存在';

  @override
  String get errorBackdropNotFound => '背景素材不存在';

  @override
  String get errorDownloadSizeExceeded => '文件大小超出下载上限';

  @override
  String get videoSubtitleSize => '字幕字号';

  @override
  String get videoSubtitleOffset => '字幕偏移';

  @override
  String get videoSubtitleOffsetReset => '归零';

  @override
  String get videoSubtitleColor => '字幕颜色';

  @override
  String get videoSubtitleColorWhite => '白色';

  @override
  String get videoSubtitleColorYellow => '暖黄';

  @override
  String get videoSubtitleBackground => '字幕背景';

  @override
  String get videoSubtitleBgNone => '无';

  @override
  String get videoSubtitleBgTranslucent => '半透';

  @override
  String get videoSubtitleBgSolid => '深底';

  @override
  String get videoAutoplayNext => '自动连播下一集';

  @override
  String get accountEntryBackdropDefaultSubtitle => '壁纸与环境氛围';

  @override
  String accountEntryBackdropActiveSubtitle(String title) {
    return '当前壁纸 · $title';
  }

  @override
  String get photosInspectorDetailsTitle => '文件与拍摄详情';

  @override
  String get photosInspectorAddedAt => '添加时间';

  @override
  String get photosInspectorFormatAndSize => '格式与大小';

  @override
  String get photosInspectorCoordsCopied => '已复制坐标';

  @override
  String get readerOpdsSectionTitle => 'OPDS 外部阅读器接入';

  @override
  String get readerOpdsEnabledBadge => '已启用';

  @override
  String get readerOpdsDisabledBadge => '默认关闭（请在系统配置开启 reader.opds.enabled）';

  @override
  String get readerOpdsGenerateToken => '生成令牌';

  @override
  String get readerOpdsDialogCreateTitle => '生成 OPDS 独立应用令牌';

  @override
  String get readerOpdsDialogCreateDesc =>
      '此令牌仅供 KOReader、静读天下、Panels 等外部阅读器通过 HTTP Basic 认证访问书库，绝不暴露账号主密码。';

  @override
  String get readerOpdsClientLabel => '设备或客户端名称';

  @override
  String get readerOpdsClientHint => '例如：Kindle KOReader / iPad Panels';

  @override
  String get readerOpdsValidDaysLabel => '有效天数（留空则长期有效）';

  @override
  String get readerOpdsTokenCreatedTitle => '令牌已生成（仅显示一次）';

  @override
  String get readerOpdsTokenCreatedDesc =>
      '请立即复制下方令牌，作为外部阅读器 HTTP Basic 认证的密码（用户名为当前登录账号）。关闭后将无法再次查看明文。';

  @override
  String get readerOpdsCopyToken => '复制令牌';

  @override
  String get readerOpdsTokenSavedAck => '我已妥善保存';

  @override
  String readerOpdsCopiedFeedback(String label) {
    return '已复制 $label';
  }

  @override
  String get readerOpdsTokenLabel => 'OPDS 令牌';

  @override
  String readerOpdsRevokedFeedback(String label) {
    return '已吊销令牌「$label」';
  }

  @override
  String get readerOpdsEndpoint12Label =>
      'OPDS 1.2 (Atom XML · KOReader / 静读天下)';

  @override
  String get readerOpdsEndpoint20Label => 'OPDS 2.0 (JSON · Thorium / Panels)';

  @override
  String get readerOpdsEndpoint12CopyLabel => 'OPDS 1.2 地址';

  @override
  String get readerOpdsEndpoint20CopyLabel => 'OPDS 2.0 地址';

  @override
  String get readerOpdsCopyUrlTooltip => '复制地址';

  @override
  String get readerOpdsEmptyTokens => '尚未创建 OPDS 令牌。点击上方「生成令牌」为外部阅读器签发独立只读凭据。';

  @override
  String readerOpdsTokenPrefixMeta(String prefix, String usage) {
    return '前缀 $prefix... · $usage';
  }

  @override
  String readerOpdsLastUsedAt(String date) {
    return '最近使用 $date';
  }

  @override
  String get readerOpdsNeverUsed => '尚未使用';

  @override
  String get readerOpdsRevokeAction => '吊销';

  @override
  String readerDuplicatesTitle(int count) {
    return '语义重复书审计 ($count)';
  }

  @override
  String get readerDuplicatesRescan => '重新扫描';

  @override
  String get readerDuplicatesMigrateNotes => '合并时迁移批注、书签与书单归属';

  @override
  String get readerDuplicatesDeleteSources => '同步删除冗余副本的源文件';

  @override
  String get readerDuplicatesEmpty => '未检测到跨格式或同 ISBN 的疑似重复书目。';

  @override
  String get readerDuplicatesMatchIsbn => '同 ISBN';

  @override
  String get readerDuplicatesMatchTitleAuthor => '同名同作者';

  @override
  String get readerDuplicatesMerging => '合并中...';

  @override
  String get readerDuplicatesKeepAndMerge => '保留所选并合并';

  @override
  String get readerDuplicatesConfirmDeleteTitle => '确认合并并永久删除源文件？';

  @override
  String readerDuplicatesConfirmDeleteBody(int count) {
    return '将保留所选版本并永久删除其余 $count 份冗余副本的网盘源文件（不可恢复）。是否继续？';
  }

  @override
  String get readerDuplicatesConfirmDeleteAction => '确认合并并删除';

  @override
  String readerDuplicatesMergedFeedback(
    int removed,
    int annotations,
    int bookmarks,
    int collections,
  ) {
    return '已合并 $removed 份副本（迁移批注 $annotations、书签 $bookmarks、书单 $collections）';
  }

  @override
  String readerDuplicatesCandidateMeta(
    String size,
    int percent,
    int annotations,
    int bookmarks,
  ) {
    return '$size · $percent% · 批注 $annotations · 书签 $bookmarks';
  }

  @override
  String get adminConfigInvalidNumber => '请输入有效的数值';
}
