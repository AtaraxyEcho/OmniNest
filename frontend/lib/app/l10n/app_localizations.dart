// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'OmniNest'**
  String get appName;

  /// No description provided for @mobileNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get mobileNavHome;

  /// No description provided for @mobileNavFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get mobileNavFiles;

  /// No description provided for @mobileNavMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get mobileNavMusic;

  /// No description provided for @mobileNavVisual.
  ///
  /// In en, this message translates to:
  /// **'Visual'**
  String get mobileNavVisual;

  /// No description provided for @mobileNavReader.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get mobileNavReader;

  /// No description provided for @mobileOfflineBanner.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Some actions are unavailable.'**
  String get mobileOfflineBanner;

  /// No description provided for @fullscreenEnterShortcut.
  ///
  /// In en, this message translates to:
  /// **'Full screen (F11)'**
  String get fullscreenEnterShortcut;

  /// No description provided for @fullscreenExitShortcut.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen (F11)'**
  String get fullscreenExitShortcut;

  /// No description provided for @portalImmersiveModeEnter.
  ///
  /// In en, this message translates to:
  /// **'Immersive mode'**
  String get portalImmersiveModeEnter;

  /// No description provided for @portalImmersiveModeExit.
  ///
  /// In en, this message translates to:
  /// **'Exit immersive mode'**
  String get portalImmersiveModeExit;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search files, books, videos…'**
  String get searchHint;

  /// No description provided for @searchEmptyQuery.
  ///
  /// In en, this message translates to:
  /// **'Enter keywords to start searching'**
  String get searchEmptyQuery;

  /// No description provided for @searchEmptyResult.
  ///
  /// In en, this message translates to:
  /// **'No matching results found'**
  String get searchEmptyResult;

  /// No description provided for @searchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed'**
  String get searchFailed;

  /// No description provided for @searchScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchScopeAll;

  /// No description provided for @searchGroupFile.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get searchGroupFile;

  /// No description provided for @searchGroupBook.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get searchGroupBook;

  /// No description provided for @searchGroupVideo.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get searchGroupVideo;

  /// No description provided for @searchGroupMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get searchGroupMusic;

  /// No description provided for @searchGroupPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get searchGroupPhoto;

  /// No description provided for @searchGroupCommand.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get searchGroupCommand;

  /// No description provided for @searchPaletteHint.
  ///
  /// In en, this message translates to:
  /// **'Search media, music, books, files, or type a command…'**
  String get searchPaletteHint;

  /// No description provided for @searchFooterNavigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get searchFooterNavigate;

  /// No description provided for @searchFooterSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get searchFooterSelect;

  /// No description provided for @searchFooterFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get searchFooterFilter;

  /// No description provided for @searchFooterClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get searchFooterClose;

  /// No description provided for @tasksTimeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String tasksTimeMinutesAgo(Object count);

  /// No description provided for @tasksTimeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} hr ago'**
  String tasksTimeHoursAgo(Object count);

  /// No description provided for @tasksTimeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String tasksTimeDaysAgo(Object count);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String settingsLoadFailed(Object error);

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get settingsLanguageChinese;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsNotification.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotification;

  /// No description provided for @settingsNotificationEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable notifications'**
  String get settingsNotificationEnable;

  /// No description provided for @settingsNotificationEnableHint.
  ///
  /// In en, this message translates to:
  /// **'Receive push notifications'**
  String get settingsNotificationEnableHint;

  /// No description provided for @settingsEmailNotification.
  ///
  /// In en, this message translates to:
  /// **'Email notifications'**
  String get settingsEmailNotification;

  /// No description provided for @settingsEmailNotificationHint.
  ///
  /// In en, this message translates to:
  /// **'Receive important notifications via email'**
  String get settingsEmailNotificationHint;

  /// No description provided for @settingsSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Sync and offline'**
  String get settingsSyncOffline;

  /// No description provided for @settingsSyncOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Manage online sync status and offline content'**
  String get settingsSyncOfflineHint;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security and devices'**
  String get settingsSecurity;

  /// No description provided for @settingsSecurityHint.
  ///
  /// In en, this message translates to:
  /// **'Manage your password and active sessions'**
  String get settingsSecurityHint;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About OmniNest'**
  String get settingsAbout;

  /// No description provided for @settingsAboutHint.
  ///
  /// In en, this message translates to:
  /// **'Version 0.1.0'**
  String get settingsAboutHint;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Initial Setup'**
  String get setupTitle;

  /// No description provided for @setupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create the super administrator account for this OmniNest instance.'**
  String get setupSubtitle;

  /// No description provided for @setupUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Setup is not ready'**
  String get setupUnavailableTitle;

  /// No description provided for @setupUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Configure OMNINEST_SETUP_TOKEN with at least 32 characters on the server, then restart the backend.'**
  String get setupUnavailableMessage;

  /// No description provided for @setupToken.
  ///
  /// In en, this message translates to:
  /// **'Setup token'**
  String get setupToken;

  /// No description provided for @setupTokenHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the setup token configured on the server'**
  String get setupTokenHint;

  /// No description provided for @setupInstanceName.
  ///
  /// In en, this message translates to:
  /// **'Instance name'**
  String get setupInstanceName;

  /// No description provided for @setupInstanceNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an instance name'**
  String get setupInstanceNameRequired;

  /// No description provided for @setupDefaultLocale.
  ///
  /// In en, this message translates to:
  /// **'Default locale'**
  String get setupDefaultLocale;

  /// No description provided for @setupDefaultTimezone.
  ///
  /// In en, this message translates to:
  /// **'Default time zone'**
  String get setupDefaultTimezone;

  /// No description provided for @setupDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get setupDisplayName;

  /// No description provided for @setupEmail.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get setupEmail;

  /// No description provided for @setupConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get setupConfirmPassword;

  /// No description provided for @setupPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'The super administrator password must be between 8 and 64 characters and at most 72 UTF-8 bytes'**
  String get setupPasswordLength;

  /// No description provided for @setupTwoFactorSection.
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Verification'**
  String get setupTwoFactorSection;

  /// No description provided for @setupTwoFactorHint.
  ///
  /// In en, this message translates to:
  /// **'This deployment requires two-factor verification for the super administrator: scan the QR code with an authenticator app and enter the 6-digit code to finish setup.'**
  String get setupTwoFactorHint;

  /// No description provided for @setupTwoFactorGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate QR code'**
  String get setupTwoFactorGenerate;

  /// No description provided for @setupTwoFactorRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate secret'**
  String get setupTwoFactorRegenerate;

  /// No description provided for @setupTwoFactorGenerateFirst.
  ///
  /// In en, this message translates to:
  /// **'Generate the two-factor QR code and enter the verification code first'**
  String get setupTwoFactorGenerateFirst;

  /// No description provided for @setupTwoFactorGoLogin.
  ///
  /// In en, this message translates to:
  /// **'Backup codes saved, continue to sign in'**
  String get setupTwoFactorGoLogin;

  /// No description provided for @setupPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get setupPasswordMismatch;

  /// No description provided for @setupCreateAdmin.
  ///
  /// In en, this message translates to:
  /// **'Create super administrator'**
  String get setupCreateAdmin;

  /// No description provided for @setupRetryStatus.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get setupRetryStatus;

  /// No description provided for @setupStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to read setup status'**
  String get setupStatusFailed;

  /// No description provided for @setupCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create super administrator'**
  String get setupCreateFailed;

  /// No description provided for @setupAdminCreated.
  ///
  /// In en, this message translates to:
  /// **'Super administrator created'**
  String get setupAdminCreated;

  /// No description provided for @setupAutoLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Super administrator created, but automatic sign-in failed. Please sign in manually.'**
  String get setupAutoLoginFailed;

  /// No description provided for @setupSecureNotice.
  ///
  /// In en, this message translates to:
  /// **'The setup token is only used for initialization and is not stored on this device.'**
  String get setupSecureNotice;

  /// No description provided for @setupLanguageSelector.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get setupLanguageSelector;

  /// No description provided for @setupLanguageChineseSimplified.
  ///
  /// In en, this message translates to:
  /// **'中文（简体）'**
  String get setupLanguageChineseSimplified;

  /// No description provided for @setupTwoFactorOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get setupTwoFactorOptional;

  /// No description provided for @setupTwoFactorRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get setupTwoFactorRequired;

  /// No description provided for @setupTwoFactorOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'You can enable two-factor authentication now by scanning the QR code and verifying a 6-digit code. You can also skip it and enable it later.'**
  String get setupTwoFactorOptionalHint;

  /// No description provided for @setupDisplayNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a display name.'**
  String get setupDisplayNameRequired;

  /// No description provided for @setupUsernameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use 3–32 characters: lowercase letters, digits, . _ -, starting with a letter.'**
  String get setupUsernameInvalid;

  /// No description provided for @setupPasswordStrengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get setupPasswordStrengthWeak;

  /// No description provided for @setupPasswordStrengthFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get setupPasswordStrengthFair;

  /// No description provided for @setupPasswordStrengthGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get setupPasswordStrengthGood;

  /// No description provided for @setupPasswordStrengthStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get setupPasswordStrengthStrong;

  /// No description provided for @setupSectionInstance.
  ///
  /// In en, this message translates to:
  /// **'Instance'**
  String get setupSectionInstance;

  /// No description provided for @setupSectionAdmin.
  ///
  /// In en, this message translates to:
  /// **'Administrator account'**
  String get setupSectionAdmin;

  /// No description provided for @setupFeatureFiles.
  ///
  /// In en, this message translates to:
  /// **'Files · multi-provider storage'**
  String get setupFeatureFiles;

  /// No description provided for @setupFeatureMedia.
  ///
  /// In en, this message translates to:
  /// **'Video · music · photos'**
  String get setupFeatureMedia;

  /// No description provided for @setupFeatureReader.
  ///
  /// In en, this message translates to:
  /// **'Reader · offline sync'**
  String get setupFeatureReader;

  /// No description provided for @adminSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search…'**
  String get adminSearchHint;

  /// No description provided for @adminNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching data found.'**
  String get adminNoMatch;

  /// No description provided for @adminClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get adminClearFilters;

  /// No description provided for @notificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationTitle;

  /// No description provided for @notificationTitleWithCount.
  ///
  /// In en, this message translates to:
  /// **'Notifications ({count})'**
  String notificationTitleWithCount(Object count);

  /// No description provided for @notificationNoTitle.
  ///
  /// In en, this message translates to:
  /// **'No title'**
  String get notificationNoTitle;

  /// No description provided for @notificationLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load notifications'**
  String get notificationLoadFailed;

  /// No description provided for @notificationEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get notificationEmpty;

  /// No description provided for @notificationEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'New notifications will appear here'**
  String get notificationEmptyHint;

  /// No description provided for @coreSignOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get coreSignOutConfirmTitle;

  /// No description provided for @coreSignOutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to continue.'**
  String get coreSignOutConfirmMessage;

  /// No description provided for @notificationForegroundToastView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get notificationForegroundToastView;

  /// No description provided for @notificationForegroundToastToggle.
  ///
  /// In en, this message translates to:
  /// **'In-app new notification toasts'**
  String get notificationForegroundToastToggle;

  /// No description provided for @notificationForegroundToastToggleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show a lightweight toast when a notification arrives'**
  String get notificationForegroundToastToggleSubtitle;

  /// No description provided for @notificationQuietHours.
  ///
  /// In en, this message translates to:
  /// **'Do Not Disturb'**
  String get notificationQuietHours;

  /// No description provided for @profileNotificationEmail.
  ///
  /// In en, this message translates to:
  /// **'Email notifications'**
  String get profileNotificationEmail;

  /// No description provided for @profileNotificationEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Receive notifications by email; requires the administrator to enable the mail channel'**
  String get profileNotificationEmailHint;

  /// No description provided for @notificationQuietHoursHint.
  ///
  /// In en, this message translates to:
  /// **'Suppress toasts and sounds during this period'**
  String get notificationQuietHoursHint;

  /// No description provided for @notificationQuietHoursStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get notificationQuietHoursStart;

  /// No description provided for @notificationQuietHoursEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get notificationQuietHoursEnd;

  /// No description provided for @notificationContentHidden.
  ///
  /// In en, this message translates to:
  /// **'New notification'**
  String get notificationContentHidden;

  /// No description provided for @notificationFilterAllLabel.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notificationFilterAllLabel;

  /// No description provided for @notificationFilterUnreadLabel.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationFilterUnreadLabel;

  /// No description provided for @notificationMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationMarkAllRead;

  /// No description provided for @notificationMarkAllReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to mark all as read. Try again.'**
  String get notificationMarkAllReadFailed;

  /// No description provided for @notificationMarkReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to mark as read. Try again.'**
  String get notificationMarkReadFailed;

  /// No description provided for @notificationDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete notification'**
  String get notificationDelete;

  /// No description provided for @notificationClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear notifications'**
  String get notificationClearAll;

  /// No description provided for @notificationClearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all notifications?'**
  String get notificationClearConfirmTitle;

  /// No description provided for @notificationClearConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes every notification for the current account.'**
  String get notificationClearConfirmMessage;

  /// No description provided for @notificationDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete notification. Try again.'**
  String get notificationDeleteFailed;

  /// No description provided for @notificationClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear notifications. Try again.'**
  String get notificationClearFailed;

  /// No description provided for @notificationTypeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get notificationTypeCompleted;

  /// No description provided for @notificationTypeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get notificationTypeFailed;

  /// No description provided for @notificationTypeShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get notificationTypeShare;

  /// No description provided for @notificationTypeTaskCompleted.
  ///
  /// In en, this message translates to:
  /// **'Task Completed'**
  String get notificationTypeTaskCompleted;

  /// No description provided for @notificationTypeTaskCompletedDesc.
  ///
  /// In en, this message translates to:
  /// **'Async task completed successfully'**
  String get notificationTypeTaskCompletedDesc;

  /// No description provided for @notificationTypeTaskFailed.
  ///
  /// In en, this message translates to:
  /// **'Task Failed'**
  String get notificationTypeTaskFailed;

  /// No description provided for @notificationTypeTaskFailedDesc.
  ///
  /// In en, this message translates to:
  /// **'Async task execution failed'**
  String get notificationTypeTaskFailedDesc;

  /// No description provided for @notificationTypeShareAccess.
  ///
  /// In en, this message translates to:
  /// **'Share Access'**
  String get notificationTypeShareAccess;

  /// No description provided for @notificationTypeShareAccessDesc.
  ///
  /// In en, this message translates to:
  /// **'Someone accessed your share link'**
  String get notificationTypeShareAccessDesc;

  /// No description provided for @notificationTypeSystemMessage.
  ///
  /// In en, this message translates to:
  /// **'System Message'**
  String get notificationTypeSystemMessage;

  /// No description provided for @notificationTypeSystemMessageDesc.
  ///
  /// In en, this message translates to:
  /// **'System-level notification'**
  String get notificationTypeSystemMessageDesc;

  /// No description provided for @notificationTypeMetadataScrape.
  ///
  /// In en, this message translates to:
  /// **'Metadata Scrape'**
  String get notificationTypeMetadataScrape;

  /// No description provided for @notificationTypeMetadataScrapeDesc.
  ///
  /// In en, this message translates to:
  /// **'Media metadata scraping completed'**
  String get notificationTypeMetadataScrapeDesc;

  /// No description provided for @notificationTypeShareVisited.
  ///
  /// In en, this message translates to:
  /// **'Share Visited'**
  String get notificationTypeShareVisited;

  /// No description provided for @notificationTypeShareVisitedDesc.
  ///
  /// In en, this message translates to:
  /// **'Your share link was visited'**
  String get notificationTypeShareVisitedDesc;

  /// No description provided for @notificationTypeStorageWarning.
  ///
  /// In en, this message translates to:
  /// **'Storage Warning'**
  String get notificationTypeStorageWarning;

  /// No description provided for @notificationTypeStorageWarningDesc.
  ///
  /// In en, this message translates to:
  /// **'Storage usage is running high'**
  String get notificationTypeStorageWarningDesc;

  /// No description provided for @notificationTypeNewDeviceLogin.
  ///
  /// In en, this message translates to:
  /// **'New Device Login'**
  String get notificationTypeNewDeviceLogin;

  /// No description provided for @notificationTypeNewDeviceLoginDesc.
  ///
  /// In en, this message translates to:
  /// **'New device login detected'**
  String get notificationTypeNewDeviceLoginDesc;

  /// No description provided for @notificationTypePasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password Changed'**
  String get notificationTypePasswordChanged;

  /// No description provided for @notificationTypePasswordChangedDesc.
  ///
  /// In en, this message translates to:
  /// **'Account password was changed'**
  String get notificationTypePasswordChangedDesc;

  /// No description provided for @notificationTypeSecurityThreat.
  ///
  /// In en, this message translates to:
  /// **'Security Threat'**
  String get notificationTypeSecurityThreat;

  /// No description provided for @notificationTypeSecurityThreatDesc.
  ///
  /// In en, this message translates to:
  /// **'Suspicious file upload activity detected'**
  String get notificationTypeSecurityThreatDesc;

  /// No description provided for @notificationTypeSecurityScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Security Scan Failed'**
  String get notificationTypeSecurityScanFailed;

  /// No description provided for @notificationTypeSecurityScanFailedDesc.
  ///
  /// In en, this message translates to:
  /// **'A file failed the security scan and was quarantined'**
  String get notificationTypeSecurityScanFailedDesc;

  /// No description provided for @notificationTypesHeader.
  ///
  /// In en, this message translates to:
  /// **'Notification Types'**
  String get notificationTypesHeader;

  /// No description provided for @notificationEmailTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test email'**
  String get notificationEmailTestTitle;

  /// No description provided for @notificationEmailTestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a test email with the current SMTP settings to verify the configuration.'**
  String get notificationEmailTestSubtitle;

  /// No description provided for @notificationEmailTestAction.
  ///
  /// In en, this message translates to:
  /// **'Send test email'**
  String get notificationEmailTestAction;

  /// No description provided for @notificationEmailTestConfirm.
  ///
  /// In en, this message translates to:
  /// **'This sends a test email using the current SMTP settings. Continue?'**
  String get notificationEmailTestConfirm;

  /// No description provided for @notificationEmailTestRecipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient (optional)'**
  String get notificationEmailTestRecipient;

  /// No description provided for @notificationEmailTestRecipientHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to send to the current admin\'s address'**
  String get notificationEmailTestRecipientHint;

  /// No description provided for @notificationEmailTestSent.
  ///
  /// In en, this message translates to:
  /// **'Test email sent'**
  String get notificationEmailTestSent;

  /// No description provided for @notificationTypeAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification type management'**
  String get notificationTypeAdminTitle;

  /// No description provided for @notificationTypeAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable notification types globally; disabled types are not delivered to any user.'**
  String get notificationTypeAdminSubtitle;

  /// No description provided for @notificationTypeAdminEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notification types.'**
  String get notificationTypeAdminEmpty;

  /// No description provided for @notificationTypeAdminConfirm.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get notificationTypeAdminConfirm;

  /// No description provided for @notificationTypeAdminUpdated.
  ///
  /// In en, this message translates to:
  /// **'Notification type updated'**
  String get notificationTypeAdminUpdated;

  /// No description provided for @notificationTypeAdminToggleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Set \"{label}\" to {state}?'**
  String notificationTypeAdminToggleConfirm(String label, String state);

  /// No description provided for @notificationTypeAdminStateEnabled.
  ///
  /// In en, this message translates to:
  /// **'enabled'**
  String get notificationTypeAdminStateEnabled;

  /// No description provided for @notificationTypeAdminStateDisabled.
  ///
  /// In en, this message translates to:
  /// **'disabled'**
  String get notificationTypeAdminStateDisabled;

  /// No description provided for @notificationTimeNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get notificationTimeNow;

  /// No description provided for @notificationTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String notificationTimeMinutes(Object n);

  /// No description provided for @notificationTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{n} hr'**
  String notificationTimeHours(Object n);

  /// No description provided for @notificationTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String notificationTimeDays(Object n);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileBackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back to Portal'**
  String get profileBackTooltip;

  /// No description provided for @profileAvatarFormatError.
  ///
  /// In en, this message translates to:
  /// **'Only JPG, PNG, WebP formats are supported'**
  String get profileAvatarFormatError;

  /// No description provided for @profileAvatarSizeError.
  ///
  /// In en, this message translates to:
  /// **'Avatar size cannot exceed 5MB'**
  String get profileAvatarSizeError;

  /// No description provided for @profileAvatarSuccess.
  ///
  /// In en, this message translates to:
  /// **'Avatar updated successfully'**
  String get profileAvatarSuccess;

  /// No description provided for @profileAvatarFailed.
  ///
  /// In en, this message translates to:
  /// **'Avatar upload failed, please retry'**
  String get profileAvatarFailed;

  /// No description provided for @profileEditAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get profileEditAvatar;

  /// No description provided for @profileUnknownUser.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get profileUnknownUser;

  /// No description provided for @profileEmailNotSet.
  ///
  /// In en, this message translates to:
  /// **'Email not set'**
  String get profileEmailNotSet;

  /// No description provided for @profileRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get profileRole;

  /// No description provided for @profileRoleSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Super Admin'**
  String get profileRoleSuperAdmin;

  /// No description provided for @envSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The photo behind everything'**
  String get envSheetSubtitle;

  /// No description provided for @envSheetLibrary.
  ///
  /// In en, this message translates to:
  /// **'YOUR LIBRARY'**
  String get envSheetLibrary;

  /// No description provided for @envSheetBehavior.
  ///
  /// In en, this message translates to:
  /// **'BEHAVIOR'**
  String get envSheetBehavior;

  /// No description provided for @envSheetLive.
  ///
  /// In en, this message translates to:
  /// **'Live environment'**
  String get envSheetLive;

  /// No description provided for @envSheetLiveSub.
  ///
  /// In en, this message translates to:
  /// **'Blur and dim follow the active space'**
  String get envSheetLiveSub;

  /// No description provided for @envSheetActive.
  ///
  /// In en, this message translates to:
  /// **'ACTIVE'**
  String get envSheetActive;

  /// No description provided for @envSheetUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload image'**
  String get envSheetUpload;

  /// No description provided for @envSheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'No environment images yet'**
  String get envSheetEmpty;

  /// No description provided for @profileGroupAppearance.
  ///
  /// In en, this message translates to:
  /// **'APPEARANCE'**
  String get profileGroupAppearance;

  /// No description provided for @profileGroupSecurity.
  ///
  /// In en, this message translates to:
  /// **'SECURITY'**
  String get profileGroupSecurity;

  /// No description provided for @profileGroupServer.
  ///
  /// In en, this message translates to:
  /// **'SERVER'**
  String get profileGroupServer;

  /// No description provided for @profileGroupAbout.
  ///
  /// In en, this message translates to:
  /// **'ABOUT'**
  String get profileGroupAbout;

  /// No description provided for @profileRowAccountInfo.
  ///
  /// In en, this message translates to:
  /// **'Account info'**
  String get profileRowAccountInfo;

  /// No description provided for @profileAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Avatar · name · email'**
  String get profileAccountSubtitle;

  /// No description provided for @profileRowChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get profileRowChangePassword;

  /// No description provided for @profileRowTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Two-factor'**
  String get profileRowTwoFactor;

  /// No description provided for @profileRowSessions.
  ///
  /// In en, this message translates to:
  /// **'Devices & sessions'**
  String get profileRowSessions;

  /// No description provided for @profileSessionsCurrent.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get profileSessionsCurrent;

  /// No description provided for @profileSessionsRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get profileSessionsRevoke;

  /// No description provided for @profileSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No other active sessions'**
  String get profileSessionsEmpty;

  /// No description provided for @profileSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get profileSaveChanges;

  /// No description provided for @profileResetChanges.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get profileResetChanges;

  /// No description provided for @profileDisplayNameField.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get profileDisplayNameField;

  /// No description provided for @profileEmailField.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileEmailField;

  /// No description provided for @profileChangeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get profileChangeAvatar;

  /// No description provided for @profileThemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get profileThemeLabel;

  /// No description provided for @profileLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get profileLanguageLabel;

  /// No description provided for @profileFontScaleLabel.
  ///
  /// In en, this message translates to:
  /// **'Font scale'**
  String get profileFontScaleLabel;

  /// No description provided for @profileServerAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get profileServerAddress;

  /// No description provided for @profileSwitchServer.
  ///
  /// In en, this message translates to:
  /// **'Switch server'**
  String get profileSwitchServer;

  /// No description provided for @envSheetClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all images'**
  String get envSheetClearAll;

  /// No description provided for @envSheetSeparate.
  ///
  /// In en, this message translates to:
  /// **'Separate images per device'**
  String get envSheetSeparate;

  /// No description provided for @envSheetSeparateSub.
  ///
  /// In en, this message translates to:
  /// **'Pick a backdrop for each device class'**
  String get envSheetSeparateSub;

  /// No description provided for @envSheetUploadHint.
  ///
  /// In en, this message translates to:
  /// **'JPG / PNG / WEBP and short videos'**
  String get envSheetUploadHint;

  /// No description provided for @profileRowEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Backdrop library'**
  String get profileRowEnvironment;

  /// No description provided for @profileRowTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme & appearance'**
  String get profileRowTheme;

  /// No description provided for @profileRowNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get profileRowNotifications;

  /// No description provided for @profileRowSecurity.
  ///
  /// In en, this message translates to:
  /// **'Password · 2FA · devices'**
  String get profileRowSecurity;

  /// No description provided for @profileRowServer.
  ///
  /// In en, this message translates to:
  /// **'Server info'**
  String get profileRowServer;

  /// No description provided for @profileRowAbout.
  ///
  /// In en, this message translates to:
  /// **'About OmniNest'**
  String get profileRowAbout;

  /// No description provided for @profileFooterTag.
  ///
  /// In en, this message translates to:
  /// **'OmniNest · self-hosted media for one household'**
  String get profileFooterTag;

  /// No description provided for @profileRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get profileRoleAdmin;

  /// No description provided for @profileRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get profileRoleMember;

  /// No description provided for @profileUnreadNotifications.
  ///
  /// In en, this message translates to:
  /// **'Unread notifications'**
  String get profileUnreadNotifications;

  /// No description provided for @profileLastLogin.
  ///
  /// In en, this message translates to:
  /// **'Last login'**
  String get profileLastLogin;

  /// No description provided for @profileToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get profileToday;

  /// No description provided for @profileAccountStatus.
  ///
  /// In en, this message translates to:
  /// **'Account status'**
  String get profileAccountStatus;

  /// No description provided for @profileStatusNormal.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get profileStatusNormal;

  /// No description provided for @profileAccountInfo.
  ///
  /// In en, this message translates to:
  /// **'Account Info'**
  String get profileAccountInfo;

  /// No description provided for @profileSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileSectionAccount;

  /// No description provided for @profileSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & language'**
  String get profileSectionAppearance;

  /// No description provided for @profileSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get profileSectionNotifications;

  /// No description provided for @profileSectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security & devices'**
  String get profileSectionSecurity;

  /// No description provided for @profileSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileSectionAbout;

  /// No description provided for @profileManageBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Manage background'**
  String get profileManageBackdrop;

  /// No description provided for @profileUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get profileUsername;

  /// No description provided for @profileEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileEmail;

  /// No description provided for @profileUserId.
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get profileUserId;

  /// No description provided for @profileChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get profileChangePassword;

  /// No description provided for @profileChangePasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your account password'**
  String get profileChangePasswordSubtitle;

  /// No description provided for @profileWeatherCity.
  ///
  /// In en, this message translates to:
  /// **'Weather City'**
  String get profileWeatherCity;

  /// No description provided for @profileWeatherCityHint.
  ///
  /// In en, this message translates to:
  /// **'Set the weather display city, leave empty to use GPS or system default'**
  String get profileWeatherCityHint;

  /// No description provided for @profileWeatherCityPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Enter city name, e.g. Beijing, Shanghai'**
  String get profileWeatherCityPlaceholder;

  /// No description provided for @profileWeatherCitySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileWeatherCitySave;

  /// No description provided for @profileWeatherCityNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set (GPS / System default)'**
  String get profileWeatherCityNotSet;

  /// No description provided for @profileWeatherCitySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save city preference: {error}'**
  String profileWeatherCitySaveFailed(Object error);

  /// No description provided for @profileNotificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification Settings'**
  String get profileNotificationSettings;

  /// No description provided for @profileNotificationMasterSwitch.
  ///
  /// In en, this message translates to:
  /// **'Master Switch'**
  String get profileNotificationMasterSwitch;

  /// No description provided for @profileNotificationMasterSwitchHint.
  ///
  /// In en, this message translates to:
  /// **'Disable to stop all notifications'**
  String get profileNotificationMasterSwitchHint;

  /// No description provided for @profileNotificationTypesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load notification types'**
  String get profileNotificationTypesLoadFailed;

  /// No description provided for @profileNotificationSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save notification preferences. Try again.'**
  String get profileNotificationSaveFailed;

  /// No description provided for @profileNotificationSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get profileNotificationSound;

  /// No description provided for @profileNotificationSoundHint.
  ///
  /// In en, this message translates to:
  /// **'Play sound on notification'**
  String get profileNotificationSoundHint;

  /// No description provided for @profileNotificationPreview.
  ///
  /// In en, this message translates to:
  /// **'Notification Preview'**
  String get profileNotificationPreview;

  /// No description provided for @profileNotificationPreviewHint.
  ///
  /// In en, this message translates to:
  /// **'Show message content in notifications'**
  String get profileNotificationPreviewHint;

  /// No description provided for @profileNotificationTypes.
  ///
  /// In en, this message translates to:
  /// **'Notification Types ({count})'**
  String profileNotificationTypes(Object count);

  /// No description provided for @profileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String profileLoadFailed(Object error);

  /// No description provided for @profileSessionManagement.
  ///
  /// In en, this message translates to:
  /// **'Session Management'**
  String get profileSessionManagement;

  /// No description provided for @profileSessionManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View and manage current login sessions'**
  String get profileSessionManagementSubtitle;

  /// No description provided for @profileActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'Active Sessions'**
  String get profileActiveSessions;

  /// No description provided for @profileNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No active sessions'**
  String get profileNoSessions;

  /// No description provided for @profileSessionDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get profileSessionDevice;

  /// No description provided for @profileSessionIp.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get profileSessionIp;

  /// No description provided for @profileSessionLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last Active'**
  String get profileSessionLastActive;

  /// No description provided for @profileSessionExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get profileSessionExpires;

  /// No description provided for @profileRevokeSession.
  ///
  /// In en, this message translates to:
  /// **'Revoke Session'**
  String get profileRevokeSession;

  /// No description provided for @profileRevokeSessionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Revoke Session?'**
  String get profileRevokeSessionConfirm;

  /// No description provided for @profileRevokeSessionMessage.
  ///
  /// In en, this message translates to:
  /// **'The device will be forcibly signed out and will need to sign in again.'**
  String get profileRevokeSessionMessage;

  /// No description provided for @profileSessionRevoked.
  ///
  /// In en, this message translates to:
  /// **'Session revoked'**
  String get profileSessionRevoked;

  /// No description provided for @profileSessionRevokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Revocation failed, please retry'**
  String get profileSessionRevokeFailed;

  /// No description provided for @profileSessionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load sessions'**
  String get profileSessionsLoadFailed;

  /// No description provided for @profileSessionCurrentDevice.
  ///
  /// In en, this message translates to:
  /// **'Current Device'**
  String get profileSessionCurrentDevice;

  /// No description provided for @changePasswordOldPassword.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get changePasswordOldPassword;

  /// No description provided for @changePasswordNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get changePasswordNewPassword;

  /// No description provided for @changePasswordEnterNew.
  ///
  /// In en, this message translates to:
  /// **'Please enter new password'**
  String get changePasswordEnterNew;

  /// No description provided for @changePasswordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get changePasswordMinLength;

  /// No description provided for @changePasswordStrengthTooShort.
  ///
  /// In en, this message translates to:
  /// **'Too short'**
  String get changePasswordStrengthTooShort;

  /// No description provided for @changePasswordMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at most 64 characters and 72 UTF-8 bytes'**
  String get changePasswordMaxLength;

  /// No description provided for @changePasswordConfirmNew.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get changePasswordConfirmNew;

  /// No description provided for @loginTwoFactorTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Verification'**
  String get loginTwoFactorTitle;

  /// No description provided for @loginInitialPasswordChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get loginInitialPasswordChangeTitle;

  /// No description provided for @loginInitialPasswordChangeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your administrator gave you a temporary password. Replace it to continue.'**
  String get loginInitialPasswordChangeSubtitle;

  /// No description provided for @loginInitialPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get loginInitialPasswordLabel;

  /// No description provided for @loginInitialPasswordConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get loginInitialPasswordConfirmLabel;

  /// No description provided for @loginInitialPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get loginInitialPasswordMismatch;

  /// No description provided for @loginInitialPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'Use 8 to 64 characters.'**
  String get loginInitialPasswordLength;

  /// No description provided for @loginInitialPasswordChangeAction.
  ///
  /// In en, this message translates to:
  /// **'Save password and continue'**
  String get loginInitialPasswordChangeAction;

  /// No description provided for @loginTwoFactorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code from your authenticator app to sign in'**
  String get loginTwoFactorSubtitle;

  /// No description provided for @loginTwoFactorCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get loginTwoFactorCodeLabel;

  /// No description provided for @loginTwoFactorCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get loginTwoFactorCodeHint;

  /// No description provided for @loginTwoFactorUseBackupHint.
  ///
  /// In en, this message translates to:
  /// **'You can also enter a one-time backup code (XXXX-XXXX)'**
  String get loginTwoFactorUseBackupHint;

  /// No description provided for @loginTwoFactorVerifyAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Verify and sign in'**
  String get loginTwoFactorVerifyAndSignIn;

  /// No description provided for @loginTwoFactorBackToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get loginTwoFactorBackToLogin;

  /// No description provided for @twoFactorEnrollTitle.
  ///
  /// In en, this message translates to:
  /// **'Set Up Two-Factor Verification'**
  String get twoFactorEnrollTitle;

  /// No description provided for @twoFactorEnrollSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your role requires two-factor verification. Complete setup to continue'**
  String get twoFactorEnrollSubtitle;

  /// No description provided for @twoFactorEnrollPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Login password'**
  String get twoFactorEnrollPasswordLabel;

  /// No description provided for @twoFactorEnrollPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your login password'**
  String get twoFactorEnrollPasswordHint;

  /// No description provided for @twoFactorEnrollContinue.
  ///
  /// In en, this message translates to:
  /// **'Next: scan QR code'**
  String get twoFactorEnrollContinue;

  /// No description provided for @twoFactorEnrollScanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code with your authenticator app, or copy the secret to add it manually'**
  String get twoFactorEnrollScanHint;

  /// No description provided for @twoFactorEnrollSecretLabel.
  ///
  /// In en, this message translates to:
  /// **'Copy secret'**
  String get twoFactorEnrollSecretLabel;

  /// No description provided for @twoFactorEnrollConfirmCode.
  ///
  /// In en, this message translates to:
  /// **'Confirm and enable'**
  String get twoFactorEnrollConfirmCode;

  /// No description provided for @twoFactorEnrollBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup codes'**
  String get twoFactorEnrollBackupTitle;

  /// No description provided for @twoFactorEnrollBackupHint.
  ///
  /// In en, this message translates to:
  /// **'These one-time backup codes are shown only once. Save them to recover access if you lose your authenticator.'**
  String get twoFactorEnrollBackupHint;

  /// No description provided for @twoFactorEnrollBackupSavedCheck.
  ///
  /// In en, this message translates to:
  /// **'I have saved the backup codes'**
  String get twoFactorEnrollBackupSavedCheck;

  /// No description provided for @twoFactorEnrollSavedAndFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish and sign in'**
  String get twoFactorEnrollSavedAndFinish;

  /// No description provided for @twoFactorCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get twoFactorCopied;

  /// No description provided for @twoFactorCopyCodes.
  ///
  /// In en, this message translates to:
  /// **'Copy all backup codes'**
  String get twoFactorCopyCodes;

  /// No description provided for @twoFactorDisableHint.
  ///
  /// In en, this message translates to:
  /// **'After disabling, sign-in will no longer require a verification code.'**
  String get twoFactorDisableHint;

  /// No description provided for @profileTwoFactorTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Verification'**
  String get profileTwoFactorTitle;

  /// No description provided for @profileTwoFactorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protect sign-in with one-time verification codes'**
  String get profileTwoFactorSubtitle;

  /// No description provided for @profileTwoFactorEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get profileTwoFactorEnabled;

  /// No description provided for @profileTwoFactorDisabled.
  ///
  /// In en, this message translates to:
  /// **'Not enabled'**
  String get profileTwoFactorDisabled;

  /// No description provided for @profileTwoFactorRequiredBadge.
  ///
  /// In en, this message translates to:
  /// **'Required for your role but not enabled yet'**
  String get profileTwoFactorRequiredBadge;

  /// No description provided for @profileTwoFactorEnableAction.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get profileTwoFactorEnableAction;

  /// No description provided for @profileTwoFactorDisableAction.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get profileTwoFactorDisableAction;

  /// No description provided for @profileTwoFactorDisableConfirm.
  ///
  /// In en, this message translates to:
  /// **'Disable it'**
  String get profileTwoFactorDisableConfirm;

  /// No description provided for @profileTwoFactorBackupRemaining.
  ///
  /// In en, this message translates to:
  /// **'{remaining} of {total} remaining'**
  String profileTwoFactorBackupRemaining(Object remaining, Object total);

  /// No description provided for @profileTwoFactorRegenerateAction.
  ///
  /// In en, this message translates to:
  /// **'Regenerate backup codes'**
  String get profileTwoFactorRegenerateAction;

  /// No description provided for @profileTwoFactorRegenerateHint.
  ///
  /// In en, this message translates to:
  /// **'Regenerating invalidates old codes immediately. New codes are shown only once; save them now.'**
  String get profileTwoFactorRegenerateHint;

  /// No description provided for @profileTwoFactorLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load status'**
  String get profileTwoFactorLoadFailed;

  /// No description provided for @changePasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get changePasswordMismatch;

  /// No description provided for @changePasswordCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get changePasswordCancel;

  /// No description provided for @changePasswordConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get changePasswordConfirm;

  /// No description provided for @changePasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully'**
  String get changePasswordSuccess;

  /// No description provided for @changePasswordWrongOld.
  ///
  /// In en, this message translates to:
  /// **'Incorrect current password'**
  String get changePasswordWrongOld;

  /// No description provided for @changePasswordFailed.
  ///
  /// In en, this message translates to:
  /// **'Password change failed, please retry'**
  String get changePasswordFailed;

  /// No description provided for @changePasswordEnterField.
  ///
  /// In en, this message translates to:
  /// **'Please enter {field}'**
  String changePasswordEnterField(Object field);

  /// No description provided for @loginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get loginWelcome;

  /// No description provided for @loginDescription.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your OmniNest account.'**
  String get loginDescription;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Consolidate family media, reading, files, and automation tasks into one stable personal space.'**
  String get loginSubtitle;

  /// No description provided for @loginRedirectHint.
  ///
  /// In en, this message translates to:
  /// **'You\'ll be redirected to your requested page after signing in'**
  String get loginRedirectHint;

  /// No description provided for @loginFeatureMedia.
  ///
  /// In en, this message translates to:
  /// **'Media Center'**
  String get loginFeatureMedia;

  /// No description provided for @loginFeatureReader.
  ///
  /// In en, this message translates to:
  /// **'Book Library'**
  String get loginFeatureReader;

  /// No description provided for @loginFeatureFiles.
  ///
  /// In en, this message translates to:
  /// **'File Manager'**
  String get loginFeatureFiles;

  /// No description provided for @loginFeatureAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get loginFeatureAdmin;

  /// No description provided for @loginUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get loginUsername;

  /// No description provided for @loginUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Please enter username'**
  String get loginUsernameHint;

  /// No description provided for @loginPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPassword;

  /// No description provided for @loginShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get loginShowPassword;

  /// No description provided for @loginHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get loginHidePassword;

  /// No description provided for @loginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Please enter password'**
  String get loginPasswordHint;

  /// No description provided for @loginSigningIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in...'**
  String get loginSigningIn;

  /// No description provided for @loginSetupNewServer.
  ///
  /// In en, this message translates to:
  /// **'Set up a new server'**
  String get loginSetupNewServer;

  /// No description provided for @loginSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginSignIn;

  /// No description provided for @loginMobileWelcomeHome.
  ///
  /// In en, this message translates to:
  /// **'Welcome home'**
  String get loginMobileWelcomeHome;

  /// No description provided for @loginMobileDescription.
  ///
  /// In en, this message translates to:
  /// **'Your quiet corner of the internet. Everything you keep, in one nest.'**
  String get loginMobileDescription;

  /// No description provided for @loginTabletArtHeadline.
  ///
  /// In en, this message translates to:
  /// **'Everything you keep, quietly in one place.'**
  String get loginTabletArtHeadline;

  /// No description provided for @loginTabletArtDescription.
  ///
  /// In en, this message translates to:
  /// **'Movies, photos, music, books and files from your own server.'**
  String get loginTabletArtDescription;

  /// No description provided for @loginMobileEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter OmniNest'**
  String get loginMobileEnter;

  /// No description provided for @loginSelfHostedFooter.
  ///
  /// In en, this message translates to:
  /// **'Self-hosted · No cloud between you and your media'**
  String get loginSelfHostedFooter;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed, please try again later'**
  String get loginFailed;

  /// No description provided for @loginConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to backend, please confirm the service is running'**
  String get loginConnectionError;

  /// No description provided for @loginRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Login request failed, please check your account or network'**
  String get loginRequestFailed;

  /// No description provided for @coreRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get coreRetry;

  /// No description provided for @coreStartupFailed.
  ///
  /// In en, this message translates to:
  /// **'Startup failed'**
  String get coreStartupFailed;

  /// No description provided for @coreStartupFailedHint.
  ///
  /// In en, this message translates to:
  /// **'A runtime dependency could not be initialized. Retry, then check the local media components and application logs if the problem continues.'**
  String get coreStartupFailedHint;

  /// No description provided for @coreCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get coreCancel;

  /// No description provided for @coreConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get coreConfirm;

  /// No description provided for @coreSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get coreSave;

  /// No description provided for @coreClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get coreClose;

  /// No description provided for @coreBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get coreBack;

  /// No description provided for @coreBackToPortal.
  ///
  /// In en, this message translates to:
  /// **'Back to Portal'**
  String get coreBackToPortal;

  /// No description provided for @coreDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get coreDelete;

  /// No description provided for @coreClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get coreClear;

  /// No description provided for @coreUnknownDate.
  ///
  /// In en, this message translates to:
  /// **'Unknown date'**
  String get coreUnknownDate;

  /// No description provided for @coreUndetermined.
  ///
  /// In en, this message translates to:
  /// **'Undetermined'**
  String get coreUndetermined;

  /// No description provided for @videoSubtitleLangZh.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get videoSubtitleLangZh;

  /// No description provided for @videoSubtitleLangEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get videoSubtitleLangEn;

  /// No description provided for @videoSubtitleLangJa.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get videoSubtitleLangJa;

  /// No description provided for @videoSubtitleLangKo.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get videoSubtitleLangKo;

  /// No description provided for @videoSubtitleLangUnd.
  ///
  /// In en, this message translates to:
  /// **'Undetermined'**
  String get videoSubtitleLangUnd;

  /// No description provided for @coreChooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose date'**
  String get coreChooseDate;

  /// No description provided for @corePlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get corePlay;

  /// No description provided for @corePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get corePause;

  /// No description provided for @corePrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get corePrevious;

  /// No description provided for @coreNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get coreNext;

  /// No description provided for @coreShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get coreShowPassword;

  /// No description provided for @coreHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get coreHidePassword;

  /// No description provided for @coreSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search…'**
  String get coreSearchHint;

  /// No description provided for @coreProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get coreProfile;

  /// No description provided for @coreStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get coreStorage;

  /// No description provided for @coreAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get coreAdmin;

  /// No description provided for @coreSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get coreSignOut;

  /// No description provided for @coreMenu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get coreMenu;

  /// No description provided for @coreMore.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get coreMore;

  /// No description provided for @coreTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get coreTheme;

  /// No description provided for @coreThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get coreThemeLight;

  /// No description provided for @coreThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get coreThemeDark;

  /// No description provided for @coreLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get coreLanguage;

  /// No description provided for @coreRoleSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get coreRoleSuperAdmin;

  /// No description provided for @coreRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Mod'**
  String get coreRoleAdmin;

  /// No description provided for @coreRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get coreRoleMember;

  /// No description provided for @filesAllFiles.
  ///
  /// In en, this message translates to:
  /// **'All Files'**
  String get filesAllFiles;

  /// No description provided for @filesRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get filesRecent;

  /// No description provided for @filesFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get filesFavorites;

  /// No description provided for @filesRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin'**
  String get filesRecycleBin;

  /// No description provided for @filesSharedWithMe.
  ///
  /// In en, this message translates to:
  /// **'Shared With Me'**
  String get filesSharedWithMe;

  /// No description provided for @filesMyShares.
  ///
  /// In en, this message translates to:
  /// **'My Shares'**
  String get filesMyShares;

  /// No description provided for @filesShareManagement.
  ///
  /// In en, this message translates to:
  /// **'Share Link Management'**
  String get filesShareManagement;

  /// No description provided for @filesStorageStats.
  ///
  /// In en, this message translates to:
  /// **'Storage Statistics'**
  String get filesStorageStats;

  /// No description provided for @filesUploadQueue.
  ///
  /// In en, this message translates to:
  /// **'Upload Queue'**
  String get filesUploadQueue;

  /// No description provided for @filesExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'External Storage'**
  String get filesExternalStorage;

  /// No description provided for @filesImportTasks.
  ///
  /// In en, this message translates to:
  /// **'Import Tasks'**
  String get filesImportTasks;

  /// No description provided for @filesAllFilesDesc.
  ///
  /// In en, this message translates to:
  /// **'Browse root or specified directory to manage folders, files and paths.'**
  String get filesAllFilesDesc;

  /// No description provided for @filesRecentDesc.
  ///
  /// In en, this message translates to:
  /// **'View recently opened or downloaded files sorted by access time.'**
  String get filesRecentDesc;

  /// No description provided for @filesFavoritesDesc.
  ///
  /// In en, this message translates to:
  /// **'View starred files in one place, ideal for frequently used materials.'**
  String get filesFavoritesDesc;

  /// No description provided for @filesRecycleBinDesc.
  ///
  /// In en, this message translates to:
  /// **'View soft-deleted files, supports restore or permanent delete.'**
  String get filesRecycleBinDesc;

  /// No description provided for @filesSharedWithMeDesc.
  ///
  /// In en, this message translates to:
  /// **'View files shared to your account by other users.'**
  String get filesSharedWithMeDesc;

  /// No description provided for @filesMySharesDesc.
  ///
  /// In en, this message translates to:
  /// **'View share links created by you.'**
  String get filesMySharesDesc;

  /// No description provided for @filesShareManagementDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage active, expired or revoked share links.'**
  String get filesShareManagementDesc;

  /// No description provided for @filesStorageStatsDesc.
  ///
  /// In en, this message translates to:
  /// **'View capacity, quota, file type distribution and space usage.'**
  String get filesStorageStatsDesc;

  /// No description provided for @filesUploadQueueDesc.
  ///
  /// In en, this message translates to:
  /// **'View multipart upload sessions, resume progress and upload status.'**
  String get filesUploadQueueDesc;

  /// No description provided for @filesUploadQueueEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing is uploading'**
  String get filesUploadQueueEmptyTitle;

  /// No description provided for @filesUploadQueueEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Start an upload from any folder; progress and failure reasons stay here.'**
  String get filesUploadQueueEmptyMessage;

  /// No description provided for @filesUploadQueueSummaryActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filesUploadQueueSummaryActive;

  /// No description provided for @filesUploadQueueSummaryCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filesUploadQueueSummaryCompleted;

  /// No description provided for @filesUploadQueueSummaryFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get filesUploadQueueSummaryFailed;

  /// No description provided for @filesSharesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No share links yet'**
  String get filesSharesEmptyTitle;

  /// No description provided for @filesSharesEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Long-press a file and choose Share; links and their access state show up here.'**
  String get filesSharesEmptyMessage;

  /// No description provided for @filesStorageEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage stats unavailable'**
  String get filesStorageEmptyTitle;

  /// No description provided for @filesStorageEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Stats are aggregated by the server; retry once the network is back.'**
  String get filesStorageEmptyMessage;

  /// No description provided for @filesStorageRetry.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get filesStorageRetry;

  /// No description provided for @filesStorageQuotaTitle.
  ///
  /// In en, this message translates to:
  /// **'Quota usage'**
  String get filesStorageQuotaTitle;

  /// No description provided for @filesStorageQuotaUnlimited.
  ///
  /// In en, this message translates to:
  /// **'No quota limit'**
  String get filesStorageQuotaUnlimited;

  /// No description provided for @filesStorageSummaryFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesStorageSummaryFiles;

  /// No description provided for @filesStorageSummaryFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get filesStorageSummaryFolders;

  /// No description provided for @filesStorageSummaryUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get filesStorageSummaryUsed;

  /// No description provided for @filesStorageTypeDistribution.
  ///
  /// In en, this message translates to:
  /// **'Type distribution'**
  String get filesStorageTypeDistribution;

  /// No description provided for @filesUploadQueueLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more ({loaded} of {total})'**
  String filesUploadQueueLoadMore(String loaded, String total);

  /// No description provided for @filesExternalStorageDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage OneDrive, WebDAV and other third-party storage mounts.'**
  String get filesExternalStorageDesc;

  /// No description provided for @filesImportTasksDesc.
  ///
  /// In en, this message translates to:
  /// **'View external storage file import progress, supports cancelling queued tasks.'**
  String get filesImportTasksDesc;

  /// No description provided for @filesHostedItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String filesHostedItemCount(int count);

  /// No description provided for @filesSharedWithMeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nobody has shared files with you'**
  String get filesSharedWithMeEmptyTitle;

  /// No description provided for @filesSharedWithMeEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Files others share with your account are listed here and open straight into preview.'**
  String get filesSharedWithMeEmptyMessage;

  /// No description provided for @filesExternalEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No storage mounted'**
  String get filesExternalEmptyTitle;

  /// No description provided for @filesExternalEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a OneDrive, WebDAV or other source to browse and import files here.'**
  String get filesExternalEmptyMessage;

  /// No description provided for @filesExternalCredentialsMissing.
  ///
  /// In en, this message translates to:
  /// **'Credentials missing'**
  String get filesExternalCredentialsMissing;

  /// No description provided for @filesExternalOAuthSuccess.
  ///
  /// In en, this message translates to:
  /// **'Storage authorization completed.'**
  String get filesExternalOAuthSuccess;

  /// No description provided for @filesExternalOAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Storage authorization failed. Please try again.'**
  String get filesExternalOAuthFailed;

  /// No description provided for @filesExternalBrowseFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Cannot read the mount directory'**
  String get filesExternalBrowseFailedTitle;

  /// No description provided for @filesExternalBrowseEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'This directory has nothing to browse.'**
  String get filesExternalBrowseEmptyMessage;

  /// No description provided for @filesImportEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No import tasks'**
  String get filesImportEmptyTitle;

  /// No description provided for @filesImportEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Import a file from external storage and its progress is listed here.'**
  String get filesImportEmptyMessage;

  /// No description provided for @filesHomeWorkspaceTools.
  ///
  /// In en, this message translates to:
  /// **'Workspace tools'**
  String get filesHomeWorkspaceTools;

  /// No description provided for @filesHomeShortcutMountsOnline.
  ///
  /// In en, this message translates to:
  /// **'{online} of {total} mounts online'**
  String filesHomeShortcutMountsOnline(int online, int total);

  /// No description provided for @filesHomeShortcutTasksActive.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks running'**
  String filesHomeShortcutTasksActive(int count);

  /// No description provided for @filesHomeShortcutUploadRemaining.
  ///
  /// In en, this message translates to:
  /// **'{size} still to upload'**
  String filesHomeShortcutUploadRemaining(String size);

  /// No description provided for @filesShareExpiryDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String filesShareExpiryDays(int days);

  /// No description provided for @filesSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Shared Space'**
  String get filesSharedSpace;

  /// No description provided for @filesSharedSpaceDesc.
  ///
  /// In en, this message translates to:
  /// **'All users shared file space'**
  String get filesSharedSpaceDesc;

  /// No description provided for @filesSharedSpaceUsage.
  ///
  /// In en, this message translates to:
  /// **'Shared Space Usage'**
  String get filesSharedSpaceUsage;

  /// No description provided for @filesSharedSpaceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No files in shared space'**
  String get filesSharedSpaceEmpty;

  /// No description provided for @filesSharedSpaceInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Household space'**
  String get filesSharedSpaceInfoTitle;

  /// No description provided for @filesSharedSpaceInfo.
  ///
  /// In en, this message translates to:
  /// **'Used {used} of {capacity} · {items} items'**
  String filesSharedSpaceInfo(String used, String capacity, int items);

  /// No description provided for @filesSharedSpaceUnlimited.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get filesSharedSpaceUnlimited;

  /// No description provided for @filesSharedSpaceMember.
  ///
  /// In en, this message translates to:
  /// **'a member'**
  String get filesSharedSpaceMember;

  /// No description provided for @filesMoveToShared.
  ///
  /// In en, this message translates to:
  /// **'Move to Shared Space'**
  String get filesMoveToShared;

  /// No description provided for @filesMoveToSharedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move to Shared Space'**
  String get filesMoveToSharedConfirm;

  /// No description provided for @filesMoveToSharedMessage.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to shared space? All users will see it.'**
  String filesMoveToSharedMessage(Object name);

  /// No description provided for @filesMoveToSharedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Moved to shared space'**
  String get filesMoveToSharedSuccess;

  /// No description provided for @filesMoveToPersonal.
  ///
  /// In en, this message translates to:
  /// **'Move to Personal Space'**
  String get filesMoveToPersonal;

  /// No description provided for @filesMoveToPersonalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move to Personal Space'**
  String get filesMoveToPersonalConfirm;

  /// No description provided for @filesMoveToPersonalMessage.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to personal space?'**
  String filesMoveToPersonalMessage(Object name);

  /// No description provided for @filesMoveToPersonalLabel.
  ///
  /// In en, this message translates to:
  /// **'Move back'**
  String get filesMoveToPersonalLabel;

  /// No description provided for @filesMoveToPersonalSuccess.
  ///
  /// In en, this message translates to:
  /// **'Moved back to personal space'**
  String get filesMoveToPersonalSuccess;

  /// No description provided for @filesMoveSpaceFailed.
  ///
  /// In en, this message translates to:
  /// **'Space migration failed. Please try again later.'**
  String get filesMoveSpaceFailed;

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'files'**
  String get filesCount;

  /// No description provided for @filesCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filesCategoryAll;

  /// No description provided for @filesCategoryFolder.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get filesCategoryFolder;

  /// No description provided for @filesCategoryImage.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get filesCategoryImage;

  /// No description provided for @filesCategoryVideo.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get filesCategoryVideo;

  /// No description provided for @filesCategoryAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get filesCategoryAudio;

  /// No description provided for @filesCategoryDocument.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get filesCategoryDocument;

  /// No description provided for @filesCategoryNovel.
  ///
  /// In en, this message translates to:
  /// **'Novels'**
  String get filesCategoryNovel;

  /// No description provided for @filesCategoryComic.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get filesCategoryComic;

  /// No description provided for @filesCategoryArchive.
  ///
  /// In en, this message translates to:
  /// **'Archives'**
  String get filesCategoryArchive;

  /// No description provided for @filesCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get filesCategoryOther;

  /// No description provided for @filesGroupFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesGroupFiles;

  /// No description provided for @filesGroupSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get filesGroupSharing;

  /// No description provided for @filesGroupTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get filesGroupTransfer;

  /// No description provided for @filesGroupStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get filesGroupStorage;

  /// No description provided for @filesNavFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesNavFiles;

  /// No description provided for @filesNavRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get filesNavRecent;

  /// No description provided for @filesNavShared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get filesNavShared;

  /// No description provided for @filesNavRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin'**
  String get filesNavRecycleBin;

  /// No description provided for @filesOpenFileMenu.
  ///
  /// In en, this message translates to:
  /// **'Open file menu'**
  String get filesOpenFileMenu;

  /// No description provided for @filesSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get filesSearch;

  /// No description provided for @filesRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get filesRefresh;

  /// No description provided for @filesSearchFiles.
  ///
  /// In en, this message translates to:
  /// **'Search Files'**
  String get filesSearchFiles;

  /// No description provided for @filesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter filename, path or type'**
  String get filesSearchHint;

  /// No description provided for @filesStorageUsage.
  ///
  /// In en, this message translates to:
  /// **'Storage Usage'**
  String get filesStorageUsage;

  /// No description provided for @filesWaitingStats.
  ///
  /// In en, this message translates to:
  /// **'Waiting for statistics'**
  String get filesWaitingStats;

  /// No description provided for @filesUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get filesUnlimited;

  /// No description provided for @filesUnlimitedQuota.
  ///
  /// In en, this message translates to:
  /// **'Unlimited quota'**
  String get filesUnlimitedQuota;

  /// No description provided for @filesUsedPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% used · {remaining} remaining'**
  String filesUsedPercent(Object percent, Object remaining);

  /// No description provided for @filesUsedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} / {total}'**
  String filesUsedOf(Object used, Object total);

  /// No description provided for @filesStorageSpace.
  ///
  /// In en, this message translates to:
  /// **'Storage Space'**
  String get filesStorageSpace;

  /// No description provided for @filesFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get filesFolders;

  /// No description provided for @filesFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesFiles;

  /// No description provided for @filesCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get filesCapacity;

  /// No description provided for @filesCurrentView.
  ///
  /// In en, this message translates to:
  /// **'Current View'**
  String get filesCurrentView;

  /// No description provided for @filesCurrentViewTotal.
  ///
  /// In en, this message translates to:
  /// **'Current View Total'**
  String get filesCurrentViewTotal;

  /// No description provided for @filesSoftDeleted.
  ///
  /// In en, this message translates to:
  /// **'Soft Deleted Files'**
  String get filesSoftDeleted;

  /// No description provided for @filesColumnName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get filesColumnName;

  /// No description provided for @filesColumnModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get filesColumnModified;

  /// No description provided for @filesColumnSharedAt.
  ///
  /// In en, this message translates to:
  /// **'Shared at'**
  String get filesColumnSharedAt;

  /// No description provided for @filesColumnExpiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires at'**
  String get filesColumnExpiresAt;

  /// No description provided for @paginationTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} total'**
  String paginationTotal(Object count);

  /// No description provided for @paginationRange.
  ///
  /// In en, this message translates to:
  /// **'{start}-{end}'**
  String paginationRange(Object start, Object end);

  /// No description provided for @paginationFirst.
  ///
  /// In en, this message translates to:
  /// **'First page'**
  String get paginationFirst;

  /// No description provided for @paginationPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get paginationPrev;

  /// No description provided for @paginationNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get paginationNext;

  /// No description provided for @paginationLast.
  ///
  /// In en, this message translates to:
  /// **'Last page'**
  String get paginationLast;

  /// No description provided for @paginationJumpTo.
  ///
  /// In en, this message translates to:
  /// **'Jump to'**
  String get paginationJumpTo;

  /// No description provided for @paginationRows.
  ///
  /// In en, this message translates to:
  /// **'Rows'**
  String get paginationRows;

  /// No description provided for @paginationRowsPerPage.
  ///
  /// In en, this message translates to:
  /// **'Rows per page'**
  String get paginationRowsPerPage;

  /// No description provided for @filesColumnSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get filesColumnSize;

  /// No description provided for @filesColumnUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get filesColumnUpdatedAt;

  /// No description provided for @filesColumnCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get filesColumnCreatedAt;

  /// No description provided for @filesImportFileCount.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesImportFileCount;

  /// No description provided for @filesColumnType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get filesColumnType;

  /// No description provided for @filesColumnFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get filesColumnFormat;

  /// No description provided for @filesColumnStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get filesColumnStatus;

  /// No description provided for @filesTaskCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel Task'**
  String get filesTaskCancel;

  /// No description provided for @filesImportSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get filesImportSpeed;

  /// No description provided for @filesStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get filesStatusRunning;

  /// No description provided for @filesStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filesStatusCompleted;

  /// No description provided for @filesImportCancelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel import task?'**
  String get filesImportCancelConfirm;

  /// No description provided for @filesImportCancelMessage.
  ///
  /// In en, this message translates to:
  /// **'The running import pipeline will be aborted.'**
  String get filesImportCancelMessage;

  /// No description provided for @filesShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share Link'**
  String get filesShareLink;

  /// No description provided for @filesShareAccess.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get filesShareAccess;

  /// No description provided for @filesShareRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get filesShareRemaining;

  /// No description provided for @filesShareExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get filesShareExpires;

  /// No description provided for @filesShareCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get filesShareCreated;

  /// No description provided for @filesShareExtract.
  ///
  /// In en, this message translates to:
  /// **'Extract Code'**
  String get filesShareExtract;

  /// No description provided for @filesMetricSharedOwners.
  ///
  /// In en, this message translates to:
  /// **'Share Owners'**
  String get filesMetricSharedOwners;

  /// No description provided for @filesMetricSharedItems.
  ///
  /// In en, this message translates to:
  /// **'Shared Items'**
  String get filesMetricSharedItems;

  /// No description provided for @filesMetricSharedSize.
  ///
  /// In en, this message translates to:
  /// **'Total Size'**
  String get filesMetricSharedSize;

  /// No description provided for @filesMetricTotalShares.
  ///
  /// In en, this message translates to:
  /// **'Total Links'**
  String get filesMetricTotalShares;

  /// No description provided for @filesMetricActiveShares.
  ///
  /// In en, this message translates to:
  /// **'Active Links'**
  String get filesMetricActiveShares;

  /// No description provided for @filesMetricExpiredShares.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get filesMetricExpiredShares;

  /// No description provided for @filesMetricRevokedShares.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get filesMetricRevokedShares;

  /// No description provided for @filesSharePublic.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get filesSharePublic;

  /// No description provided for @filesSharePermanent.
  ///
  /// In en, this message translates to:
  /// **'Permanent'**
  String get filesSharePermanent;

  /// No description provided for @filesShareExpiredShort.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get filesShareExpiredShort;

  /// No description provided for @filesOpViewShare.
  ///
  /// In en, this message translates to:
  /// **'View share'**
  String get filesOpViewShare;

  /// No description provided for @filesOpRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get filesOpRevoke;

  /// No description provided for @filesMetricUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get filesMetricUploading;

  /// No description provided for @filesMetricQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get filesMetricQueued;

  /// No description provided for @filesMetricCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filesMetricCompleted;

  /// No description provided for @filesMetricFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get filesMetricFailed;

  /// No description provided for @filesMetricMounts.
  ///
  /// In en, this message translates to:
  /// **'Mounts'**
  String get filesMetricMounts;

  /// No description provided for @filesMetricReady.
  ///
  /// In en, this message translates to:
  /// **'Credentials Ready'**
  String get filesMetricReady;

  /// No description provided for @filesMetricAbnormal.
  ///
  /// In en, this message translates to:
  /// **'Abnormal'**
  String get filesMetricAbnormal;

  /// No description provided for @filesOpBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get filesOpBrowse;

  /// No description provided for @filesOpUnmount.
  ///
  /// In en, this message translates to:
  /// **'Unmount'**
  String get filesOpUnmount;

  /// No description provided for @filesOpConfig.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get filesOpConfig;

  /// No description provided for @filesTaskSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get filesTaskSource;

  /// No description provided for @filesProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get filesProgress;

  /// No description provided for @filesStatusFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filesStatusFilterAll;

  /// No description provided for @filesInspectorTitle.
  ///
  /// In en, this message translates to:
  /// **'File Details'**
  String get filesInspectorTitle;

  /// No description provided for @filesColumnUploader.
  ///
  /// In en, this message translates to:
  /// **'Uploader'**
  String get filesColumnUploader;

  /// No description provided for @filesNewFolderDefault.
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get filesNewFolderDefault;

  /// No description provided for @filesToolbarTableView.
  ///
  /// In en, this message translates to:
  /// **'Table View'**
  String get filesToolbarTableView;

  /// No description provided for @filesToolbarGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid View'**
  String get filesToolbarGridView;

  /// No description provided for @filesToggleInspector.
  ///
  /// In en, this message translates to:
  /// **'Details Panel'**
  String get filesToggleInspector;

  /// No description provided for @filesInspectorTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get filesInspectorTabOverview;

  /// No description provided for @filesInspectorTabVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get filesInspectorTabVersions;

  /// No description provided for @filesInspectorTabActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get filesInspectorTabActivity;

  /// No description provided for @filesInspectorEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Select an item to inspect its technical details'**
  String get filesInspectorEmptyHint;

  /// No description provided for @filesInspectorPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get filesInspectorPath;

  /// No description provided for @filesInspectorNode.
  ///
  /// In en, this message translates to:
  /// **'Node'**
  String get filesInspectorNode;

  /// No description provided for @filesInspectorExactBytes.
  ///
  /// In en, this message translates to:
  /// **'Exact bytes'**
  String get filesInspectorExactBytes;

  /// No description provided for @filesInspectorResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get filesInspectorResolution;

  /// No description provided for @filesInspectorDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get filesInspectorDuration;

  /// No description provided for @filesInspectorMime.
  ///
  /// In en, this message translates to:
  /// **'MIME'**
  String get filesInspectorMime;

  /// No description provided for @filesInspectorSpace.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get filesInspectorSpace;

  /// No description provided for @filesInspectorNoVersions.
  ///
  /// In en, this message translates to:
  /// **'No version history'**
  String get filesInspectorNoVersions;

  /// No description provided for @filesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No files'**
  String get filesEmpty;

  /// No description provided for @filesRecycleBinEmpty.
  ///
  /// In en, this message translates to:
  /// **'Recycle bin is empty'**
  String get filesRecycleBinEmpty;

  /// No description provided for @filesCameraTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take Photo & Upload'**
  String get filesCameraTakePhoto;

  /// No description provided for @filesCameraRecordVideo.
  ///
  /// In en, this message translates to:
  /// **'Record Video & Upload'**
  String get filesCameraRecordVideo;

  /// No description provided for @filesCameraCaptureFailed.
  ///
  /// In en, this message translates to:
  /// **'Camera unavailable: {error}'**
  String filesCameraCaptureFailed(Object error);

  /// No description provided for @filesUploadFile.
  ///
  /// In en, this message translates to:
  /// **'Upload File'**
  String get filesUploadFile;

  /// No description provided for @filesDropToUpload.
  ///
  /// In en, this message translates to:
  /// **'Drop files here to upload'**
  String get filesDropToUpload;

  /// No description provided for @filesUploadProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing {count} files · Progress {progress}'**
  String filesUploadProcessing(Object count, Object progress);

  /// No description provided for @filesViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get filesViewAll;

  /// No description provided for @filesCollapseQueue.
  ///
  /// In en, this message translates to:
  /// **'Collapse upload queue'**
  String get filesCollapseQueue;

  /// No description provided for @filesExpandQueue.
  ///
  /// In en, this message translates to:
  /// **'Expand upload queue'**
  String get filesExpandQueue;

  /// No description provided for @filesMoreInQueue.
  ///
  /// In en, this message translates to:
  /// **'{count} more tasks in upload queue'**
  String filesMoreInQueue(Object count);

  /// No description provided for @filesSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort By'**
  String get filesSortBy;

  /// No description provided for @filesSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get filesSortName;

  /// No description provided for @filesSortTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get filesSortTime;

  /// No description provided for @filesSortSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get filesSortSize;

  /// No description provided for @filesNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get filesNewFolder;

  /// No description provided for @filesCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get filesCreate;

  /// No description provided for @filesFolderName.
  ///
  /// In en, this message translates to:
  /// **'Folder Name'**
  String get filesFolderName;

  /// No description provided for @filesRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get filesRename;

  /// No description provided for @filesSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get filesSave;

  /// No description provided for @filesFileName.
  ///
  /// In en, this message translates to:
  /// **'Filename'**
  String get filesFileName;

  /// No description provided for @filesFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get filesFolder;

  /// No description provided for @filesMoveToRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Move to Recycle Bin'**
  String get filesMoveToRecycleBin;

  /// No description provided for @filesPurge.
  ///
  /// In en, this message translates to:
  /// **'Permanently Delete'**
  String get filesPurge;

  /// No description provided for @filesCopyToEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Copy to…'**
  String get filesCopyToEllipsis;

  /// No description provided for @filesCopiedFile.
  ///
  /// In en, this message translates to:
  /// **'Copied \"{name}\"'**
  String filesCopiedFile(Object name);

  /// No description provided for @filesCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Copy failed'**
  String get filesCopyFailed;

  /// No description provided for @filesMoveToEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Move to…'**
  String get filesMoveToEllipsis;

  /// No description provided for @filesDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get filesDownload;

  /// No description provided for @filesShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get filesShare;

  /// No description provided for @filesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filesOpen;

  /// No description provided for @filesPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get filesPreview;

  /// No description provided for @filesPreviewFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get filesPreviewFullscreen;

  /// No description provided for @filesPreviewExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get filesPreviewExitFullscreen;

  /// No description provided for @filesRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get filesRestore;

  /// No description provided for @filesMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More Actions'**
  String get filesMoreActions;

  /// No description provided for @filesMoreSections.
  ///
  /// In en, this message translates to:
  /// **'More Sections'**
  String get filesMoreSections;

  /// No description provided for @filesFilterSort.
  ///
  /// In en, this message translates to:
  /// **'Sort & Filter'**
  String get filesFilterSort;

  /// No description provided for @filesSwitchView.
  ///
  /// In en, this message translates to:
  /// **'Switch View'**
  String get filesSwitchView;

  /// No description provided for @filesFileActions.
  ///
  /// In en, this message translates to:
  /// **'File Actions'**
  String get filesFileActions;

  /// No description provided for @filesDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Recycle Bin?'**
  String filesDeleteConfirmTitle(Object name);

  /// No description provided for @filesDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be removed from the file list and associated records in video, music and other modules will be cleaned up.'**
  String filesDeleteConfirmMessage(Object name);

  /// No description provided for @filesRemoveSharedConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from shared space?'**
  String get filesRemoveSharedConfirmTitle;

  /// No description provided for @filesRemoveSharedConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Other members will no longer see these items.'**
  String get filesRemoveSharedConfirmMessage;

  /// No description provided for @filesRemoveSharedConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get filesRemoveSharedConfirmAction;

  /// No description provided for @filesPurgeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently Delete?'**
  String filesPurgeConfirmTitle(Object name);

  /// No description provided for @filesPurgeConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be permanently deleted from the recycle bin. This action cannot be undone.'**
  String filesPurgeConfirmMessage(Object name);

  /// No description provided for @filesFolderItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String filesFolderItemCount(Object count);

  /// No description provided for @filesShareManageEntry.
  ///
  /// In en, this message translates to:
  /// **'Manage share links'**
  String get filesShareManageEntry;

  /// No description provided for @filesSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String filesSelectedCount(Object count);

  /// No description provided for @filesSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get filesSelectAll;

  /// No description provided for @filesDeselect.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get filesDeselect;

  /// No description provided for @filesBatchRestore.
  ///
  /// In en, this message translates to:
  /// **'Batch Restore'**
  String get filesBatchRestore;

  /// No description provided for @filesBatchPurge.
  ///
  /// In en, this message translates to:
  /// **'Batch Purge'**
  String get filesBatchPurge;

  /// No description provided for @filesBatchMove.
  ///
  /// In en, this message translates to:
  /// **'Batch Move'**
  String get filesBatchMove;

  /// No description provided for @filesBatchDelete.
  ///
  /// In en, this message translates to:
  /// **'Batch Delete'**
  String get filesBatchDelete;

  /// No description provided for @filesBatchAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Batch Favorite'**
  String get filesBatchAddFavorite;

  /// No description provided for @filesBatchRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Batch Unfavorite'**
  String get filesBatchRemoveFavorite;

  /// No description provided for @filesAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get filesAddFavorite;

  /// No description provided for @filesRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get filesRemoveFavorite;

  /// No description provided for @filesBatchRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Restore?'**
  String get filesBatchRestoreTitle;

  /// No description provided for @filesBatchRestoreMessage.
  ///
  /// In en, this message translates to:
  /// **'Will restore {count} selected files.'**
  String filesBatchRestoreMessage(Object count);

  /// No description provided for @filesBatchPurgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Permanently Delete?'**
  String get filesBatchPurgeTitle;

  /// No description provided for @filesBatchPurgeMessage.
  ///
  /// In en, this message translates to:
  /// **'{count} selected files will be permanently deleted. This action cannot be undone.'**
  String filesBatchPurgeMessage(Object count);

  /// No description provided for @filesBatchDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Move to Recycle Bin?'**
  String get filesBatchDeleteTitle;

  /// No description provided for @filesBatchDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'{count} selected files will be moved to the recycle bin.'**
  String filesBatchDeleteMessage(Object count);

  /// No description provided for @filesDownloadLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Download link copied to clipboard'**
  String get filesDownloadLinkCopied;

  /// No description provided for @filesDownloadOpened.
  ///
  /// In en, this message translates to:
  /// **'Opened the download in a new tab'**
  String get filesDownloadOpened;

  /// No description provided for @filesDownloadSaved.
  ///
  /// In en, this message translates to:
  /// **'File saved to this device'**
  String get filesDownloadSaved;

  /// No description provided for @filesDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to get download link'**
  String get filesDownloadFailed;

  /// No description provided for @filesMovedFile.
  ///
  /// In en, this message translates to:
  /// **'Moved \"{name}\"'**
  String filesMovedFile(Object name);

  /// No description provided for @filesMovedCount.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} files'**
  String filesMovedCount(Object count);

  /// No description provided for @filesUploadComplete.
  ///
  /// In en, this message translates to:
  /// **'{count} files uploaded'**
  String filesUploadComplete(Object count);

  /// No description provided for @filesUploadBatchSummary.
  ///
  /// In en, this message translates to:
  /// **'{completed} uploaded, {conflicts} conflicted, {failed} failed, {paused} paused'**
  String filesUploadBatchSummary(
    Object completed,
    Object conflicts,
    Object failed,
    Object paused,
  );

  /// No description provided for @filesSelectTargetFolder.
  ///
  /// In en, this message translates to:
  /// **'Select Target Folder'**
  String get filesSelectTargetFolder;

  /// No description provided for @filesRootDirectory.
  ///
  /// In en, this message translates to:
  /// **'Root Directory'**
  String get filesRootDirectory;

  /// No description provided for @filesGoToParent.
  ///
  /// In en, this message translates to:
  /// **'Go to parent folder'**
  String get filesGoToParent;

  /// No description provided for @filesFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get filesFolderEmpty;

  /// No description provided for @filesShareItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String filesShareItemCount(Object count);

  /// Location label shown when browsing the top level of a directed shared folder
  ///
  /// In en, this message translates to:
  /// **'Shared folder root'**
  String get filesSharedFolderRoot;

  /// No description provided for @filesMoveToFolder.
  ///
  /// In en, this message translates to:
  /// **'Move to \"{name}\"'**
  String filesMoveToFolder(Object name);

  /// No description provided for @filesStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get filesStatusQueued;

  /// No description provided for @filesStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get filesStatusUploading;

  /// No description provided for @filesStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get filesStatusPaused;

  /// No description provided for @filesStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get filesStatusFailed;

  /// No description provided for @filesStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get filesStatusCancelled;

  /// No description provided for @filesStatusCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling'**
  String get filesStatusCancelling;

  /// No description provided for @filesNewTask.
  ///
  /// In en, this message translates to:
  /// **'New Task'**
  String get filesNewTask;

  /// No description provided for @filesCancelTask.
  ///
  /// In en, this message translates to:
  /// **'Cancel Task'**
  String get filesCancelTask;

  /// No description provided for @filesTaskEnded.
  ///
  /// In en, this message translates to:
  /// **'Task Ended'**
  String get filesTaskEnded;

  /// No description provided for @filesNoExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'No external storage'**
  String get filesNoExternalStorage;

  /// No description provided for @filesAddMount.
  ///
  /// In en, this message translates to:
  /// **'Add Mount'**
  String get filesAddMount;

  /// No description provided for @filesEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get filesEdit;

  /// No description provided for @filesBrowseRemote.
  ///
  /// In en, this message translates to:
  /// **'Browse Remote Files'**
  String get filesBrowseRemote;

  /// No description provided for @filesDisableMount.
  ///
  /// In en, this message translates to:
  /// **'Disable Mount'**
  String get filesDisableMount;

  /// No description provided for @filesDisableMountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Disable External Mount?'**
  String get filesDisableMountConfirm;

  /// No description provided for @filesDisableMountMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will no longer participate in file mount and sync.'**
  String filesDisableMountMessage(Object name);

  /// No description provided for @filesDeleteMount.
  ///
  /// In en, this message translates to:
  /// **'Delete Mount'**
  String get filesDeleteMount;

  /// No description provided for @filesDeleteMountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete External Mount?'**
  String get filesDeleteMountConfirm;

  /// No description provided for @filesDeleteMountMessage.
  ///
  /// In en, this message translates to:
  /// **'Will permanently delete \"{name}\" and its rclone configuration. This action cannot be undone.'**
  String filesDeleteMountMessage(Object name);

  /// No description provided for @filesCloseBrowse.
  ///
  /// In en, this message translates to:
  /// **'Close Browse'**
  String get filesCloseBrowse;

  /// No description provided for @filesDirectoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'This directory is empty'**
  String get filesDirectoryEmpty;

  /// No description provided for @filesEnterFolder.
  ///
  /// In en, this message translates to:
  /// **'Enter Folder'**
  String get filesEnterFolder;

  /// No description provided for @filesImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import This File'**
  String get filesImportFile;

  /// No description provided for @filesImportFolder.
  ///
  /// In en, this message translates to:
  /// **'Import Entire Folder'**
  String get filesImportFolder;

  /// No description provided for @filesImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import External Content?'**
  String get filesImportConfirm;

  /// No description provided for @filesImportMessage.
  ///
  /// In en, this message translates to:
  /// **'Import \"{name}\" to current file directory.'**
  String filesImportMessage(Object name);

  /// No description provided for @filesImportSizeGuardHint.
  ///
  /// In en, this message translates to:
  /// **'Very large files may be rejected; put 4K originals in the local media library instead.'**
  String get filesImportSizeGuardHint;

  /// No description provided for @filesTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get filesTestConnection;

  /// No description provided for @filesAuthorizeAccount.
  ///
  /// In en, this message translates to:
  /// **'Authorize'**
  String get filesAuthorizeAccount;

  /// No description provided for @filesAuthorizeHint.
  ///
  /// In en, this message translates to:
  /// **'Open this link in a browser to finish authorization. The dialog stays open until you confirm here.'**
  String get filesAuthorizeHint;

  /// No description provided for @filesOAuthCompleted.
  ///
  /// In en, this message translates to:
  /// **'I\'ve completed authorization'**
  String get filesOAuthCompleted;

  /// No description provided for @filesImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get filesImport;

  /// No description provided for @filesNoImportTasks.
  ///
  /// In en, this message translates to:
  /// **'No import tasks'**
  String get filesNoImportTasks;

  /// No description provided for @filesCancelImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel Import Task?'**
  String get filesCancelImportConfirm;

  /// No description provided for @filesCancelImportMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" import will be cancelled.'**
  String filesCancelImportMessage(Object name);

  /// No description provided for @filesDeleteRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete Record'**
  String get filesDeleteRecord;

  /// No description provided for @filesDeleteImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete Import Record?'**
  String get filesDeleteImportConfirm;

  /// No description provided for @filesDeleteImportMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" import record will be deleted.'**
  String filesDeleteImportMessage(Object name);

  /// No description provided for @filesNoSharedFiles.
  ///
  /// In en, this message translates to:
  /// **'No shared files'**
  String get filesNoSharedFiles;

  /// No description provided for @filesFromUser.
  ///
  /// In en, this message translates to:
  /// **'From {userId}'**
  String filesFromUser(Object userId);

  /// No description provided for @filesLongTerm.
  ///
  /// In en, this message translates to:
  /// **'Long term'**
  String get filesLongTerm;

  /// No description provided for @filesHasExpiry.
  ///
  /// In en, this message translates to:
  /// **'Has expiry'**
  String get filesHasExpiry;

  /// No description provided for @filesShareMgmt.
  ///
  /// In en, this message translates to:
  /// **'Share Management'**
  String get filesShareMgmt;

  /// No description provided for @filesShareMgmtDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage share links created by you. Revocable.'**
  String get filesShareMgmtDesc;

  /// No description provided for @filesNoShareLinks.
  ///
  /// In en, this message translates to:
  /// **'No share links'**
  String get filesNoShareLinks;

  /// No description provided for @filesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String filesLoadFailed(Object error);

  /// No description provided for @filesAccessUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get filesAccessUnlimited;

  /// No description provided for @filesShareActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filesShareActive;

  /// No description provided for @filesShareScopeMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get filesShareScopeMine;

  /// No description provided for @filesShareScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All links'**
  String get filesShareScopeAll;

  /// No description provided for @filesShareRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get filesShareRevoked;

  /// No description provided for @filesShareExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get filesShareExpired;

  /// No description provided for @filesShareExhausted.
  ///
  /// In en, this message translates to:
  /// **'Exhausted'**
  String get filesShareExhausted;

  /// No description provided for @filesRevokeShare.
  ///
  /// In en, this message translates to:
  /// **'Revoke Share'**
  String get filesRevokeShare;

  /// No description provided for @filesRevokeShareConfirm.
  ///
  /// In en, this message translates to:
  /// **'Revoke Share?'**
  String get filesRevokeShareConfirm;

  /// No description provided for @filesRevokeShareMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" share link will be invalidated. People with the link can no longer access.'**
  String filesRevokeShareMessage(Object name);

  /// No description provided for @filesClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get filesClose;

  /// No description provided for @filesWaitingUpload.
  ///
  /// In en, this message translates to:
  /// **'Waiting to upload'**
  String get filesWaitingUpload;

  /// No description provided for @filesDirectUploading.
  ///
  /// In en, this message translates to:
  /// **'Direct uploading'**
  String get filesDirectUploading;

  /// No description provided for @filesMultipartUploading.
  ///
  /// In en, this message translates to:
  /// **'Multipart uploading'**
  String get filesMultipartUploading;

  /// No description provided for @filesUploadPausedMsg.
  ///
  /// In en, this message translates to:
  /// **'Paused, can resume'**
  String get filesUploadPausedMsg;

  /// No description provided for @filesUploadPausePending.
  ///
  /// In en, this message translates to:
  /// **'Stopping the current transfer'**
  String get filesUploadPausePending;

  /// No description provided for @filesResumingUpload.
  ///
  /// In en, this message translates to:
  /// **'Resuming upload'**
  String get filesResumingUpload;

  /// No description provided for @filesUploadPurgingConflict.
  ///
  /// In en, this message translates to:
  /// **'Cleaning up the conflicting item in trash'**
  String get filesUploadPurgingConflict;

  /// No description provided for @filesUploadRetrying.
  ///
  /// In en, this message translates to:
  /// **'Cleanup complete. Retrying upload'**
  String get filesUploadRetrying;

  /// No description provided for @filesUploadDone.
  ///
  /// In en, this message translates to:
  /// **'Upload complete'**
  String get filesUploadDone;

  /// No description provided for @filesUploadScanPending.
  ///
  /// In en, this message translates to:
  /// **'Upload complete. Security scan in progress; the file will appear once it passes.'**
  String get filesUploadScanPending;

  /// No description provided for @filesUploadedParts.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {current}/{total} parts'**
  String filesUploadedParts(Object current, Object total);

  /// No description provided for @filesCleanupConflict.
  ///
  /// In en, this message translates to:
  /// **'Clean up same-name file in recycle bin?'**
  String get filesCleanupConflict;

  /// No description provided for @filesCleanupMessage.
  ///
  /// In en, this message translates to:
  /// **'Same-name file exists in recycle bin. Will auto re-upload after cleanup.'**
  String get filesCleanupMessage;

  /// No description provided for @filesCleanupAndRetry.
  ///
  /// In en, this message translates to:
  /// **'Clean up and retry'**
  String get filesCleanupAndRetry;

  /// No description provided for @filesDeleteUploadTask.
  ///
  /// In en, this message translates to:
  /// **'Delete Upload Task?'**
  String get filesDeleteUploadTask;

  /// No description provided for @filesDeleteUploadTaskMessage.
  ///
  /// In en, this message translates to:
  /// **'The upload task will be removed from the queue. Unfinished server sessions will be cancelled.'**
  String get filesDeleteUploadTaskMessage;

  /// No description provided for @filesCancelUploadSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel Upload Session?'**
  String get filesCancelUploadSessionTitle;

  /// No description provided for @filesCancelUploadSessionMessage.
  ///
  /// In en, this message translates to:
  /// **'The server-side multipart upload will be cancelled and unfinished parts will be discarded.'**
  String get filesCancelUploadSessionMessage;

  /// No description provided for @filesRebindUpload.
  ///
  /// In en, this message translates to:
  /// **'Resume from original file'**
  String get filesRebindUpload;

  /// No description provided for @filesRebindUploadNameMismatch.
  ///
  /// In en, this message translates to:
  /// **'The selected file name differs from the original task. Continue with this file?'**
  String get filesRebindUploadNameMismatch;

  /// No description provided for @filesRebindUploadSizeMismatch.
  ///
  /// In en, this message translates to:
  /// **'The selected file size does not match the upload session.'**
  String get filesRebindUploadSizeMismatch;

  /// No description provided for @filesRebindUploadRestart.
  ///
  /// In en, this message translates to:
  /// **'Upload again'**
  String get filesRebindUploadRestart;

  /// No description provided for @filesRebindUploadExpired.
  ///
  /// In en, this message translates to:
  /// **'This upload session has expired or failed and can\'t be resumed. The selected file will be uploaded again to the original location, and the old session will be released.'**
  String get filesRebindUploadExpired;

  /// No description provided for @filesRebindUploadRestartMismatch.
  ///
  /// In en, this message translates to:
  /// **'The selected file\'s name or size differs from the original task. Upload it again to the original location?'**
  String get filesRebindUploadRestartMismatch;

  /// No description provided for @filesDeleteTask.
  ///
  /// In en, this message translates to:
  /// **'Delete Task'**
  String get filesDeleteTask;

  /// No description provided for @filesEditExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Edit External Storage'**
  String get filesEditExternalStorage;

  /// No description provided for @filesAddExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Add External Storage'**
  String get filesAddExternalStorage;

  /// No description provided for @externalStorageSpace.
  ///
  /// In en, this message translates to:
  /// **'Space Usage'**
  String get externalStorageSpace;

  /// No description provided for @externalMkdir.
  ///
  /// In en, this message translates to:
  /// **'Create Directory'**
  String get externalMkdir;

  /// No description provided for @externalMkdirHint.
  ///
  /// In en, this message translates to:
  /// **'Enter directory path, e.g. /photos/2024'**
  String get externalMkdirHint;

  /// No description provided for @externalDeleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get externalDeleteFile;

  /// No description provided for @externalRenameFile.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get externalRenameFile;

  /// No description provided for @externalDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this remote file? This cannot be undone.'**
  String get externalDeleteConfirm;

  /// No description provided for @externalSpaceUsedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} / {total}'**
  String externalSpaceUsedOf(Object used, Object total);

  /// No description provided for @filesStorageType.
  ///
  /// In en, this message translates to:
  /// **'Storage Type'**
  String get filesStorageType;

  /// No description provided for @filesDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get filesDisplayName;

  /// No description provided for @filesDisplayNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. My Cloud Storage'**
  String get filesDisplayNameHint;

  /// No description provided for @filesConnectionCredentials.
  ///
  /// In en, this message translates to:
  /// **'Connection Credentials'**
  String get filesConnectionCredentials;

  /// No description provided for @filesExistingSecretPreserved.
  ///
  /// In en, this message translates to:
  /// **'Passwords, secrets, and tokens are never returned. Leave them blank to keep the saved values.'**
  String get filesExistingSecretPreserved;

  /// No description provided for @filesKeepExistingSecretHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to keep the saved value'**
  String get filesKeepExistingSecretHint;

  /// No description provided for @filesOAuthAppMissing.
  ///
  /// In en, this message translates to:
  /// **'This type requires the administrator to configure an OAuth app under Admin - External Storage first. It is not configured yet, so creating is unavailable.'**
  String get filesOAuthAppMissing;

  /// No description provided for @filesS3Provider.
  ///
  /// In en, this message translates to:
  /// **'S3 Provider'**
  String get filesS3Provider;

  /// No description provided for @filesEndpointRequired.
  ///
  /// In en, this message translates to:
  /// **'Endpoint (required)'**
  String get filesEndpointRequired;

  /// No description provided for @filesEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint'**
  String get filesEndpoint;

  /// No description provided for @filesEndpointHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. http://omninest-seaweedfs:8333'**
  String get filesEndpointHint;

  /// No description provided for @filesRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get filesRegion;

  /// No description provided for @filesRegionHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. us-east-1 (optional)'**
  String get filesRegionHint;

  /// No description provided for @filesS3Bucket.
  ///
  /// In en, this message translates to:
  /// **'Default Bucket (optional)'**
  String get filesS3Bucket;

  /// No description provided for @filesS3BucketHint.
  ///
  /// In en, this message translates to:
  /// **'Recommended for single-bucket setups; leave blank to browse buckets at root'**
  String get filesS3BucketHint;

  /// No description provided for @filesS3PathStyle.
  ///
  /// In en, this message translates to:
  /// **'Addressing Style'**
  String get filesS3PathStyle;

  /// No description provided for @filesS3PathStyleAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (recommended)'**
  String get filesS3PathStyleAuto;

  /// No description provided for @filesS3PathStylePath.
  ///
  /// In en, this message translates to:
  /// **'Path-Style (MinIO / RustFS / self-hosted)'**
  String get filesS3PathStylePath;

  /// No description provided for @filesS3PathStyleVirtualHost.
  ///
  /// In en, this message translates to:
  /// **'Virtual-Hosted (OSS / COS / AWS S3)'**
  String get filesS3PathStyleVirtualHost;

  /// No description provided for @filesServiceType.
  ///
  /// In en, this message translates to:
  /// **'Service Type'**
  String get filesServiceType;

  /// No description provided for @filesWebdavUrl.
  ///
  /// In en, this message translates to:
  /// **'WebDAV URL'**
  String get filesWebdavUrl;

  /// No description provided for @filesUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get filesUsername;

  /// No description provided for @filesPasswordOrApp.
  ///
  /// In en, this message translates to:
  /// **'Password / App Password'**
  String get filesPasswordOrApp;

  /// No description provided for @filesDirectoryPath.
  ///
  /// In en, this message translates to:
  /// **'Directory Path'**
  String get filesDirectoryPath;

  /// No description provided for @filesClientIdOptional.
  ///
  /// In en, this message translates to:
  /// **'Client ID (optional)'**
  String get filesClientIdOptional;

  /// No description provided for @filesClientSecretOptional.
  ///
  /// In en, this message translates to:
  /// **'Client Secret (optional)'**
  String get filesClientSecretOptional;

  /// No description provided for @filesUnknownStorageType.
  ///
  /// In en, this message translates to:
  /// **'Unknown Storage Type'**
  String get filesUnknownStorageType;

  /// No description provided for @filesAdvancedOptions.
  ///
  /// In en, this message translates to:
  /// **'Advanced Options'**
  String get filesAdvancedOptions;

  /// No description provided for @filesMaxAccessCount.
  ///
  /// In en, this message translates to:
  /// **'Max Access Count'**
  String get filesMaxAccessCount;

  /// No description provided for @filesNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get filesNoLimit;

  /// No description provided for @filesExpiryTime.
  ///
  /// In en, this message translates to:
  /// **'Expiry Time'**
  String get filesExpiryTime;

  /// No description provided for @filesNeverExpire.
  ///
  /// In en, this message translates to:
  /// **'Never expire'**
  String get filesNeverExpire;

  /// No description provided for @filesCreateShareLink.
  ///
  /// In en, this message translates to:
  /// **'Create Share Link'**
  String get filesCreateShareLink;

  /// No description provided for @filesCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Creation failed'**
  String get filesCreateFailed;

  /// No description provided for @filesShareAccessOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get filesShareAccessOff;

  /// No description provided for @filesShareAccessAnyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone with link'**
  String get filesShareAccessAnyone;

  /// No description provided for @filesShareAccessPasscode.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get filesShareAccessPasscode;

  /// No description provided for @filesSetPassword.
  ///
  /// In en, this message translates to:
  /// **'Set Password'**
  String get filesSetPassword;

  /// No description provided for @filesPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password required to access'**
  String get filesPasswordRequired;

  /// No description provided for @filesNoPasswordAnyone.
  ///
  /// In en, this message translates to:
  /// **'No password, anyone can access'**
  String get filesNoPasswordAnyone;

  /// No description provided for @filesRandomGenerate.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get filesRandomGenerate;

  /// No description provided for @filesCustomPassword.
  ///
  /// In en, this message translates to:
  /// **'Custom Password'**
  String get filesCustomPassword;

  /// No description provided for @filesEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get filesEnterPassword;

  /// No description provided for @filesEnterCustomPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter custom password'**
  String get filesEnterCustomPassword;

  /// No description provided for @filesCopiedClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get filesCopiedClipboard;

  /// No description provided for @clipboardCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Copy failed, please select and copy manually'**
  String get clipboardCopyFailed;

  /// No description provided for @filesPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get filesPasswordLabel;

  /// No description provided for @filesSharePasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password: {password}'**
  String filesSharePasswordLabel(Object password);

  /// No description provided for @filesShareCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy share link'**
  String get filesShareCopyLink;

  /// No description provided for @filesShareCopyPassword.
  ///
  /// In en, this message translates to:
  /// **'Copy access code'**
  String get filesShareCopyPassword;

  /// No description provided for @filesCopyLinkWithPassword.
  ///
  /// In en, this message translates to:
  /// **'Copy link (with password)'**
  String get filesCopyLinkWithPassword;

  /// No description provided for @filesShareLinkUnrecoverable.
  ///
  /// In en, this message translates to:
  /// **'This link address can no longer be shown; revoke and create a new share'**
  String get filesShareLinkUnrecoverable;

  /// No description provided for @filesShareEditSettings.
  ///
  /// In en, this message translates to:
  /// **'Share settings'**
  String get filesShareEditSettings;

  /// No description provided for @filesAllowDownloads.
  ///
  /// In en, this message translates to:
  /// **'Allow downloads'**
  String get filesAllowDownloads;

  /// No description provided for @filesAllowDownloadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Visitors can save the file'**
  String get filesAllowDownloadsSubtitle;

  /// No description provided for @filesOriginalQuality.
  ///
  /// In en, this message translates to:
  /// **'Original quality'**
  String get filesOriginalQuality;

  /// No description provided for @filesOriginalQualitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Otherwise a web-sized copy is served'**
  String get filesOriginalQualitySubtitle;

  /// No description provided for @filesIncludeLocation.
  ///
  /// In en, this message translates to:
  /// **'Include location'**
  String get filesIncludeLocation;

  /// No description provided for @filesIncludeLocationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep GPS data in the shared copy'**
  String get filesIncludeLocationSubtitle;

  /// No description provided for @filesDownloadsDisabled.
  ///
  /// In en, this message translates to:
  /// **'The owner disabled downloads and saving'**
  String get filesDownloadsDisabled;

  /// No description provided for @filesShareSaveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get filesShareSaveSettings;

  /// No description provided for @filesShareSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Share settings updated'**
  String get filesShareSettingsSaved;

  /// No description provided for @filesSharePasswordKeepHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to keep the current password'**
  String get filesSharePasswordKeepHint;

  /// No description provided for @filesSharePasswordClear.
  ///
  /// In en, this message translates to:
  /// **'Remove password'**
  String get filesSharePasswordClear;

  /// No description provided for @filesCopyLinkOnly.
  ///
  /// In en, this message translates to:
  /// **'Copy link only'**
  String get filesCopyLinkOnly;

  /// No description provided for @filesCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy Link'**
  String get filesCopyLink;

  /// No description provided for @filesCannotLoadImage.
  ///
  /// In en, this message translates to:
  /// **'Cannot load image'**
  String get filesCannotLoadImage;

  /// No description provided for @filesImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Image load failed'**
  String get filesImageLoadFailed;

  /// No description provided for @filesCannotGetImageUrl.
  ///
  /// In en, this message translates to:
  /// **'Cannot get image URL'**
  String get filesCannotGetImageUrl;

  /// No description provided for @filesCannotLoadVideo.
  ///
  /// In en, this message translates to:
  /// **'Cannot load video'**
  String get filesCannotLoadVideo;

  /// No description provided for @filesCannotGetVideoUrl.
  ///
  /// In en, this message translates to:
  /// **'Cannot get video URL'**
  String get filesCannotGetVideoUrl;

  /// No description provided for @filesCannotLoadAudio.
  ///
  /// In en, this message translates to:
  /// **'Cannot load audio'**
  String get filesCannotLoadAudio;

  /// No description provided for @filesCannotGetAudioUrl.
  ///
  /// In en, this message translates to:
  /// **'Cannot get audio URL'**
  String get filesCannotGetAudioUrl;

  /// No description provided for @filesCannotLoadFile.
  ///
  /// In en, this message translates to:
  /// **'Cannot load file'**
  String get filesCannotLoadFile;

  /// No description provided for @filesCannotGetFileUrl.
  ///
  /// In en, this message translates to:
  /// **'Cannot get file URL'**
  String get filesCannotGetFileUrl;

  /// No description provided for @filesPdfDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'This PDF could not be opened online. Download it to view.'**
  String get filesPdfDownloadHint;

  /// No description provided for @filesAccessKeyId.
  ///
  /// In en, this message translates to:
  /// **'Access Key ID'**
  String get filesAccessKeyId;

  /// No description provided for @filesSecretAccessKey.
  ///
  /// In en, this message translates to:
  /// **'Secret Access Key'**
  String get filesSecretAccessKey;

  /// No description provided for @filesOauthTokenJson.
  ///
  /// In en, this message translates to:
  /// **'OAuth Token JSON'**
  String get filesOauthTokenJson;

  /// No description provided for @filesType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get filesType;

  /// No description provided for @filesUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get filesUnknown;

  /// No description provided for @filesSizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get filesSizeLabel;

  /// No description provided for @filesPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get filesPath;

  /// No description provided for @filesShareAccessError.
  ///
  /// In en, this message translates to:
  /// **'Cannot access share link'**
  String get filesShareAccessError;

  /// No description provided for @filesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get filesRetry;

  /// No description provided for @filesSavedToMyFiles.
  ///
  /// In en, this message translates to:
  /// **'File saved to my files'**
  String get filesSavedToMyFiles;

  /// No description provided for @filesFileExists.
  ///
  /// In en, this message translates to:
  /// **'File already exists'**
  String get filesFileExists;

  /// No description provided for @filesGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get filesGotIt;

  /// No description provided for @filesSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {message}'**
  String filesSaveFailed(Object message);

  /// No description provided for @filesPasswordAccess.
  ///
  /// In en, this message translates to:
  /// **'This share requires password access'**
  String get filesPasswordAccess;

  /// No description provided for @filesEnterSharePassword.
  ///
  /// In en, this message translates to:
  /// **'Enter share password to view the file'**
  String get filesEnterSharePassword;

  /// No description provided for @filesAccess.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get filesAccess;

  /// No description provided for @filesSaveToMyFiles.
  ///
  /// In en, this message translates to:
  /// **'Save to my files'**
  String get filesSaveToMyFiles;

  /// No description provided for @filesSaveWholeSharedFolder.
  ///
  /// In en, this message translates to:
  /// **'Save the entire shared folder'**
  String get filesSaveWholeSharedFolder;

  /// No description provided for @filesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get filesDelete;

  /// No description provided for @filesCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get filesCancel;

  /// No description provided for @filesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get filesConfirm;

  /// No description provided for @filesOpenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filesOpenTooltip;

  /// No description provided for @filesConflictMsg.
  ///
  /// In en, this message translates to:
  /// **'A file with the same name \"{name}\" exists in the recycle bin. Clean up and retry.'**
  String filesConflictMsg(Object name);

  /// No description provided for @filesStatusConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get filesStatusConflict;

  /// No description provided for @filesStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get filesStatusPending;

  /// No description provided for @filesUploadOrigin.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get filesUploadOrigin;

  /// No description provided for @filesUploadOriginLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get filesUploadOriginLocal;

  /// No description provided for @filesUploadOriginServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get filesUploadOriginServer;

  /// No description provided for @filesUploadPartsUnit.
  ///
  /// In en, this message translates to:
  /// **'parts'**
  String get filesUploadPartsUnit;

  /// No description provided for @filesStatusCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get filesStatusCreated;

  /// No description provided for @filesLocalUpload.
  ///
  /// In en, this message translates to:
  /// **'Local Upload'**
  String get filesLocalUpload;

  /// No description provided for @filesUploadTaskCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks'**
  String filesUploadTaskCount(Object count);

  /// No description provided for @filesNoLocalUpload.
  ///
  /// In en, this message translates to:
  /// **'No local uploads'**
  String get filesNoLocalUpload;

  /// No description provided for @filesFailedTasks.
  ///
  /// In en, this message translates to:
  /// **'Failed Tasks'**
  String get filesFailedTasks;

  /// No description provided for @filesNoFailedTasks.
  ///
  /// In en, this message translates to:
  /// **'No failed tasks'**
  String get filesNoFailedTasks;

  /// No description provided for @filesNoUploadTasks.
  ///
  /// In en, this message translates to:
  /// **'No upload tasks'**
  String get filesNoUploadTasks;

  /// No description provided for @filesPauseUpload.
  ///
  /// In en, this message translates to:
  /// **'Pause Upload'**
  String get filesPauseUpload;

  /// No description provided for @filesResumeUpload.
  ///
  /// In en, this message translates to:
  /// **'Resume Upload'**
  String get filesResumeUpload;

  /// No description provided for @filesCleanAndRetry.
  ///
  /// In en, this message translates to:
  /// **'Clean up and retry'**
  String get filesCleanAndRetry;

  /// No description provided for @filesImportQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get filesImportQueued;

  /// No description provided for @filesImportScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning source content'**
  String get filesImportScanning;

  /// No description provided for @filesImportTransferring.
  ///
  /// In en, this message translates to:
  /// **'Transferring from external storage'**
  String get filesImportTransferring;

  /// No description provided for @filesImportWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing to the file library'**
  String get filesImportWriting;

  /// No description provided for @filesImportWaitingWorker.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the background worker'**
  String get filesImportWaitingWorker;

  /// No description provided for @filesImportFileProgress.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{total} files completed'**
  String filesImportFileProgress(int completed, int total);

  /// No description provided for @filesImportCurrentFile.
  ///
  /// In en, this message translates to:
  /// **'Current: {name}'**
  String filesImportCurrentFile(Object name);

  /// No description provided for @filesImportRunning.
  ///
  /// In en, this message translates to:
  /// **'Importing'**
  String get filesImportRunning;

  /// No description provided for @filesImportCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling'**
  String get filesImportCancelling;

  /// No description provided for @filesImportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get filesImportCancelled;

  /// No description provided for @filesS3Compatible.
  ///
  /// In en, this message translates to:
  /// **'S3 Compatible Storage'**
  String get filesS3Compatible;

  /// No description provided for @filesAliyunDrive.
  ///
  /// In en, this message translates to:
  /// **'Aliyun Drive'**
  String get filesAliyunDrive;

  /// No description provided for @filesLocalStorage.
  ///
  /// In en, this message translates to:
  /// **'Local Directory'**
  String get filesLocalStorage;

  /// No description provided for @portalSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get portalSearch;

  /// No description provided for @portalOpenReadingItem.
  ///
  /// In en, this message translates to:
  /// **'Open Reading'**
  String get portalOpenReadingItem;

  /// No description provided for @portalOpenPhoto.
  ///
  /// In en, this message translates to:
  /// **'View Photo'**
  String get portalOpenPhoto;

  /// No description provided for @portalEnterSystem.
  ///
  /// In en, this message translates to:
  /// **'Enter System'**
  String get portalEnterSystem;

  /// No description provided for @portalVisualCompactTitle.
  ///
  /// In en, this message translates to:
  /// **'Desktop Portal switched to one column'**
  String get portalVisualCompactTitle;

  /// No description provided for @portalVisualCompactBody.
  ///
  /// In en, this message translates to:
  /// **'The current window is narrow, so content covers and status information are stacked.'**
  String get portalVisualCompactBody;

  /// No description provided for @portalVisualEyebrowRecentContent.
  ///
  /// In en, this message translates to:
  /// **'Recent Content'**
  String get portalVisualEyebrowRecentContent;

  /// No description provided for @portalVisualEyebrowCompact.
  ///
  /// In en, this message translates to:
  /// **'OmniNest Portal'**
  String get portalVisualEyebrowCompact;

  /// No description provided for @portalVisualStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs Attention'**
  String get portalVisualStatusTitle;

  /// No description provided for @portalVisualLastReadingLocation.
  ///
  /// In en, this message translates to:
  /// **'Last reading position'**
  String get portalVisualLastReadingLocation;

  /// No description provided for @portalVisualSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get portalVisualSync;

  /// No description provided for @portalFileManager.
  ///
  /// In en, this message translates to:
  /// **'File Manager'**
  String get portalFileManager;

  /// No description provided for @portalFileManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Network storage, folders, recycle bin and object preview.'**
  String get portalFileManagerSubtitle;

  /// No description provided for @portalMovieCenter.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get portalMovieCenter;

  /// No description provided for @portalMovieCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage movies, TV series, and anime with metadata sync and direct playback.'**
  String get portalMovieCenterSubtitle;

  /// No description provided for @portalReaderCenter.
  ///
  /// In en, this message translates to:
  /// **'Reader Center'**
  String get portalReaderCenter;

  /// No description provided for @portalReaderCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Books, comics, and reading progress continuation.'**
  String get portalReaderCenterSubtitle;

  /// No description provided for @portalMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get portalMusic;

  /// No description provided for @portalMusicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lossless music, play queue and playlist management.'**
  String get portalMusicSubtitle;

  /// No description provided for @portalPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get portalPhotos;

  /// No description provided for @portalPhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Albums, auto backup and memory timeline.'**
  String get portalPhotosSubtitle;

  /// No description provided for @portalAdmin.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get portalAdmin;

  /// No description provided for @portalAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'User permissions, system config, tasks and status.'**
  String get portalAdminSubtitle;

  /// No description provided for @portalDescriptionAdmin.
  ///
  /// In en, this message translates to:
  /// **'Switch between media, reading, files and system admin from one entry; each subsystem has its own workspace.'**
  String get portalDescriptionAdmin;

  /// No description provided for @portalDescriptionMember.
  ///
  /// In en, this message translates to:
  /// **'Switch between media, reading and file management from one entry; each subsystem has its own workspace.'**
  String get portalDescriptionMember;

  /// No description provided for @portalNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files'**
  String get portalNoFiles;

  /// No description provided for @portalNoPlayHistory.
  ///
  /// In en, this message translates to:
  /// **'No play history'**
  String get portalNoPlayHistory;

  /// No description provided for @portalNoReadingHistory.
  ///
  /// In en, this message translates to:
  /// **'No reading history'**
  String get portalNoReadingHistory;

  /// No description provided for @portalNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos'**
  String get portalNoPhotos;

  /// No description provided for @photosSlideshowPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} of {total}'**
  String photosSlideshowPosition(Object index, Object total);

  /// No description provided for @portalPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String portalPhotoCount(Object count);

  /// No description provided for @portalAlbumCount.
  ///
  /// In en, this message translates to:
  /// **'{count} albums'**
  String portalAlbumCount(Object count);

  /// No description provided for @portalMovieBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} movies'**
  String portalMovieBadge(Object count);

  /// No description provided for @portalReaderBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} reading'**
  String portalReaderBadge(Object count);

  /// No description provided for @portalMusicBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String portalMusicBadge(Object count);

  /// No description provided for @portalPhotoBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String portalPhotoBadge(Object count);

  /// No description provided for @portalRelativeNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get portalRelativeNow;

  /// No description provided for @portalRelativeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String portalRelativeMinutes(Object n);

  /// No description provided for @portalRelativeHours.
  ///
  /// In en, this message translates to:
  /// **'{n} hr ago'**
  String portalRelativeHours(Object n);

  /// No description provided for @portalRelativeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get portalRelativeYesterday;

  /// No description provided for @portalRelativeDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days ago'**
  String portalRelativeDays(Object n);

  /// No description provided for @portalRelativeMonths.
  ///
  /// In en, this message translates to:
  /// **'{n} months ago'**
  String portalRelativeMonths(Object n);

  /// No description provided for @portalRelativeYears.
  ///
  /// In en, this message translates to:
  /// **'{n} years ago'**
  String portalRelativeYears(Object n);

  /// No description provided for @portalStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get portalStorageTitle;

  /// No description provided for @portalStorageUnlimited.
  ///
  /// In en, this message translates to:
  /// **'{used} GiB / Unlimited'**
  String portalStorageUnlimited(Object used);

  /// No description provided for @portalTaskRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get portalTaskRunning;

  /// No description provided for @portalTaskQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get portalTaskQueued;

  /// No description provided for @portalTaskFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get portalTaskFailed;

  /// No description provided for @portalNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get portalNowPlaying;

  /// No description provided for @portalNoPlayRecord.
  ///
  /// In en, this message translates to:
  /// **'No play record'**
  String get portalNoPlayRecord;

  /// No description provided for @portalImmersivePlayback.
  ///
  /// In en, this message translates to:
  /// **'Immersive playback'**
  String get portalImmersivePlayback;

  /// No description provided for @portalExitImmersivePlayback.
  ///
  /// In en, this message translates to:
  /// **'Exit immersive playback'**
  String get portalExitImmersivePlayback;

  /// No description provided for @portalMusicVisualizerSeek.
  ///
  /// In en, this message translates to:
  /// **'Playback progress'**
  String get portalMusicVisualizerSeek;

  /// No description provided for @portalMusicVisualizerVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get portalMusicVisualizerVolume;

  /// No description provided for @portalMusicVisualizerEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit visuals'**
  String get portalMusicVisualizerEdit;

  /// No description provided for @portalMusicVisualizerSave.
  ///
  /// In en, this message translates to:
  /// **'Save visuals'**
  String get portalMusicVisualizerSave;

  /// No description provided for @portalMusicVisualizerResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get portalMusicVisualizerResetDefault;

  /// No description provided for @portalMusicVisualizerLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get portalMusicVisualizerLyrics;

  /// No description provided for @musicVisualizerLyricMode.
  ///
  /// In en, this message translates to:
  /// **'Lyric layout'**
  String get musicVisualizerLyricMode;

  /// No description provided for @musicVisualizerLyricModeScroll.
  ///
  /// In en, this message translates to:
  /// **'Scrolling lyrics'**
  String get musicVisualizerLyricModeScroll;

  /// No description provided for @musicVisualizerLyricModeMultiline.
  ///
  /// In en, this message translates to:
  /// **'Multi-line lyrics'**
  String get musicVisualizerLyricModeMultiline;

  /// No description provided for @portalMusicVisualizerPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get portalMusicVisualizerPlayer;

  /// No description provided for @portalMusicVisualizerCurrentFont.
  ///
  /// In en, this message translates to:
  /// **'Current line size'**
  String get portalMusicVisualizerCurrentFont;

  /// No description provided for @portalMusicVisualizerInactiveOpacity.
  ///
  /// In en, this message translates to:
  /// **'Inactive opacity'**
  String get portalMusicVisualizerInactiveOpacity;

  /// No description provided for @portalMusicVisualizerVisibleLines.
  ///
  /// In en, this message translates to:
  /// **'Visible lines'**
  String get portalMusicVisualizerVisibleLines;

  /// No description provided for @musicVisualizerLyricCurrentColor.
  ///
  /// In en, this message translates to:
  /// **'Current line color'**
  String get musicVisualizerLyricCurrentColor;

  /// No description provided for @musicVisualizerLyricInactiveColor.
  ///
  /// In en, this message translates to:
  /// **'Other lines color'**
  String get musicVisualizerLyricInactiveColor;

  /// No description provided for @musicVisualizerLyricFontSize.
  ///
  /// In en, this message translates to:
  /// **'Lyric size'**
  String get musicVisualizerLyricFontSize;

  /// No description provided for @musicVisualizerUnitLines.
  ///
  /// In en, this message translates to:
  /// **'lines'**
  String get musicVisualizerUnitLines;

  /// No description provided for @musicLyricSemanticsCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current lyric: {text}'**
  String musicLyricSemanticsCurrent(Object text);

  /// No description provided for @musicVisualizerLyricTranslation.
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get musicVisualizerLyricTranslation;

  /// No description provided for @musicVisualizerLyricKaraokeFill.
  ///
  /// In en, this message translates to:
  /// **'Word-by-word fill'**
  String get musicVisualizerLyricKaraokeFill;

  /// No description provided for @musicVisualizerLyricFocusAnchor.
  ///
  /// In en, this message translates to:
  /// **'Focus line position'**
  String get musicVisualizerLyricFocusAnchor;

  /// No description provided for @musicVisualizerLyricFocusBand.
  ///
  /// In en, this message translates to:
  /// **'Focus band'**
  String get musicVisualizerLyricFocusBand;

  /// No description provided for @musicVisualizerActiveBackground.
  ///
  /// In en, this message translates to:
  /// **'Active line backdrop'**
  String get musicVisualizerActiveBackground;

  /// No description provided for @musicVisualizerLyricTimeTag.
  ///
  /// In en, this message translates to:
  /// **'Active line time tag'**
  String get musicVisualizerLyricTimeTag;

  /// No description provided for @musicVisualizerActiveFontScale.
  ///
  /// In en, this message translates to:
  /// **'Active lyric size'**
  String get musicVisualizerActiveFontScale;

  /// No description provided for @musicVisualizerInactiveFontScale.
  ///
  /// In en, this message translates to:
  /// **'Inactive lyric size'**
  String get musicVisualizerInactiveFontScale;

  /// No description provided for @musicLyricBackToCurrent.
  ///
  /// In en, this message translates to:
  /// **'Back to current'**
  String get musicLyricBackToCurrent;

  /// No description provided for @musicLyricCopied.
  ///
  /// In en, this message translates to:
  /// **'Lyric line copied'**
  String get musicLyricCopied;

  /// No description provided for @musicLyricCopyLine.
  ///
  /// In en, this message translates to:
  /// **'Copy lyric'**
  String get musicLyricCopyLine;

  /// No description provided for @musicLyricDelayLater.
  ///
  /// In en, this message translates to:
  /// **'Delay lyrics by 0.1s'**
  String get musicLyricDelayLater;

  /// No description provided for @musicLyricAdvanceEarlier.
  ///
  /// In en, this message translates to:
  /// **'Advance lyrics by 0.1s'**
  String get musicLyricAdvanceEarlier;

  /// No description provided for @musicLyricOffsetLater.
  ///
  /// In en, this message translates to:
  /// **'Delay lyrics by 0.2s'**
  String get musicLyricOffsetLater;

  /// No description provided for @musicLyricOffsetEarlier.
  ///
  /// In en, this message translates to:
  /// **'Advance lyrics by 0.2s'**
  String get musicLyricOffsetEarlier;

  /// No description provided for @musicLyricOffsetReset.
  ///
  /// In en, this message translates to:
  /// **'Reset lyric offset'**
  String get musicLyricOffsetReset;

  /// No description provided for @musicLyricOffsetDelayed.
  ///
  /// In en, this message translates to:
  /// **'Delayed by {seconds}s'**
  String musicLyricOffsetDelayed(Object seconds);

  /// No description provided for @musicLyricOffsetAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced by {seconds}s'**
  String musicLyricOffsetAdvanced(Object seconds);

  /// No description provided for @musicVisualizerDeckToggle.
  ///
  /// In en, this message translates to:
  /// **'Show cover deck'**
  String get musicVisualizerDeckToggle;

  /// No description provided for @musicLyricSyncBadge.
  ///
  /// In en, this message translates to:
  /// **'Synced lyrics'**
  String get musicLyricSyncBadge;

  /// No description provided for @musicSeekBack10.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get musicSeekBack10;

  /// No description provided for @musicSeekForward10.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get musicSeekForward10;

  /// No description provided for @musicVisualizerLyricStyle.
  ///
  /// In en, this message translates to:
  /// **'Lyric style'**
  String get musicVisualizerLyricStyle;

  /// No description provided for @musicVisualizerLyricBreathing.
  ///
  /// In en, this message translates to:
  /// **'Lyric breathing'**
  String get musicVisualizerLyricBreathing;

  /// No description provided for @musicVisualizerLyricLineSpacing.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get musicVisualizerLyricLineSpacing;

  /// No description provided for @musicVisualizerLayout.
  ///
  /// In en, this message translates to:
  /// **'Desktop layout'**
  String get musicVisualizerLayout;

  /// No description provided for @musicVisualizerLayoutLyricsLeft.
  ///
  /// In en, this message translates to:
  /// **'Lyrics left'**
  String get musicVisualizerLayoutLyricsLeft;

  /// No description provided for @musicVisualizerLayoutLyricsCenter.
  ///
  /// In en, this message translates to:
  /// **'Lyrics centered'**
  String get musicVisualizerLayoutLyricsCenter;

  /// No description provided for @musicVisualizerLayoutLyricsRight.
  ///
  /// In en, this message translates to:
  /// **'Lyrics right'**
  String get musicVisualizerLayoutLyricsRight;

  /// No description provided for @musicVisualizerColorHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get musicVisualizerColorHue;

  /// No description provided for @musicVisualizerColorPreset.
  ///
  /// In en, this message translates to:
  /// **'Preset colors'**
  String get musicVisualizerColorPreset;

  /// No description provided for @musicVisualizerColorTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme colors'**
  String get musicVisualizerColorTheme;

  /// No description provided for @musicVisualizerColorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get musicVisualizerColorCustom;

  /// No description provided for @musicVisualizerColorCustomStop.
  ///
  /// In en, this message translates to:
  /// **'Custom color · {stop}'**
  String musicVisualizerColorCustomStop(Object stop);

  /// No description provided for @musicVisualizerColorHex.
  ///
  /// In en, this message translates to:
  /// **'HEX value'**
  String get musicVisualizerColorHex;

  /// No description provided for @musicVisualizerColorResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get musicVisualizerColorResetDefault;

  /// No description provided for @musicVisualizerColorPaintMode.
  ///
  /// In en, this message translates to:
  /// **'Paint'**
  String get musicVisualizerColorPaintMode;

  /// No description provided for @musicVisualizerColorPaintSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get musicVisualizerColorPaintSolid;

  /// No description provided for @musicVisualizerColorPaintGradient.
  ///
  /// In en, this message translates to:
  /// **'Vertical gradient'**
  String get musicVisualizerColorPaintGradient;

  /// No description provided for @musicVisualizerColorPaintStops.
  ///
  /// In en, this message translates to:
  /// **'Gradient ends'**
  String get musicVisualizerColorPaintStops;

  /// No description provided for @musicVisualizerColorPaintTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get musicVisualizerColorPaintTop;

  /// No description provided for @musicVisualizerColorPaintBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get musicVisualizerColorPaintBottom;

  /// No description provided for @portalMusicVisualizerProgressControl.
  ///
  /// In en, this message translates to:
  /// **'Progress bar'**
  String get portalMusicVisualizerProgressControl;

  /// No description provided for @musicVisualizerPlayerVisible.
  ///
  /// In en, this message translates to:
  /// **'Show bottom player'**
  String get musicVisualizerPlayerVisible;

  /// No description provided for @musicVisualizerGroupDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop immersive'**
  String get musicVisualizerGroupDesktop;

  /// No description provided for @musicVisualizerGroupMobileLyrics.
  ///
  /// In en, this message translates to:
  /// **'Mobile lyric style'**
  String get musicVisualizerGroupMobileLyrics;

  /// No description provided for @musicVisualizerScopeDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get musicVisualizerScopeDesktop;

  /// No description provided for @musicVisualizerScopeMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get musicVisualizerScopeMobile;

  /// No description provided for @musicVisualizerScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All devices'**
  String get musicVisualizerScopeAll;

  /// No description provided for @portalReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get portalReading;

  /// No description provided for @portalNoReadingBook.
  ///
  /// In en, this message translates to:
  /// **'No books being read'**
  String get portalNoReadingBook;

  /// No description provided for @portalRecentPhotos.
  ///
  /// In en, this message translates to:
  /// **'Recent Photos'**
  String get portalRecentPhotos;

  /// No description provided for @portalNewPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} new photos'**
  String portalNewPhotoCount(Object count);

  /// No description provided for @portalQuickUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get portalQuickUpload;

  /// No description provided for @portalQuickDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get portalQuickDownload;

  /// No description provided for @portalQuickNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get portalQuickNew;

  /// No description provided for @portalQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get portalQuickActions;

  /// No description provided for @portalQuickSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get portalQuickSearch;

  /// No description provided for @portalQuickScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get portalQuickScan;

  /// No description provided for @portalQuickPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get portalQuickPlay;

  /// No description provided for @portalMobileGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get portalMobileGreetingMorning;

  /// No description provided for @portalMobileGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get portalMobileGreetingAfternoon;

  /// No description provided for @portalMobileGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get portalMobileGreetingEvening;

  /// No description provided for @portalMobileContinueUsing.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get portalMobileContinueUsing;

  /// No description provided for @portalMobileNoContinue.
  ///
  /// In en, this message translates to:
  /// **'Nothing waiting to resume'**
  String get portalMobileNoContinue;

  /// No description provided for @portalMobileSystemSummary.
  ///
  /// In en, this message translates to:
  /// **'System summary'**
  String get portalMobileSystemSummary;

  /// No description provided for @portalMobileSyncOnline.
  ///
  /// In en, this message translates to:
  /// **'Sync service online'**
  String get portalMobileSyncOnline;

  /// No description provided for @portalMobileSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline, waiting to sync'**
  String get portalMobileSyncOffline;

  /// No description provided for @portalMobileStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} used'**
  String portalMobileStorageUsed(Object used);

  /// No description provided for @portalMobileViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get portalMobileViewAll;

  /// No description provided for @portalContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get portalContinueWatching;

  /// No description provided for @portalNoWatchingContent.
  ///
  /// In en, this message translates to:
  /// **'No content being watched'**
  String get portalNoWatchingContent;

  /// No description provided for @portalPressBackAgain.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get portalPressBackAgain;

  /// No description provided for @portalLoadMovieFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load media library info'**
  String get portalLoadMovieFailed;

  /// No description provided for @portalLoadMusicFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load music info'**
  String get portalLoadMusicFailed;

  /// No description provided for @portalLoadStorageFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load storage info'**
  String get portalLoadStorageFailed;

  /// No description provided for @portalLoadReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load reading info'**
  String get portalLoadReadingFailed;

  /// No description provided for @portalLoadPhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load photo info'**
  String get portalLoadPhotoFailed;

  /// No description provided for @portalDockFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get portalDockFiles;

  /// No description provided for @portalDockMovies.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get portalDockMovies;

  /// No description provided for @portalDockMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get portalDockMusic;

  /// No description provided for @portalDockPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get portalDockPhotos;

  /// No description provided for @portalDockReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get portalDockReading;

  /// No description provided for @portalWeatherTitle.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get portalWeatherTitle;

  /// No description provided for @portalWeatherUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get portalWeatherUpdated;

  /// No description provided for @portalWeatherDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get portalWeatherDisconnected;

  /// No description provided for @portalWeatherFeelsLike.
  ///
  /// In en, this message translates to:
  /// **'{text} · Feels like {feelsLike}°'**
  String portalWeatherFeelsLike(Object text, Object feelsLike);

  /// No description provided for @portalWeatherSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise {time}'**
  String portalWeatherSunrise(Object time);

  /// No description provided for @portalWeatherSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset {time}'**
  String portalWeatherSunset(Object time);

  /// No description provided for @portalWeatherConfigApiKey.
  ///
  /// In en, this message translates to:
  /// **'Please configure API Key'**
  String get portalWeatherConfigApiKey;

  /// No description provided for @portalWeatherWeeklyStats.
  ///
  /// In en, this message translates to:
  /// **'Weekly Stats'**
  String get portalWeatherWeeklyStats;

  /// No description provided for @portalWeatherStatReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get portalWeatherStatReading;

  /// No description provided for @portalWeatherStatPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get portalWeatherStatPlaying;

  /// No description provided for @portalWeatherStatPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get portalWeatherStatPhotos;

  /// No description provided for @portalWeatherUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get portalWeatherUnknown;

  /// No description provided for @portalWeatherLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get portalWeatherLoading;

  /// No description provided for @portalWeatherDefaultLocation.
  ///
  /// In en, this message translates to:
  /// **'Beijing'**
  String get portalWeatherDefaultLocation;

  /// No description provided for @portalWeatherTipMask.
  ///
  /// In en, this message translates to:
  /// **'Poor air quality, wear a mask'**
  String get portalWeatherTipMask;

  /// No description provided for @portalWeatherTipRain.
  ///
  /// In en, this message translates to:
  /// **'Rain expected, bring an umbrella'**
  String get portalWeatherTipRain;

  /// No description provided for @portalWeatherTipIce.
  ///
  /// In en, this message translates to:
  /// **'Roads may be slippery, watch your step'**
  String get portalWeatherTipIce;

  /// No description provided for @portalWeatherTipUV.
  ///
  /// In en, this message translates to:
  /// **'Strong UV, protect from sun'**
  String get portalWeatherTipUV;

  /// No description provided for @portalWeatherTipCold.
  ///
  /// In en, this message translates to:
  /// **'Feels cold, dress warmly'**
  String get portalWeatherTipCold;

  /// No description provided for @portalWeatherTipHot.
  ///
  /// In en, this message translates to:
  /// **'Hot weather, stay hydrated'**
  String get portalWeatherTipHot;

  /// No description provided for @portalWeatherTipFog.
  ///
  /// In en, this message translates to:
  /// **'Foggy, drive safely'**
  String get portalWeatherTipFog;

  /// No description provided for @portalWeatherTipNice.
  ///
  /// In en, this message translates to:
  /// **'Nice weather, great for outdoor activities'**
  String get portalWeatherTipNice;

  /// No description provided for @portalWeatherHumidity.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get portalWeatherHumidity;

  /// No description provided for @portalWeatherWind.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get portalWeatherWind;

  /// No description provided for @portalWeatherVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get portalWeatherVisibility;

  /// No description provided for @portalWeatherPressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get portalWeatherPressure;

  /// No description provided for @portalWeatherUV.
  ///
  /// In en, this message translates to:
  /// **'UV Index'**
  String get portalWeatherUV;

  /// No description provided for @portalWeatherPrecip.
  ///
  /// In en, this message translates to:
  /// **'Precip'**
  String get portalWeatherPrecip;

  /// No description provided for @portalWeatherAdvice.
  ///
  /// In en, this message translates to:
  /// **'Advice'**
  String get portalWeatherAdvice;

  /// No description provided for @portalWeatherSunriseLabel.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get portalWeatherSunriseLabel;

  /// No description provided for @portalWeatherSunsetLabel.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get portalWeatherSunsetLabel;

  /// No description provided for @portalWeatherForecastHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get portalWeatherForecastHourly;

  /// No description provided for @portalWeatherForecastWeekly.
  ///
  /// In en, this message translates to:
  /// **'7-Day'**
  String get portalWeatherForecastWeekly;

  /// No description provided for @portalWeatherForecastToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get portalWeatherForecastToday;

  /// No description provided for @portalWeatherForecastNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get portalWeatherForecastNow;

  /// No description provided for @portalWeatherForecastEmpty.
  ///
  /// In en, this message translates to:
  /// **'No forecast data'**
  String get portalWeatherForecastEmpty;

  /// No description provided for @portalWeatherDebugTooltip.
  ///
  /// In en, this message translates to:
  /// **'Debug weather visuals'**
  String get portalWeatherDebugTooltip;

  /// No description provided for @portalWeatherDebugLive.
  ///
  /// In en, this message translates to:
  /// **'Live weather'**
  String get portalWeatherDebugLive;

  /// No description provided for @portalWeatherDebugDawn.
  ///
  /// In en, this message translates to:
  /// **'Dawn'**
  String get portalWeatherDebugDawn;

  /// No description provided for @portalWeatherDebugSunny.
  ///
  /// In en, this message translates to:
  /// **'Sunny'**
  String get portalWeatherDebugSunny;

  /// No description provided for @portalWeatherDebugSunnyNight.
  ///
  /// In en, this message translates to:
  /// **'Clear night'**
  String get portalWeatherDebugSunnyNight;

  /// No description provided for @portalWeatherDebugDusk.
  ///
  /// In en, this message translates to:
  /// **'Dusk'**
  String get portalWeatherDebugDusk;

  /// No description provided for @portalWeatherDebugPartlyCloudy.
  ///
  /// In en, this message translates to:
  /// **'Partly cloudy'**
  String get portalWeatherDebugPartlyCloudy;

  /// No description provided for @portalWeatherDebugPartlyCloudyNight.
  ///
  /// In en, this message translates to:
  /// **'Partly cloudy night'**
  String get portalWeatherDebugPartlyCloudyNight;

  /// No description provided for @portalWeatherDebugCloudy.
  ///
  /// In en, this message translates to:
  /// **'Cloudy'**
  String get portalWeatherDebugCloudy;

  /// No description provided for @portalWeatherDebugCloudyNight.
  ///
  /// In en, this message translates to:
  /// **'Cloudy night'**
  String get portalWeatherDebugCloudyNight;

  /// No description provided for @portalWeatherDebugLightRain.
  ///
  /// In en, this message translates to:
  /// **'Light rain'**
  String get portalWeatherDebugLightRain;

  /// No description provided for @portalWeatherDebugLightRainLeft.
  ///
  /// In en, this message translates to:
  /// **'Light rain left'**
  String get portalWeatherDebugLightRainLeft;

  /// No description provided for @portalWeatherDebugHeavyRain.
  ///
  /// In en, this message translates to:
  /// **'Heavy rain'**
  String get portalWeatherDebugHeavyRain;

  /// No description provided for @portalWeatherDebugHeavyRainRight.
  ///
  /// In en, this message translates to:
  /// **'Heavy rain right'**
  String get portalWeatherDebugHeavyRainRight;

  /// No description provided for @portalWeatherDebugRainNight.
  ///
  /// In en, this message translates to:
  /// **'Night rain'**
  String get portalWeatherDebugRainNight;

  /// No description provided for @portalWeatherDebugStorm.
  ///
  /// In en, this message translates to:
  /// **'Storm'**
  String get portalWeatherDebugStorm;

  /// No description provided for @portalWeatherDebugLightSnow.
  ///
  /// In en, this message translates to:
  /// **'Light snow'**
  String get portalWeatherDebugLightSnow;

  /// No description provided for @portalWeatherDebugHeavySnow.
  ///
  /// In en, this message translates to:
  /// **'Heavy snow'**
  String get portalWeatherDebugHeavySnow;

  /// No description provided for @portalWeatherDebugSnowNight.
  ///
  /// In en, this message translates to:
  /// **'Night snow'**
  String get portalWeatherDebugSnowNight;

  /// No description provided for @portalWeatherDebugFog.
  ///
  /// In en, this message translates to:
  /// **'Fog'**
  String get portalWeatherDebugFog;

  /// No description provided for @portalWeatherDebugHaze.
  ///
  /// In en, this message translates to:
  /// **'Haze'**
  String get portalWeatherDebugHaze;

  /// No description provided for @portalWeatherDebugDust.
  ///
  /// In en, this message translates to:
  /// **'Dust'**
  String get portalWeatherDebugDust;

  /// No description provided for @portalWeatherDebugHeat.
  ///
  /// In en, this message translates to:
  /// **'Heat'**
  String get portalWeatherDebugHeat;

  /// No description provided for @portalWeatherDebugCold.
  ///
  /// In en, this message translates to:
  /// **'Cold'**
  String get portalWeatherDebugCold;

  /// No description provided for @portalWeatherDebugTimeDawn.
  ///
  /// In en, this message translates to:
  /// **'Dawn'**
  String get portalWeatherDebugTimeDawn;

  /// No description provided for @portalWeatherDebugTimeDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get portalWeatherDebugTimeDay;

  /// No description provided for @portalWeatherDebugTimeDusk.
  ///
  /// In en, this message translates to:
  /// **'Dusk'**
  String get portalWeatherDebugTimeDusk;

  /// No description provided for @portalWeatherDebugTimeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get portalWeatherDebugTimeNight;

  /// No description provided for @portalLocalBackdropShort.
  ///
  /// In en, this message translates to:
  /// **'Backdrops'**
  String get portalLocalBackdropShort;

  /// No description provided for @portalLocalBackdropTitle.
  ///
  /// In en, this message translates to:
  /// **'Backdrops'**
  String get portalLocalBackdropTitle;

  /// No description provided for @portalLocalBackdropSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your backdrop library is synced to your account and shared across Web, desktop, and mobile. The bundled wallpaper also works offline.'**
  String get portalLocalBackdropSubtitle;

  /// No description provided for @portalLocalBackdropLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load backdrops'**
  String get portalLocalBackdropLoadFailed;

  /// No description provided for @portalLocalBackdropAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Add backdrops'**
  String get portalLocalBackdropAddFiles;

  /// No description provided for @portalLocalBackdropScanDirectory.
  ///
  /// In en, this message translates to:
  /// **'Scan folder'**
  String get portalLocalBackdropScanDirectory;

  /// No description provided for @portalLocalBackdropUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get portalLocalBackdropUploading;

  /// No description provided for @portalLocalBackdropDropHint.
  ///
  /// In en, this message translates to:
  /// **'Drop files to upload backdrops'**
  String get portalLocalBackdropDropHint;

  /// No description provided for @portalLocalBackdropUploadFailedNames.
  ///
  /// In en, this message translates to:
  /// **'Failed to upload: {titles}'**
  String portalLocalBackdropUploadFailedNames(Object titles);

  /// No description provided for @portalLocalBackdropDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed. Please try again later.'**
  String get portalLocalBackdropDeleteFailed;

  /// No description provided for @portalLocalBackdropQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'Backdrop count or storage quota exceeded'**
  String get portalLocalBackdropQuotaExceeded;

  /// No description provided for @portalLocalBackdropUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'Only JPG, PNG, WebP, GIF images or MP4, WebM, MOV, M4V videos are supported'**
  String get portalLocalBackdropUnsupportedFormat;

  /// No description provided for @portalLocalBackdropWebUnsupportedBadge.
  ///
  /// In en, this message translates to:
  /// **'No web playback'**
  String get portalLocalBackdropWebUnsupportedBadge;

  /// No description provided for @portalLocalBackdropWebUnsupportedNotice.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" uses a video codec the browser may not play; desktop is unaffected'**
  String portalLocalBackdropWebUnsupportedNotice(Object title);

  /// No description provided for @portalLocalBackdropFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Backdrop file is too large'**
  String get portalLocalBackdropFileTooLarge;

  /// No description provided for @portalLocalBackdropScanUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Security scanning is unavailable, upload blocked'**
  String get portalLocalBackdropScanUnavailable;

  /// No description provided for @portalLocalBackdropMalwareDetected.
  ///
  /// In en, this message translates to:
  /// **'Malware detected, upload rejected'**
  String get portalLocalBackdropMalwareDetected;

  /// No description provided for @portalLocalBackdropRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Uploading too frequently, please try again later'**
  String get portalLocalBackdropRateLimited;

  /// No description provided for @portalLocalBackdropClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get portalLocalBackdropClearAll;

  /// No description provided for @portalLocalBackdropClearAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove all backdrops?'**
  String get portalLocalBackdropClearAllTitle;

  /// No description provided for @portalLocalBackdropClearAllMessage.
  ///
  /// In en, this message translates to:
  /// **'Your backdrop assets will be removed from the server library on all devices. The bundled wallpaper stays available offline.'**
  String get portalLocalBackdropClearAllMessage;

  /// No description provided for @portalLocalBackdropClearAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get portalLocalBackdropClearAllConfirm;

  /// No description provided for @portalLocalBackdropCount.
  ///
  /// In en, this message translates to:
  /// **'{count} backdrops'**
  String portalLocalBackdropCount(Object count);

  /// No description provided for @portalLocalBackdropEmpty.
  ///
  /// In en, this message translates to:
  /// **'No backdrops yet. Add videos, GIFs, or images and they will sync to all your devices.'**
  String get portalLocalBackdropEmpty;

  /// No description provided for @portalLocalBackdropFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No backdrops in this category'**
  String get portalLocalBackdropFilterEmpty;

  /// No description provided for @portalLocalBackdropEmptyScan.
  ///
  /// In en, this message translates to:
  /// **'No usable backdrop files found. MP4, WEBM, MOV, M4V, GIF, JPG, PNG, and WEBP are supported.'**
  String get portalLocalBackdropEmptyScan;

  /// No description provided for @portalLocalBackdropScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed. Check folder permissions.'**
  String get portalLocalBackdropScanFailed;

  /// No description provided for @portalLocalBackdropMissing.
  ///
  /// In en, this message translates to:
  /// **'File missing'**
  String get portalLocalBackdropMissing;

  /// No description provided for @portalLocalBackdropProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get portalLocalBackdropProcessing;

  /// No description provided for @portalLocalBackdropProcessingVideo.
  ///
  /// In en, this message translates to:
  /// **'Processing (videos take 1-2 minutes)'**
  String get portalLocalBackdropProcessingVideo;

  /// No description provided for @portalLocalBackdropFailed.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get portalLocalBackdropFailed;

  /// No description provided for @portalLocalBackdropRemoveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this backdrop?'**
  String get portalLocalBackdropRemoveConfirmTitle;

  /// No description provided for @portalLocalBackdropRemoveConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'It will be deleted from the server library and disappear on all devices.'**
  String get portalLocalBackdropRemoveConfirmMessage;

  /// No description provided for @portalLocalBackdropClearPartial.
  ///
  /// In en, this message translates to:
  /// **'Cleared {removed} item(s); {failed} failed.'**
  String portalLocalBackdropClearPartial(int removed, int failed);

  /// No description provided for @portalLocalBackdropRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove backdrop'**
  String get portalLocalBackdropRemove;

  /// No description provided for @portalLocalBackdropEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable backdrop'**
  String get portalLocalBackdropEnable;

  /// No description provided for @portalLocalBackdropEnableHint.
  ///
  /// In en, this message translates to:
  /// **'Used by Portal and Music. The bundled wallpaper also works offline.'**
  String get portalLocalBackdropEnableHint;

  /// No description provided for @portalLocalBackdropSeparateDevices.
  ///
  /// In en, this message translates to:
  /// **'Separate desktop and mobile'**
  String get portalLocalBackdropSeparateDevices;

  /// No description provided for @portalLocalBackdropSeparateDevicesHint.
  ///
  /// In en, this message translates to:
  /// **'Off uses one shared selection. On keeps a separate backdrop for each device class.'**
  String get portalLocalBackdropSeparateDevicesHint;

  /// No description provided for @portalLocalBackdropCurrentDesktop.
  ///
  /// In en, this message translates to:
  /// **'Currently configuring the desktop backdrop'**
  String get portalLocalBackdropCurrentDesktop;

  /// No description provided for @portalLocalBackdropCurrentMobile.
  ///
  /// In en, this message translates to:
  /// **'Currently configuring the mobile backdrop'**
  String get portalLocalBackdropCurrentMobile;

  /// No description provided for @portalLocalBackdropFit.
  ///
  /// In en, this message translates to:
  /// **'Display mode'**
  String get portalLocalBackdropFit;

  /// No description provided for @portalLocalBackdropFitCover.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get portalLocalBackdropFitCover;

  /// No description provided for @portalLocalBackdropFitContain.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get portalLocalBackdropFitContain;

  /// No description provided for @portalLocalBackdropFitFill.
  ///
  /// In en, this message translates to:
  /// **'Stretch'**
  String get portalLocalBackdropFitFill;

  /// No description provided for @portalLocalBackdropAlignment.
  ///
  /// In en, this message translates to:
  /// **'Crop anchor'**
  String get portalLocalBackdropAlignment;

  /// No description provided for @portalLocalBackdropAlignTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get portalLocalBackdropAlignTop;

  /// No description provided for @portalLocalBackdropAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get portalLocalBackdropAlignCenter;

  /// No description provided for @portalLocalBackdropAlignBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get portalLocalBackdropAlignBottom;

  /// No description provided for @portalLocalBackdropClearVideoCache.
  ///
  /// In en, this message translates to:
  /// **'Clear video cache'**
  String get portalLocalBackdropClearVideoCache;

  /// No description provided for @portalLocalBackdropFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get portalLocalBackdropFilterAll;

  /// No description provided for @portalLocalBackdropFilterJpeg.
  ///
  /// In en, this message translates to:
  /// **'JPG'**
  String get portalLocalBackdropFilterJpeg;

  /// No description provided for @portalLocalBackdropFilterPng.
  ///
  /// In en, this message translates to:
  /// **'PNG'**
  String get portalLocalBackdropFilterPng;

  /// No description provided for @portalLocalBackdropFilterWebp.
  ///
  /// In en, this message translates to:
  /// **'WEBP'**
  String get portalLocalBackdropFilterWebp;

  /// No description provided for @portalLocalBackdropFilterGif.
  ///
  /// In en, this message translates to:
  /// **'GIF'**
  String get portalLocalBackdropFilterGif;

  /// No description provided for @portalLocalBackdropFilterMp4.
  ///
  /// In en, this message translates to:
  /// **'MP4'**
  String get portalLocalBackdropFilterMp4;

  /// No description provided for @portalLocalBackdropFilterWebm.
  ///
  /// In en, this message translates to:
  /// **'WEBM'**
  String get portalLocalBackdropFilterWebm;

  /// No description provided for @portalLocalBackdropFilterMov.
  ///
  /// In en, this message translates to:
  /// **'MOV'**
  String get portalLocalBackdropFilterMov;

  /// No description provided for @portalLocalBackdropFilterM4v.
  ///
  /// In en, this message translates to:
  /// **'M4V'**
  String get portalLocalBackdropFilterM4v;

  /// No description provided for @portalLocalBackdropDim.
  ///
  /// In en, this message translates to:
  /// **'Dim'**
  String get portalLocalBackdropDim;

  /// No description provided for @portalLocalBackdropBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get portalLocalBackdropBlur;

  /// No description provided for @portalLocalBackdropVideoMuted.
  ///
  /// In en, this message translates to:
  /// **'Mute video'**
  String get portalLocalBackdropVideoMuted;

  /// No description provided for @portalLocalBackdropRetryPlayback.
  ///
  /// In en, this message translates to:
  /// **'Retry playback'**
  String get portalLocalBackdropRetryPlayback;

  /// No description provided for @portalLocalBackdropLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Backdrop paths are stored only in SQLite on this device. Use short loops with common codecs; playback pauses when the page is hidden or the app enters the background. Web uses the default theme backdrop.'**
  String get portalLocalBackdropLocalOnly;

  /// No description provided for @adminOpenMenu.
  ///
  /// In en, this message translates to:
  /// **'Open admin menu'**
  String get adminOpenMenu;

  /// No description provided for @adminStorageOverview.
  ///
  /// In en, this message translates to:
  /// **'Storage Overview'**
  String get adminStorageOverview;

  /// No description provided for @adminStorageUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get adminStorageUsageTitle;

  /// No description provided for @adminPercentUsed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% used'**
  String adminPercentUsed(Object percent);

  /// No description provided for @adminTopBarPortal.
  ///
  /// In en, this message translates to:
  /// **'Portal'**
  String get adminTopBarPortal;

  /// No description provided for @adminShellTitle.
  ///
  /// In en, this message translates to:
  /// **'OmniNest Admin'**
  String get adminShellTitle;

  /// No description provided for @adminShellSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Central Console'**
  String get adminShellSubtitle;

  /// No description provided for @adminRolePillLabel.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminRolePillLabel;

  /// No description provided for @adminRoleSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Super Admin'**
  String get adminRoleSuperAdmin;

  /// No description provided for @adminRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminRoleAdmin;

  /// No description provided for @adminRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get adminRoleMember;

  /// No description provided for @adminRoleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get adminRoleGuest;

  /// No description provided for @adminUserStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminUserStatusActive;

  /// No description provided for @adminUserStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminUserStatusDisabled;

  /// No description provided for @adminStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'Used {size}'**
  String adminStorageUsed(Object size);

  /// No description provided for @adminStorageFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String adminStorageFileCount(Object count);

  /// No description provided for @adminStorageFolderCount.
  ///
  /// In en, this message translates to:
  /// **'{count} folders'**
  String adminStorageFolderCount(Object count);

  /// No description provided for @adminStorageObjectCount.
  ///
  /// In en, this message translates to:
  /// **'{count} objects'**
  String adminStorageObjectCount(Object count);

  /// No description provided for @adminStorageUsageTotal.
  ///
  /// In en, this message translates to:
  /// **'Total used'**
  String get adminStorageUsageTotal;

  /// No description provided for @adminOverviewTasksTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks'**
  String adminOverviewTasksTotal(Object count);

  /// No description provided for @adminLoadMemory.
  ///
  /// In en, this message translates to:
  /// **'MEM'**
  String get adminLoadMemory;

  /// No description provided for @adminLoadDisk.
  ///
  /// In en, this message translates to:
  /// **'DISK'**
  String get adminLoadDisk;

  /// No description provided for @adminLoadJvm.
  ///
  /// In en, this message translates to:
  /// **'JVM'**
  String get adminLoadJvm;

  /// No description provided for @adminMonitoringStepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes}min step'**
  String adminMonitoringStepMinutes(Object minutes);

  /// No description provided for @adminSystemMonitoring.
  ///
  /// In en, this message translates to:
  /// **'System Monitoring'**
  String get adminSystemMonitoring;

  /// No description provided for @adminMonitoringSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View service status, resource usage, component health, alerts and admin operation records.'**
  String get adminMonitoringSubtitle;

  /// No description provided for @adminRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get adminRunning;

  /// No description provided for @adminAttentionItems.
  ///
  /// In en, this message translates to:
  /// **'{count} items to watch'**
  String adminAttentionItems(Object count);

  /// No description provided for @adminServiceStatus.
  ///
  /// In en, this message translates to:
  /// **'Service Status'**
  String get adminServiceStatus;

  /// No description provided for @adminUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime {uptime}'**
  String adminUptime(Object uptime);

  /// No description provided for @adminComponents.
  ///
  /// In en, this message translates to:
  /// **'Components'**
  String get adminComponents;

  /// No description provided for @adminAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get adminAlerts;

  /// No description provided for @adminSystemCpu.
  ///
  /// In en, this message translates to:
  /// **'System CPU'**
  String get adminSystemCpu;

  /// No description provided for @adminMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get adminMemory;

  /// No description provided for @adminDiskUsage.
  ///
  /// In en, this message translates to:
  /// **'Disk Usage'**
  String get adminDiskUsage;

  /// No description provided for @adminDataDirectoryDisk.
  ///
  /// In en, this message translates to:
  /// **'Data directory disk'**
  String get adminDataDirectoryDisk;

  /// No description provided for @adminRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get adminRequests;

  /// No description provided for @adminComponentHealth.
  ///
  /// In en, this message translates to:
  /// **'Component Health'**
  String get adminComponentHealth;

  /// No description provided for @adminComponentHealthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Current snapshot of database, Redis, RabbitMQ, object storage and index components.'**
  String get adminComponentHealthSubtitle;

  /// No description provided for @adminMiddlewareTopologyTitle.
  ///
  /// In en, this message translates to:
  /// **'Middleware & Infrastructure Topology'**
  String get adminMiddlewareTopologyTitle;

  /// No description provided for @adminChartTipCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed {count}'**
  String adminChartTipCompleted(Object count);

  /// No description provided for @adminChartTipFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed {count}'**
  String adminChartTipFailed(Object count);

  /// No description provided for @adminChartTipRunning.
  ///
  /// In en, this message translates to:
  /// **'Running {count}'**
  String adminChartTipRunning(Object count);

  /// No description provided for @adminNoComponentHealth.
  ///
  /// In en, this message translates to:
  /// **'No component health data.'**
  String get adminNoComponentHealth;

  /// No description provided for @adminRecentAlerts.
  ///
  /// In en, this message translates to:
  /// **'Recent System Alerts'**
  String get adminRecentAlerts;

  /// No description provided for @adminRecentAlertsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generated by snapshot rules, can be connected to real alert table later.'**
  String get adminRecentAlertsSubtitle;

  /// No description provided for @adminNoAlerts.
  ///
  /// In en, this message translates to:
  /// **'No system alerts.'**
  String get adminNoAlerts;

  /// No description provided for @adminRecentOperations.
  ///
  /// In en, this message translates to:
  /// **'Recent Operations'**
  String get adminRecentOperations;

  /// No description provided for @adminRecentOperationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From audit logs, useful for troubleshooting config and admin actions.'**
  String get adminRecentOperationsSubtitle;

  /// No description provided for @adminNoOperations.
  ///
  /// In en, this message translates to:
  /// **'No admin operation records.'**
  String get adminNoOperations;

  /// No description provided for @adminTrendCharts.
  ///
  /// In en, this message translates to:
  /// **'Real-time Trend Charts'**
  String get adminTrendCharts;

  /// No description provided for @adminTrendChartsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Currently showing 55-minute sampling trends, can be replaced with real time-series storage later.'**
  String get adminTrendChartsSubtitle;

  /// No description provided for @adminNoTrendData.
  ///
  /// In en, this message translates to:
  /// **'No trend data.'**
  String get adminNoTrendData;

  /// No description provided for @adminLogCenter.
  ///
  /// In en, this message translates to:
  /// **'Log Center'**
  String get adminLogCenter;

  /// No description provided for @adminLogCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unified view of operation audit and login logs.'**
  String get adminLogCenterSubtitle;

  /// No description provided for @adminAuditCount.
  ///
  /// In en, this message translates to:
  /// **'{count} audit records'**
  String adminAuditCount(Object count);

  /// No description provided for @adminTabAudit.
  ///
  /// In en, this message translates to:
  /// **'Operation Audit'**
  String get adminTabAudit;

  /// No description provided for @adminTabLoginLog.
  ///
  /// In en, this message translates to:
  /// **'Login Log'**
  String get adminTabLoginLog;

  /// No description provided for @adminRecentAudit.
  ///
  /// In en, this message translates to:
  /// **'Recent Audit'**
  String get adminRecentAudit;

  /// No description provided for @adminRecentAuditSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From audit_logs, sorted by creation time descending.'**
  String get adminRecentAuditSubtitle;

  /// No description provided for @adminServiceInspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get adminServiceInspect;

  /// No description provided for @adminUserColumn.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get adminUserColumn;

  /// No description provided for @adminUserQuotaUsageColumn.
  ///
  /// In en, this message translates to:
  /// **'Quota Usage'**
  String get adminUserQuotaUsageColumn;

  /// No description provided for @adminUserCreatedAtColumn.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get adminUserCreatedAtColumn;

  /// No description provided for @adminUserTwoFactorColumn.
  ///
  /// In en, this message translates to:
  /// **'2FA'**
  String get adminUserTwoFactorColumn;

  /// No description provided for @adminUserPermissionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} permissions'**
  String adminUserPermissionsCount(int count);

  /// No description provided for @adminUserProtected.
  ///
  /// In en, this message translates to:
  /// **'PROTECTED'**
  String get adminUserProtected;

  /// No description provided for @adminUserProtectedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Super admin accounts are protected and cannot be disabled, deleted, or batch-updated.'**
  String get adminUserProtectedTooltip;

  /// No description provided for @adminUserDisableConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable account'**
  String get adminUserDisableConfirmTitle;

  /// No description provided for @adminUserDisableConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Disable {name}? The account will be signed out and denied login until re-enabled.'**
  String adminUserDisableConfirmMessage(Object name);

  /// No description provided for @adminUserEnableConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable account'**
  String get adminUserEnableConfirmTitle;

  /// No description provided for @adminUserEnableConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Enable {name}? The account will be allowed to sign in again.'**
  String adminUserEnableConfirmMessage(Object name);

  /// No description provided for @adminDeleteUser.
  ///
  /// In en, this message translates to:
  /// **'Delete user'**
  String get adminDeleteUser;

  /// No description provided for @adminDeleteUserConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete {name}. Only empty accounts with no content ownership can be deleted; type the username to confirm.'**
  String adminDeleteUserConfirmMessage(Object name);

  /// No description provided for @adminResetTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Reset two-factor'**
  String get adminResetTwoFactor;

  /// No description provided for @adminResetTwoFactorSuccess.
  ///
  /// In en, this message translates to:
  /// **'Two-factor reset. All sessions of this user were ended.'**
  String get adminResetTwoFactorSuccess;

  /// No description provided for @adminResetTwoFactorConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear {name}\'s authenticator secret and backup codes, then end all of their sessions. Use this after a lost authenticator or a credential-key rotation; the user can enrol again with their password.'**
  String adminResetTwoFactorConfirmMessage(Object name);

  /// No description provided for @adminResetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get adminResetPassword;

  /// No description provided for @adminResetPasswordConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Resetting {name}\'s password immediately revokes all their sessions. Share the new password privately.'**
  String adminResetPasswordConfirmMessage(Object name);

  /// No description provided for @adminResetPasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s password was reset and all their sessions were revoked.'**
  String adminResetPasswordSuccess(Object name);

  /// No description provided for @adminRequirePasswordChangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Require a new password at first sign-in'**
  String get adminRequirePasswordChangeLabel;

  /// No description provided for @adminRequirePasswordChangeHint.
  ///
  /// In en, this message translates to:
  /// **'The user must replace this temporary password before accessing OmniNest.'**
  String get adminRequirePasswordChangeHint;

  /// No description provided for @adminEditRolesHint.
  ///
  /// In en, this message translates to:
  /// **'Assign one or more system roles. Changing roles immediately updates the user\'s permissions and visible menus.'**
  String get adminEditRolesHint;

  /// No description provided for @adminCreateRole.
  ///
  /// In en, this message translates to:
  /// **'New custom role'**
  String get adminCreateRole;

  /// No description provided for @adminRolePermissionsSaved.
  ///
  /// In en, this message translates to:
  /// **'Role permissions updated'**
  String get adminRolePermissionsSaved;

  /// No description provided for @adminRoleCode.
  ///
  /// In en, this message translates to:
  /// **'Role code'**
  String get adminRoleCode;

  /// No description provided for @adminRoleCodeRule.
  ///
  /// In en, this message translates to:
  /// **'Must start with ROLE_ and contain only uppercase letters, digits and underscores (7-66 chars in total).'**
  String get adminRoleCodeRule;

  /// No description provided for @adminRoleDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get adminRoleDisplayName;

  /// No description provided for @adminRoleDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get adminRoleDescription;

  /// No description provided for @adminRoleBaseTemplate.
  ///
  /// In en, this message translates to:
  /// **'Permission template'**
  String get adminRoleBaseTemplate;

  /// No description provided for @adminRoleTemplateNone.
  ///
  /// In en, this message translates to:
  /// **'Empty permission set (configure later)'**
  String get adminRoleTemplateNone;

  /// No description provided for @adminRoleTemplateMember.
  ///
  /// In en, this message translates to:
  /// **'Clone ROLE_MEMBER baseline'**
  String get adminRoleTemplateMember;

  /// No description provided for @adminRoleTemplateAdmin.
  ///
  /// In en, this message translates to:
  /// **'Clone ROLE_ADMIN baseline'**
  String get adminRoleTemplateAdmin;

  /// No description provided for @adminRoleNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Display name is required'**
  String get adminRoleNameRequired;

  /// No description provided for @adminRoleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete role'**
  String get adminRoleDelete;

  /// No description provided for @adminRoleDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete role {name} ({code})? Roles still bound to users cannot be deleted.'**
  String adminRoleDeleteConfirmMessage(Object name, Object code);

  /// No description provided for @adminRoleSuperAdminLocked.
  ///
  /// In en, this message translates to:
  /// **'SUPER_ADMIN holds every permission and is read-only by design.'**
  String get adminRoleSuperAdminLocked;

  /// No description provided for @adminRolePermissionSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} permissions granted across {modules} modules'**
  String adminRolePermissionSummary(Object count, Object modules);

  /// No description provided for @adminRoleBuiltinTag.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get adminRoleBuiltinTag;

  /// No description provided for @adminRoleCustomTag.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get adminRoleCustomTag;

  /// No description provided for @adminPermissionMatrixTitle.
  ///
  /// In en, this message translates to:
  /// **'Business module permission matrix'**
  String get adminPermissionMatrixTitle;

  /// No description provided for @adminPermissionMatrixSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Derived from the permission catalog grouped by module; open a role to edit its bindings.'**
  String get adminPermissionMatrixSubtitle;

  /// No description provided for @adminPermissionSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{selected} / {total} permissions selected'**
  String adminPermissionSelectedCount(Object selected, Object total);

  /// No description provided for @adminPermissionSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get adminPermissionSelectAll;

  /// No description provided for @adminPermissionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get adminPermissionClear;

  /// No description provided for @adminPermissionGroupToggle.
  ///
  /// In en, this message translates to:
  /// **'Toggle group'**
  String get adminPermissionGroupToggle;

  /// No description provided for @adminPermissionToggleModule.
  ///
  /// In en, this message translates to:
  /// **'Collapse / expand module'**
  String get adminPermissionToggleModule;

  /// No description provided for @adminModuleActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get adminModuleActivity;

  /// No description provided for @adminModulePreference.
  ///
  /// In en, this message translates to:
  /// **'Preference'**
  String get adminModulePreference;

  /// No description provided for @adminModuleProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get adminModuleProfile;

  /// No description provided for @adminModuleFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get adminModuleFile;

  /// No description provided for @adminModuleMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get adminModuleMedia;

  /// No description provided for @adminModulePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get adminModulePhoto;

  /// No description provided for @adminModuleBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Backdrop'**
  String get adminModuleBackdrop;

  /// No description provided for @adminModuleTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get adminModuleTask;

  /// No description provided for @adminModuleSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get adminModuleSystem;

  /// No description provided for @adminServiceColumn.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get adminServiceColumn;

  /// No description provided for @adminStatusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminStatusColumn;

  /// No description provided for @adminLatencyColumn.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get adminLatencyColumn;

  /// No description provided for @adminViewAllAuditLogs.
  ///
  /// In en, this message translates to:
  /// **'View all audit logs'**
  String get adminViewAllAuditLogs;

  /// No description provided for @adminAutoRefresh.
  ///
  /// In en, this message translates to:
  /// **'Live refresh'**
  String get adminAutoRefresh;

  /// No description provided for @adminThroughputTrend.
  ///
  /// In en, this message translates to:
  /// **'Task Throughput Trend'**
  String get adminThroughputTrend;

  /// No description provided for @adminThroughputTrendSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Completed and failed task throughput for this week (Mon-Sun).'**
  String get adminThroughputTrendSubtitle;

  /// No description provided for @adminLoadStateNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get adminLoadStateNormal;

  /// No description provided for @adminLoadStateWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get adminLoadStateWarning;

  /// No description provided for @adminLoadStateCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get adminLoadStateCritical;

  /// No description provided for @adminFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get adminFailedCount;

  /// No description provided for @adminNoAuditLogs.
  ///
  /// In en, this message translates to:
  /// **'No audit logs.'**
  String get adminNoAuditLogs;

  /// No description provided for @adminNoLoginLogs.
  ///
  /// In en, this message translates to:
  /// **'No login logs.'**
  String get adminNoLoginLogs;

  /// No description provided for @adminLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load failed: {error}'**
  String adminLoadFailed(Object error);

  /// No description provided for @adminLoginLog.
  ///
  /// In en, this message translates to:
  /// **'Login Log'**
  String get adminLoginLog;

  /// No description provided for @adminLoginLogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From auth_login_audit, records all login attempts.'**
  String get adminLoginLogSubtitle;

  /// No description provided for @adminLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get adminLoginSuccess;

  /// No description provided for @adminLoginFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get adminLoginFailed;

  /// No description provided for @adminLoginPendingTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Pending 2FA'**
  String get adminLoginPendingTwoFactor;

  /// No description provided for @adminFilterAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get adminFilterAction;

  /// No description provided for @adminFilterStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminFilterStatus;

  /// No description provided for @adminFilterPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get adminFilterPlatform;

  /// No description provided for @adminFilterRetention.
  ///
  /// In en, this message translates to:
  /// **'Retention'**
  String get adminFilterRetention;

  /// No description provided for @adminCleanup.
  ///
  /// In en, this message translates to:
  /// **'Clean up'**
  String get adminCleanup;

  /// No description provided for @adminRetentionDays.
  ///
  /// In en, this message translates to:
  /// **'Keep {days} days'**
  String adminRetentionDays(Object days);

  /// No description provided for @adminCleanupConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm cleanup'**
  String get adminCleanupConfirmTitle;

  /// No description provided for @adminCleanupConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Records outside the retention period will be deleted permanently.'**
  String get adminCleanupConfirmMessage;

  /// No description provided for @adminCleanupCompleted.
  ///
  /// In en, this message translates to:
  /// **'Cleaned up {count} records'**
  String adminCleanupCompleted(Object count);

  /// No description provided for @adminBackgroundTasks.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get adminBackgroundTasks;

  /// No description provided for @adminBackgroundTasksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track indexing, transcoding, sync, backup and cleanup tasks.'**
  String get adminBackgroundTasksSubtitle;

  /// No description provided for @adminTotalTasks.
  ///
  /// In en, this message translates to:
  /// **'Total Tasks'**
  String get adminTotalTasks;

  /// No description provided for @adminRecentTasks.
  ///
  /// In en, this message translates to:
  /// **'Recent tasks'**
  String get adminRecentTasks;

  /// No description provided for @adminRunningTasks.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get adminRunningTasks;

  /// No description provided for @adminRunningTasksStat.
  ///
  /// In en, this message translates to:
  /// **'Running tasks'**
  String get adminRunningTasksStat;

  /// No description provided for @adminExecuting.
  ///
  /// In en, this message translates to:
  /// **'Executing'**
  String get adminExecuting;

  /// No description provided for @adminFailedTasks.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get adminFailedTasks;

  /// No description provided for @adminRetryable.
  ///
  /// In en, this message translates to:
  /// **'Retryable'**
  String get adminRetryable;

  /// No description provided for @adminTaskList.
  ///
  /// In en, this message translates to:
  /// **'Task List'**
  String get adminTaskList;

  /// No description provided for @adminTaskStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get adminTaskStatusRunning;

  /// No description provided for @adminTaskStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get adminTaskStatusCompleted;

  /// No description provided for @adminTaskStatusDlq.
  ///
  /// In en, this message translates to:
  /// **'Dead letter'**
  String get adminTaskStatusDlq;

  /// No description provided for @adminTaskErrorSummary.
  ///
  /// In en, this message translates to:
  /// **'Error summary'**
  String get adminTaskErrorSummary;

  /// No description provided for @adminTaskUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated at'**
  String get adminTaskUpdatedAt;

  /// No description provided for @adminTaskCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created at'**
  String get adminTaskCreatedAt;

  /// No description provided for @adminTaskRetryCount.
  ///
  /// In en, this message translates to:
  /// **'Retries'**
  String get adminTaskRetryCount;

  /// No description provided for @adminTaskIdColumn.
  ///
  /// In en, this message translates to:
  /// **'Task ID'**
  String get adminTaskIdColumn;

  /// No description provided for @adminTaskName.
  ///
  /// In en, this message translates to:
  /// **'Task name'**
  String get adminTaskName;

  /// No description provided for @adminTaskOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get adminTaskOwner;

  /// No description provided for @adminTaskExecutionStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminTaskExecutionStatus;

  /// No description provided for @adminTaskListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Failed, cancelled and DLQ status support re-queue.'**
  String get adminTaskListSubtitle;

  /// No description provided for @adminTaskSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title, type, owner or error'**
  String get adminTaskSearchHint;

  /// No description provided for @adminDlqSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title, type or error'**
  String get adminDlqSearchHint;

  /// No description provided for @adminDlqDiscardAll.
  ///
  /// In en, this message translates to:
  /// **'Discard all'**
  String get adminDlqDiscardAll;

  /// No description provided for @adminTaskFilterSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Succeeded'**
  String get adminTaskFilterSucceeded;

  /// No description provided for @adminLoginAuditSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search user, device, IP or reason'**
  String get adminLoginAuditSearchHint;

  /// No description provided for @adminSessionSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search user, device or IP'**
  String get adminSessionSearchHint;

  /// No description provided for @adminNoBackgroundTasks.
  ///
  /// In en, this message translates to:
  /// **'No background tasks.'**
  String get adminNoBackgroundTasks;

  /// No description provided for @adminNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get adminNotSet;

  /// No description provided for @adminProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get adminProgress;

  /// No description provided for @adminRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get adminRetry;

  /// No description provided for @adminRoleManagement.
  ///
  /// In en, this message translates to:
  /// **'Role Management'**
  String get adminRoleManagement;

  /// No description provided for @adminRoleManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Maintain roles, permission sets and resource access boundaries.'**
  String get adminRoleManagementSubtitle;

  /// No description provided for @adminPermissionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} permissions'**
  String adminPermissionCount(Object count);

  /// No description provided for @adminRoles.
  ///
  /// In en, this message translates to:
  /// **'Roles'**
  String get adminRoles;

  /// No description provided for @adminSystemRoles.
  ///
  /// In en, this message translates to:
  /// **'System roles'**
  String get adminSystemRoles;

  /// No description provided for @adminPermissionBindings.
  ///
  /// In en, this message translates to:
  /// **'Permission Bindings'**
  String get adminPermissionBindings;

  /// No description provided for @adminRolePermissions.
  ///
  /// In en, this message translates to:
  /// **'Role permissions'**
  String get adminRolePermissions;

  /// No description provided for @adminPermissionModules.
  ///
  /// In en, this message translates to:
  /// **'Permission Modules'**
  String get adminPermissionModules;

  /// No description provided for @adminBusinessDomains.
  ///
  /// In en, this message translates to:
  /// **'Business domains'**
  String get adminBusinessDomains;

  /// No description provided for @adminRolePermissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Role Permissions'**
  String get adminRolePermissionsTitle;

  /// No description provided for @adminRolePermissionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in roles cannot be deleted, SUPER_ADMIN permissions maintained by system.'**
  String get adminRolePermissionsSubtitle;

  /// No description provided for @adminNoRoles.
  ///
  /// In en, this message translates to:
  /// **'No role data.'**
  String get adminNoRoles;

  /// No description provided for @adminPermissionCountInline.
  ///
  /// In en, this message translates to:
  /// **'{count} permissions'**
  String adminPermissionCountInline(Object count);

  /// No description provided for @adminConfigurePermissions.
  ///
  /// In en, this message translates to:
  /// **'Configure Permissions'**
  String get adminConfigurePermissions;

  /// No description provided for @adminConfigureRolePermissions.
  ///
  /// In en, this message translates to:
  /// **'Configure {name} Permissions'**
  String adminConfigureRolePermissions(Object name);

  /// No description provided for @adminSecurityWarning.
  ///
  /// In en, this message translates to:
  /// **'Security Warning'**
  String get adminSecurityWarning;

  /// No description provided for @adminSecurityWarningMessage.
  ///
  /// In en, this message translates to:
  /// **'Only grant permissions that are actually needed. Over-privileged roles may lead to unauthorized data access or system misuse.'**
  String get adminSecurityWarningMessage;

  /// No description provided for @adminConfigCenter.
  ///
  /// In en, this message translates to:
  /// **'Config Center'**
  String get adminConfigCenter;

  /// No description provided for @adminConfigCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage business policies and external service integrations.'**
  String get adminConfigCenterSubtitle;

  /// No description provided for @adminConfigRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh settings'**
  String get adminConfigRefresh;

  /// No description provided for @adminConfigGroupItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} settings'**
  String adminConfigGroupItemCount(int count);

  /// No description provided for @adminConfigGroupMedia.
  ///
  /// In en, this message translates to:
  /// **'Media Import'**
  String get adminConfigGroupMedia;

  /// No description provided for @adminConfigGroupReader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get adminConfigGroupReader;

  /// No description provided for @adminConfigGroupMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get adminConfigGroupMusic;

  /// No description provided for @adminConfigGroupPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos and Backup'**
  String get adminConfigGroupPhotos;

  /// No description provided for @adminConfigGroupStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage and Shared Space'**
  String get adminConfigGroupStorage;

  /// No description provided for @adminConfigGroupUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get adminConfigGroupUpload;

  /// No description provided for @adminConfigGroupSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get adminConfigGroupSecurity;

  /// No description provided for @adminConfigGroupAuth.
  ///
  /// In en, this message translates to:
  /// **'Authentication'**
  String get adminConfigGroupAuth;

  /// No description provided for @adminConfigGroupWeather.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get adminConfigGroupWeather;

  /// No description provided for @adminConfigGroupBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Backdrop Library'**
  String get adminConfigGroupBackdrop;

  /// No description provided for @adminConfigGroupSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get adminConfigGroupSystem;

  /// No description provided for @adminConfigGroupOther.
  ///
  /// In en, this message translates to:
  /// **'Other Settings'**
  String get adminConfigGroupOther;

  /// No description provided for @adminConfigProviderPhotoAi.
  ///
  /// In en, this message translates to:
  /// **'Image analysis'**
  String get adminConfigProviderPhotoAi;

  /// No description provided for @adminConfigProviderMusicBrainz.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz'**
  String get adminConfigProviderMusicBrainz;

  /// No description provided for @adminConfigProviderTmdb.
  ///
  /// In en, this message translates to:
  /// **'TMDB'**
  String get adminConfigProviderTmdb;

  /// No description provided for @adminConfigProviderGoogleBooks.
  ///
  /// In en, this message translates to:
  /// **'Google Books'**
  String get adminConfigProviderGoogleBooks;

  /// No description provided for @adminConfigProviderOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open Library'**
  String get adminConfigProviderOpenLibrary;

  /// No description provided for @adminConfigProviderNetease.
  ///
  /// In en, this message translates to:
  /// **'NetEase Cloud Music'**
  String get adminConfigProviderNetease;

  /// No description provided for @adminConfigProviderQWeather.
  ///
  /// In en, this message translates to:
  /// **'QWeather'**
  String get adminConfigProviderQWeather;

  /// No description provided for @adminConfigManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get adminConfigManage;

  /// No description provided for @adminConfigSecretConfigured.
  ///
  /// In en, this message translates to:
  /// **'Sensitive credential configured; its value is never shown'**
  String get adminConfigSecretConfigured;

  /// No description provided for @adminConfigNeedsSetup.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get adminConfigNeedsSetup;

  /// No description provided for @adminConfigCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'Current value: {value}'**
  String adminConfigCurrentValue(Object value);

  /// No description provided for @adminConfigClearCredential.
  ///
  /// In en, this message translates to:
  /// **'Clear credential'**
  String get adminConfigClearCredential;

  /// No description provided for @adminConfigClearCredentialConfirm.
  ///
  /// In en, this message translates to:
  /// **'The related integration will stop working after this credential is cleared. Continue?'**
  String get adminConfigClearCredentialConfirm;

  /// No description provided for @adminConfigCredentialClearedReason.
  ///
  /// In en, this message translates to:
  /// **'Integration credential cleared by administrator'**
  String get adminConfigCredentialClearedReason;

  /// No description provided for @adminConfigMediaAutoImport.
  ///
  /// In en, this message translates to:
  /// **'Automatically import discovered media'**
  String get adminConfigMediaAutoImport;

  /// No description provided for @adminConfigDefaultQuota.
  ///
  /// In en, this message translates to:
  /// **'Default quota for new users'**
  String get adminConfigDefaultQuota;

  /// No description provided for @adminConfigQuotaWarning.
  ///
  /// In en, this message translates to:
  /// **'Quota warning threshold'**
  String get adminConfigQuotaWarning;

  /// No description provided for @adminConfigSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Shared space'**
  String get adminConfigSharedSpace;

  /// No description provided for @adminConfigSharedSpaceLimit.
  ///
  /// In en, this message translates to:
  /// **'Shared space capacity limit'**
  String get adminConfigSharedSpaceLimit;

  /// No description provided for @adminConfigLocalMedia.
  ///
  /// In en, this message translates to:
  /// **'Local read-only media'**
  String get adminConfigLocalMedia;

  /// No description provided for @adminConfigWeather.
  ///
  /// In en, this message translates to:
  /// **'Weather feature'**
  String get adminConfigWeather;

  /// No description provided for @adminConfigMusicBrainzEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable MusicBrainz'**
  String get adminConfigMusicBrainzEnabled;

  /// No description provided for @adminConfigTmdbEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable TMDB'**
  String get adminConfigTmdbEnabled;

  /// No description provided for @adminConfigTmdbApiKey.
  ///
  /// In en, this message translates to:
  /// **'TMDB API Key'**
  String get adminConfigTmdbApiKey;

  /// No description provided for @adminConfigTmdbAccessToken.
  ///
  /// In en, this message translates to:
  /// **'TMDB Access Token'**
  String get adminConfigTmdbAccessToken;

  /// No description provided for @adminConfigTmdbLanguage.
  ///
  /// In en, this message translates to:
  /// **'Metadata language'**
  String get adminConfigTmdbLanguage;

  /// No description provided for @adminConfigTmdbAdult.
  ///
  /// In en, this message translates to:
  /// **'Include adult content'**
  String get adminConfigTmdbAdult;

  /// No description provided for @adminConfigPhotoAiEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable image analysis'**
  String get adminConfigPhotoAiEnabled;

  /// No description provided for @adminConfigNeteaseEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable NetEase Cloud Music'**
  String get adminConfigNeteaseEnabled;

  /// No description provided for @adminConfigQWeatherProjectId.
  ///
  /// In en, this message translates to:
  /// **'Project ID'**
  String get adminConfigQWeatherProjectId;

  /// No description provided for @adminConfigQWeatherCredentialId.
  ///
  /// In en, this message translates to:
  /// **'Credential ID'**
  String get adminConfigQWeatherCredentialId;

  /// No description provided for @adminConfigQWeatherPrivateKey.
  ///
  /// In en, this message translates to:
  /// **'Ed25519 private key'**
  String get adminConfigQWeatherPrivateKey;

  /// No description provided for @adminConfigTmdbTimeout.
  ///
  /// In en, this message translates to:
  /// **'TMDB request timeout'**
  String get adminConfigTmdbTimeout;

  /// No description provided for @adminConfigTmdbStrategy.
  ///
  /// In en, this message translates to:
  /// **'TMDB search strategy'**
  String get adminConfigTmdbStrategy;

  /// No description provided for @adminConfigTmdbLimit.
  ///
  /// In en, this message translates to:
  /// **'TMDB result limit'**
  String get adminConfigTmdbLimit;

  /// No description provided for @adminConfigMediaTranscode.
  ///
  /// In en, this message translates to:
  /// **'Enable media transcoding'**
  String get adminConfigMediaTranscode;

  /// No description provided for @adminConfigReaderGoogleBooksEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable Google Books'**
  String get adminConfigReaderGoogleBooksEnabled;

  /// No description provided for @adminConfigReaderGoogleBooksUrl.
  ///
  /// In en, this message translates to:
  /// **'Google Books service URL'**
  String get adminConfigReaderGoogleBooksUrl;

  /// No description provided for @adminConfigReaderGoogleBooksLanguage.
  ///
  /// In en, this message translates to:
  /// **'Google Books language'**
  String get adminConfigReaderGoogleBooksLanguage;

  /// No description provided for @adminConfigReaderGoogleBooksLimit.
  ///
  /// In en, this message translates to:
  /// **'Google Books result limit'**
  String get adminConfigReaderGoogleBooksLimit;

  /// No description provided for @adminConfigReaderGoogleBooksTimeout.
  ///
  /// In en, this message translates to:
  /// **'Google Books request timeout'**
  String get adminConfigReaderGoogleBooksTimeout;

  /// No description provided for @adminConfigReaderGoogleBooksApiKey.
  ///
  /// In en, this message translates to:
  /// **'Google Books API Key'**
  String get adminConfigReaderGoogleBooksApiKey;

  /// No description provided for @adminConfigReaderOpenLibraryEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable Open Library'**
  String get adminConfigReaderOpenLibraryEnabled;

  /// No description provided for @adminConfigReaderOpenLibraryUrl.
  ///
  /// In en, this message translates to:
  /// **'Open Library service URL'**
  String get adminConfigReaderOpenLibraryUrl;

  /// No description provided for @adminConfigReaderOpenLibraryLanguage.
  ///
  /// In en, this message translates to:
  /// **'Open Library language'**
  String get adminConfigReaderOpenLibraryLanguage;

  /// No description provided for @adminConfigReaderAutoImport.
  ///
  /// In en, this message translates to:
  /// **'Enable reader auto-import'**
  String get adminConfigReaderAutoImport;

  /// No description provided for @adminConfigMusicBrainzBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz service URL'**
  String get adminConfigMusicBrainzBaseUrl;

  /// No description provided for @adminConfigMusicAutoImport.
  ///
  /// In en, this message translates to:
  /// **'Enable music auto-import'**
  String get adminConfigMusicAutoImport;

  /// No description provided for @adminConfigMusicBrainzUserAgent.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz User-Agent'**
  String get adminConfigMusicBrainzUserAgent;

  /// No description provided for @adminConfigMusicBrainzCoverUrl.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz cover service URL'**
  String get adminConfigMusicBrainzCoverUrl;

  /// No description provided for @adminConfigMusicOnlineEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable online music'**
  String get adminConfigMusicOnlineEnabled;

  /// No description provided for @adminConfigTmdbBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'TMDB service URL'**
  String get adminConfigTmdbBaseUrl;

  /// No description provided for @adminConfigTmdbImageUrl.
  ///
  /// In en, this message translates to:
  /// **'TMDB image base URL'**
  String get adminConfigTmdbImageUrl;

  /// No description provided for @adminConfigTmdbProxyUrl.
  ///
  /// In en, this message translates to:
  /// **'TMDB outbound proxy'**
  String get adminConfigTmdbProxyUrl;

  /// No description provided for @adminConfigPhotoAiEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Image analysis service URL'**
  String get adminConfigPhotoAiEndpoint;

  /// No description provided for @adminConfigNeteaseBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'NetEase Music service URL'**
  String get adminConfigNeteaseBaseUrl;

  /// No description provided for @adminConfigNeteaseHosts.
  ///
  /// In en, this message translates to:
  /// **'NetEase playback hosts'**
  String get adminConfigNeteaseHosts;

  /// No description provided for @adminConfigQWeatherBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'QWeather service URL'**
  String get adminConfigQWeatherBaseUrl;

  /// No description provided for @adminConfigWeatherLocation.
  ///
  /// In en, this message translates to:
  /// **'Weather location'**
  String get adminConfigWeatherLocation;

  /// No description provided for @adminConfigPhotoAiTimeout.
  ///
  /// In en, this message translates to:
  /// **'Image analysis request timeout'**
  String get adminConfigPhotoAiTimeout;

  /// No description provided for @adminConfigPhotoGeoRate.
  ///
  /// In en, this message translates to:
  /// **'Photo geocoding rate'**
  String get adminConfigPhotoGeoRate;

  /// No description provided for @adminConfigUploadRateEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable upload rate limiting'**
  String get adminConfigUploadRateEnabled;

  /// No description provided for @adminConfigSecurityRateLimit.
  ///
  /// In en, this message translates to:
  /// **'Default security rate limit'**
  String get adminConfigSecurityRateLimit;

  /// No description provided for @adminConfigClamavEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable ClamAV'**
  String get adminConfigClamavEnabled;

  /// No description provided for @adminConfigClamavHost.
  ///
  /// In en, this message translates to:
  /// **'ClamAV host'**
  String get adminConfigClamavHost;

  /// No description provided for @adminConfigClamavPort.
  ///
  /// In en, this message translates to:
  /// **'ClamAV port'**
  String get adminConfigClamavPort;

  /// No description provided for @adminConfigUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get adminConfigUnlimited;

  /// No description provided for @adminConfigUnlimitedDescription.
  ///
  /// In en, this message translates to:
  /// **'No capacity check is applied when unlimited is selected.'**
  String get adminConfigUnlimitedDescription;

  /// No description provided for @adminConfigQuotaUnlimitedDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter a value directly, or move the slider to the far right or enable unlimited to remove the cap.'**
  String get adminConfigQuotaUnlimitedDescription;

  /// No description provided for @adminConfigQuotaSliderUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Far right: unlimited'**
  String get adminConfigQuotaSliderUnlimited;

  /// No description provided for @adminConfigQuotaSliderMinimum.
  ///
  /// In en, this message translates to:
  /// **'1 GB'**
  String get adminConfigQuotaSliderMinimum;

  /// No description provided for @adminConfigQuotaInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a quota greater than 0 GB, or enable unlimited.'**
  String get adminConfigQuotaInvalid;

  /// No description provided for @adminConfigQuotaWholeGb.
  ///
  /// In en, this message translates to:
  /// **'The default user quota must be a whole number of GB.'**
  String get adminConfigQuotaWholeGb;

  /// No description provided for @adminConfigEndpointDescription.
  ///
  /// In en, this message translates to:
  /// **'Base address used by server requests; adjust it for your deployment.'**
  String get adminConfigEndpointDescription;

  /// No description provided for @adminConfigWeatherLocationDescription.
  ///
  /// In en, this message translates to:
  /// **'City, coordinates, or a provider-specific location identifier used for weather queries.'**
  String get adminConfigWeatherLocationDescription;

  /// No description provided for @adminConfigUnknownItem.
  ///
  /// In en, this message translates to:
  /// **'Unknown setting'**
  String get adminConfigUnknownItem;

  /// No description provided for @adminConfigLogRetentionEnabled.
  ///
  /// In en, this message translates to:
  /// **'Log retention cleanup'**
  String get adminConfigLogRetentionEnabled;

  /// No description provided for @adminConfigLogRetentionDays.
  ///
  /// In en, this message translates to:
  /// **'Log retention days'**
  String get adminConfigLogRetentionDays;

  /// No description provided for @adminConfigLogRetentionPaths.
  ///
  /// In en, this message translates to:
  /// **'Log retention scan paths'**
  String get adminConfigLogRetentionPaths;

  /// No description provided for @adminConfigLogRetentionEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically cleans archived logs and temporary files based on retention days.'**
  String get adminConfigLogRetentionEnabledDescription;

  /// No description provided for @adminConfigLogRetentionDaysDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum number of days archived logs and temporary files are kept.'**
  String get adminConfigLogRetentionDaysDescription;

  /// No description provided for @adminConfigLogRetentionPathsDescription.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated paths relative to the runtime directory included in retention cleanup.'**
  String get adminConfigLogRetentionPathsDescription;

  /// No description provided for @adminConfigPhotoGeoOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline reverse geocoding'**
  String get adminConfigPhotoGeoOffline;

  /// No description provided for @adminConfigPhotoGeoOfflineDescription.
  ///
  /// In en, this message translates to:
  /// **'Resolve photo coordinates into place names using the local GeoNames dataset.'**
  String get adminConfigPhotoGeoOfflineDescription;

  /// No description provided for @adminConfigPhotoGeoNominatim.
  ///
  /// In en, this message translates to:
  /// **'Online geocoding fallback'**
  String get adminConfigPhotoGeoNominatim;

  /// No description provided for @adminConfigPhotoGeoNominatimDescription.
  ///
  /// In en, this message translates to:
  /// **'Fall back to the Nominatim online service when offline matching misses.'**
  String get adminConfigPhotoGeoNominatimDescription;

  /// No description provided for @adminConfigPhotoGeoMaxDistance.
  ///
  /// In en, this message translates to:
  /// **'Nearest-city max distance'**
  String get adminConfigPhotoGeoMaxDistance;

  /// No description provided for @adminConfigPhotoGeoMaxDistanceDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum trusted distance in km to the nearest city (0 disables the limit).'**
  String get adminConfigPhotoGeoMaxDistanceDescription;

  /// No description provided for @adminConfigPhotoGeoImportBatchSize.
  ///
  /// In en, this message translates to:
  /// **'GeoNames import batch size'**
  String get adminConfigPhotoGeoImportBatchSize;

  /// No description provided for @adminConfigPhotoGeoImportBatchSizeDescription.
  ///
  /// In en, this message translates to:
  /// **'Number of rows written per batch while importing GeoNames data.'**
  String get adminConfigPhotoGeoImportBatchSizeDescription;

  /// No description provided for @adminConfigPhotoGeoImportAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto GeoNames import'**
  String get adminConfigPhotoGeoImportAuto;

  /// No description provided for @adminConfigPhotoGeoImportAutoDescription.
  ///
  /// In en, this message translates to:
  /// **'Trigger the GeoNames import automatically at startup when no dataset is published and files are present.'**
  String get adminConfigPhotoGeoImportAutoDescription;

  /// No description provided for @adminConfigQuarantineRetentionDays.
  ///
  /// In en, this message translates to:
  /// **'Quarantine retention days'**
  String get adminConfigQuarantineRetentionDays;

  /// No description provided for @adminConfigQuarantineRetentionDaysDescription.
  ///
  /// In en, this message translates to:
  /// **'Days quarantined objects are kept before automatic cleanup.'**
  String get adminConfigQuarantineRetentionDaysDescription;

  /// No description provided for @adminConfigClamavTimeout.
  ///
  /// In en, this message translates to:
  /// **'Scan timeout'**
  String get adminConfigClamavTimeout;

  /// No description provided for @adminConfigClamavTimeoutDescription.
  ///
  /// In en, this message translates to:
  /// **'Per-file virus scan time limit in milliseconds; exceeding it is reported as incomplete.'**
  String get adminConfigClamavTimeoutDescription;

  /// No description provided for @adminConfigTwoFactorRequiredRoles.
  ///
  /// In en, this message translates to:
  /// **'Mandatory 2FA roles'**
  String get adminConfigTwoFactorRequiredRoles;

  /// No description provided for @adminConfigTwoFactorRequiredRolesDescription.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated role codes required to enable two-factor authentication; empty means optional for everyone.'**
  String get adminConfigTwoFactorRequiredRolesDescription;

  /// No description provided for @adminConfigBackdropMaxImageBytes.
  ///
  /// In en, this message translates to:
  /// **'Backdrop image size limit'**
  String get adminConfigBackdropMaxImageBytes;

  /// No description provided for @adminConfigBackdropMaxImageBytesDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum size of a single backdrop image, entered in MB and stored as bytes.'**
  String get adminConfigBackdropMaxImageBytesDescription;

  /// No description provided for @adminConfigBackdropMaxVideoBytes.
  ///
  /// In en, this message translates to:
  /// **'Backdrop video size limit'**
  String get adminConfigBackdropMaxVideoBytes;

  /// No description provided for @adminConfigBackdropMaxVideoBytesDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum size of a single backdrop video, entered in MB and stored as bytes.'**
  String get adminConfigBackdropMaxVideoBytesDescription;

  /// No description provided for @adminConfigMbInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a size limit of at least 1 MB.'**
  String get adminConfigMbInvalid;

  /// No description provided for @adminConfigBackdropMaxAssets.
  ///
  /// In en, this message translates to:
  /// **'Backdrop asset count limit'**
  String get adminConfigBackdropMaxAssets;

  /// No description provided for @adminConfigBackdropMaxAssetsDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum number of backdrop assets kept per user.'**
  String get adminConfigBackdropMaxAssetsDescription;

  /// No description provided for @adminConfigBackdropUploadRate.
  ///
  /// In en, this message translates to:
  /// **'Backdrop upload rate limit'**
  String get adminConfigBackdropUploadRate;

  /// No description provided for @adminConfigBackdropUploadRateDescription.
  ///
  /// In en, this message translates to:
  /// **'Backdrop uploads allowed per user each hour.'**
  String get adminConfigBackdropUploadRateDescription;

  /// No description provided for @adminConfigAppVersionLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest client version'**
  String get adminConfigAppVersionLatest;

  /// No description provided for @adminConfigAppVersionLatestDescription.
  ///
  /// In en, this message translates to:
  /// **'Latest client version number; empty means every client is up to date.'**
  String get adminConfigAppVersionLatestDescription;

  /// No description provided for @adminConfigAppVersionReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes URL'**
  String get adminConfigAppVersionReleaseNotes;

  /// No description provided for @adminConfigAppVersionReleaseNotesDescription.
  ///
  /// In en, this message translates to:
  /// **'Link to the release notes of the current version.'**
  String get adminConfigAppVersionReleaseNotesDescription;

  /// No description provided for @adminConfigAppVersionDownloadUrl.
  ///
  /// In en, this message translates to:
  /// **'Installer download URL'**
  String get adminConfigAppVersionDownloadUrl;

  /// No description provided for @adminConfigAppVersionDownloadUrlDescription.
  ///
  /// In en, this message translates to:
  /// **'Link to the client installer download page.'**
  String get adminConfigAppVersionDownloadUrlDescription;

  /// No description provided for @adminConfigMediaAutoImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Allows discovered titles to enter the media import flow according to Media rules.'**
  String get adminConfigMediaAutoImportDescription;

  /// No description provided for @adminConfigDefaultQuotaDescription.
  ///
  /// In en, this message translates to:
  /// **'Storage assigned to newly created users, in GB.'**
  String get adminConfigDefaultQuotaDescription;

  /// No description provided for @adminConfigQuotaWarningDescription.
  ///
  /// In en, this message translates to:
  /// **'Shows a capacity warning when usage reaches this percentage.'**
  String get adminConfigQuotaWarningDescription;

  /// No description provided for @adminConfigSharedSpaceDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls whether users can access the shared space.'**
  String get adminConfigSharedSpaceDescription;

  /// No description provided for @adminConfigSharedSpaceLimitDescription.
  ///
  /// In en, this message translates to:
  /// **'Limits the total capacity available to the shared space.'**
  String get adminConfigSharedSpaceLimitDescription;

  /// No description provided for @adminConfigLocalMediaDescription.
  ///
  /// In en, this message translates to:
  /// **'Can only disable local media authorized at deployment; it cannot expand mount access.'**
  String get adminConfigLocalMediaDescription;

  /// No description provided for @adminConfigWeatherDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls whether clients can request weather data.'**
  String get adminConfigWeatherDescription;

  /// No description provided for @adminConfigProviderToggleDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls whether this integration may be used.'**
  String get adminConfigProviderToggleDescription;

  /// No description provided for @adminConfigCredentialDescription.
  ///
  /// In en, this message translates to:
  /// **'Used for server-side authentication and never shown again after saving.'**
  String get adminConfigCredentialDescription;

  /// No description provided for @adminConfigProviderIdentifierDescription.
  ///
  /// In en, this message translates to:
  /// **'Project or credential identifier supplied by the external service console.'**
  String get adminConfigProviderIdentifierDescription;

  /// No description provided for @adminConfigTmdbLanguageDescription.
  ///
  /// In en, this message translates to:
  /// **'Preferred language for titles, descriptions, and image metadata returned by TMDB.'**
  String get adminConfigTmdbLanguageDescription;

  /// No description provided for @adminConfigTmdbAdultDescription.
  ///
  /// In en, this message translates to:
  /// **'Search results may include adult content when enabled.'**
  String get adminConfigTmdbAdultDescription;

  /// No description provided for @adminConfigInternalNumericDescription.
  ///
  /// In en, this message translates to:
  /// **'Internal request or result bound used by this provider.'**
  String get adminConfigInternalNumericDescription;

  /// No description provided for @adminConfigTmdbStrategyDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls the normalized and fallback queries used for TMDB matching.'**
  String get adminConfigTmdbStrategyDescription;

  /// No description provided for @adminConfigMediaTranscodeDescription.
  ///
  /// In en, this message translates to:
  /// **'Allows the media pipeline to generate playback derivatives.'**
  String get adminConfigMediaTranscodeDescription;

  /// No description provided for @adminConfigReaderAutoImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Allows recognized reader files to enter the import flow automatically.'**
  String get adminConfigReaderAutoImportDescription;

  /// No description provided for @adminConfigMusicAutoImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Allows recognized music files to enter the import flow automatically.'**
  String get adminConfigMusicAutoImportDescription;

  /// No description provided for @adminConfigPhotoGeoRateDescription.
  ///
  /// In en, this message translates to:
  /// **'Maximum geocoding requests permitted per second.'**
  String get adminConfigPhotoGeoRateDescription;

  /// No description provided for @adminConfigUploadRateDescription.
  ///
  /// In en, this message translates to:
  /// **'Controls whether upload traffic is subject to the server rate policy.'**
  String get adminConfigUploadRateDescription;

  /// No description provided for @adminConfigSecurityRateLimitDescription.
  ///
  /// In en, this message translates to:
  /// **'Default request limit applied by security controls.'**
  String get adminConfigSecurityRateLimitDescription;

  /// No description provided for @adminConfigMusicBrainzUserAgentDescription.
  ///
  /// In en, this message translates to:
  /// **'Identification string sent with MusicBrainz requests.'**
  String get adminConfigMusicBrainzUserAgentDescription;

  /// No description provided for @adminConfigHostSuffixesDescription.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated host suffixes accepted for provider media requests.'**
  String get adminConfigHostSuffixesDescription;

  /// No description provided for @adminConfigItems.
  ///
  /// In en, this message translates to:
  /// **'Config Items'**
  String get adminConfigItems;

  /// No description provided for @adminAllConfigs.
  ///
  /// In en, this message translates to:
  /// **'All configs'**
  String get adminAllConfigs;

  /// No description provided for @adminHotUpdate.
  ///
  /// In en, this message translates to:
  /// **'Hot Update'**
  String get adminHotUpdate;

  /// No description provided for @adminEffectiveImmediately.
  ///
  /// In en, this message translates to:
  /// **'Effective immediately'**
  String get adminEffectiveImmediately;

  /// No description provided for @adminRestartRequired.
  ///
  /// In en, this message translates to:
  /// **'Restart Required'**
  String get adminRestartRequired;

  /// No description provided for @adminEffectiveAfterRestart.
  ///
  /// In en, this message translates to:
  /// **'Effective after restart'**
  String get adminEffectiveAfterRestart;

  /// No description provided for @adminConfigItemList.
  ///
  /// In en, this message translates to:
  /// **'Config Items'**
  String get adminConfigItemList;

  /// No description provided for @adminConfigItemListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Settings take effect by hot update, on the next task, or after restart.'**
  String get adminConfigItemListSubtitle;

  /// No description provided for @adminNoConfigItems.
  ///
  /// In en, this message translates to:
  /// **'No config items.'**
  String get adminNoConfigItems;

  /// No description provided for @adminAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All Categories'**
  String get adminAllCategories;

  /// No description provided for @adminAllScopes.
  ///
  /// In en, this message translates to:
  /// **'All Scopes'**
  String get adminAllScopes;

  /// No description provided for @adminHotReload.
  ///
  /// In en, this message translates to:
  /// **'Hot Reload'**
  String get adminHotReload;

  /// No description provided for @adminNextTask.
  ///
  /// In en, this message translates to:
  /// **'Next Task'**
  String get adminNextTask;

  /// No description provided for @adminNeedsRestart.
  ///
  /// In en, this message translates to:
  /// **'Needs Restart'**
  String get adminNeedsRestart;

  /// No description provided for @adminEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get adminEdit;

  /// No description provided for @adminConfigValue.
  ///
  /// In en, this message translates to:
  /// **'Config Value'**
  String get adminConfigValue;

  /// No description provided for @adminSensitiveValuePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Enter a new sensitive value; the current value is never displayed'**
  String get adminSensitiveValuePlaceholder;

  /// No description provided for @adminShowValue.
  ///
  /// In en, this message translates to:
  /// **'Show value'**
  String get adminShowValue;

  /// No description provided for @adminHideValue.
  ///
  /// In en, this message translates to:
  /// **'Hide value'**
  String get adminHideValue;

  /// No description provided for @adminChangeReason.
  ///
  /// In en, this message translates to:
  /// **'Change Reason'**
  String get adminChangeReason;

  /// No description provided for @adminTrue.
  ///
  /// In en, this message translates to:
  /// **'True'**
  String get adminTrue;

  /// No description provided for @adminFalse.
  ///
  /// In en, this message translates to:
  /// **'False'**
  String get adminFalse;

  /// No description provided for @adminConfigHistory.
  ///
  /// In en, this message translates to:
  /// **'Change History'**
  String get adminConfigHistory;

  /// No description provided for @adminNoConfigHistory.
  ///
  /// In en, this message translates to:
  /// **'No change history'**
  String get adminNoConfigHistory;

  /// No description provided for @adminRollback.
  ///
  /// In en, this message translates to:
  /// **'Rollback'**
  String get adminRollback;

  /// No description provided for @adminNoReason.
  ///
  /// In en, this message translates to:
  /// **'No reason'**
  String get adminNoReason;

  /// No description provided for @adminDlq.
  ///
  /// In en, this message translates to:
  /// **'Dead Letter Queue'**
  String get adminDlq;

  /// No description provided for @adminDlqSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Failed tasks exhausted retries — re-queue manually'**
  String get adminDlqSubtitle;

  /// No description provided for @adminDlqMetricHint.
  ///
  /// In en, this message translates to:
  /// **'Retries exhausted; manual action needed'**
  String get adminDlqMetricHint;

  /// No description provided for @adminDlqEmptyHealthy.
  ///
  /// In en, this message translates to:
  /// **'No dead letter tasks — queue is healthy'**
  String get adminDlqEmptyHealthy;

  /// No description provided for @adminNoDlqTasks.
  ///
  /// In en, this message translates to:
  /// **'No DLQ tasks'**
  String get adminNoDlqTasks;

  /// No description provided for @adminNoErrorSummary.
  ///
  /// In en, this message translates to:
  /// **'No error summary'**
  String get adminNoErrorSummary;

  /// No description provided for @adminStorageManagement.
  ///
  /// In en, this message translates to:
  /// **'Storage Management'**
  String get adminStorageManagement;

  /// No description provided for @adminListEmpty.
  ///
  /// In en, this message translates to:
  /// **'No data. Try adjusting the filters.'**
  String get adminListEmpty;

  /// No description provided for @adminListPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String adminListPageOf(String current, Object total);

  /// No description provided for @adminListActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get adminListActions;

  /// No description provided for @adminListIndex.
  ///
  /// In en, this message translates to:
  /// **'#'**
  String get adminListIndex;

  /// No description provided for @adminListSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String adminListSelectedCount(int count);

  /// No description provided for @adminListSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get adminListSelectAll;

  /// No description provided for @adminListExpandFilters.
  ///
  /// In en, this message translates to:
  /// **'Expand filters'**
  String get adminListExpandFilters;

  /// No description provided for @adminListCollapseFilters.
  ///
  /// In en, this message translates to:
  /// **'Collapse filters'**
  String get adminListCollapseFilters;

  /// No description provided for @adminListSortAsc.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get adminListSortAsc;

  /// No description provided for @adminListSortDesc.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get adminListSortDesc;

  /// No description provided for @adminListExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get adminListExportCsv;

  /// No description provided for @adminLibrarySourcesSection.
  ///
  /// In en, this message translates to:
  /// **'Video library sources'**
  String get adminLibrarySourcesSection;

  /// No description provided for @statusHealthHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get statusHealthHealthy;

  /// No description provided for @statusHealthAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get statusHealthAvailable;

  /// No description provided for @statusHealthUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get statusHealthUnavailable;

  /// No description provided for @statusScopePersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal space'**
  String get statusScopePersonal;

  /// No description provided for @statusScopeShared.
  ///
  /// In en, this message translates to:
  /// **'Shared space'**
  String get statusScopeShared;

  /// No description provided for @statusProviderLocalFilesystem.
  ///
  /// In en, this message translates to:
  /// **'Local filesystem'**
  String get statusProviderLocalFilesystem;

  /// No description provided for @statusProviderObjectStorage.
  ///
  /// In en, this message translates to:
  /// **'Object storage'**
  String get statusProviderObjectStorage;

  /// No description provided for @statusManagementManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed'**
  String get statusManagementManaged;

  /// No description provided for @statusScanReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get statusScanReady;

  /// No description provided for @statusScanDiscovering.
  ///
  /// In en, this message translates to:
  /// **'Discovering'**
  String get statusScanDiscovering;

  /// No description provided for @statusScanApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying'**
  String get statusScanApplying;

  /// No description provided for @statusScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusScanFailed;

  /// No description provided for @statusScanCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusScanCancelled;

  /// No description provided for @statusScanPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusScanPaused;

  /// No description provided for @statusScanPartial.
  ///
  /// In en, this message translates to:
  /// **'Partially applied'**
  String get statusScanPartial;

  /// No description provided for @statusScanQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get statusScanQueued;

  /// No description provided for @statusPhaseDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Discovery phase'**
  String get statusPhaseDiscovery;

  /// No description provided for @statusPhaseReview.
  ///
  /// In en, this message translates to:
  /// **'Review phase'**
  String get statusPhaseReview;

  /// No description provided for @statusPhaseApply.
  ///
  /// In en, this message translates to:
  /// **'Apply phase'**
  String get statusPhaseApply;

  /// No description provided for @adminLibrarySourceAdd.
  ///
  /// In en, this message translates to:
  /// **'Add library source'**
  String get adminLibrarySourceAdd;

  /// No description provided for @adminLibrarySourcesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No media library sources yet. Set up a default library or add a source from a trusted server location.'**
  String get adminLibrarySourcesEmpty;

  /// No description provided for @adminLibrarySetupDefault.
  ///
  /// In en, this message translates to:
  /// **'Set up default libraries'**
  String get adminLibrarySetupDefault;

  /// No description provided for @adminLibraryDefaultMountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No available trusted media mount is configured. Add or enable one under Admin → Storage, then choose it here.'**
  String get adminLibraryDefaultMountUnavailable;

  /// No description provided for @adminLibrarySourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sources created when a mount media library is enabled. Advanced custom sources can still be added manually.'**
  String get adminLibrarySourcesSubtitle;

  /// No description provided for @adminLibraryMetricSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get adminLibraryMetricSources;

  /// No description provided for @adminLibraryMetricSourcesHint.
  ///
  /// In en, this message translates to:
  /// **'Configured video roots'**
  String get adminLibraryMetricSourcesHint;

  /// No description provided for @adminLibraryMetricIndexedTitles.
  ///
  /// In en, this message translates to:
  /// **'Titles indexed'**
  String get adminLibraryMetricIndexedTitles;

  /// No description provided for @adminLibraryMetricIndexedTitlesHint.
  ///
  /// In en, this message translates to:
  /// **'Current items in these sources'**
  String get adminLibraryMetricIndexedTitlesHint;

  /// No description provided for @adminLibraryMetricAwaitingReview.
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get adminLibraryMetricAwaitingReview;

  /// No description provided for @adminLibraryMetricAwaitingReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Scans ready for selection'**
  String get adminLibraryMetricAwaitingReviewHint;

  /// No description provided for @adminLibraryMetricScansRunning.
  ///
  /// In en, this message translates to:
  /// **'Scans running'**
  String get adminLibraryMetricScansRunning;

  /// No description provided for @adminLibraryMetricScansRunningHint.
  ///
  /// In en, this message translates to:
  /// **'Queued, discovering, or applying'**
  String get adminLibraryMetricScansRunningHint;

  /// No description provided for @adminLibraryMetricStorageIssues.
  ///
  /// In en, this message translates to:
  /// **'Storage issues'**
  String get adminLibraryMetricStorageIssues;

  /// No description provided for @adminLibraryMetricStorageIssuesHint.
  ///
  /// In en, this message translates to:
  /// **'Enabled sources needing attention'**
  String get adminLibraryMetricStorageIssuesHint;

  /// No description provided for @adminLibraryIndexedUnit.
  ///
  /// In en, this message translates to:
  /// **'indexed'**
  String get adminLibraryIndexedUnit;

  /// No description provided for @adminLibraryPolicyManualReview.
  ///
  /// In en, this message translates to:
  /// **'Manual review'**
  String get adminLibraryPolicyManualReview;

  /// No description provided for @adminLibraryPolicyAutomaticImport.
  ///
  /// In en, this message translates to:
  /// **'Automatic import'**
  String get adminLibraryPolicyAutomaticImport;

  /// No description provided for @adminLibraryReviewCandidates.
  ///
  /// In en, this message translates to:
  /// **'Review candidates'**
  String get adminLibraryReviewCandidates;

  /// No description provided for @adminLibraryPauseScan.
  ///
  /// In en, this message translates to:
  /// **'Pause scan'**
  String get adminLibraryPauseScan;

  /// No description provided for @adminLibraryCancelScan.
  ///
  /// In en, this message translates to:
  /// **'Cancel scan'**
  String get adminLibraryCancelScan;

  /// No description provided for @adminLibraryScanProgress.
  ///
  /// In en, this message translates to:
  /// **'{phase} · {count} found'**
  String adminLibraryScanProgress(String phase, int count);

  /// No description provided for @adminLibraryOtherMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Other media libraries'**
  String get adminLibraryOtherMediaTitle;

  /// No description provided for @adminLibraryOtherMediaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Music, Photos, and Reader use their existing module workflows.'**
  String get adminLibraryOtherMediaSubtitle;

  /// No description provided for @adminLibraryOtherMediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unified administration controls will appear here when those modules expose a real server-side source and scan contract.'**
  String get adminLibraryOtherMediaUnavailable;

  /// No description provided for @adminMountLibraryScanAll.
  ///
  /// In en, this message translates to:
  /// **'Scan all'**
  String get adminMountLibraryScanAll;

  /// No description provided for @adminMountLibraryScanAllSuccess.
  ///
  /// In en, this message translates to:
  /// **'Discovery scan started for {count} library sources'**
  String adminMountLibraryScanAllSuccess(int count);

  /// No description provided for @adminMountLibraryScanAllPartial.
  ///
  /// In en, this message translates to:
  /// **'Started {success} scans, {failed} failed'**
  String adminMountLibraryScanAllPartial(int success, int failed);

  /// No description provided for @adminLibraryAdvancedAdd.
  ///
  /// In en, this message translates to:
  /// **'Advanced: add library source'**
  String get adminLibraryAdvancedAdd;

  /// No description provided for @adminMountLibraryScanAllHint.
  ///
  /// In en, this message translates to:
  /// **'Run discovery for movie, TV, and anime library sources together'**
  String get adminMountLibraryScanAllHint;

  /// No description provided for @adminMountLibraryProvisionSuccess.
  ///
  /// In en, this message translates to:
  /// **'Media library enabled. Put files under Movie / TV / Anime, then choose Scan all to import.'**
  String get adminMountLibraryProvisionSuccess;

  /// No description provided for @adminLibrarySourceCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} total'**
  String adminLibrarySourceCountLabel(int count);

  /// No description provided for @adminLibrarySourceManaged.
  ///
  /// In en, this message translates to:
  /// **'Mount catalog'**
  String get adminLibrarySourceManaged;

  /// No description provided for @adminLibrarySourceCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get adminLibrarySourceCustom;

  /// No description provided for @adminListRangeLabel.
  ///
  /// In en, this message translates to:
  /// **'{start}–{end} of {total}'**
  String adminListRangeLabel(Object start, Object end, Object total);

  /// No description provided for @adminLibraryReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a source to review the scan results and apply them.'**
  String get adminLibraryReviewSubtitle;

  /// No description provided for @adminStorageStatusHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get adminStorageStatusHealthy;

  /// No description provided for @adminStorageFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get adminStorageFilterAll;

  /// No description provided for @adminStorageFilterEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get adminStorageFilterEnabled;

  /// No description provided for @adminStorageFilterDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminStorageFilterDisabled;

  /// No description provided for @adminStorageFilterUnhealthy.
  ///
  /// In en, this message translates to:
  /// **'Unhealthy'**
  String get adminStorageFilterUnhealthy;

  /// No description provided for @adminStorageEmptyList.
  ///
  /// In en, this message translates to:
  /// **'No storage locations match the filter'**
  String get adminStorageEmptyList;

  /// No description provided for @adminStorageDetailHint.
  ///
  /// In en, this message translates to:
  /// **'Select a storage location to view details'**
  String get adminStorageDetailHint;

  /// No description provided for @adminStorageStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminStorageStatusDisabled;

  /// No description provided for @adminStorageDisableConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable storage location'**
  String get adminStorageDisableConfirmTitle;

  /// No description provided for @adminStorageDisableConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Scanning and media access stop for \"{name}\" until you enable it again.'**
  String adminStorageDisableConfirmBody(String name);

  /// No description provided for @adminStorageDisableAction.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get adminStorageDisableAction;

  /// No description provided for @adminStorageEnableAction.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get adminStorageEnableAction;

  /// No description provided for @adminStorageDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete storage location'**
  String get adminStorageDeleteConfirmTitle;

  /// No description provided for @adminStorageDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes the \"{name}\" registration. Imported content is not affected.'**
  String adminStorageDeleteConfirmBody(String name);

  /// No description provided for @adminStorageDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get adminStorageDeleteAction;

  /// No description provided for @adminStorageFieldPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get adminStorageFieldPath;

  /// No description provided for @adminStorageFieldScope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get adminStorageFieldScope;

  /// No description provided for @adminStorageFieldProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get adminStorageFieldProvider;

  /// No description provided for @adminStorageFieldManagement.
  ///
  /// In en, this message translates to:
  /// **'Management'**
  String get adminStorageFieldManagement;

  /// No description provided for @adminStorageFieldNode.
  ///
  /// In en, this message translates to:
  /// **'Node'**
  String get adminStorageFieldNode;

  /// No description provided for @adminStorageParentDir.
  ///
  /// In en, this message translates to:
  /// **'Up one level'**
  String get adminStorageParentDir;

  /// No description provided for @adminStorageManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage object storage buckets and local media locations; use local locations for 4K playback.'**
  String get adminStorageManagementSubtitle;

  /// No description provided for @adminStorageAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get adminStorageAddAction;

  /// No description provided for @adminStorageAddLocation.
  ///
  /// In en, this message translates to:
  /// **'Add storage location'**
  String get adminStorageAddLocation;

  /// No description provided for @adminStorageAddLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Mount keys come from the deployment allowlist.'**
  String get adminStorageAddLocationHint;

  /// No description provided for @adminStorageDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get adminStorageDisplayName;

  /// No description provided for @adminStorageSectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get adminStorageSectionLabel;

  /// No description provided for @adminStorageVisibleTo.
  ///
  /// In en, this message translates to:
  /// **'Visible to'**
  String get adminStorageVisibleTo;

  /// No description provided for @adminStorageScopeEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone (system)'**
  String get adminStorageScopeEveryone;

  /// No description provided for @adminStorageScopeOneUser.
  ///
  /// In en, this message translates to:
  /// **'One user'**
  String get adminStorageScopeOneUser;

  /// No description provided for @adminStorageMountAction.
  ///
  /// In en, this message translates to:
  /// **'Mount'**
  String get adminStorageMountAction;

  /// No description provided for @adminStorageNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Family media'**
  String get adminStorageNameHint;

  /// No description provided for @adminStorageMountRoot.
  ///
  /// In en, this message translates to:
  /// **'Mount root'**
  String get adminStorageMountRoot;

  /// No description provided for @adminStorageBrowseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load directories.'**
  String get adminStorageBrowseFailed;

  /// No description provided for @adminStorageCreated.
  ///
  /// In en, this message translates to:
  /// **'Storage location added.'**
  String get adminStorageCreated;

  /// No description provided for @adminStorageAdvancedLibraries.
  ///
  /// In en, this message translates to:
  /// **'Library sources and mount controls'**
  String get adminStorageAdvancedLibraries;

  /// No description provided for @adminBucketConfig.
  ///
  /// In en, this message translates to:
  /// **'Bucket Config'**
  String get adminBucketConfig;

  /// No description provided for @adminObjectStorageBuckets.
  ///
  /// In en, this message translates to:
  /// **'Object Storage Buckets'**
  String get adminObjectStorageBuckets;

  /// No description provided for @adminRecentRecords.
  ///
  /// In en, this message translates to:
  /// **'Recent records'**
  String get adminRecentRecords;

  /// No description provided for @adminWaitingToExecute.
  ///
  /// In en, this message translates to:
  /// **'Waiting to execute'**
  String get adminWaitingToExecute;

  /// No description provided for @adminObjectBuckets.
  ///
  /// In en, this message translates to:
  /// **'Object Buckets'**
  String get adminObjectBuckets;

  /// No description provided for @adminObjectBucketsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From backend object storage config.'**
  String get adminObjectBucketsSubtitle;

  /// No description provided for @adminNoBucketConfig.
  ///
  /// In en, this message translates to:
  /// **'No bucket config.'**
  String get adminNoBucketConfig;

  /// No description provided for @adminExternalStorageIntegration.
  ///
  /// In en, this message translates to:
  /// **'External Storage'**
  String get adminExternalStorageIntegration;

  /// No description provided for @adminExternalStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Govern every user connection and configure instance-level OAuth apps; users create and import from Files - External Storage.'**
  String get adminExternalStorageSubtitle;

  /// No description provided for @adminOAuthAppsTitle.
  ///
  /// In en, this message translates to:
  /// **'OAuth apps'**
  String get adminOAuthAppsTitle;

  /// No description provided for @adminOAuthAppsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Instance-level integration: register app credentials for connectors like OneDrive / Google; user OAuth authorization depends on it.'**
  String get adminOAuthAppsSubtitle;

  /// No description provided for @adminOAuthProviderAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'{provider} account'**
  String adminOAuthProviderAccountTitle(String provider);

  /// No description provided for @adminOAuthSecretStorageHint.
  ///
  /// In en, this message translates to:
  /// **'Stored encrypted. Never shown again.'**
  String get adminOAuthSecretStorageHint;

  /// No description provided for @adminOAuthNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get adminOAuthNotConfigured;

  /// No description provided for @adminConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get adminConfigure;

  /// No description provided for @adminOAuthRedirectHint.
  ///
  /// In en, this message translates to:
  /// **'Must exactly match the redirect URI registered in the provider console; usually this site\'s callback URL.'**
  String get adminOAuthRedirectHint;

  /// No description provided for @adminNoOAuthApps.
  ///
  /// In en, this message translates to:
  /// **'No OAuth apps configured yet.'**
  String get adminNoOAuthApps;

  /// No description provided for @adminNewConnection.
  ///
  /// In en, this message translates to:
  /// **'New Connection'**
  String get adminNewConnection;

  /// No description provided for @adminType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get adminType;

  /// No description provided for @adminExternalStorageClientId.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get adminExternalStorageClientId;

  /// No description provided for @adminExternalStorageClientSecret.
  ///
  /// In en, this message translates to:
  /// **'Client Secret'**
  String get adminExternalStorageClientSecret;

  /// No description provided for @adminExternalStorageRedirectUri.
  ///
  /// In en, this message translates to:
  /// **'Redirect URI'**
  String get adminExternalStorageRedirectUri;

  /// No description provided for @adminLocalMount.
  ///
  /// In en, this message translates to:
  /// **'Local (rclone) account'**
  String get adminLocalMount;

  /// No description provided for @adminDisplayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get adminDisplayNameLabel;

  /// No description provided for @adminCredentialsJson.
  ///
  /// In en, this message translates to:
  /// **'Credentials JSON'**
  String get adminCredentialsJson;

  /// No description provided for @adminEnterDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Please enter display name'**
  String get adminEnterDisplayName;

  /// No description provided for @adminCreatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Creating'**
  String get adminCreatingLabel;

  /// No description provided for @adminConnections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get adminConnections;

  /// No description provided for @adminExternalSources.
  ///
  /// In en, this message translates to:
  /// **'External sources'**
  String get adminExternalSources;

  /// No description provided for @adminEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get adminEnabled;

  /// No description provided for @adminSyncable.
  ///
  /// In en, this message translates to:
  /// **'Syncable'**
  String get adminSyncable;

  /// No description provided for @adminDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminDisabled;

  /// No description provided for @adminPausedSync.
  ///
  /// In en, this message translates to:
  /// **'Paused sync'**
  String get adminPausedSync;

  /// No description provided for @adminConnectionList.
  ///
  /// In en, this message translates to:
  /// **'Connection List'**
  String get adminConnectionList;

  /// No description provided for @adminConnectionListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Supervision only: enable or disable any user connection. Create and manage under Files - External Storage.'**
  String get adminConnectionListSubtitle;

  /// No description provided for @adminExternalStorageOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get adminExternalStorageOwner;

  /// No description provided for @adminNoExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'No external storage connections.'**
  String get adminNoExternalStorage;

  /// No description provided for @adminDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get adminDeactivate;

  /// No description provided for @adminActivate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get adminActivate;

  /// No description provided for @adminSessionManagement.
  ///
  /// In en, this message translates to:
  /// **'Session Management'**
  String get adminSessionManagement;

  /// No description provided for @adminSessionStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminSessionStatusActive;

  /// No description provided for @adminSessionStatusRevoked.
  ///
  /// In en, this message translates to:
  /// **'Force-signed out'**
  String get adminSessionStatusRevoked;

  /// No description provided for @adminSessionStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get adminSessionStatusExpired;

  /// No description provided for @adminSessionDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Session details'**
  String get adminSessionDetailTitle;

  /// No description provided for @adminSessionFieldDeviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID'**
  String get adminSessionFieldDeviceId;

  /// No description provided for @adminSessionDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get adminSessionDeviceName;

  /// No description provided for @adminSessionLoginTime.
  ///
  /// In en, this message translates to:
  /// **'Signed in at'**
  String get adminSessionLoginTime;

  /// No description provided for @adminSessionExpiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires at'**
  String get adminSessionExpiresAt;

  /// No description provided for @adminSessionLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active at'**
  String get adminSessionLastActive;

  /// No description provided for @adminSessionIp.
  ///
  /// In en, this message translates to:
  /// **'IP address'**
  String get adminSessionIp;

  /// No description provided for @adminAuditActorColumn.
  ///
  /// In en, this message translates to:
  /// **'Actor'**
  String get adminAuditActorColumn;

  /// No description provided for @adminAuditActorIdColumn.
  ///
  /// In en, this message translates to:
  /// **'Account ID'**
  String get adminAuditActorIdColumn;

  /// No description provided for @adminLoginClientColumn.
  ///
  /// In en, this message translates to:
  /// **'Client'**
  String get adminLoginClientColumn;

  /// No description provided for @adminResourceType.
  ///
  /// In en, this message translates to:
  /// **'Resource type'**
  String get adminResourceType;

  /// No description provided for @adminLogContent.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get adminLogContent;

  /// No description provided for @adminLogTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get adminLogTime;

  /// No description provided for @adminConfigDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get adminConfigDescription;

  /// No description provided for @adminStorageOpenDetail.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get adminStorageOpenDetail;

  /// No description provided for @adminStorageColumnType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get adminStorageColumnType;

  /// No description provided for @adminStorageMountsSection.
  ///
  /// In en, this message translates to:
  /// **'Underlying storage locations (read-only)'**
  String get adminStorageMountsSection;

  /// No description provided for @adminTrustedMountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Trusted mounts'**
  String get adminTrustedMountsTitle;

  /// No description provided for @adminTrustedMountsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Mount keys registered in deployment config and their availability on this node. Enabling a mount provisions Movie / TV / Anime library sources under the agreed folders.'**
  String get adminTrustedMountsSubtitle;

  /// No description provided for @adminTrustedMountsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No mounts registered in deployment config'**
  String get adminTrustedMountsEmpty;

  /// No description provided for @adminMountLibraryEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable media library'**
  String get adminMountLibraryEnable;

  /// No description provided for @adminMountLibraryEnableHint.
  ///
  /// In en, this message translates to:
  /// **'Creates three libraries at the mount root: Movie, TV, and Anime. Drop files into those folders to be scanned and classified.'**
  String get adminMountLibraryEnableHint;

  /// No description provided for @adminMountLibraryEnableHintOff.
  ///
  /// In en, this message translates to:
  /// **'Not enabled yet. Enabling creates libraries for Movie, TV, and Anime folders automatically.'**
  String get adminMountLibraryEnableHintOff;

  /// No description provided for @adminMountLibraryAutoImport.
  ///
  /// In en, this message translates to:
  /// **'Auto-import after scan'**
  String get adminMountLibraryAutoImport;

  /// No description provided for @adminMountLibraryAutoImportHint.
  ///
  /// In en, this message translates to:
  /// **'On: matched files join the library after scan. Off: review and import from Library Sources first.'**
  String get adminMountLibraryAutoImportHint;

  /// No description provided for @adminMountLibraryStatusOff.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminMountLibraryStatusOff;

  /// No description provided for @adminMountLibraryStatusOn.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get adminMountLibraryStatusOn;

  /// No description provided for @adminMountLibraryStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get adminMountLibraryStatusPartial;

  /// No description provided for @adminMountLibraryCatalogLabel.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get adminMountLibraryCatalogLabel;

  /// No description provided for @adminMountLibraryCatalogMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get adminMountLibraryCatalogMovie;

  /// No description provided for @adminMountLibraryCatalogTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get adminMountLibraryCatalogTv;

  /// No description provided for @adminMountLibraryCatalogAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get adminMountLibraryCatalogAnime;

  /// No description provided for @adminMountLibraryPartialHint.
  ///
  /// In en, this message translates to:
  /// **'Only {count}/3 type libraries exist. Turn on Enable media library to create the missing ones.'**
  String adminMountLibraryPartialHint(int count);

  /// No description provided for @adminMountLibraryProvisionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to configure mount media library'**
  String get adminMountLibraryProvisionFailed;

  /// No description provided for @adminLibraryOrphanLocation.
  ///
  /// In en, this message translates to:
  /// **'{count} mount location(s) no longer referenced by any library source. Clean them up in the list above.'**
  String adminLibraryOrphanLocation(Object count);

  /// No description provided for @adminLibraryCleanupOrphan.
  ///
  /// In en, this message translates to:
  /// **'Clean up mount location'**
  String get adminLibraryCleanupOrphan;

  /// No description provided for @adminLibraryColumnName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get adminLibraryColumnName;

  /// No description provided for @adminLibraryColumnLocation.
  ///
  /// In en, this message translates to:
  /// **'Location · Root'**
  String get adminLibraryColumnLocation;

  /// No description provided for @adminLibraryColumnVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get adminLibraryColumnVisibility;

  /// No description provided for @adminLibraryColumnHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get adminLibraryColumnHealth;

  /// No description provided for @adminLibraryColumnScanStatus.
  ///
  /// In en, this message translates to:
  /// **'Scan status'**
  String get adminLibraryColumnScanStatus;

  /// No description provided for @adminLibraryColumnLastScan.
  ///
  /// In en, this message translates to:
  /// **'Last scan'**
  String get adminLibraryColumnLastScan;

  /// No description provided for @adminLibraryManageInfoSection.
  ///
  /// In en, this message translates to:
  /// **'Library info'**
  String get adminLibraryManageInfoSection;

  /// No description provided for @adminLibraryManageReviewSection.
  ///
  /// In en, this message translates to:
  /// **'Discovery & review'**
  String get adminLibraryManageReviewSection;

  /// No description provided for @adminLibraryLastScanSummary.
  ///
  /// In en, this message translates to:
  /// **'Found {found} · Created {created} · Missing {missing}'**
  String adminLibraryLastScanSummary(
    Object found,
    Object created,
    Object missing,
  );

  /// No description provided for @adminLibraryScanNever.
  ///
  /// In en, this message translates to:
  /// **'Never scanned'**
  String get adminLibraryScanNever;

  /// No description provided for @adminLibraryDeleteSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete library source'**
  String get adminLibraryDeleteSourceTitle;

  /// No description provided for @adminLibraryDeleteSourceBody.
  ///
  /// In en, this message translates to:
  /// **'Delete library source \"{name}\"? This cannot be undone.'**
  String adminLibraryDeleteSourceBody(Object name);

  /// No description provided for @adminLibraryAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Access management'**
  String get adminLibraryAccessTitle;

  /// No description provided for @adminStorageColumnName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get adminStorageColumnName;

  /// No description provided for @adminStorageColumnMountKey.
  ///
  /// In en, this message translates to:
  /// **'Mount key'**
  String get adminStorageColumnMountKey;

  /// No description provided for @adminStorageColumnRoot.
  ///
  /// In en, this message translates to:
  /// **'Root'**
  String get adminStorageColumnRoot;

  /// No description provided for @adminStorageColumnHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get adminStorageColumnHealth;

  /// No description provided for @adminLibraryDiscoverUpdates.
  ///
  /// In en, this message translates to:
  /// **'Discover updates'**
  String get adminLibraryDiscoverUpdates;

  /// No description provided for @adminConfigGroupColumn.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get adminConfigGroupColumn;

  /// No description provided for @adminBatchRevokeSessions.
  ///
  /// In en, this message translates to:
  /// **'Force sign out selected'**
  String get adminBatchRevokeSessions;

  /// No description provided for @adminBatchRetryTasks.
  ///
  /// In en, this message translates to:
  /// **'Retry selected'**
  String get adminBatchRetryTasks;

  /// No description provided for @adminBatchCancelTasks.
  ///
  /// In en, this message translates to:
  /// **'Cancel selected'**
  String get adminBatchCancelTasks;

  /// No description provided for @adminBatchCancelConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will cancel {count} queued or retry-waiting tasks; running tasks are unaffected. Failed items are skipped.'**
  String adminBatchCancelConfirmMessage(Object count);

  /// No description provided for @adminBatchDiscardConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will permanently discard {count} dead-letter tasks; discarded tasks cannot be retried. Failed items are skipped.'**
  String adminBatchDiscardConfirmMessage(Object count);

  /// No description provided for @adminBatchClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get adminBatchClearSelection;

  /// No description provided for @adminBatchCompleted.
  ///
  /// In en, this message translates to:
  /// **'Batch finished: {success} succeeded, {failed} failed'**
  String adminBatchCompleted(Object success, Object failed);

  /// No description provided for @adminBatchConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm batch operation'**
  String get adminBatchConfirmTitle;

  /// No description provided for @adminBatchConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This applies to {count} selected items one by one; failed items are skipped.'**
  String adminBatchConfirmMessage(Object count);

  /// No description provided for @adminCsvExported.
  ///
  /// In en, this message translates to:
  /// **'Current page exported'**
  String get adminCsvExported;

  /// No description provided for @adminLoginFailureReason.
  ///
  /// In en, this message translates to:
  /// **'Failure reason'**
  String get adminLoginFailureReason;

  /// No description provided for @adminSessionRevokeReason.
  ///
  /// In en, this message translates to:
  /// **'Revoke reason'**
  String get adminSessionRevokeReason;

  /// No description provided for @adminSessionManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View all user active sessions, supports forced logout.'**
  String get adminSessionManagementSubtitle;

  /// No description provided for @adminActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'active'**
  String get adminActiveSessions;

  /// No description provided for @adminRevokedSessions.
  ///
  /// In en, this message translates to:
  /// **'revoked'**
  String get adminRevokedSessions;

  /// No description provided for @adminActiveSessionCount.
  ///
  /// In en, this message translates to:
  /// **'Active Sessions'**
  String get adminActiveSessionCount;

  /// No description provided for @adminCurrentOnlineDevices.
  ///
  /// In en, this message translates to:
  /// **'Currently online devices'**
  String get adminCurrentOnlineDevices;

  /// No description provided for @adminRevokedCount.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get adminRevokedCount;

  /// No description provided for @adminBeenKicked.
  ///
  /// In en, this message translates to:
  /// **'Been kicked out'**
  String get adminBeenKicked;

  /// No description provided for @adminSessionList.
  ///
  /// In en, this message translates to:
  /// **'Session List'**
  String get adminSessionList;

  /// No description provided for @adminSessionListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sorted by creation time descending.'**
  String get adminSessionListSubtitle;

  /// No description provided for @adminNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No session records.'**
  String get adminNoSessions;

  /// No description provided for @adminConfirmKick.
  ///
  /// In en, this message translates to:
  /// **'Confirm Kick'**
  String get adminConfirmKick;

  /// No description provided for @adminConfirmKickMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to revoke this session? Device: {device}'**
  String adminConfirmKickMessage(Object device);

  /// No description provided for @adminRevokeSession.
  ///
  /// In en, this message translates to:
  /// **'Kick Session'**
  String get adminRevokeSession;

  /// No description provided for @adminRevokedLabel.
  ///
  /// In en, this message translates to:
  /// **'revoked'**
  String get adminRevokedLabel;

  /// No description provided for @adminSessionAllStatuses.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get adminSessionAllStatuses;

  /// No description provided for @adminSessionActiveOnly.
  ///
  /// In en, this message translates to:
  /// **'Active only'**
  String get adminSessionActiveOnly;

  /// No description provided for @adminSessionRevokedOnly.
  ///
  /// In en, this message translates to:
  /// **'Revoked only'**
  String get adminSessionRevokedOnly;

  /// No description provided for @adminSessionExpiredOnly.
  ///
  /// In en, this message translates to:
  /// **'Expired only'**
  String get adminSessionExpiredOnly;

  /// No description provided for @adminExpiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get adminExpiredLabel;

  /// No description provided for @adminCurrentPage.
  ///
  /// In en, this message translates to:
  /// **'Current page'**
  String get adminCurrentPage;

  /// No description provided for @adminFilterTaskType.
  ///
  /// In en, this message translates to:
  /// **'Task type'**
  String get adminFilterTaskType;

  /// No description provided for @adminPageIndicator.
  ///
  /// In en, this message translates to:
  /// **'Page {page} / {totalPages}'**
  String adminPageIndicator(Object page, Object totalPages);

  /// No description provided for @adminTotalCount.
  ///
  /// In en, this message translates to:
  /// **'Total {count}'**
  String adminTotalCount(Object count);

  /// No description provided for @adminPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get adminPreviousPage;

  /// No description provided for @adminNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get adminNextPage;

  /// No description provided for @adminUserManagement.
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get adminUserManagement;

  /// No description provided for @adminUserManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage accounts, status, quota and role assignment.'**
  String get adminUserManagementSubtitle;

  /// No description provided for @adminAccountList.
  ///
  /// In en, this message translates to:
  /// **'Account List'**
  String get adminAccountList;

  /// No description provided for @adminAccountListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Filter accounts by username, nickname, email and role.'**
  String get adminAccountListSubtitle;

  /// No description provided for @adminCreateUser.
  ///
  /// In en, this message translates to:
  /// **'Create User'**
  String get adminCreateUser;

  /// No description provided for @adminCreateAccountEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get adminCreateAccountEyebrow;

  /// No description provided for @adminSearchUsers.
  ///
  /// In en, this message translates to:
  /// **'Search username, nickname or email'**
  String get adminSearchUsers;

  /// No description provided for @adminAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get adminAll;

  /// No description provided for @adminNoMatchingUsers.
  ///
  /// In en, this message translates to:
  /// **'No matching users.'**
  String get adminNoMatchingUsers;

  /// No description provided for @adminNoUsers.
  ///
  /// In en, this message translates to:
  /// **'No users yet.'**
  String get adminNoUsers;

  /// No description provided for @adminLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more (loaded {loaded} / {total})'**
  String adminLoadMore(Object loaded, Object total);

  /// No description provided for @adminTotalUsers.
  ///
  /// In en, this message translates to:
  /// **'Total Users'**
  String get adminTotalUsers;

  /// No description provided for @adminDatabaseAccounts.
  ///
  /// In en, this message translates to:
  /// **'Database accounts'**
  String get adminDatabaseAccounts;

  /// No description provided for @adminSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Super Admin'**
  String get adminSuperAdmin;

  /// No description provided for @adminHighestPrivilege.
  ///
  /// In en, this message translates to:
  /// **'Highest privilege'**
  String get adminHighestPrivilege;

  /// No description provided for @adminSystemMaintenance.
  ///
  /// In en, this message translates to:
  /// **'System maintenance'**
  String get adminSystemMaintenance;

  /// No description provided for @adminMemberGuest.
  ///
  /// In en, this message translates to:
  /// **'Member / Guest'**
  String get adminMemberGuest;

  /// No description provided for @adminBusinessAccess.
  ///
  /// In en, this message translates to:
  /// **'Business access'**
  String get adminBusinessAccess;

  /// No description provided for @adminSuperAdminDisableNote.
  ///
  /// In en, this message translates to:
  /// **'Cannot be disabled'**
  String get adminSuperAdminDisableNote;

  /// No description provided for @adminAssignableRoles.
  ///
  /// In en, this message translates to:
  /// **'Assignable roles'**
  String get adminAssignableRoles;

  /// No description provided for @adminQuotaUsedBytes.
  ///
  /// In en, this message translates to:
  /// **'Used {size}'**
  String adminQuotaUsedBytes(Object size);

  /// No description provided for @adminNotSetEmail.
  ///
  /// In en, this message translates to:
  /// **'Email not set'**
  String get adminNotSetEmail;

  /// No description provided for @adminDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get adminDisable;

  /// No description provided for @adminRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get adminRole;

  /// No description provided for @adminQuota.
  ///
  /// In en, this message translates to:
  /// **'Quota'**
  String get adminQuota;

  /// No description provided for @adminUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get adminUnlimited;

  /// No description provided for @adminBatchQuota.
  ///
  /// In en, this message translates to:
  /// **'Batch Set Quota'**
  String get adminBatchQuota;

  /// No description provided for @adminDeselect.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get adminDeselect;

  /// No description provided for @adminSelectedUsers.
  ///
  /// In en, this message translates to:
  /// **'{count} users selected'**
  String adminSelectedUsers(Object count);

  /// No description provided for @adminBatchSetStorageQuota.
  ///
  /// In en, this message translates to:
  /// **'Batch Set Storage Quota ({count} users)'**
  String adminBatchSetStorageQuota(Object count);

  /// No description provided for @adminBatchDisableUsers.
  ///
  /// In en, this message translates to:
  /// **'Batch disable'**
  String get adminBatchDisableUsers;

  /// No description provided for @adminBatchEnableUsers.
  ///
  /// In en, this message translates to:
  /// **'Batch enable'**
  String get adminBatchEnableUsers;

  /// No description provided for @adminBatchDisableConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will disable {count} users: all their sessions are revoked immediately and they cannot sign in until re-enabled. Failed items are skipped.'**
  String adminBatchDisableConfirmMessage(Object count);

  /// No description provided for @adminBatchEnableConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will enable {count} users, restoring their ability to sign in. Failed items are skipped.'**
  String adminBatchEnableConfirmMessage(Object count);

  /// No description provided for @adminBatchQuotaHint.
  ///
  /// In en, this message translates to:
  /// **'Will set the same storage quota for all selected users. Super admins and users with insufficient space will be skipped.'**
  String get adminBatchQuotaHint;

  /// No description provided for @adminQuotaGib.
  ///
  /// In en, this message translates to:
  /// **'Quota (GiB)'**
  String get adminQuotaGib;

  /// No description provided for @adminQuotaHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 50'**
  String get adminQuotaHint;

  /// No description provided for @adminQuotaDefaultHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the configured system default. Custom values: 1–10000 GiB.'**
  String get adminQuotaDefaultHint;

  /// No description provided for @adminQuotaRangeError.
  ///
  /// In en, this message translates to:
  /// **'Enter a quota between 1 and 10000 GiB'**
  String get adminQuotaRangeError;

  /// No description provided for @adminPasswordShareHint.
  ///
  /// In en, this message translates to:
  /// **'Share the initial password with the user through a private channel.'**
  String get adminPasswordShareHint;

  /// No description provided for @adminSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get adminSaving;

  /// No description provided for @adminSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get adminSave;

  /// No description provided for @adminValidQuotaRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid quota value'**
  String get adminValidQuotaRequired;

  /// No description provided for @adminNoUsersSelected.
  ///
  /// In en, this message translates to:
  /// **'No users selected'**
  String get adminNoUsersSelected;

  /// No description provided for @adminUsersQuotaUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated storage quota for {count} users'**
  String adminUsersQuotaUpdated(Object count);

  /// No description provided for @adminEditQuota.
  ///
  /// In en, this message translates to:
  /// **'Adjust Storage Quota for {name}'**
  String adminEditQuota(Object name);

  /// No description provided for @adminCurrentUsage.
  ///
  /// In en, this message translates to:
  /// **'Current usage: {used} / {quota}'**
  String adminCurrentUsage(Object used, Object quota);

  /// No description provided for @adminNewQuotaGib.
  ///
  /// In en, this message translates to:
  /// **'New Quota (GiB)'**
  String get adminNewQuotaGib;

  /// No description provided for @adminQuotaMinError.
  ///
  /// In en, this message translates to:
  /// **'New quota cannot be less than current used space ({used} GiB)'**
  String adminQuotaMinError(Object used);

  /// No description provided for @adminEditRoles.
  ///
  /// In en, this message translates to:
  /// **'Adjust Roles for {name}'**
  String adminEditRoles(Object name);

  /// No description provided for @adminSelectAtLeastOneRole.
  ///
  /// In en, this message translates to:
  /// **'Please select at least one role'**
  String get adminSelectAtLeastOneRole;

  /// No description provided for @adminCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating'**
  String get adminCreating;

  /// No description provided for @adminCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get adminCreate;

  /// No description provided for @adminUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get adminUsername;

  /// No description provided for @adminAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get adminAccount;

  /// No description provided for @adminAccountFormatError.
  ///
  /// In en, this message translates to:
  /// **'Use 3–24 characters: start with a lowercase letter, then lowercase letters, numbers, dot, dash or underscore.'**
  String get adminAccountFormatError;

  /// No description provided for @adminEnterUsername.
  ///
  /// In en, this message translates to:
  /// **'Please enter username'**
  String get adminEnterUsername;

  /// No description provided for @adminDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get adminDisplayName;

  /// No description provided for @adminEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get adminEmail;

  /// No description provided for @adminInitialPassword.
  ///
  /// In en, this message translates to:
  /// **'Initial Password'**
  String get adminInitialPassword;

  /// No description provided for @adminEnterInitialPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter initial password'**
  String get adminEnterInitialPassword;

  /// No description provided for @adminPasswordMinChars.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get adminPasswordMinChars;

  /// No description provided for @adminPasswordMaxChars.
  ///
  /// In en, this message translates to:
  /// **'Password must be at most 24 characters'**
  String get adminPasswordMaxChars;

  /// No description provided for @adminRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get adminRoleLabel;

  /// No description provided for @adminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get adminConsole;

  /// No description provided for @adminConsoleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Key metrics of users, permissions, runtime status and storage capacity.'**
  String get adminConsoleSubtitle;

  /// No description provided for @adminAccountOverview.
  ///
  /// In en, this message translates to:
  /// **'Account Overview'**
  String get adminAccountOverview;

  /// No description provided for @adminActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminActive;

  /// No description provided for @adminPermissionModel.
  ///
  /// In en, this message translates to:
  /// **'Permission Model'**
  String get adminPermissionModel;

  /// No description provided for @adminPermissionBindingsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} permission bindings'**
  String adminPermissionBindingsCount(Object count);

  /// No description provided for @adminTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get adminTasks;

  /// No description provided for @adminRunningLabel.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get adminRunningLabel;

  /// No description provided for @adminQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get adminQueued;

  /// No description provided for @adminCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get adminCompleted;

  /// No description provided for @adminNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'Need attention'**
  String get adminNeedAttention;

  /// No description provided for @adminStorageAssets.
  ///
  /// In en, this message translates to:
  /// **'Storage Assets'**
  String get adminStorageAssets;

  /// No description provided for @adminFilesFolders.
  ///
  /// In en, this message translates to:
  /// **'{files} files · {folders} folders'**
  String adminFilesFolders(Object files, Object folders);

  /// No description provided for @adminObjects.
  ///
  /// In en, this message translates to:
  /// **'Objects'**
  String get adminObjects;

  /// No description provided for @adminTaskThroughput7d.
  ///
  /// In en, this message translates to:
  /// **'Task Throughput (7D)'**
  String get adminTaskThroughput7d;

  /// No description provided for @adminOverviewThroughputTrend.
  ///
  /// In en, this message translates to:
  /// **'Task Throughput Trend (Last 7 Days)'**
  String get adminOverviewThroughputTrend;

  /// No description provided for @adminGrowthPanelTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity & Storage Growth'**
  String get adminGrowthPanelTitle;

  /// No description provided for @adminGrowthPanelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily user growth and storage growth from analytics.'**
  String get adminGrowthPanelSubtitle;

  /// No description provided for @adminUserGrowthLabel.
  ///
  /// In en, this message translates to:
  /// **'User Growth'**
  String get adminUserGrowthLabel;

  /// No description provided for @adminStorageGrowthLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage Growth'**
  String get adminStorageGrowthLabel;

  /// No description provided for @adminFilesFoldersObjects.
  ///
  /// In en, this message translates to:
  /// **'{files} files · {folders} folders · {objects} objects'**
  String adminFilesFoldersObjects(Object files, Object folders, Object objects);

  /// No description provided for @adminHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get adminHealthy;

  /// No description provided for @adminFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get adminFiles;

  /// No description provided for @adminFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get adminFolders;

  /// No description provided for @adminExternalStorageLabel.
  ///
  /// In en, this message translates to:
  /// **'External Storage'**
  String get adminExternalStorageLabel;

  /// No description provided for @adminWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get adminWarning;

  /// No description provided for @adminActivityChart.
  ///
  /// In en, this message translates to:
  /// **'Activity Chart'**
  String get adminActivityChart;

  /// No description provided for @adminActivityChartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Admin-side trend view generated from current system statistics.'**
  String get adminActivityChartSubtitle;

  /// No description provided for @adminHealthStatus.
  ///
  /// In en, this message translates to:
  /// **'Health Status'**
  String get adminHealthStatus;

  /// No description provided for @adminHealthStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Health status from admin aggregation endpoint.'**
  String get adminHealthStatusSubtitle;

  /// No description provided for @adminUserLabel.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get adminUserLabel;

  /// No description provided for @adminTaskLabel.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get adminTaskLabel;

  /// No description provided for @adminStorageLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get adminStorageLabel;

  /// No description provided for @adminObjectsLabel.
  ///
  /// In en, this message translates to:
  /// **'objects'**
  String get adminObjectsLabel;

  /// No description provided for @adminSystemLoad.
  ///
  /// In en, this message translates to:
  /// **'System Load'**
  String get adminSystemLoad;

  /// No description provided for @adminHotConfig.
  ///
  /// In en, this message translates to:
  /// **'Hot Config'**
  String get adminHotConfig;

  /// No description provided for @adminRestartItems.
  ///
  /// In en, this message translates to:
  /// **'Restart Items'**
  String get adminRestartItems;

  /// No description provided for @adminStatusEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get adminStatusEnabled;

  /// No description provided for @adminStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminStatusDisabled;

  /// No description provided for @adminGroupOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminGroupOverview;

  /// No description provided for @adminGroupOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get adminGroupOperations;

  /// No description provided for @adminGroupIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity & Permissions'**
  String get adminGroupIdentity;

  /// No description provided for @adminGroupConfiguration.
  ///
  /// In en, this message translates to:
  /// **'System Config'**
  String get adminGroupConfiguration;

  /// No description provided for @adminGroupStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get adminGroupStorage;

  /// No description provided for @adminNavOverview.
  ///
  /// In en, this message translates to:
  /// **'Console Home'**
  String get adminNavOverview;

  /// No description provided for @adminNavMonitoring.
  ///
  /// In en, this message translates to:
  /// **'System Monitor'**
  String get adminNavMonitoring;

  /// No description provided for @adminNavLogs.
  ///
  /// In en, this message translates to:
  /// **'Log Center'**
  String get adminNavLogs;

  /// No description provided for @adminNavTasks.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get adminNavTasks;

  /// No description provided for @adminNavSessions.
  ///
  /// In en, this message translates to:
  /// **'Session Management'**
  String get adminNavSessions;

  /// No description provided for @adminNavUsers.
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get adminNavUsers;

  /// No description provided for @adminNavRoles.
  ///
  /// In en, this message translates to:
  /// **'Role Management'**
  String get adminNavRoles;

  /// No description provided for @adminNavConfig.
  ///
  /// In en, this message translates to:
  /// **'Config Center'**
  String get adminNavConfig;

  /// No description provided for @adminNavStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage Management'**
  String get adminNavStorage;

  /// No description provided for @adminNavExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'External Storage'**
  String get adminNavExternalStorage;

  /// No description provided for @adminNavMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get adminNavMaintenance;

  /// No description provided for @adminMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance & audit'**
  String get adminMaintenanceTitle;

  /// No description provided for @adminMaintenanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One place for site-wide shares, photo geo data and unavailable media sources.'**
  String get adminMaintenanceSubtitle;

  /// No description provided for @adminMaintenanceNoPermission.
  ///
  /// In en, this message translates to:
  /// **'Your role has no maintenance panels available.'**
  String get adminMaintenanceNoPermission;

  /// No description provided for @adminMaintenanceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get adminMaintenanceConfirm;

  /// No description provided for @adminMaintenanceSharesTitle.
  ///
  /// In en, this message translates to:
  /// **'Site-wide share audit'**
  String get adminMaintenanceSharesTitle;

  /// No description provided for @adminMaintenanceSharesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review active share links created by any user and how often they were opened.'**
  String get adminMaintenanceSharesSubtitle;

  /// No description provided for @adminMaintenanceSharesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No share links.'**
  String get adminMaintenanceSharesEmpty;

  /// No description provided for @adminMaintenanceSharesResource.
  ///
  /// In en, this message translates to:
  /// **'Resource'**
  String get adminMaintenanceSharesResource;

  /// No description provided for @adminMaintenanceSharesOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get adminMaintenanceSharesOwner;

  /// No description provided for @adminMaintenanceSharesStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminMaintenanceSharesStatus;

  /// No description provided for @adminMaintenanceSharesAccess.
  ///
  /// In en, this message translates to:
  /// **'Accesses'**
  String get adminMaintenanceSharesAccess;

  /// No description provided for @adminMaintenanceSharesCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get adminMaintenanceSharesCreated;

  /// No description provided for @adminMaintenanceSharesExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get adminMaintenanceSharesExpires;

  /// No description provided for @adminMaintenanceShareStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminMaintenanceShareStatusActive;

  /// No description provided for @adminMaintenanceShareStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminMaintenanceShareStatusDisabled;

  /// No description provided for @adminMaintenanceShareStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get adminMaintenanceShareStatusExpired;

  /// No description provided for @adminMaintenancePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo geo data'**
  String get adminMaintenancePhotoTitle;

  /// No description provided for @adminMaintenancePhotoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import GeoNames data, reload the index, backfill photo locations and rescan motion photos.'**
  String get adminMaintenancePhotoSubtitle;

  /// No description provided for @adminMaintenanceGeoImport.
  ///
  /// In en, this message translates to:
  /// **'Import dataset'**
  String get adminMaintenanceGeoImport;

  /// No description provided for @adminMaintenanceGeoReload.
  ///
  /// In en, this message translates to:
  /// **'Reload index'**
  String get adminMaintenanceGeoReload;

  /// No description provided for @adminMaintenanceGeoBackfill.
  ///
  /// In en, this message translates to:
  /// **'Backfill locations'**
  String get adminMaintenanceGeoBackfill;

  /// No description provided for @adminMaintenanceMotionRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan motion photos'**
  String get adminMaintenanceMotionRescan;

  /// No description provided for @adminMaintenanceGeoImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Read a GeoNames dump from the server shared directory and publish it as a background import task.'**
  String get adminMaintenanceGeoImportDescription;

  /// No description provided for @adminMaintenanceGeoReloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Reload this instance\'s in-memory index from the currently published dataset.'**
  String get adminMaintenanceGeoReloadDescription;

  /// No description provided for @adminMaintenanceGeoBackfillDescription.
  ///
  /// In en, this message translates to:
  /// **'Resolve place names for imported photos that have coordinates but no location label.'**
  String get adminMaintenanceGeoBackfillDescription;

  /// No description provided for @adminMaintenanceMotionDescription.
  ///
  /// In en, this message translates to:
  /// **'Rescan decodable JPEGs for motion-photo markers and extract their embedded videos.'**
  String get adminMaintenanceMotionDescription;

  /// No description provided for @adminMaintenanceViewTask.
  ///
  /// In en, this message translates to:
  /// **'View task'**
  String get adminMaintenanceViewTask;

  /// No description provided for @adminMaintenanceGeoConfirmImport.
  ///
  /// In en, this message translates to:
  /// **'This reads the dump files from the server\'s shared directory and creates a background import task. Continue?'**
  String get adminMaintenanceGeoConfirmImport;

  /// No description provided for @adminMaintenanceGeoConfirmReload.
  ///
  /// In en, this message translates to:
  /// **'This reloads this instance\'s in-memory index from the published dataset. Continue?'**
  String get adminMaintenanceGeoConfirmReload;

  /// No description provided for @adminMaintenanceGeoConfirmBackfill.
  ///
  /// In en, this message translates to:
  /// **'This creates a background backfill task for photos with coordinates but no place name. Continue?'**
  String get adminMaintenanceGeoConfirmBackfill;

  /// No description provided for @adminMaintenanceMotionConfirm.
  ///
  /// In en, this message translates to:
  /// **'This rescans previously imported decodable JPEGs for motion-photo markers and extracts their videos. Continue?'**
  String get adminMaintenanceMotionConfirm;

  /// No description provided for @adminMaintenanceGeoDumpDate.
  ///
  /// In en, this message translates to:
  /// **'Dump date'**
  String get adminMaintenanceGeoDumpDate;

  /// No description provided for @adminMaintenanceGeoDumpDateHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 2026-01-01'**
  String get adminMaintenanceGeoDumpDateHint;

  /// No description provided for @adminMaintenanceGeoDumpDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the dump date'**
  String get adminMaintenanceGeoDumpDateRequired;

  /// No description provided for @adminMaintenanceGeoSourceHash.
  ///
  /// In en, this message translates to:
  /// **'Source hash (optional)'**
  String get adminMaintenanceGeoSourceHash;

  /// No description provided for @adminMaintenanceGeoBatchSize.
  ///
  /// In en, this message translates to:
  /// **'Batch size (optional)'**
  String get adminMaintenanceGeoBatchSize;

  /// No description provided for @adminMaintenanceGeoTaskCreated.
  ///
  /// In en, this message translates to:
  /// **'Task created: {taskId}'**
  String adminMaintenanceGeoTaskCreated(String taskId);

  /// No description provided for @adminMaintenanceMotionTaskCreated.
  ///
  /// In en, this message translates to:
  /// **'Motion photo rescan task created: {taskId}'**
  String adminMaintenanceMotionTaskCreated(String taskId);

  /// No description provided for @adminMaintenanceGeoTaskReused.
  ///
  /// In en, this message translates to:
  /// **'Reused the active backfill task: {taskId}'**
  String adminMaintenanceGeoTaskReused(String taskId);

  /// No description provided for @adminMaintenanceGeoReloaded.
  ///
  /// In en, this message translates to:
  /// **'Reloaded dataset: {version}'**
  String adminMaintenanceGeoReloaded(String version);

  /// No description provided for @adminMaintenanceGeoReloadedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Reloaded (no published dataset yet)'**
  String get adminMaintenanceGeoReloadedEmpty;

  /// No description provided for @adminMaintenanceUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Unavailable media'**
  String get adminMaintenanceUnavailableTitle;

  /// No description provided for @adminMaintenanceUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Entries that are missing or unreadable in local media libraries.'**
  String get adminMaintenanceUnavailableSubtitle;

  /// No description provided for @adminMaintenanceUnavailableEmpty.
  ///
  /// In en, this message translates to:
  /// **'No unavailable entries.'**
  String get adminMaintenanceUnavailableEmpty;

  /// No description provided for @adminMaintenanceUnavailableName.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get adminMaintenanceUnavailableName;

  /// No description provided for @adminMaintenanceUnavailableSource.
  ///
  /// In en, this message translates to:
  /// **'Library source'**
  String get adminMaintenanceUnavailableSource;

  /// No description provided for @adminMaintenanceUnavailableStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminMaintenanceUnavailableStatus;

  /// No description provided for @adminMaintenanceUnavailableSince.
  ///
  /// In en, this message translates to:
  /// **'Missing since'**
  String get adminMaintenanceUnavailableSince;

  /// No description provided for @adminMaintenanceUnavailableConfirmations.
  ///
  /// In en, this message translates to:
  /// **'Confirmations'**
  String get adminMaintenanceUnavailableConfirmations;

  /// No description provided for @adminSharedSpaceMatrixTitle.
  ///
  /// In en, this message translates to:
  /// **'Shared space capability matrix'**
  String get adminSharedSpaceMatrixTitle;

  /// No description provided for @adminSharedSpaceMatrixSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure browse, upload, download, delete, move and folder creation per role. Changes apply immediately.'**
  String get adminSharedSpaceMatrixSubtitle;

  /// No description provided for @adminSharedSpaceMatrixSave.
  ///
  /// In en, this message translates to:
  /// **'Save matrix'**
  String get adminSharedSpaceMatrixSave;

  /// No description provided for @adminSharedSpaceMatrixConfirm.
  ///
  /// In en, this message translates to:
  /// **'This updates shared space capabilities for {count} roles. Continue?'**
  String adminSharedSpaceMatrixConfirm(String count);

  /// No description provided for @adminSharedSpaceMatrixSaved.
  ///
  /// In en, this message translates to:
  /// **'Shared space capabilities updated'**
  String get adminSharedSpaceMatrixSaved;

  /// No description provided for @adminSharedSpaceMatrixEmpty.
  ///
  /// In en, this message translates to:
  /// **'No roles to configure.'**
  String get adminSharedSpaceMatrixEmpty;

  /// No description provided for @adminSharedSpaceRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get adminSharedSpaceRole;

  /// No description provided for @adminSharedSpaceCapabilityBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get adminSharedSpaceCapabilityBrowse;

  /// No description provided for @adminSharedSpaceCapabilityUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get adminSharedSpaceCapabilityUpload;

  /// No description provided for @adminSharedSpaceCapabilityDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get adminSharedSpaceCapabilityDownload;

  /// No description provided for @adminSharedSpaceCapabilityDeleteOwn.
  ///
  /// In en, this message translates to:
  /// **'Delete own'**
  String get adminSharedSpaceCapabilityDeleteOwn;

  /// No description provided for @adminSharedSpaceCapabilityDeleteAny.
  ///
  /// In en, this message translates to:
  /// **'Delete any'**
  String get adminSharedSpaceCapabilityDeleteAny;

  /// No description provided for @adminSharedSpaceCapabilityMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move in'**
  String get adminSharedSpaceCapabilityMoveTo;

  /// No description provided for @adminSharedSpaceCapabilityMoveFrom.
  ///
  /// In en, this message translates to:
  /// **'Move out'**
  String get adminSharedSpaceCapabilityMoveFrom;

  /// No description provided for @adminSharedSpaceCapabilityCreateFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get adminSharedSpaceCapabilityCreateFolder;

  /// No description provided for @adminOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin Console'**
  String get adminOverviewTitle;

  /// No description provided for @adminOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Key metrics of users, permissions, runtime status and storage capacity.'**
  String get adminOverviewSubtitle;

  /// No description provided for @adminMonitoringTitle.
  ///
  /// In en, this message translates to:
  /// **'System Monitor'**
  String get adminMonitoringTitle;

  /// No description provided for @adminMonitoringSubtitle2.
  ///
  /// In en, this message translates to:
  /// **'View health checks, service metrics, node status and alerts.'**
  String get adminMonitoringSubtitle2;

  /// No description provided for @adminLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Center'**
  String get adminLogsTitle;

  /// No description provided for @adminLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unified view of application logs, error logs and login audit.'**
  String get adminLogsSubtitle;

  /// No description provided for @adminTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get adminTasksTitle;

  /// No description provided for @adminTasksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track indexing, transcoding, sync, backup and cleanup tasks.'**
  String get adminTasksSubtitle;

  /// No description provided for @adminSectionForbidden.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to open this admin section.'**
  String get adminSectionForbidden;

  /// No description provided for @adminSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Session Management'**
  String get adminSessionsTitle;

  /// No description provided for @adminSessionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View and manage user active sessions, supports forced logout.'**
  String get adminSessionsSubtitle;

  /// No description provided for @adminUsersTitle.
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get adminUsersTitle;

  /// No description provided for @adminUsersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage accounts, status, quota and role assignment.'**
  String get adminUsersSubtitle;

  /// No description provided for @adminRolesTitle.
  ///
  /// In en, this message translates to:
  /// **'Role Management'**
  String get adminRolesTitle;

  /// No description provided for @adminRolesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Maintain roles, permission sets and resource access boundaries.'**
  String get adminRolesSubtitle;

  /// No description provided for @adminConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Config Center'**
  String get adminConfigTitle;

  /// No description provided for @adminConfigSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage system config items, feature flags and hot update release status.'**
  String get adminConfigSubtitle;

  /// No description provided for @adminStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage Management'**
  String get adminStorageTitle;

  /// No description provided for @adminGroupLibrary.
  ///
  /// In en, this message translates to:
  /// **'Media library'**
  String get adminGroupLibrary;

  /// No description provided for @adminMediaLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Media library'**
  String get adminMediaLibraryTitle;

  /// No description provided for @adminMediaLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Library sources, discovery scans and recent match results.'**
  String get adminMediaLibrarySubtitle;

  /// No description provided for @adminStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage object storage buckets, capacity, and index maintenance.'**
  String get adminStorageSubtitle;

  /// No description provided for @adminExternalStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'External Storage'**
  String get adminExternalStorageTitle;

  /// No description provided for @adminRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get adminRefresh;

  /// No description provided for @adminOverviewAutoRefresh.
  ///
  /// In en, this message translates to:
  /// **'Auto refresh'**
  String get adminOverviewAutoRefresh;

  /// No description provided for @adminOverviewRefreshOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get adminOverviewRefreshOff;

  /// No description provided for @adminOverviewRefresh30s.
  ///
  /// In en, this message translates to:
  /// **'30s'**
  String get adminOverviewRefresh30s;

  /// No description provided for @adminOverviewRefresh5m.
  ///
  /// In en, this message translates to:
  /// **'5m'**
  String get adminOverviewRefresh5m;

  /// No description provided for @adminRecalculate.
  ///
  /// In en, this message translates to:
  /// **'Recalculate'**
  String get adminRecalculate;

  /// No description provided for @adminRecalculateDone.
  ///
  /// In en, this message translates to:
  /// **'Updated storage for {count} users'**
  String adminRecalculateDone(Object count);

  /// No description provided for @adminUploads14Days.
  ///
  /// In en, this message translates to:
  /// **'Uploads, last 14 days'**
  String get adminUploads14Days;

  /// No description provided for @adminRecalculateStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Recalculate storage'**
  String get adminRecalculateStorageTitle;

  /// No description provided for @adminRecalculateStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rebuilds per-user usage from the object store.'**
  String get adminRecalculateStorageSubtitle;

  /// No description provided for @adminApiResponseFormat.
  ///
  /// In en, this message translates to:
  /// **'Admin response format is incorrect'**
  String get adminApiResponseFormat;

  /// No description provided for @adminNoResponse.
  ///
  /// In en, this message translates to:
  /// **'Server did not return admin result'**
  String get adminNoResponse;

  /// No description provided for @adminUserListFormat.
  ///
  /// In en, this message translates to:
  /// **'User list format is incorrect'**
  String get adminUserListFormat;

  /// No description provided for @adminUserResponseFormat.
  ///
  /// In en, this message translates to:
  /// **'User response format is incorrect'**
  String get adminUserResponseFormat;

  /// No description provided for @adminNoUserResult.
  ///
  /// In en, this message translates to:
  /// **'Server did not return user result'**
  String get adminNoUserResult;

  /// No description provided for @adminUserOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'User operation failed'**
  String get adminUserOperationFailed;

  /// No description provided for @adminConsoleResponseFormat.
  ///
  /// In en, this message translates to:
  /// **'Admin console response format is incorrect'**
  String get adminConsoleResponseFormat;

  /// No description provided for @adminNoConsoleResult.
  ///
  /// In en, this message translates to:
  /// **'Server did not return admin console result'**
  String get adminNoConsoleResult;

  /// No description provided for @adminConsoleLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Admin console load failed'**
  String get adminConsoleLoadFailed;

  /// No description provided for @adminNoDetailDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'No detailed diagnostics available'**
  String get adminNoDetailDiagnostics;

  /// No description provided for @readerNavBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get readerNavBookshelf;

  /// No description provided for @readerNavLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get readerNavLibrary;

  /// No description provided for @readerNavStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get readerNavStats;

  /// No description provided for @readerNavManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get readerNavManage;

  /// No description provided for @readerAdminModuleTitle.
  ///
  /// In en, this message translates to:
  /// **'Reader management'**
  String get readerAdminModuleTitle;

  /// No description provided for @readerAdminModuleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Imports, pending files and metadata'**
  String get readerAdminModuleSubtitle;

  /// No description provided for @toolsReaderAdminDetail.
  ///
  /// In en, this message translates to:
  /// **'Import queue and metadata management'**
  String get toolsReaderAdminDetail;

  /// No description provided for @readerShelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your shelf is empty. Add books from the library.'**
  String get readerShelfEmpty;

  /// No description provided for @readerShelfEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Browse the library and add books to your shelf.'**
  String get readerShelfEmptyHint;

  /// No description provided for @readerStatsActivity.
  ///
  /// In en, this message translates to:
  /// **'Reading Activity'**
  String get readerStatsActivity;

  /// No description provided for @readerStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get readerStatsTitle;

  /// No description provided for @adminHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reading sessions yet.'**
  String get adminHistoryEmpty;

  /// No description provided for @readerStatsLast14.
  ///
  /// In en, this message translates to:
  /// **'Last 14 days'**
  String get readerStatsLast14;

  /// No description provided for @readerStatsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get readerStatsCompleted;

  /// No description provided for @readerStatsInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get readerStatsInProgress;

  /// No description provided for @readerStatsInLibrary.
  ///
  /// In en, this message translates to:
  /// **'In Library'**
  String get readerStatsInLibrary;

  /// No description provided for @readerStatsBooksRead.
  ///
  /// In en, this message translates to:
  /// **'Books Read'**
  String get readerStatsBooksRead;

  /// No description provided for @readerStatsDayUnit.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get readerStatsDayUnit;

  /// No description provided for @readerDetailInfo.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get readerDetailInfo;

  /// No description provided for @readerDetailChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get readerDetailChapters;

  /// No description provided for @readerDetailAnnotations.
  ///
  /// In en, this message translates to:
  /// **'Annotations'**
  String get readerDetailAnnotations;

  /// No description provided for @readerDetailBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get readerDetailBookmarks;

  /// No description provided for @readerDetailProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get readerDetailProgress;

  /// No description provided for @readerDetailComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get readerDetailComplete;

  /// No description provided for @readerDetailType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get readerDetailType;

  /// No description provided for @readerDetailLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get readerDetailLanguage;

  /// No description provided for @readerDetailAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get readerDetailAdded;

  /// No description provided for @readerDetailLastRead.
  ///
  /// In en, this message translates to:
  /// **'Last read'**
  String get readerDetailLastRead;

  /// No description provided for @readerDetailWords.
  ///
  /// In en, this message translates to:
  /// **'Words'**
  String get readerDetailWords;

  /// No description provided for @readerDetailMinRead.
  ///
  /// In en, this message translates to:
  /// **'min read'**
  String get readerDetailMinRead;

  /// No description provided for @readerDetailEditMeta.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get readerDetailEditMeta;

  /// No description provided for @readerDetailReparse.
  ///
  /// In en, this message translates to:
  /// **'Reparse'**
  String get readerDetailReparse;

  /// No description provided for @readerDetailNoAnn.
  ///
  /// In en, this message translates to:
  /// **'No annotations yet.'**
  String get readerDetailNoAnn;

  /// No description provided for @readerDetailNoBm.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet.'**
  String get readerDetailNoBm;

  /// No description provided for @readerNavComics.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get readerNavComics;

  /// No description provided for @readerSegmentAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get readerSegmentAll;

  /// No description provided for @readerSegmentBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get readerSegmentBooks;

  /// No description provided for @readerSegmentComics.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get readerSegmentComics;

  /// No description provided for @readerNavBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get readerNavBookmarks;

  /// No description provided for @readerNavFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get readerNavFavorites;

  /// No description provided for @readerManageHint.
  ///
  /// In en, this message translates to:
  /// **'Management tools visible to super admins only'**
  String get readerManageHint;

  /// No description provided for @readerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search book titles, authors…'**
  String get readerSearchHint;

  /// No description provided for @readerSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get readerSearch;

  /// No description provided for @readerThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get readerThemeLight;

  /// No description provided for @readerThemeEyeCare.
  ///
  /// In en, this message translates to:
  /// **'Eye Care'**
  String get readerThemeEyeCare;

  /// No description provided for @readerThemeDusk.
  ///
  /// In en, this message translates to:
  /// **'Dusk'**
  String get readerThemeDusk;

  /// No description provided for @readerThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get readerThemeDark;

  /// No description provided for @readerThemeGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get readerThemeGreen;

  /// No description provided for @readerSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading Settings'**
  String get readerSettingsTitle;

  /// No description provided for @readerBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get readerBrightness;

  /// No description provided for @readerWarmth.
  ///
  /// In en, this message translates to:
  /// **'Eye comfort warmth'**
  String get readerWarmth;

  /// No description provided for @readerAutoNight.
  ///
  /// In en, this message translates to:
  /// **'Auto night (20:00–06:00)'**
  String get readerAutoNight;

  /// No description provided for @readerAutoNightHint.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark paper automatically at night'**
  String get readerAutoNightHint;

  /// No description provided for @readerReadingMode.
  ///
  /// In en, this message translates to:
  /// **'Reading Mode'**
  String get readerReadingMode;

  /// No description provided for @readerModeScroll.
  ///
  /// In en, this message translates to:
  /// **'Scroll'**
  String get readerModeScroll;

  /// No description provided for @readerModePage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get readerModePage;

  /// No description provided for @readerModeBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get readerModeBook;

  /// No description provided for @readerModeSwipe.
  ///
  /// In en, this message translates to:
  /// **'Swipe'**
  String get readerModeSwipe;

  /// No description provided for @readerChapterPagePosition.
  ///
  /// In en, this message translates to:
  /// **'Ch. page {current}/{total}'**
  String readerChapterPagePosition(int current, int total);

  /// No description provided for @readerProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String readerProgressPercent(int percent);

  /// No description provided for @readerFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font Size'**
  String get readerFontSize;

  /// No description provided for @readerLineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line Height'**
  String get readerLineHeight;

  /// No description provided for @readerFontFamily.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get readerFontFamily;

  /// No description provided for @readerFontSerif.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get readerFontSerif;

  /// No description provided for @readerFontSans.
  ///
  /// In en, this message translates to:
  /// **'Sans'**
  String get readerFontSans;

  /// No description provided for @readerFontBook.
  ///
  /// In en, this message translates to:
  /// **'Editorial'**
  String get readerFontBook;

  /// No description provided for @readerFontKai.
  ///
  /// In en, this message translates to:
  /// **'Kai'**
  String get readerFontKai;

  /// No description provided for @readerFontMono.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get readerFontMono;

  /// No description provided for @readerFontSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get readerFontSystem;

  /// No description provided for @readerTypographyPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get readerTypographyPreview;

  /// No description provided for @readerTypographyPreviewSample.
  ///
  /// In en, this message translates to:
  /// **'Morning light crosses the page, margins breathe easily, and every line reads calm and clear.'**
  String get readerTypographyPreviewSample;

  /// No description provided for @readerTypographyReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get readerTypographyReset;

  /// No description provided for @readerComicDirection.
  ///
  /// In en, this message translates to:
  /// **'Reading direction'**
  String get readerComicDirection;

  /// No description provided for @readerComicCanvasTheme.
  ///
  /// In en, this message translates to:
  /// **'Canvas theme'**
  String get readerComicCanvasTheme;

  /// No description provided for @readerComicThemeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get readerComicThemeAuto;

  /// No description provided for @readerComicThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get readerComicThemeLight;

  /// No description provided for @readerComicThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get readerComicThemeDark;

  /// No description provided for @readerComicDirectionLtr.
  ///
  /// In en, this message translates to:
  /// **'L → R'**
  String get readerComicDirectionLtr;

  /// No description provided for @readerComicDirectionRtl.
  ///
  /// In en, this message translates to:
  /// **'R → L · Manga'**
  String get readerComicDirectionRtl;

  /// No description provided for @readerComicDualPage.
  ///
  /// In en, this message translates to:
  /// **'Double-page spread'**
  String get readerComicDualPage;

  /// No description provided for @readerComicDualPageHint.
  ///
  /// In en, this message translates to:
  /// **'Display two pages side by side; wide spreads fill the screen'**
  String get readerComicDualPageHint;

  /// No description provided for @readerComicImageFit.
  ///
  /// In en, this message translates to:
  /// **'Image fit'**
  String get readerComicImageFit;

  /// No description provided for @readerComicFitContain.
  ///
  /// In en, this message translates to:
  /// **'Fit screen'**
  String get readerComicFitContain;

  /// No description provided for @readerComicFitWidth.
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get readerComicFitWidth;

  /// No description provided for @readerComicFitHeight.
  ///
  /// In en, this message translates to:
  /// **'Fit height'**
  String get readerComicFitHeight;

  /// No description provided for @readerComicFitOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get readerComicFitOriginal;

  /// No description provided for @readerComicZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get readerComicZoom;

  /// No description provided for @readerComicZoomReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get readerComicZoomReset;

  /// No description provided for @readerComicZoomPagedOnly.
  ///
  /// In en, this message translates to:
  /// **'Paged modes only'**
  String get readerComicZoomPagedOnly;

  /// No description provided for @readerComicRotatePage.
  ///
  /// In en, this message translates to:
  /// **'Rotate page'**
  String get readerComicRotatePage;

  /// No description provided for @readerComicSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Double-tap to zoom, drag to pan, swipe or tap the edges to turn.'**
  String get readerComicSwipeHint;

  /// No description provided for @readerComicBookHint.
  ///
  /// In en, this message translates to:
  /// **'Two-page spread. Drag a page corner or swipe to turn.'**
  String get readerComicBookHint;

  /// No description provided for @readerComicScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Scroll continuously through pages. Tap the center to toggle controls.'**
  String get readerComicScrollHint;

  /// No description provided for @readerTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get readerTheme;

  /// No description provided for @readerImmersiveMode.
  ///
  /// In en, this message translates to:
  /// **'Immersive mode'**
  String get readerImmersiveMode;

  /// No description provided for @readerVolumeKeyPaging.
  ///
  /// In en, this message translates to:
  /// **'Volume keys turn pages'**
  String get readerVolumeKeyPaging;

  /// No description provided for @readerFollowBookTypesetting.
  ///
  /// In en, this message translates to:
  /// **'Follow the book\'s typography'**
  String get readerFollowBookTypesetting;

  /// No description provided for @readerFollowBookTypesettingHint.
  ///
  /// In en, this message translates to:
  /// **'Takes this book\'s first-line indent, paragraph spacing and alignment. Font size, typeface and line spacing always follow your settings.'**
  String get readerFollowBookTypesettingHint;

  /// No description provided for @readerPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get readerPreviousPage;

  /// No description provided for @readerNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get readerNextPage;

  /// No description provided for @readerPreviousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get readerPreviousChapter;

  /// No description provided for @readerReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get readerReadAloud;

  /// No description provided for @readerShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get readerShortcutsTitle;

  /// No description provided for @readerShortcutNavigation.
  ///
  /// In en, this message translates to:
  /// **'Reading navigation'**
  String get readerShortcutNavigation;

  /// No description provided for @readerShortcutTurnPage.
  ///
  /// In en, this message translates to:
  /// **'Turn a page or move one viewport'**
  String get readerShortcutTurnPage;

  /// No description provided for @readerShortcutContents.
  ///
  /// In en, this message translates to:
  /// **'Open or close contents'**
  String get readerShortcutContents;

  /// No description provided for @readerShortcutBookmark.
  ///
  /// In en, this message translates to:
  /// **'Add or remove bookmark'**
  String get readerShortcutBookmark;

  /// No description provided for @readerShortcutSearch.
  ///
  /// In en, this message translates to:
  /// **'Search the current chapter'**
  String get readerShortcutSearch;

  /// No description provided for @readerShortcutAnnotations.
  ///
  /// In en, this message translates to:
  /// **'Open annotations and notes'**
  String get readerShortcutAnnotations;

  /// No description provided for @readerShortcutSelectionHighlight.
  ///
  /// In en, this message translates to:
  /// **'While text is selected: 1-5 sets the highlight color, N removes an overlapping highlight'**
  String get readerShortcutSelectionHighlight;

  /// No description provided for @readerShortcutImmersive.
  ///
  /// In en, this message translates to:
  /// **'Toggle immersive mode'**
  String get readerShortcutImmersive;

  /// No description provided for @readerShortcutFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Toggle fullscreen'**
  String get readerShortcutFullscreen;

  /// No description provided for @readerShortcutTypography.
  ///
  /// In en, this message translates to:
  /// **'Adjust or reset typography'**
  String get readerShortcutTypography;

  /// No description provided for @readerShortcutClose.
  ///
  /// In en, this message translates to:
  /// **'Close the current panel or go back'**
  String get readerShortcutClose;

  /// No description provided for @readerShortcutMode.
  ///
  /// In en, this message translates to:
  /// **'Switch comic reading mode'**
  String get readerShortcutMode;

  /// No description provided for @readerSearchCurrentChapter.
  ///
  /// In en, this message translates to:
  /// **'Search current chapter'**
  String get readerSearchCurrentChapter;

  /// No description provided for @readerSearchInBook.
  ///
  /// In en, this message translates to:
  /// **'Search in book'**
  String get readerSearchInBook;

  /// No description provided for @readerSearchInBookHint.
  ///
  /// In en, this message translates to:
  /// **'Type at least 2 letters'**
  String get readerSearchInBookHint;

  /// No description provided for @readerSearchIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some chapters could not be searched'**
  String get readerSearchIncomplete;

  /// No description provided for @readerNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching content found'**
  String get readerNoSearchResults;

  /// No description provided for @readerSearchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count} matches'**
  String readerSearchResultCount(int count);

  /// No description provided for @readerImagesNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'{count} images not loaded'**
  String readerImagesNotLoaded(int count);

  /// 图片降级提示的辅助说明；只说明范围，不承诺可恢复
  ///
  /// In en, this message translates to:
  /// **'This chapter exceeded the per-chapter image budget; the text is unaffected'**
  String get readerImagesNotLoadedHint;

  /// No description provided for @readerReadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading progress {percent}%'**
  String readerReadingProgress(int percent);

  /// No description provided for @readerSessionSaved.
  ///
  /// In en, this message translates to:
  /// **'Reading session saved · {minutes} min'**
  String readerSessionSaved(int minutes);

  /// No description provided for @readerBookmarksTab.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks ({count})'**
  String readerBookmarksTab(int count);

  /// No description provided for @readerBookmarkFallback.
  ///
  /// In en, this message translates to:
  /// **'Bookmark {index}'**
  String readerBookmarkFallback(int index);

  /// No description provided for @readerFilterChaptersHint.
  ///
  /// In en, this message translates to:
  /// **'Filter chapters…'**
  String get readerFilterChaptersHint;

  /// No description provided for @readerInlineNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Write a note… (Ctrl+Enter to save)'**
  String get readerInlineNoteHint;

  /// No description provided for @readerSaveAnnotation.
  ///
  /// In en, this message translates to:
  /// **'Save annotation'**
  String get readerSaveAnnotation;

  /// No description provided for @readerJustifyLabel.
  ///
  /// In en, this message translates to:
  /// **'Justify text'**
  String get readerJustifyLabel;

  /// No description provided for @readerJustifyHint.
  ///
  /// In en, this message translates to:
  /// **'Justify body paragraphs'**
  String get readerJustifyHint;

  /// No description provided for @readerMarginLabel.
  ///
  /// In en, this message translates to:
  /// **'Page margins'**
  String get readerMarginLabel;

  /// No description provided for @readerMarginNarrow.
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get readerMarginNarrow;

  /// No description provided for @readerMarginStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get readerMarginStandard;

  /// No description provided for @readerMarginWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get readerMarginWide;

  /// No description provided for @readerParagraphSpacing.
  ///
  /// In en, this message translates to:
  /// **'Paragraph spacing'**
  String get readerParagraphSpacing;

  /// No description provided for @readerColumnLayout.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get readerColumnLayout;

  /// No description provided for @readerColumnSingle.
  ///
  /// In en, this message translates to:
  /// **'Single'**
  String get readerColumnSingle;

  /// No description provided for @readerColumnDouble.
  ///
  /// In en, this message translates to:
  /// **'Two-column'**
  String get readerColumnDouble;

  /// No description provided for @readerPageRange.
  ///
  /// In en, this message translates to:
  /// **'Pages {start}–{end} / {total}'**
  String readerPageRange(int start, int end, int total);

  /// No description provided for @readerPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} / {total}'**
  String readerPageOf(int page, int total);

  /// No description provided for @readerMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'~{minutes} min left'**
  String readerMinutesLeft(int minutes);

  /// No description provided for @readerBookChapterPosition.
  ///
  /// In en, this message translates to:
  /// **'Ch. {current}/{total} · {percent}%'**
  String readerBookChapterPosition(int current, int total, int percent);

  /// No description provided for @readerResetTypography.
  ///
  /// In en, this message translates to:
  /// **'Reset typography'**
  String get readerResetTypography;

  /// No description provided for @readerComicModePage.
  ///
  /// In en, this message translates to:
  /// **'Page mode'**
  String get readerComicModePage;

  /// No description provided for @readerComicModeScroll.
  ///
  /// In en, this message translates to:
  /// **'Scroll mode'**
  String get readerComicModeScroll;

  /// No description provided for @readerComicFullWidth.
  ///
  /// In en, this message translates to:
  /// **'Use all available width in continuous mode'**
  String get readerComicFullWidth;

  /// No description provided for @readerComicFullWidthHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off to limit page width on desktop and avoid excessive upscaling'**
  String get readerComicFullWidthHint;

  /// No description provided for @readerComicContentWidth.
  ///
  /// In en, this message translates to:
  /// **'Content width: {width} px'**
  String readerComicContentWidth(int width);

  /// No description provided for @readerComicPageGap.
  ///
  /// In en, this message translates to:
  /// **'Page spacing: {gap} px'**
  String readerComicPageGap(int gap);

  /// No description provided for @readerComicImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Comic page failed to load'**
  String get readerComicImageLoadFailed;

  /// No description provided for @readerComicImageDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Comic page failed to decode'**
  String get readerComicImageDecodeFailed;

  /// No description provided for @readerStatsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get readerStatsToday;

  /// No description provided for @readerStatsWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get readerStatsWeek;

  /// No description provided for @readerStatsStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get readerStatsStreak;

  /// No description provided for @readerStatsThisWeek.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get readerStatsThisWeek;

  /// No description provided for @readerStatsCurrent.
  ///
  /// In en, this message translates to:
  /// **'current'**
  String get readerStatsCurrent;

  /// No description provided for @readerStatsDayCount.
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String readerStatsDayCount(int days);

  /// No description provided for @readerStatsBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get readerStatsBooks;

  /// No description provided for @readerStatsHoursTitle.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get readerStatsHoursTitle;

  /// No description provided for @readerStatsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String readerStatsMinutes(Object count);

  /// No description provided for @readerStatsHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String readerStatsHoursMinutes(Object hours, Object minutes);

  /// No description provided for @readerStatsHours.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String readerStatsHours(Object hours);

  /// No description provided for @readerStatsDays.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String readerStatsDays(Object count);

  /// No description provided for @readerNoContent.
  ///
  /// In en, this message translates to:
  /// **'No content'**
  String get readerNoContent;

  /// No description provided for @readerTtsPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get readerTtsPlay;

  /// No description provided for @readerTtsPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get readerTtsPause;

  /// No description provided for @readerTtsStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get readerTtsStop;

  /// No description provided for @readerAlreadyFirstChapter.
  ///
  /// In en, this message translates to:
  /// **'Already at the first chapter'**
  String get readerAlreadyFirstChapter;

  /// No description provided for @readerChapterSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching chapter, please wait…'**
  String get readerChapterSwitching;

  /// 同章远端进度落后于本机位置而被自动丢弃时，提示可手动跳转到该进度
  ///
  /// In en, this message translates to:
  /// **'Another device is at {percent} of this chapter — tap to go'**
  String readerSyncRemoteProgress(String percent);

  /// No description provided for @readerAlreadyLastChapter.
  ///
  /// In en, this message translates to:
  /// **'Already at the last chapter'**
  String get readerAlreadyLastChapter;

  /// No description provided for @readerRestoringProgress.
  ///
  /// In en, this message translates to:
  /// **'Restoring reading position…'**
  String get readerRestoringProgress;

  /// No description provided for @readerReturnToProgress.
  ///
  /// In en, this message translates to:
  /// **'Return to last position'**
  String get readerReturnToProgress;

  /// No description provided for @readerReturn.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get readerReturn;

  /// No description provided for @readerBookmarkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get readerBookmarkRemoved;

  /// No description provided for @readerBookmarkAdded.
  ///
  /// In en, this message translates to:
  /// **'Bookmark added'**
  String get readerBookmarkAdded;

  /// No description provided for @readerBookmarkFailed.
  ///
  /// In en, this message translates to:
  /// **'Bookmark operation failed'**
  String get readerBookmarkFailed;

  /// No description provided for @readerHighlightAdded.
  ///
  /// In en, this message translates to:
  /// **'Highlight added'**
  String get readerHighlightAdded;

  /// No description provided for @readerAddAnnotation.
  ///
  /// In en, this message translates to:
  /// **'Add Annotation'**
  String get readerAddAnnotation;

  /// No description provided for @readerAnnotationHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your notes...'**
  String get readerAnnotationHint;

  /// No description provided for @readerAddBookmark.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get readerAddBookmark;

  /// No description provided for @readerRemoveBookmark.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get readerRemoveBookmark;

  /// No description provided for @readerChapterList.
  ///
  /// In en, this message translates to:
  /// **'Chapter List'**
  String get readerChapterList;

  /// No description provided for @readerOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed, please try again later'**
  String get readerOperationFailed;

  /// No description provided for @readerOperationSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Operation submitted'**
  String get readerOperationSubmitted;

  /// No description provided for @readerChapterLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The chapter could not be loaded. Please try again.'**
  String get readerChapterLoadFailed;

  /// No description provided for @readerLibraryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load library. Please retry.'**
  String get readerLibraryLoadFailed;

  /// TXT 章节离线不可读时的提示
  ///
  /// In en, this message translates to:
  /// **'This chapter is not cached for offline reading. Connect to the network and try again.'**
  String get readerChapterNeedsNetwork;

  /// 章节正文与清单偏移不一致时的提示
  ///
  /// In en, this message translates to:
  /// **'The chapter text no longer matches this book. Reparse it in the book details and try again.'**
  String get readerChapterNeedsReparse;

  /// EPUB 条目声明了客户端没有解码能力的字符集（如 Big5/cp936）时的提示
  ///
  /// In en, this message translates to:
  /// **'This chapter uses a text encoding that can\'t be decoded here. Convert the book to UTF-8 and import it again.'**
  String get readerChapterUnsupportedEncoding;

  /// No description provided for @readerRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get readerRemoveFavorite;

  /// No description provided for @readerAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get readerAddFavorite;

  /// No description provided for @readerReadComic.
  ///
  /// In en, this message translates to:
  /// **'Read Comic'**
  String get readerReadComic;

  /// No description provided for @readerNoPages.
  ///
  /// In en, this message translates to:
  /// **'No pages available'**
  String get readerNoPages;

  /// No description provided for @readerContinueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue Reading'**
  String get readerContinueReading;

  /// No description provided for @readerNavNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get readerNavNotes;

  /// No description provided for @readerStartReading.
  ///
  /// In en, this message translates to:
  /// **'Start Reading'**
  String get readerStartReading;

  /// No description provided for @readerAddedToBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Added to Bookshelf'**
  String get readerAddedToBookshelf;

  /// No description provided for @readerAddToBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Add to Bookshelf'**
  String get readerAddToBookshelf;

  /// No description provided for @readerNoDescription.
  ///
  /// In en, this message translates to:
  /// **'No description'**
  String get readerNoDescription;

  /// No description provided for @readerNoChapters.
  ///
  /// In en, this message translates to:
  /// **'No chapters yet, wait for parsing or re-parse the book'**
  String get readerNoChapters;

  /// No description provided for @readerDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get readerDescription;

  /// No description provided for @readerCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get readerCollapse;

  /// No description provided for @readerExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get readerExpand;

  /// No description provided for @readerExpandFull.
  ///
  /// In en, this message translates to:
  /// **'Show full text'**
  String get readerExpandFull;

  /// No description provided for @readerChapterListCount.
  ///
  /// In en, this message translates to:
  /// **'Chapter List ({count} chapters)'**
  String readerChapterListCount(Object count);

  /// No description provided for @readerTotalPages.
  ///
  /// In en, this message translates to:
  /// **'{count} pages total'**
  String readerTotalPages(Object count);

  /// No description provided for @readerPageCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String readerPageCount(Object count);

  /// No description provided for @readerViewAllChapters.
  ///
  /// In en, this message translates to:
  /// **'View all {count} chapters'**
  String readerViewAllChapters(Object count);

  /// No description provided for @readerPageInfo.
  ///
  /// In en, this message translates to:
  /// **'Page Info'**
  String get readerPageInfo;

  /// No description provided for @readerTableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Table of Contents'**
  String get readerTableOfContents;

  /// No description provided for @readerTotalChapters.
  ///
  /// In en, this message translates to:
  /// **'{count} chapters total'**
  String readerTotalChapters(Object count);

  /// No description provided for @readerChapterPosition.
  ///
  /// In en, this message translates to:
  /// **'Ch. {current}/{total}'**
  String readerChapterPosition(int current, int total);

  /// No description provided for @readerNowReading.
  ///
  /// In en, this message translates to:
  /// **'Reading now'**
  String get readerNowReading;

  /// No description provided for @readerDeleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete Collection'**
  String get readerDeleteCollection;

  /// No description provided for @readerCollectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String readerCollectionCount(Object count);

  /// No description provided for @readerCollectionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No books in this collection'**
  String get readerCollectionEmpty;

  /// No description provided for @readerCollectionEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Long press a book on the bookshelf to add it to a collection.'**
  String get readerCollectionEmptyHint;

  /// No description provided for @readerConfirmDeleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get readerConfirmDeleteCollection;

  /// No description provided for @readerConfirmDeleteCollectionMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"? Books in the collection will not be deleted.'**
  String readerConfirmDeleteCollectionMsg(Object name);

  /// No description provided for @readerDeletedCollection.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String readerDeletedCollection(Object name);

  /// No description provided for @readerDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String readerDeleteFailed(Object error);

  /// No description provided for @readerNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes made'**
  String get readerNoChanges;

  /// No description provided for @readerMetadataSaved.
  ///
  /// In en, this message translates to:
  /// **'Metadata saved'**
  String get readerMetadataSaved;

  /// No description provided for @readerSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String readerSaveFailed(Object error);

  /// No description provided for @readerEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit Metadata'**
  String get readerEditMetadata;

  /// No description provided for @readerSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get readerSave;

  /// No description provided for @readerLabelTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get readerLabelTitle;

  /// No description provided for @readerLabelAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get readerLabelAuthor;

  /// No description provided for @readerLabelType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get readerLabelType;

  /// No description provided for @readerTypeBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get readerTypeBook;

  /// No description provided for @readerTypeComic.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get readerTypeComic;

  /// No description provided for @readerTypeManga.
  ///
  /// In en, this message translates to:
  /// **'Manga'**
  String get readerTypeManga;

  /// No description provided for @readerLabelSeries.
  ///
  /// In en, this message translates to:
  /// **'Series name'**
  String get readerLabelSeries;

  /// No description provided for @readerLabelVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume number'**
  String get readerLabelVolume;

  /// No description provided for @readerVolumeNumberInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a volume number from 1 to 999'**
  String get readerVolumeNumberInvalid;

  /// No description provided for @readerLabelCoverUrl.
  ///
  /// In en, this message translates to:
  /// **'Cover image URL'**
  String get readerLabelCoverUrl;

  /// No description provided for @readerLabelCoverUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the library cover'**
  String get readerLabelCoverUrlHint;

  /// No description provided for @readerInvalidCoverUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTP or HTTPS URL'**
  String get readerInvalidCoverUrl;

  /// No description provided for @readerRestoreOriginalMetadata.
  ///
  /// In en, this message translates to:
  /// **'Restore original metadata'**
  String get readerRestoreOriginalMetadata;

  /// No description provided for @readerMetadataRestored.
  ///
  /// In en, this message translates to:
  /// **'Original metadata restored'**
  String get readerMetadataRestored;

  /// No description provided for @readerLabelDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get readerLabelDescription;

  /// No description provided for @readerLabelPublisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get readerLabelPublisher;

  /// No description provided for @readerLabelReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release Date'**
  String get readerLabelReleaseDate;

  /// No description provided for @readerLabelRating.
  ///
  /// In en, this message translates to:
  /// **'Rating (0-10)'**
  String get readerLabelRating;

  /// No description provided for @readerLabelGenres.
  ///
  /// In en, this message translates to:
  /// **'Genre Tags (comma separated)'**
  String get readerLabelGenres;

  /// No description provided for @readerLabelSerialStatus.
  ///
  /// In en, this message translates to:
  /// **'Serial Status'**
  String get readerLabelSerialStatus;

  /// No description provided for @readerStatusOngoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get readerStatusOngoing;

  /// No description provided for @readerStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get readerStatusCompleted;

  /// No description provided for @readerStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get readerStatusUnknown;

  /// No description provided for @readerSelectFromFile.
  ///
  /// In en, this message translates to:
  /// **'Select from Files'**
  String get readerSelectFromFile;

  /// No description provided for @readerUploadCover.
  ///
  /// In en, this message translates to:
  /// **'Upload New Cover'**
  String get readerUploadCover;

  /// No description provided for @readerNoImageFiles.
  ///
  /// In en, this message translates to:
  /// **'No image files available in the file system'**
  String get readerNoImageFiles;

  /// No description provided for @readerSelectCoverImage.
  ///
  /// In en, this message translates to:
  /// **'Select Cover Image'**
  String get readerSelectCoverImage;

  /// No description provided for @readerUnknownFile.
  ///
  /// In en, this message translates to:
  /// **'Unknown file'**
  String get readerUnknownFile;

  /// No description provided for @readerCoverUpdated.
  ///
  /// In en, this message translates to:
  /// **'Cover updated'**
  String get readerCoverUpdated;

  /// No description provided for @readerCoverTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Cover images must be 12 MB or smaller'**
  String get readerCoverTooLarge;

  /// No description provided for @readerOperationFailedError.
  ///
  /// In en, this message translates to:
  /// **'Operation failed: {error}'**
  String readerOperationFailedError(Object error);

  /// No description provided for @readerCoverUploaded.
  ///
  /// In en, this message translates to:
  /// **'Cover uploaded'**
  String get readerCoverUploaded;

  /// No description provided for @readerUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed: {error}'**
  String readerUploadFailed(Object error);

  /// No description provided for @readerPageInfoFormat.
  ///
  /// In en, this message translates to:
  /// **'Page {current} / {total} pages'**
  String readerPageInfoFormat(Object current, Object total);

  /// No description provided for @readerPageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String readerPageNumber(Object page);

  /// No description provided for @readerWordCount.
  ///
  /// In en, this message translates to:
  /// **'{count} characters'**
  String readerWordCount(Object count);

  /// No description provided for @readerWordCountWan.
  ///
  /// In en, this message translates to:
  /// **'{count} × 10,000 words'**
  String readerWordCountWan(Object count);

  /// No description provided for @readerRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get readerRetry;

  /// No description provided for @readerRtl.
  ///
  /// In en, this message translates to:
  /// **'Right to Left (RTL)'**
  String get readerRtl;

  /// No description provided for @readerLtr.
  ///
  /// In en, this message translates to:
  /// **'Left to Right (LTR)'**
  String get readerLtr;

  /// No description provided for @readerChapterListBtn.
  ///
  /// In en, this message translates to:
  /// **'Chapter List'**
  String get readerChapterListBtn;

  /// No description provided for @readerPrevChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous Chapter'**
  String get readerPrevChapter;

  /// No description provided for @readerNextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next Chapter'**
  String get readerNextChapter;

  /// No description provided for @readerClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get readerClose;

  /// No description provided for @readerDeletedItem.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String readerDeletedItem(Object name);

  /// No description provided for @readerDeleteItemFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed, please try again later'**
  String get readerDeleteItemFailed;

  /// No description provided for @readerRemovedFromBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Removed from bookshelf'**
  String get readerRemovedFromBookshelf;

  /// No description provided for @readerSearchBooksHint.
  ///
  /// In en, this message translates to:
  /// **'Search book titles, authors…'**
  String get readerSearchBooksHint;

  /// No description provided for @readerCollectionCreated.
  ///
  /// In en, this message translates to:
  /// **'Collection \"{name}\" created'**
  String readerCollectionCreated(Object name);

  /// No description provided for @readerCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Create failed, please try again later'**
  String get readerCreateFailed;

  /// No description provided for @readerImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" imported successfully'**
  String readerImportSuccess(Object name);

  /// No description provided for @readerImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed, please try again later'**
  String get readerImportFailed;

  /// No description provided for @readerImportFailedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Failed to import {name}: {reason}'**
  String readerImportFailedWithReason(Object name, Object reason);

  /// No description provided for @readerImportNoReadableFiles.
  ///
  /// In en, this message translates to:
  /// **'No readable files selected'**
  String get readerImportNoReadableFiles;

  /// No description provided for @readerImportFromFile.
  ///
  /// In en, this message translates to:
  /// **'Import from device'**
  String get readerImportFromFile;

  /// No description provided for @readerImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing...'**
  String get readerImporting;

  /// No description provided for @readerImportTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose EPUB import type'**
  String get readerImportTypeTitle;

  /// No description provided for @readerImportTypeDesc.
  ///
  /// In en, this message translates to:
  /// **'Fixed-layout or image-based EPUB files can be imported as comics. Text EPUB files should usually be imported as books.'**
  String get readerImportTypeDesc;

  /// No description provided for @readerImportNovel.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get readerImportNovel;

  /// No description provided for @readerImportLiterature.
  ///
  /// In en, this message translates to:
  /// **'Literature'**
  String get readerImportLiterature;

  /// No description provided for @readerImportAcademic.
  ///
  /// In en, this message translates to:
  /// **'Academic'**
  String get readerImportAcademic;

  /// No description provided for @readerImportTechnical.
  ///
  /// In en, this message translates to:
  /// **'Technical'**
  String get readerImportTechnical;

  /// No description provided for @readerImportPoetry.
  ///
  /// In en, this message translates to:
  /// **'Poetry'**
  String get readerImportPoetry;

  /// No description provided for @readerImportEssay.
  ///
  /// In en, this message translates to:
  /// **'Essay'**
  String get readerImportEssay;

  /// No description provided for @readerImportComic.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get readerImportComic;

  /// No description provided for @readerPendingImport.
  ///
  /// In en, this message translates to:
  /// **'Pending Import'**
  String get readerPendingImport;

  /// No description provided for @readerImportCandidatesTruncated.
  ///
  /// In en, this message translates to:
  /// **'Some importable files are hidden because the list is too long'**
  String get readerImportCandidatesTruncated;

  /// No description provided for @readerPendingImportCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String readerPendingImportCount(Object count);

  /// No description provided for @readerPendingImportDesc.
  ///
  /// In en, this message translates to:
  /// **'These files have been uploaded but not yet imported to the Reader Center. EPUB files can be imported as books or comics.'**
  String get readerPendingImportDesc;

  /// No description provided for @readerNoPendingImport.
  ///
  /// In en, this message translates to:
  /// **'No files pending import'**
  String get readerNoPendingImport;

  /// No description provided for @readerNoPendingImportHint.
  ///
  /// In en, this message translates to:
  /// **'After uploading EPUB, CBZ and other reading files, they will appear here. Already imported files won\'t be shown again.'**
  String get readerNoPendingImportHint;

  /// No description provided for @readerReparse.
  ///
  /// In en, this message translates to:
  /// **'Re-parse'**
  String get readerReparse;

  /// No description provided for @readerReparseDesc.
  ///
  /// In en, this message translates to:
  /// **'Re-parse cover, metadata and chapters for imported content. Useful when parsing was incomplete or new parsing capabilities have been added.'**
  String get readerReparseDesc;

  /// No description provided for @readerNoImportedContent.
  ///
  /// In en, this message translates to:
  /// **'No imported content'**
  String get readerNoImportedContent;

  /// No description provided for @readerNoImportedContentHint.
  ///
  /// In en, this message translates to:
  /// **'After importing books, you can re-parse them here.'**
  String get readerNoImportedContentHint;

  /// No description provided for @readerNoFileNode.
  ///
  /// In en, this message translates to:
  /// **'This entry has no file node, cannot re-parse'**
  String get readerNoFileNode;

  /// No description provided for @readerReparseSuccess.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" re-parsed successfully'**
  String readerReparseSuccess(Object name);

  /// No description provided for @readerComicReparseStarted.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" re-parse has started. Refresh later to view the status.'**
  String readerComicReparseStarted(Object name);

  /// No description provided for @readerReparseFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-parse failed, please try again later'**
  String get readerReparseFailed;

  /// No description provided for @readerComicImportStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Comic Parse Status'**
  String get readerComicImportStatusTitle;

  /// No description provided for @readerComicImportStatusValue.
  ///
  /// In en, this message translates to:
  /// **'Current status: {status}'**
  String readerComicImportStatusValue(Object status);

  /// No description provided for @readerComicSourceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sources'**
  String readerComicSourceCount(Object count);

  /// No description provided for @readerComicCatalogCount.
  ///
  /// In en, this message translates to:
  /// **'{count} catalog entries'**
  String readerComicCatalogCount(Object count);

  /// No description provided for @readerComicCatalogPreview.
  ///
  /// In en, this message translates to:
  /// **'Catalog Structure'**
  String get readerComicCatalogPreview;

  /// No description provided for @readerComicPagePreview.
  ///
  /// In en, this message translates to:
  /// **'Page Preview'**
  String get readerComicPagePreview;

  /// No description provided for @readerComicCatalogPending.
  ///
  /// In en, this message translates to:
  /// **'Catalog parsing is still in progress. Refresh later to view the result.'**
  String get readerComicCatalogPending;

  /// No description provided for @readerComicPagesPending.
  ///
  /// In en, this message translates to:
  /// **'Pages are still being parsed. Refresh later to view previews.'**
  String get readerComicPagesPending;

  /// No description provided for @readerComicImportPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to parse'**
  String get readerComicImportPending;

  /// No description provided for @readerComicImportParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing'**
  String get readerComicImportParsing;

  /// No description provided for @readerComicImportReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get readerComicImportReady;

  /// No description provided for @readerComicImportPartialFailed.
  ///
  /// In en, this message translates to:
  /// **'Partially Failed'**
  String get readerComicImportPartialFailed;

  /// No description provided for @readerComicImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Parse Failed'**
  String get readerComicImportFailed;

  /// No description provided for @readerComicEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No comics yet'**
  String get readerComicEmptyTitle;

  /// No description provided for @readerComicEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Import a CBZ, ZIP, or image-based EPUB to start reading.'**
  String get readerComicEmptyHint;

  /// No description provided for @readerComicParsingMessage.
  ///
  /// In en, this message translates to:
  /// **'The comic is being parsed…'**
  String get readerComicParsingMessage;

  /// No description provided for @readerComicPartialFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Some sources failed to parse. Retry or remove the failed sources.'**
  String get readerComicPartialFailedMessage;

  /// No description provided for @readerComicFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Parsing failed. Retry the failed source.'**
  String get readerComicFailedMessage;

  /// No description provided for @readerComicSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get readerComicSources;

  /// No description provided for @readerComicRetryCount.
  ///
  /// In en, this message translates to:
  /// **'Retried {count} times'**
  String readerComicRetryCount(Object count);

  /// No description provided for @readerRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed, please try again later'**
  String get readerRefreshFailed;

  /// No description provided for @readerCoverBadgeComic.
  ///
  /// In en, this message translates to:
  /// **'C'**
  String get readerCoverBadgeComic;

  /// No description provided for @readerCoverBadgeText.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get readerCoverBadgeText;

  /// No description provided for @readerDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get readerDone;

  /// No description provided for @readerUnsupportedLink.
  ///
  /// In en, this message translates to:
  /// **'This link is not supported yet'**
  String get readerUnsupportedLink;

  /// No description provided for @readerUnknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown author'**
  String get readerUnknownAuthor;

  /// No description provided for @readerUnknownBook.
  ///
  /// In en, this message translates to:
  /// **'Unknown book'**
  String get readerUnknownBook;

  /// No description provided for @readerReadingReport.
  ///
  /// In en, this message translates to:
  /// **'Reading Report'**
  String get readerReadingReport;

  /// No description provided for @readerWeeklyHours.
  ///
  /// In en, this message translates to:
  /// **'Read {hours} hours this week'**
  String readerWeeklyHours(Object hours);

  /// No description provided for @readerContinueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue Reading'**
  String get readerContinueBtn;

  /// No description provided for @readerBookshelfSection.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get readerBookshelfSection;

  /// No description provided for @readerViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get readerViewAll;

  /// No description provided for @readerBookCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String readerBookCount(Object count);

  /// No description provided for @readerContinueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} continue'**
  String readerContinueCount(Object count);

  /// No description provided for @readerRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get readerRefresh;

  /// No description provided for @readerAddBook.
  ///
  /// In en, this message translates to:
  /// **'Add Book'**
  String get readerAddBook;

  /// No description provided for @readerImportQueued.
  ///
  /// In en, this message translates to:
  /// **'File uploaded. Import is running in the background...'**
  String get readerImportQueued;

  /// No description provided for @readerImportQueuedShort.
  ///
  /// In en, this message translates to:
  /// **'Waiting to upload'**
  String get readerImportQueuedShort;

  /// No description provided for @readerImportRegistering.
  ///
  /// In en, this message translates to:
  /// **'Adding to library'**
  String get readerImportRegistering;

  /// No description provided for @readerCancelImport.
  ///
  /// In en, this message translates to:
  /// **'Stop import'**
  String get readerCancelImport;

  /// No description provided for @readerImportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled'**
  String get readerImportCancelled;

  /// No description provided for @readerMetadataManagement.
  ///
  /// In en, this message translates to:
  /// **'Metadata Management'**
  String get readerMetadataManagement;

  /// No description provided for @readerMetadataDesc.
  ///
  /// In en, this message translates to:
  /// **'Manually edit metadata for books/comics, including title, author, description, cover, etc. Visible to super admins only.'**
  String get readerMetadataDesc;

  /// No description provided for @readerNoBookEntries.
  ///
  /// In en, this message translates to:
  /// **'No book entries'**
  String get readerNoBookEntries;

  /// No description provided for @readerNoBookEntriesHint.
  ///
  /// In en, this message translates to:
  /// **'Import books to manage their metadata here.'**
  String get readerNoBookEntriesHint;

  /// No description provided for @readerStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get readerStatusPending;

  /// No description provided for @readerStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get readerStatusFailed;

  /// No description provided for @readerStatusManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get readerStatusManual;

  /// No description provided for @readerStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get readerStatusMatched;

  /// No description provided for @readerEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get readerEdit;

  /// No description provided for @readerScrapeQueue.
  ///
  /// In en, this message translates to:
  /// **'Scrape Queue'**
  String get readerScrapeQueue;

  /// No description provided for @readerScrapeQueueDesc.
  ///
  /// In en, this message translates to:
  /// **'Entries missing metadata (description, rating, genre, etc.) can be manually scraped. Visible to super admins only.'**
  String get readerScrapeQueueDesc;

  /// No description provided for @readerAllMetadataComplete.
  ///
  /// In en, this message translates to:
  /// **'All entries have complete metadata'**
  String get readerAllMetadataComplete;

  /// No description provided for @readerScrapeHint.
  ///
  /// In en, this message translates to:
  /// **'Newly imported books will be automatically scraped. You can also manually retry from the detail page.'**
  String get readerScrapeHint;

  /// No description provided for @readerScrapeSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Scrape task submitted: {id}…'**
  String readerScrapeSubmitted(Object id);

  /// No description provided for @readerScrapeSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Scrape task submission failed, please try again later'**
  String get readerScrapeSubmitFailed;

  /// No description provided for @readerSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting…'**
  String get readerSubmitting;

  /// No description provided for @readerBatchScrape.
  ///
  /// In en, this message translates to:
  /// **'Batch Scrape'**
  String get readerBatchScrape;

  /// No description provided for @readerBatchScrapeResult.
  ///
  /// In en, this message translates to:
  /// **'Submitted {success} / {total} scrape tasks'**
  String readerBatchScrapeResult(Object success, Object total);

  /// No description provided for @readerSubmittingLabel.
  ///
  /// In en, this message translates to:
  /// **'Submitting'**
  String get readerSubmittingLabel;

  /// No description provided for @readerScrapeLabel.
  ///
  /// In en, this message translates to:
  /// **'Scrape'**
  String get readerScrapeLabel;

  /// No description provided for @readerRemoveFromBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Remove from Bookshelf'**
  String get readerRemoveFromBookshelf;

  /// No description provided for @readerDeleteBook.
  ///
  /// In en, this message translates to:
  /// **'Delete Book'**
  String get readerDeleteBook;

  /// No description provided for @readerDeleteBookHint.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete the book and its source file'**
  String get readerDeleteBookHint;

  /// No description provided for @readerDeleteSource.
  ///
  /// In en, this message translates to:
  /// **'Delete source'**
  String get readerDeleteSource;

  /// No description provided for @readerConfirmDeleteSource.
  ///
  /// In en, this message translates to:
  /// **'Delete source \"{name}\"? Its parsed pages will be removed from this comic, while the original file remains in Files.'**
  String readerConfirmDeleteSource(Object name);

  /// No description provided for @readerConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm Permanent Deletion'**
  String get readerConfirmDelete;

  /// No description provided for @readerConfirmDeleteMsg.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete \"{name}\"? Both the library entry and the source file will be removed. This cannot be undone.'**
  String readerConfirmDeleteMsg(Object name);

  /// No description provided for @readerFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'{field} cannot be empty'**
  String readerFieldRequired(Object field);

  /// No description provided for @readerInvalidRating.
  ///
  /// In en, this message translates to:
  /// **'Rating must be a number from 0 to 10'**
  String get readerInvalidRating;

  /// No description provided for @readerInvalidReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release date must use YYYY-MM-DD'**
  String get readerInvalidReleaseDate;

  /// No description provided for @readerHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get readerHistory;

  /// No description provided for @readerImports.
  ///
  /// In en, this message translates to:
  /// **'Imports'**
  String get readerImports;

  /// No description provided for @readerGroupPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get readerGroupPersonal;

  /// No description provided for @readerGroupTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get readerGroupTools;

  /// No description provided for @readerGroupManagement.
  ///
  /// In en, this message translates to:
  /// **'Management'**
  String get readerGroupManagement;

  /// No description provided for @readerPercentRead.
  ///
  /// In en, this message translates to:
  /// **'{percent}% read'**
  String readerPercentRead(Object percent);

  /// No description provided for @readerSectionNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'{section} not yet available'**
  String readerSectionNotAvailable(Object section);

  /// No description provided for @readerSectionNotAvailableHint.
  ///
  /// In en, this message translates to:
  /// **'This entry has been reserved and will be connected to an independent content page later.'**
  String get readerSectionNotAvailableHint;

  /// No description provided for @readerNoBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get readerNoBookmarks;

  /// No description provided for @readerNoBookmarksHint.
  ///
  /// In en, this message translates to:
  /// **'Add bookmarks while reading to quickly jump back here later.'**
  String get readerNoBookmarksHint;

  /// No description provided for @readerEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'No content here yet'**
  String get readerEmptyHint;

  /// No description provided for @readerEmptyHintDesc.
  ///
  /// In en, this message translates to:
  /// **'Supports EPUB, TXT, CBZ, ZIP, and PDF. Imported books appear on the bookshelf automatically.'**
  String get readerEmptyHintDesc;

  /// No description provided for @readerImportBooks.
  ///
  /// In en, this message translates to:
  /// **'Import books'**
  String get readerImportBooks;

  /// No description provided for @readerHighlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get readerHighlight;

  /// No description provided for @readerHighlightColor.
  ///
  /// In en, this message translates to:
  /// **'Highlight color'**
  String get readerHighlightColor;

  /// No description provided for @readerHighlightColorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow highlight'**
  String get readerHighlightColorYellow;

  /// No description provided for @readerHighlightColorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green highlight'**
  String get readerHighlightColorGreen;

  /// No description provided for @readerHighlightColorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue highlight'**
  String get readerHighlightColorBlue;

  /// No description provided for @readerHighlightColorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink highlight'**
  String get readerHighlightColorPink;

  /// No description provided for @readerHighlightColorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple highlight'**
  String get readerHighlightColorPurple;

  /// No description provided for @readerAnnotationStyleHighlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get readerAnnotationStyleHighlight;

  /// No description provided for @readerAnnotationStyleUnderline.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get readerAnnotationStyleUnderline;

  /// No description provided for @readerAnnotationStyleWavy.
  ///
  /// In en, this message translates to:
  /// **'Wavy'**
  String get readerAnnotationStyleWavy;

  /// No description provided for @readerInlineNotesToggle.
  ///
  /// In en, this message translates to:
  /// **'Margin notes'**
  String get readerInlineNotesToggle;

  /// No description provided for @readerInlineNotesToggleEnableTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show margin notes & note cues'**
  String get readerInlineNotesToggleEnableTooltip;

  /// No description provided for @readerInlineNotesToggleDisableTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide margin notes & note cues'**
  String get readerInlineNotesToggleDisableTooltip;

  /// No description provided for @readerInlineAnnotationOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get readerInlineAnnotationOff;

  /// No description provided for @readerInlineAnnotationMargin.
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get readerInlineAnnotationMargin;

  /// No description provided for @readerInlineAnnotationInterlinear.
  ///
  /// In en, this message translates to:
  /// **'Interlinear'**
  String get readerInlineAnnotationInterlinear;

  /// No description provided for @readerInlineAnnotationOverflowCount.
  ///
  /// In en, this message translates to:
  /// **'+{count} more notes'**
  String readerInlineAnnotationOverflowCount(int count);

  /// No description provided for @readerHighlightColorGray.
  ///
  /// In en, this message translates to:
  /// **'Gray highlight'**
  String get readerHighlightColorGray;

  /// No description provided for @readerAnnotate.
  ///
  /// In en, this message translates to:
  /// **'Annotate'**
  String get readerAnnotate;

  /// No description provided for @readerRemoveHighlight.
  ///
  /// In en, this message translates to:
  /// **'Remove highlight'**
  String get readerRemoveHighlight;

  /// No description provided for @readerRemoveAnnotation.
  ///
  /// In en, this message translates to:
  /// **'Remove annotation'**
  String get readerRemoveAnnotation;

  /// No description provided for @readerCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get readerCopy;

  /// No description provided for @readerAnnotations.
  ///
  /// In en, this message translates to:
  /// **'Annotations'**
  String get readerAnnotations;

  /// No description provided for @readerAnnotationCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No annotations} other{{count} annotations}}'**
  String readerAnnotationCount(int count);

  /// No description provided for @readerNoAnnotations.
  ///
  /// In en, this message translates to:
  /// **'No annotations yet'**
  String get readerNoAnnotations;

  /// No description provided for @readerEditAnnotation.
  ///
  /// In en, this message translates to:
  /// **'Edit annotation'**
  String get readerEditAnnotation;

  /// No description provided for @readerDeleteAnnotation.
  ///
  /// In en, this message translates to:
  /// **'Delete annotation'**
  String get readerDeleteAnnotation;

  /// No description provided for @readerAnnotationDeleted.
  ///
  /// In en, this message translates to:
  /// **'Annotation deleted'**
  String get readerAnnotationDeleted;

  /// No description provided for @readerUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get readerUndo;

  /// No description provided for @readerDeleteAnnotationNoteConfirm.
  ///
  /// In en, this message translates to:
  /// **'This annotation contains a note. Delete it?'**
  String get readerDeleteAnnotationNoteConfirm;

  /// No description provided for @readerSearchAnnotations.
  ///
  /// In en, this message translates to:
  /// **'Search annotations'**
  String get readerSearchAnnotations;

  /// No description provided for @readerSearchAnnotationsHint.
  ///
  /// In en, this message translates to:
  /// **'Search annotations...'**
  String get readerSearchAnnotationsHint;

  /// No description provided for @readerThisChapter.
  ///
  /// In en, this message translates to:
  /// **'This chapter'**
  String get readerThisChapter;

  /// No description provided for @readerAllChapters.
  ///
  /// In en, this message translates to:
  /// **'All chapters'**
  String get readerAllChapters;

  /// No description provided for @readerPageTransition.
  ///
  /// In en, this message translates to:
  /// **'Page Transition'**
  String get readerPageTransition;

  /// No description provided for @readerTransitionSlide.
  ///
  /// In en, this message translates to:
  /// **'Slide'**
  String get readerTransitionSlide;

  /// No description provided for @readerTransitionCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get readerTransitionCover;

  /// No description provided for @readerTransitionFade.
  ///
  /// In en, this message translates to:
  /// **'Fade'**
  String get readerTransitionFade;

  /// No description provided for @readerTransitionScroll.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get readerTransitionScroll;

  /// No description provided for @videoSectionMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get videoSectionMovies;

  /// No description provided for @videoSectionTvShows.
  ///
  /// In en, this message translates to:
  /// **'TV Shows'**
  String get videoSectionTvShows;

  /// No description provided for @videoSectionAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get videoSectionAnime;

  /// No description provided for @videoSectionCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get videoSectionCollections;

  /// No description provided for @videoSectionRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get videoSectionRecent;

  /// No description provided for @videoSectionForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get videoSectionForYou;

  /// No description provided for @videoSectionFilms.
  ///
  /// In en, this message translates to:
  /// **'Films'**
  String get videoSectionFilms;

  /// No description provided for @videoSectionSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get videoSectionSeries;

  /// No description provided for @videoMobileSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get videoMobileSortRecent;

  /// No description provided for @videoToggleOrientation.
  ///
  /// In en, this message translates to:
  /// **'Rotate screen'**
  String get videoToggleOrientation;

  /// No description provided for @videoMobileStatusFilter.
  ///
  /// In en, this message translates to:
  /// **'Status filter'**
  String get videoMobileStatusFilter;

  /// No description provided for @videoHostedFilmsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'RECENTLY ADDED'**
  String get videoHostedFilmsEyebrow;

  /// No description provided for @videoHostedContinueEyebrow.
  ///
  /// In en, this message translates to:
  /// **'PICK UP WHERE YOU LEFT OFF'**
  String get videoHostedContinueEyebrow;

  /// No description provided for @videoHeroMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String videoHeroMinutesLeft(Object minutes);

  /// No description provided for @videoHeroResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get videoHeroResume;

  /// No description provided for @videoHeroInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get videoHeroInfo;

  /// No description provided for @videoSectionContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get videoSectionContinueWatching;

  /// No description provided for @videoSectionFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get videoSectionFavorites;

  /// No description provided for @videoSectionHistory.
  ///
  /// In en, this message translates to:
  /// **'Watch History'**
  String get videoSectionHistory;

  /// No description provided for @videoSeriesFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get videoSeriesFeatured;

  /// No description provided for @videoSectionMetadataManagement.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get videoSectionMetadataManagement;

  /// No description provided for @videoSectionLibraryScan.
  ///
  /// In en, this message translates to:
  /// **'Media Library Management'**
  String get videoSectionLibraryScan;

  /// No description provided for @videoSidebarGroupLibrary.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get videoSidebarGroupLibrary;

  /// No description provided for @videoSidebarGroupMine.
  ///
  /// In en, this message translates to:
  /// **'My Media'**
  String get videoSidebarGroupMine;

  /// No description provided for @videoSidebarGroupManagement.
  ///
  /// In en, this message translates to:
  /// **'Management Tools'**
  String get videoSidebarGroupManagement;

  /// No description provided for @videoRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get videoRefreshTooltip;

  /// No description provided for @videoBackToPortal.
  ///
  /// In en, this message translates to:
  /// **'Portal home'**
  String get videoBackToPortal;

  /// No description provided for @videoBackToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Back to library'**
  String get videoBackToLibrary;

  /// No description provided for @videoSearchMovies.
  ///
  /// In en, this message translates to:
  /// **'Search Movies'**
  String get videoSearchMovies;

  /// No description provided for @videoSearchMovieHint.
  ///
  /// In en, this message translates to:
  /// **'Enter movie name...'**
  String get videoSearchMovieHint;

  /// No description provided for @videoCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get videoCancel;

  /// No description provided for @videoSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get videoSearch;

  /// No description provided for @videoManageAdminOnly.
  ///
  /// In en, this message translates to:
  /// **'Management tools visible to admins only'**
  String get videoManageAdminOnly;

  /// No description provided for @videoBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get videoBrowse;

  /// No description provided for @videoMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get videoMore;

  /// No description provided for @videoClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get videoClose;

  /// No description provided for @videoSearchLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Search movie library...'**
  String get videoSearchLibraryHint;

  /// No description provided for @videoMovieLibrary.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get videoMovieLibrary;

  /// No description provided for @videoMovieLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse movies, TV series, and anime with filters and categories.'**
  String get videoMovieLibrarySubtitle;

  /// No description provided for @videoAnimeLibrary.
  ///
  /// In en, this message translates to:
  /// **'Anime Library'**
  String get videoAnimeLibrary;

  /// No description provided for @videoAnimeLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Japanese anime organized by series, click to view details, season/episode list and direct playback.'**
  String get videoAnimeLibrarySubtitle;

  /// No description provided for @videoRecentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Content added in the last 30 days is shown here.'**
  String get videoRecentSubtitle;

  /// No description provided for @videoFavoritesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Movies and TV shows starred by the current user are shown here.'**
  String get videoFavoritesSubtitle;

  /// No description provided for @videoSeasonProgress.
  ///
  /// In en, this message translates to:
  /// **'Season {season} - {current}/{total} episodes'**
  String videoSeasonProgress(Object season, Object current, Object total);

  /// No description provided for @videoDefaultVersion.
  ///
  /// In en, this message translates to:
  /// **'Default Version'**
  String get videoDefaultVersion;

  /// No description provided for @videoSelectVersion.
  ///
  /// In en, this message translates to:
  /// **'Select Version'**
  String get videoSelectVersion;

  /// No description provided for @videoPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get videoPlay;

  /// No description provided for @videoFavorited.
  ///
  /// In en, this message translates to:
  /// **'Favorited'**
  String get videoFavorited;

  /// No description provided for @videoFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get videoFavorite;

  /// No description provided for @videoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get videoSubtitle;

  /// No description provided for @videoAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get videoAudio;

  /// No description provided for @videoItemPermanentlyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Media item and source file permanently deleted'**
  String get videoItemPermanentlyDeleted;

  /// No description provided for @videoMetadataStatusComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete info'**
  String get videoMetadataStatusComplete;

  /// No description provided for @videoMetadataStatusNeedsWork.
  ///
  /// In en, this message translates to:
  /// **'Needs organizing'**
  String get videoMetadataStatusNeedsWork;

  /// No description provided for @videoMetadataStatusIssue.
  ///
  /// In en, this message translates to:
  /// **'Has issues'**
  String get videoMetadataStatusIssue;

  /// No description provided for @videoDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get videoDelete;

  /// No description provided for @videoDeleteItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete media item?'**
  String get videoDeleteItemTitle;

  /// No description provided for @videoDeleteItemMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" and its source file will be permanently deleted. This cannot be undone.'**
  String videoDeleteItemMessage(Object title);

  /// No description provided for @videoSubtitleManagement.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Management'**
  String get videoSubtitleManagement;

  /// No description provided for @videoNoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'No subtitles available'**
  String get videoNoSubtitles;

  /// No description provided for @videoSubtitleLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load subtitle info'**
  String get videoSubtitleLoadFailed;

  /// No description provided for @videoSubtitleDisplayFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load subtitles'**
  String get videoSubtitleDisplayFailed;

  /// No description provided for @videoUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get videoUploading;

  /// No description provided for @videoUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload Subtitle File'**
  String get videoUploadSubtitle;

  /// No description provided for @videoSubtitleUploaded.
  ///
  /// In en, this message translates to:
  /// **'Subtitle uploaded successfully'**
  String get videoSubtitleUploaded;

  /// No description provided for @videoDeleteSubtitleTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Subtitle?'**
  String get videoDeleteSubtitleTitle;

  /// No description provided for @videoDeleteSubtitleMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete subtitle \"{label}\"?'**
  String videoDeleteSubtitleMessage(Object label);

  /// No description provided for @videoSubtitleDeleted.
  ///
  /// In en, this message translates to:
  /// **'Subtitle deleted'**
  String get videoSubtitleDeleted;

  /// No description provided for @videoSubtitleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Language'**
  String get videoSubtitleLanguage;

  /// No description provided for @videoSubtitleLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. chi, eng, jpn'**
  String get videoSubtitleLanguageHint;

  /// No description provided for @videoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get videoConfirm;

  /// No description provided for @videoEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded'**
  String get videoEmbedded;

  /// No description provided for @videoExternal.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get videoExternal;

  /// No description provided for @videoDeleteSubtitleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete subtitle'**
  String get videoDeleteSubtitleTooltip;

  /// No description provided for @videoAudioManagement.
  ///
  /// In en, this message translates to:
  /// **'Audio Management'**
  String get videoAudioManagement;

  /// No description provided for @videoOriginalAudio.
  ///
  /// In en, this message translates to:
  /// **'Original Audio'**
  String get videoOriginalAudio;

  /// No description provided for @videoUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get videoUnknown;

  /// No description provided for @videoCompatibleAudioCache.
  ///
  /// In en, this message translates to:
  /// **'Compatible Audio Cache'**
  String get videoCompatibleAudioCache;

  /// No description provided for @videoNotExtracted.
  ///
  /// In en, this message translates to:
  /// **'Not extracted'**
  String get videoNotExtracted;

  /// No description provided for @videoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load failed'**
  String get videoLoadFailed;

  /// No description provided for @videoAudioIncompatibleNotice.
  ///
  /// In en, this message translates to:
  /// **'Current audio codec {codec} is incompatible with web browsers. After extracting compatible audio, the web player will use cached audio.'**
  String videoAudioIncompatibleNotice(Object codec);

  /// No description provided for @videoCompatibleAudioReady.
  ///
  /// In en, this message translates to:
  /// **'Compatible audio ready'**
  String get videoCompatibleAudioReady;

  /// No description provided for @videoExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting...'**
  String get videoExtracting;

  /// No description provided for @videoExtractCompatibleAudio.
  ///
  /// In en, this message translates to:
  /// **'Extract Compatible Audio'**
  String get videoExtractCompatibleAudio;

  /// No description provided for @videoAudioExtractCreated.
  ///
  /// In en, this message translates to:
  /// **'Audio extraction task created'**
  String get videoAudioExtractCreated;

  /// No description provided for @videoCached.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get videoCached;

  /// No description provided for @videoIncompatible.
  ///
  /// In en, this message translates to:
  /// **'Incompatible'**
  String get videoIncompatible;

  /// No description provided for @videoCompatible.
  ///
  /// In en, this message translates to:
  /// **'Compatible'**
  String get videoCompatible;

  /// No description provided for @videoCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get videoCast;

  /// No description provided for @videoCrew.
  ///
  /// In en, this message translates to:
  /// **'Crew'**
  String get videoCrew;

  /// No description provided for @videoMediaGallery.
  ///
  /// In en, this message translates to:
  /// **'Media Gallery'**
  String get videoMediaGallery;

  /// No description provided for @videoTrailer.
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get videoTrailer;

  /// No description provided for @videoTechnicalInfo.
  ///
  /// In en, this message translates to:
  /// **'Technical Info'**
  String get videoTechnicalInfo;

  /// No description provided for @videoScrapeStatus.
  ///
  /// In en, this message translates to:
  /// **'Scrape Status'**
  String get videoScrapeStatus;

  /// No description provided for @videoNfoExport.
  ///
  /// In en, this message translates to:
  /// **'NFO Export'**
  String get videoNfoExport;

  /// No description provided for @videoExported.
  ///
  /// In en, this message translates to:
  /// **'Exported'**
  String get videoExported;

  /// No description provided for @videoNotExported.
  ///
  /// In en, this message translates to:
  /// **'Not exported'**
  String get videoNotExported;

  /// No description provided for @videoDetecting.
  ///
  /// In en, this message translates to:
  /// **'Detecting...'**
  String get videoDetecting;

  /// No description provided for @videoContainerFormat.
  ///
  /// In en, this message translates to:
  /// **'Container Format'**
  String get videoContainerFormat;

  /// No description provided for @videoDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get videoDuration;

  /// No description provided for @videoType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get videoType;

  /// No description provided for @videoMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get videoMatched;

  /// No description provided for @videoPendingScrape.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get videoPendingScrape;

  /// No description provided for @videoSectionMovieAdmin.
  ///
  /// In en, this message translates to:
  /// **'Movie management'**
  String get videoSectionMovieAdmin;

  /// No description provided for @videoMovieAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage metadata, scraping and transcoding for your library.'**
  String get videoMovieAdminSubtitle;

  /// No description provided for @videoMovieAdminEmpty.
  ///
  /// In en, this message translates to:
  /// **'No movies match the current filters.'**
  String get videoMovieAdminEmpty;

  /// No description provided for @videoAdminLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more ({loaded} / {total})'**
  String videoAdminLoadMore(Object loaded, Object total);

  /// No description provided for @videoLibraryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get videoLibraryFilterAll;

  /// No description provided for @videoPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get videoPreviousPage;

  /// No description provided for @videoNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get videoNextPage;

  /// No description provided for @videoTaskProgressDialog.
  ///
  /// In en, this message translates to:
  /// **'Task progress'**
  String get videoTaskProgressDialog;

  /// No description provided for @videoSnackViewProgress.
  ///
  /// In en, this message translates to:
  /// **'View progress'**
  String get videoSnackViewProgress;

  /// No description provided for @videoAdminLibrarySources.
  ///
  /// In en, this message translates to:
  /// **'Library sources'**
  String get videoAdminLibrarySources;

  /// No description provided for @videoSeriesEpisodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count} episodes'**
  String videoSeriesEpisodeCount(Object count);

  /// No description provided for @videoMatchFailed.
  ///
  /// In en, this message translates to:
  /// **'Match Failed'**
  String get videoMatchFailed;

  /// No description provided for @videoManualEdit.
  ///
  /// In en, this message translates to:
  /// **'Manual Edit'**
  String get videoManualEdit;

  /// No description provided for @videoOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get videoOverview;

  /// No description provided for @videoCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get videoCollapse;

  /// No description provided for @videoExpandAll.
  ///
  /// In en, this message translates to:
  /// **'Expand All'**
  String get videoExpandAll;

  /// No description provided for @videoRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Recommendations'**
  String get videoRecommendations;

  /// No description provided for @videoWatchRecord.
  ///
  /// In en, this message translates to:
  /// **'Watch Record'**
  String get videoWatchRecord;

  /// No description provided for @videoWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get videoWatched;

  /// No description provided for @videoWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get videoWatching;

  /// No description provided for @videoNoWatchRecord.
  ///
  /// In en, this message translates to:
  /// **'No watch record'**
  String get videoNoWatchRecord;

  /// No description provided for @videoLastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last played: {time}'**
  String videoLastPlayed(Object time);

  /// No description provided for @videoJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get videoJustNow;

  /// No description provided for @videoMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String videoMinutesAgo(Object n);

  /// No description provided for @videoHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} hr ago'**
  String videoHoursAgo(Object n);

  /// No description provided for @videoDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} days ago'**
  String videoDaysAgo(Object n);

  /// No description provided for @videoHighRated.
  ///
  /// In en, this message translates to:
  /// **'Top Rated'**
  String get videoHighRated;

  /// No description provided for @videoNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest Releases'**
  String get videoNewest;

  /// No description provided for @videoViewMore.
  ///
  /// In en, this message translates to:
  /// **'View More'**
  String get videoViewMore;

  /// No description provided for @videoContinueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows unfinished movies and TV shows, click card to resume playback.'**
  String get videoContinueSubtitle;

  /// No description provided for @videoNoContinueRecord.
  ///
  /// In en, this message translates to:
  /// **'No continue watching records.'**
  String get videoNoContinueRecord;

  /// No description provided for @videoCollectionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Supports user-defined or auto-generated collections, such as movie universes, director filmographies and family collections.'**
  String get videoCollectionsSubtitle;

  /// No description provided for @videoCollectionItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String videoCollectionItemCount(Object count);

  /// No description provided for @videoNewCollection.
  ///
  /// In en, this message translates to:
  /// **'New Collection'**
  String get videoNewCollection;

  /// No description provided for @videoAllMedia.
  ///
  /// In en, this message translates to:
  /// **'All Media'**
  String get videoAllMedia;

  /// No description provided for @videoCustomCollection.
  ///
  /// In en, this message translates to:
  /// **'Custom Collection'**
  String get videoCustomCollection;

  /// No description provided for @videoCollectionName.
  ///
  /// In en, this message translates to:
  /// **'Collection Name'**
  String get videoCollectionName;

  /// No description provided for @videoDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get videoDescription;

  /// No description provided for @videoCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get videoCreate;

  /// No description provided for @videoCollectionNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Collection name cannot be empty'**
  String get videoCollectionNameEmpty;

  /// No description provided for @videoCollectionCreated.
  ///
  /// In en, this message translates to:
  /// **'Collection created'**
  String get videoCollectionCreated;

  /// No description provided for @videoCollectionEmpty.
  ///
  /// In en, this message translates to:
  /// **'Collection is empty'**
  String get videoCollectionEmpty;

  /// No description provided for @videoCollectionAddMovies.
  ///
  /// In en, this message translates to:
  /// **'Add Movies'**
  String get videoCollectionAddMovies;

  /// No description provided for @videoCollectionPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Movies'**
  String get videoCollectionPickerTitle;

  /// No description provided for @videoCollectionPickerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles'**
  String get videoCollectionPickerSearchHint;

  /// No description provided for @videoCollectionAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already in collection'**
  String get videoCollectionAlreadyAdded;

  /// No description provided for @videoCollectionPickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching movies'**
  String get videoCollectionPickerEmpty;

  /// No description provided for @videoLoadFailedWith.
  ///
  /// In en, this message translates to:
  /// **'Load failed: {error}'**
  String videoLoadFailedWith(Object error);

  /// No description provided for @videoRequestTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out, please try again later'**
  String get videoRequestTimeout;

  /// No description provided for @videoConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to backend, please confirm the service is running'**
  String get videoConnectionError;

  /// No description provided for @videoOperationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Operation cancelled'**
  String get videoOperationCancelled;

  /// No description provided for @videoServerError.
  ///
  /// In en, this message translates to:
  /// **'Server response error, please try again later'**
  String get videoServerError;

  /// No description provided for @videoCertificateError.
  ///
  /// In en, this message translates to:
  /// **'Certificate verification failed, please check service configuration'**
  String get videoCertificateError;

  /// No description provided for @videoRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed, please try again later'**
  String get videoRequestFailed;

  /// No description provided for @videoOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed, please try again later'**
  String get videoOperationFailed;

  /// No description provided for @videoProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get videoProcessing;

  /// No description provided for @videoHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Complete playback records.'**
  String get videoHistorySubtitle;

  /// No description provided for @videoClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear History'**
  String get videoClearHistory;

  /// No description provided for @videoRemoveHistoryEntry.
  ///
  /// In en, this message translates to:
  /// **'Remove from history'**
  String get videoRemoveHistoryEntry;

  /// No description provided for @videoNoWatchHistory.
  ///
  /// In en, this message translates to:
  /// **'No watch history.'**
  String get videoNoWatchHistory;

  /// No description provided for @videoMoreFilters.
  ///
  /// In en, this message translates to:
  /// **'More Filters'**
  String get videoMoreFilters;

  /// No description provided for @videoGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get videoGenre;

  /// No description provided for @videoYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get videoYear;

  /// No description provided for @videoRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get videoRating;

  /// No description provided for @videoContentRating.
  ///
  /// In en, this message translates to:
  /// **'Content rating'**
  String get videoContentRating;

  /// No description provided for @videoSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get videoSort;

  /// No description provided for @videoClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get videoClear;

  /// No description provided for @videoSortDateAdded.
  ///
  /// In en, this message translates to:
  /// **'Date Added'**
  String get videoSortDateAdded;

  /// No description provided for @videoSortReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release Date'**
  String get videoSortReleaseDate;

  /// No description provided for @videoSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get videoSortTitle;

  /// No description provided for @videoNoMediaItems.
  ///
  /// In en, this message translates to:
  /// **'No media items here yet.'**
  String get videoNoMediaItems;

  /// No description provided for @videoTaskSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Task Submitted'**
  String get videoTaskSubmitted;

  /// No description provided for @videoRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get videoRetry;

  /// No description provided for @videoSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting'**
  String get videoSubmitting;

  /// No description provided for @videoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get videoEdit;

  /// No description provided for @videoNfo.
  ///
  /// In en, this message translates to:
  /// **'NFO'**
  String get videoNfo;

  /// No description provided for @videoEpisodeStatus.
  ///
  /// In en, this message translates to:
  /// **'Series - {count} episodes - {status}'**
  String videoEpisodeStatus(Object count, Object status);

  /// No description provided for @videoParse.
  ///
  /// In en, this message translates to:
  /// **'Parse'**
  String get videoParse;

  /// No description provided for @videoTranscode.
  ///
  /// In en, this message translates to:
  /// **'Video Transcode'**
  String get videoTranscode;

  /// No description provided for @videoAudioExtract.
  ///
  /// In en, this message translates to:
  /// **'Audio Extract'**
  String get videoAudioExtract;

  /// No description provided for @videoNoTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks.'**
  String get videoNoTasks;

  /// No description provided for @videoMetadataScrape.
  ///
  /// In en, this message translates to:
  /// **'Metadata Scrape'**
  String get videoMetadataScrape;

  /// No description provided for @videoMediaScan.
  ///
  /// In en, this message translates to:
  /// **'Media Scan'**
  String get videoMediaScan;

  /// No description provided for @videoQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get videoQueued;

  /// No description provided for @videoRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get videoRunning;

  /// No description provided for @videoCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get videoCompleted;

  /// No description provided for @videoFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get videoFailed;

  /// No description provided for @videoCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get videoCancelled;

  /// No description provided for @videoDeadLetterQueue.
  ///
  /// In en, this message translates to:
  /// **'Dead Letter Queue'**
  String get videoDeadLetterQueue;

  /// No description provided for @videoIncrementalScan.
  ///
  /// In en, this message translates to:
  /// **'Incremental Scan'**
  String get videoIncrementalScan;

  /// No description provided for @videoScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get videoScanning;

  /// No description provided for @videoIncrementalScanComplete.
  ///
  /// In en, this message translates to:
  /// **'Incremental scan complete'**
  String get videoIncrementalScanComplete;

  /// No description provided for @videoFullScan.
  ///
  /// In en, this message translates to:
  /// **'Full Scan'**
  String get videoFullScan;

  /// No description provided for @videoFullScanComplete.
  ///
  /// In en, this message translates to:
  /// **'Full scan complete'**
  String get videoFullScanComplete;

  /// No description provided for @videoNfoPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'NFO - {title}'**
  String videoNfoPreviewTitle(Object title);

  /// No description provided for @videoSeriesLibrary.
  ///
  /// In en, this message translates to:
  /// **'Series Library'**
  String get videoSeriesLibrary;

  /// No description provided for @videoSeriesLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'TV series organized by series, click to view details, season/episode list and direct playback.'**
  String get videoSeriesLibrarySubtitle;

  /// No description provided for @videoNoSeries.
  ///
  /// In en, this message translates to:
  /// **'No series yet.'**
  String get videoNoSeries;

  /// No description provided for @videoNoSeasonInfo.
  ///
  /// In en, this message translates to:
  /// **'No season info'**
  String get videoNoSeasonInfo;

  /// No description provided for @videoEpisodeList.
  ///
  /// In en, this message translates to:
  /// **'Episode List'**
  String get videoEpisodeList;

  /// No description provided for @videoSeasonTab.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String videoSeasonTab(Object number);

  /// No description provided for @videoNoEpisodesInSeason.
  ///
  /// In en, this message translates to:
  /// **'No episodes in this season'**
  String get videoNoEpisodesInSeason;

  /// No description provided for @videoMediaCenter.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get videoMediaCenter;

  /// No description provided for @videoSeasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String videoSeasonLabel(Object number);

  /// No description provided for @videoEpisodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String videoEpisodeLabel(Object number);

  /// No description provided for @videoPreviousEpisode.
  ///
  /// In en, this message translates to:
  /// **'Previous Episode'**
  String get videoPreviousEpisode;

  /// No description provided for @videoNextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Next Episode'**
  String get videoNextEpisode;

  /// No description provided for @videoTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title cannot be empty'**
  String get videoTitleRequired;

  /// No description provided for @videoMetadataSaved.
  ///
  /// In en, this message translates to:
  /// **'Metadata saved'**
  String get videoMetadataSaved;

  /// No description provided for @videoEditMetadataDesc.
  ///
  /// In en, this message translates to:
  /// **'Edit title, overview, poster and backdrop for display. Saving will lock to manual metadata.'**
  String get videoEditMetadataDesc;

  /// No description provided for @videoCoverAssets.
  ///
  /// In en, this message translates to:
  /// **'Cover Assets'**
  String get videoCoverAssets;

  /// No description provided for @videoPosterFileId.
  ///
  /// In en, this message translates to:
  /// **'Poster File ID'**
  String get videoPosterFileId;

  /// No description provided for @videoBackdropFileId.
  ///
  /// In en, this message translates to:
  /// **'Backdrop File ID'**
  String get videoBackdropFileId;

  /// No description provided for @videoCoverIdHint.
  ///
  /// In en, this message translates to:
  /// **'Use file node ID to bind poster and backdrop; saving will immediately update Media Library display resources.'**
  String get videoCoverIdHint;

  /// No description provided for @videoBrandVersion.
  ///
  /// In en, this message translates to:
  /// **'Media Library v1.0'**
  String get videoBrandVersion;

  /// No description provided for @videoMetadataStatus.
  ///
  /// In en, this message translates to:
  /// **'Metadata Status'**
  String get videoMetadataStatus;

  /// No description provided for @videoManualLock.
  ///
  /// In en, this message translates to:
  /// **'Manual Lock'**
  String get videoManualLock;

  /// No description provided for @videoPendingRecognition.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get videoPendingRecognition;

  /// No description provided for @videoRecognitionFailed.
  ///
  /// In en, this message translates to:
  /// **'Recognition Failed'**
  String get videoRecognitionFailed;

  /// No description provided for @videoOriginalTitle.
  ///
  /// In en, this message translates to:
  /// **'Original Title'**
  String get videoOriginalTitle;

  /// No description provided for @videoReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release Date'**
  String get videoReleaseDate;

  /// No description provided for @videoRuntimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'Runtime (minutes)'**
  String get videoRuntimeMinutes;

  /// No description provided for @videoOverviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get videoOverviewLabel;

  /// No description provided for @videoSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get videoSaveChanges;

  /// No description provided for @videoBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Backdrop'**
  String get videoBackdrop;

  /// No description provided for @videoFillScreen.
  ///
  /// In en, this message translates to:
  /// **'Fill Screen'**
  String get videoFillScreen;

  /// No description provided for @videoOriginalAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Original Aspect Ratio'**
  String get videoOriginalAspectRatio;

  /// No description provided for @videoCompatibleAudioNotice.
  ///
  /// In en, this message translates to:
  /// **'Using compatible audio stream. Tap the audio button at the bottom to switch audio source.'**
  String get videoCompatibleAudioNotice;

  /// No description provided for @videoGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get videoGotIt;

  /// No description provided for @videoSubtitleTrack.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Track'**
  String get videoSubtitleTrack;

  /// No description provided for @videoNoSubtitlesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No subtitles available for this video'**
  String get videoNoSubtitlesAvailable;

  /// No description provided for @videoDisableSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Disable Subtitles'**
  String get videoDisableSubtitles;

  /// No description provided for @videoAudioTrack.
  ///
  /// In en, this message translates to:
  /// **'Audio Track'**
  String get videoAudioTrack;

  /// No description provided for @videoCompatibleAudioAac.
  ///
  /// In en, this message translates to:
  /// **'Compatible Audio (AAC Cache)'**
  String get videoCompatibleAudioAac;

  /// No description provided for @videoCompatibleAudioDesc.
  ///
  /// In en, this message translates to:
  /// **'Pre-processed AAC audio stream, compatible with all web browsers'**
  String get videoCompatibleAudioDesc;

  /// No description provided for @videoOriginalAudioLabel.
  ///
  /// In en, this message translates to:
  /// **'Original Audio ({codec})'**
  String videoOriginalAudioLabel(Object codec);

  /// No description provided for @videoOriginalAudioDesc.
  ///
  /// In en, this message translates to:
  /// **'Real-time transcoded original audio, may require more processing time'**
  String get videoOriginalAudioDesc;

  /// No description provided for @videoPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get videoPlaybackSpeed;

  /// No description provided for @videoAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Aspect Ratio'**
  String get videoAspectRatio;

  /// No description provided for @videoPlaybackSettings.
  ///
  /// In en, this message translates to:
  /// **'Playback Settings'**
  String get videoPlaybackSettings;

  /// No description provided for @videoSubtitlesEnabled.
  ///
  /// In en, this message translates to:
  /// **'Subtitles Enabled'**
  String get videoSubtitlesEnabled;

  /// No description provided for @videoSubtitlesOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get videoSubtitlesOff;

  /// No description provided for @videoSubtitlesOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get videoSubtitlesOn;

  /// No description provided for @videoPlaybackInfo.
  ///
  /// In en, this message translates to:
  /// **'Playback Info'**
  String get videoPlaybackInfo;

  /// No description provided for @videoInfoMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get videoInfoMode;

  /// No description provided for @videoInfoContainer.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get videoInfoContainer;

  /// No description provided for @videoInfoVideoCodec.
  ///
  /// In en, this message translates to:
  /// **'Video Codec'**
  String get videoInfoVideoCodec;

  /// No description provided for @videoInfoAudioCodec.
  ///
  /// In en, this message translates to:
  /// **'Audio Codec'**
  String get videoInfoAudioCodec;

  /// No description provided for @videoInfoAudioSource.
  ///
  /// In en, this message translates to:
  /// **'Audio Source'**
  String get videoInfoAudioSource;

  /// No description provided for @videoInfoSubtitleCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String videoInfoSubtitleCount(Object count);

  /// No description provided for @videoInfoVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get videoInfoVolume;

  /// No description provided for @videoBackToDetail.
  ///
  /// In en, this message translates to:
  /// **'Back to Detail'**
  String get videoBackToDetail;

  /// No description provided for @videoStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Current video is {container}/{video}/{audio}, browser does not support direct playback, streaming via server transcoding. Seek precision is limited, use desktop client for precise seeking.'**
  String videoStatusSubtitle(Object container, Object video, Object audio);

  /// No description provided for @videoLastPlayedTime.
  ///
  /// In en, this message translates to:
  /// **'Last played: {time}'**
  String videoLastPlayedTime(Object time);

  /// No description provided for @photosLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get photosLoading;

  /// No description provided for @photoThumbnailLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading thumbnail'**
  String get photoThumbnailLoading;

  /// No description provided for @photosTaskFailed.
  ///
  /// In en, this message translates to:
  /// **'Task failed'**
  String get photosTaskFailed;

  /// No description provided for @photosTaskStatusRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to refresh task status. Retrying automatically'**
  String get photosTaskStatusRefreshFailed;

  /// No description provided for @photosProcessedItems.
  ///
  /// In en, this message translates to:
  /// **'{count} items completed'**
  String photosProcessedItems(Object count);

  /// No description provided for @photosHostedToolbarCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosHostedToolbarCount(Object count);

  /// No description provided for @photosHostedRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get photosHostedRecentTitle;

  /// No description provided for @photosHostedAlbumsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'MADE BY YOU'**
  String get photosHostedAlbumsEyebrow;

  /// No description provided for @photosHostedMomentsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK'**
  String get photosHostedMomentsEyebrow;

  /// No description provided for @photosHostedMomentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Moments worth keeping'**
  String get photosHostedMomentsTitle;

  /// No description provided for @photosDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get photosDone;

  /// No description provided for @photosRunInBackground.
  ///
  /// In en, this message translates to:
  /// **'Run in background'**
  String get photosRunInBackground;

  /// No description provided for @photosSlideshow3s.
  ///
  /// In en, this message translates to:
  /// **'3s'**
  String get photosSlideshow3s;

  /// No description provided for @photosSlideshow5s.
  ///
  /// In en, this message translates to:
  /// **'5s'**
  String get photosSlideshow5s;

  /// No description provided for @photosSlideshow10s.
  ///
  /// In en, this message translates to:
  /// **'10s'**
  String get photosSlideshow10s;

  /// No description provided for @photosTabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get photosTabHome;

  /// No description provided for @photosTabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get photosTabFavorites;

  /// No description provided for @photosTabTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get photosTabTimeline;

  /// No description provided for @photosTabAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get photosTabAlbums;

  /// No description provided for @photosTabGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get photosTabGroups;

  /// No description provided for @photosTabGraph.
  ///
  /// In en, this message translates to:
  /// **'Graph'**
  String get photosTabGraph;

  /// No description provided for @photosSurfaceLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get photosSurfaceLibrary;

  /// No description provided for @photosSurfaceExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get photosSurfaceExplore;

  /// No description provided for @photosGraphKindAlbum.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get photosGraphKindAlbum;

  /// No description provided for @photosGraphKindTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get photosGraphKindTime;

  /// No description provided for @photosGraphKindLocation.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get photosGraphKindLocation;

  /// No description provided for @photosGraphEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photo relationships are available yet.'**
  String get photosGraphEmpty;

  /// No description provided for @photosGraphViewPhoto.
  ///
  /// In en, this message translates to:
  /// **'View photo'**
  String get photosGraphViewPhoto;

  /// No description provided for @photosGraphPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosGraphPhotoCount(Object count);

  /// No description provided for @photosGroupByDate.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get photosGroupByDate;

  /// No description provided for @photosGroupByLocation.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get photosGroupByLocation;

  /// No description provided for @photosGroupByFormat.
  ///
  /// In en, this message translates to:
  /// **'Formats'**
  String get photosGroupByFormat;

  /// No description provided for @photosGroupByTag.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get photosGroupByTag;

  /// No description provided for @photosEditTypeRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get photosEditTypeRotate;

  /// No description provided for @photosEditTypeCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get photosEditTypeCrop;

  /// No description provided for @photosEditTypeBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get photosEditTypeBrightness;

  /// No description provided for @photosEditTypeContrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get photosEditTypeContrast;

  /// No description provided for @photosEditTypeFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get photosEditTypeFilter;

  /// No description provided for @photosImportCompletedNotVisible.
  ///
  /// In en, this message translates to:
  /// **'Import finished, but the photos are not visible in this list yet. Refresh later.'**
  String get photosImportCompletedNotVisible;

  /// No description provided for @photosImportStillProcessing.
  ///
  /// In en, this message translates to:
  /// **'Photo import is still processing. Refresh the page later.'**
  String get photosImportStillProcessing;

  /// No description provided for @photosImportBackendFailed.
  ///
  /// In en, this message translates to:
  /// **'Photo import failed in the background. Check the task center for details.'**
  String get photosImportBackendFailed;

  /// No description provided for @photosSharedPoweredBy.
  ///
  /// In en, this message translates to:
  /// **'Powered by OmniNest'**
  String get photosSharedPoweredBy;

  /// No description provided for @photosTabMemories.
  ///
  /// In en, this message translates to:
  /// **'Memories'**
  String get photosTabMemories;

  /// No description provided for @photosClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get photosClose;

  /// No description provided for @photosDeletePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently Delete Photo'**
  String get photosDeletePhotoTitle;

  /// No description provided for @photosDeletePhotoConfirm.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" and its source file will be permanently deleted. This cannot be undone.'**
  String photosDeletePhotoConfirm(Object title);

  /// No description provided for @photosCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get photosCancel;

  /// No description provided for @photosDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get photosDelete;

  /// No description provided for @photosDeletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete Permanently'**
  String get photosDeletePermanently;

  /// No description provided for @photosDeletedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted \"{title}\" and its source file'**
  String photosDeletedPhoto(Object title);

  /// No description provided for @photosDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed, please try again later'**
  String get photosDeleteFailed;

  /// No description provided for @photosDeleteAlbumTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Album'**
  String get photosDeleteAlbumTitle;

  /// No description provided for @photosDeleteAlbumConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete album \"{name}\"? Photos in the album will not be deleted.'**
  String photosDeleteAlbumConfirm(Object name);

  /// No description provided for @photosDeletedAlbum.
  ///
  /// In en, this message translates to:
  /// **'Deleted album \"{name}\"'**
  String photosDeletedAlbum(Object name);

  /// No description provided for @photosNewAlbum.
  ///
  /// In en, this message translates to:
  /// **'New Album'**
  String get photosNewAlbum;

  /// No description provided for @photosAlbumName.
  ///
  /// In en, this message translates to:
  /// **'Album Name'**
  String get photosAlbumName;

  /// No description provided for @photosAlbumNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Travel Photos'**
  String get photosAlbumNameHint;

  /// No description provided for @photosAlbumDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get photosAlbumDescription;

  /// No description provided for @photosAlbumDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Briefly describe this album'**
  String get photosAlbumDescriptionHint;

  /// No description provided for @photosAlbumCreated.
  ///
  /// In en, this message translates to:
  /// **'Album \"{name}\" created'**
  String photosAlbumCreated(Object name);

  /// No description provided for @photosCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Creation failed, please try again later'**
  String get photosCreateFailed;

  /// No description provided for @photosCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get photosCreate;

  /// No description provided for @photosBackToPortal.
  ///
  /// In en, this message translates to:
  /// **'Back to Portal'**
  String get photosBackToPortal;

  /// No description provided for @photosSearchPhotos.
  ///
  /// In en, this message translates to:
  /// **'Search Photos'**
  String get photosSearchPhotos;

  /// No description provided for @photosSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search photos...'**
  String get photosSearchHint;

  /// No description provided for @photosClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get photosClear;

  /// No description provided for @photosSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get photosSearch;

  /// No description provided for @photosAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get photosAll;

  /// No description provided for @photosNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite photos yet'**
  String get photosNoFavorites;

  /// No description provided for @photosNoFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the favorite button in photo details to add favorites.'**
  String get photosNoFavoritesHint;

  /// No description provided for @photosRecentPhotos.
  ///
  /// In en, this message translates to:
  /// **'Recent Photos'**
  String get photosRecentPhotos;

  /// No description provided for @photosNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos yet'**
  String get photosNoPhotos;

  /// No description provided for @photosNoPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'Photos will appear here automatically after uploading.'**
  String get photosNoPhotosHint;

  /// No description provided for @photosAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get photosAlbums;

  /// No description provided for @photosNoAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums yet'**
  String get photosNoAlbums;

  /// No description provided for @photosAlbumPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String photosAlbumPhotoCount(Object count);

  /// No description provided for @photosViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get photosViewAll;

  /// No description provided for @photosViewAllMonth.
  ///
  /// In en, this message translates to:
  /// **'View all {count}'**
  String photosViewAllMonth(Object count);

  /// No description provided for @photosLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more ({loaded} / {total} loaded)'**
  String photosLoadMore(Object loaded, Object total);

  /// No description provided for @photosSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String photosSelectedCount(Object count);

  /// No description provided for @photosTag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get photosTag;

  /// No description provided for @photosMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get photosMove;

  /// No description provided for @photosExportZip.
  ///
  /// In en, this message translates to:
  /// **'Export ZIP'**
  String get photosExportZip;

  /// No description provided for @photosUpdateDate.
  ///
  /// In en, this message translates to:
  /// **'Update date taken'**
  String get photosUpdateDate;

  /// No description provided for @photosSaveZip.
  ///
  /// In en, this message translates to:
  /// **'Save ZIP'**
  String get photosSaveZip;

  /// No description provided for @photosDownloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Download handed off to the browser'**
  String get photosDownloadStarted;

  /// No description provided for @photosArchiveSaved.
  ///
  /// In en, this message translates to:
  /// **'ZIP saved to {path}'**
  String photosArchiveSaved(Object path);

  /// No description provided for @photosArchiveDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'ZIP download failed. Choose the same path to resume.'**
  String get photosArchiveDownloadFailed;

  /// No description provided for @photosDownloadPhoto.
  ///
  /// In en, this message translates to:
  /// **'Download original'**
  String get photosDownloadPhoto;

  /// No description provided for @photosDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed, please try again later'**
  String get photosDownloadFailed;

  /// No description provided for @photosDownloadSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to {path}'**
  String photosDownloadSaved(Object path);

  /// No description provided for @photosExportShared.
  ///
  /// In en, this message translates to:
  /// **'System share opened — save to Photos or another app'**
  String get photosExportShared;

  /// No description provided for @photosDownloadSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Original file is unavailable for download'**
  String get photosDownloadSourceUnavailable;

  /// No description provided for @photosSlideshowBadge.
  ///
  /// In en, this message translates to:
  /// **'Slideshow · {current} / {total}'**
  String photosSlideshowBadge(int current, int total);

  /// No description provided for @photosBatchAddTag.
  ///
  /// In en, this message translates to:
  /// **'Batch Add Tags'**
  String get photosBatchAddTag;

  /// No description provided for @photosTagName.
  ///
  /// In en, this message translates to:
  /// **'Tag Name'**
  String get photosTagName;

  /// No description provided for @photosTagNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Travel'**
  String get photosTagNameHint;

  /// No description provided for @photosAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get photosAdd;

  /// No description provided for @photosTaskCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Task creation failed'**
  String get photosTaskCreateFailed;

  /// No description provided for @photosSelectPhotos.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get photosSelectPhotos;

  /// No description provided for @photosMomentsSection.
  ///
  /// In en, this message translates to:
  /// **'Moments worth keeping'**
  String get photosMomentsSection;

  /// No description provided for @photosSelectAlbum.
  ///
  /// In en, this message translates to:
  /// **'Select Album'**
  String get photosSelectAlbum;

  /// No description provided for @photosBatchDelete.
  ///
  /// In en, this message translates to:
  /// **'Batch Delete'**
  String get photosBatchDelete;

  /// No description provided for @photosBatchDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'The selected {count} photos and their source files will be permanently deleted. This cannot be undone.'**
  String photosBatchDeleteConfirm(Object count);

  /// No description provided for @photosBatchDeleted.
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted {count} photos and their source files'**
  String photosBatchDeleted(Object count);

  /// No description provided for @photosDeselect.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get photosDeselect;

  /// No description provided for @photosNoTimelineData.
  ///
  /// In en, this message translates to:
  /// **'No timeline data'**
  String get photosNoTimelineData;

  /// No description provided for @photosNoTimelineHint.
  ///
  /// In en, this message translates to:
  /// **'Photos need capture time info to display timeline'**
  String get photosNoTimelineHint;

  /// No description provided for @photosYear.
  ///
  /// In en, this message translates to:
  /// **'{year}'**
  String photosYear(Object year);

  /// No description provided for @photosOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed, please try again later'**
  String get photosOperationFailed;

  /// No description provided for @photosImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Image load failed'**
  String get photosImageLoadFailed;

  /// No description provided for @photosBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get photosBack;

  /// No description provided for @photosUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get photosUnfavorite;

  /// No description provided for @photosFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get photosFavorite;

  /// No description provided for @photosHideInfo.
  ///
  /// In en, this message translates to:
  /// **'Hide Info'**
  String get photosHideInfo;

  /// No description provided for @photosShowInfo.
  ///
  /// In en, this message translates to:
  /// **'Show Info'**
  String get photosShowInfo;

  /// No description provided for @photosEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get photosEdit;

  /// No description provided for @photosSlideshow.
  ///
  /// In en, this message translates to:
  /// **'Slideshow'**
  String get photosSlideshow;

  /// No description provided for @photosSlideshowUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No consecutive photos to play here'**
  String get photosSlideshowUnavailable;

  /// No description provided for @photosAddToAlbum.
  ///
  /// In en, this message translates to:
  /// **'Add to Album'**
  String get photosAddToAlbum;

  /// No description provided for @photosPhotoInfo.
  ///
  /// In en, this message translates to:
  /// **'Photo Info'**
  String get photosPhotoInfo;

  /// No description provided for @photosBasicInfo.
  ///
  /// In en, this message translates to:
  /// **'Basic Info'**
  String get photosBasicInfo;

  /// No description provided for @photosFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get photosFormat;

  /// No description provided for @photosFileSize.
  ///
  /// In en, this message translates to:
  /// **'File Size'**
  String get photosFileSize;

  /// No description provided for @photosResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get photosResolution;

  /// No description provided for @photosDateTaken.
  ///
  /// In en, this message translates to:
  /// **'Date Taken'**
  String get photosDateTaken;

  /// No description provided for @photosCameraInfo.
  ///
  /// In en, this message translates to:
  /// **'Camera Info'**
  String get photosCameraInfo;

  /// No description provided for @photosBrand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get photosBrand;

  /// No description provided for @photosModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get photosModel;

  /// No description provided for @photosLens.
  ///
  /// In en, this message translates to:
  /// **'Lens'**
  String get photosLens;

  /// No description provided for @photosAperture.
  ///
  /// In en, this message translates to:
  /// **'Aperture'**
  String get photosAperture;

  /// No description provided for @photosShutterSpeed.
  ///
  /// In en, this message translates to:
  /// **'Shutter Speed'**
  String get photosShutterSpeed;

  /// No description provided for @photosFocalLength.
  ///
  /// In en, this message translates to:
  /// **'Focal Length'**
  String get photosFocalLength;

  /// No description provided for @photosShootingParams.
  ///
  /// In en, this message translates to:
  /// **'Shooting Parameters'**
  String get photosShootingParams;

  /// No description provided for @photosFlash.
  ///
  /// In en, this message translates to:
  /// **'Flash'**
  String get photosFlash;

  /// No description provided for @photosWhiteBalance.
  ///
  /// In en, this message translates to:
  /// **'White Balance'**
  String get photosWhiteBalance;

  /// No description provided for @photosMeteringMode.
  ///
  /// In en, this message translates to:
  /// **'Metering Mode'**
  String get photosMeteringMode;

  /// No description provided for @photosLocationInfo.
  ///
  /// In en, this message translates to:
  /// **'Location Info'**
  String get photosLocationInfo;

  /// No description provided for @photosPlace.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get photosPlace;

  /// No description provided for @photosCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Coordinates'**
  String get photosCoordinates;

  /// No description provided for @photosAIRecognition.
  ///
  /// In en, this message translates to:
  /// **'Image Analysis'**
  String get photosAIRecognition;

  /// No description provided for @photosAnalysisSubject.
  ///
  /// In en, this message translates to:
  /// **'Subjects'**
  String get photosAnalysisSubject;

  /// No description provided for @photosAnalysisScene.
  ///
  /// In en, this message translates to:
  /// **'Scenes'**
  String get photosAnalysisScene;

  /// No description provided for @photosAnalysisStyle.
  ///
  /// In en, this message translates to:
  /// **'Styles'**
  String get photosAnalysisStyle;

  /// No description provided for @photosOcrText.
  ///
  /// In en, this message translates to:
  /// **'Text in Image (OCR)'**
  String get photosOcrText;

  /// No description provided for @photosCopyOcrText.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get photosCopyOcrText;

  /// No description provided for @photosOcrTextCopied.
  ///
  /// In en, this message translates to:
  /// **'Text copied'**
  String get photosOcrTextCopied;

  /// No description provided for @photosAiCategoryPerson.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get photosAiCategoryPerson;

  /// No description provided for @photosAiCategoryCat.
  ///
  /// In en, this message translates to:
  /// **'Cats'**
  String get photosAiCategoryCat;

  /// No description provided for @photosAiCategoryDog.
  ///
  /// In en, this message translates to:
  /// **'Dogs'**
  String get photosAiCategoryDog;

  /// No description provided for @photosAiCategoryAnimal.
  ///
  /// In en, this message translates to:
  /// **'Animals'**
  String get photosAiCategoryAnimal;

  /// No description provided for @photosAiCategoryNature.
  ///
  /// In en, this message translates to:
  /// **'Nature'**
  String get photosAiCategoryNature;

  /// No description provided for @photosAiCategoryArchitecture.
  ///
  /// In en, this message translates to:
  /// **'Architecture'**
  String get photosAiCategoryArchitecture;

  /// No description provided for @photosAiCategoryIndoor.
  ///
  /// In en, this message translates to:
  /// **'Indoor'**
  String get photosAiCategoryIndoor;

  /// No description provided for @photosAiCategoryFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get photosAiCategoryFood;

  /// No description provided for @photosAiCategoryVehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get photosAiCategoryVehicle;

  /// No description provided for @photosAiCategoryPlant.
  ///
  /// In en, this message translates to:
  /// **'Plants'**
  String get photosAiCategoryPlant;

  /// No description provided for @photosAiCategorySport.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get photosAiCategorySport;

  /// No description provided for @photosAiCategoryNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get photosAiCategoryNight;

  /// No description provided for @photosAiCategoryArt.
  ///
  /// In en, this message translates to:
  /// **'Art'**
  String get photosAiCategoryArt;

  /// No description provided for @photosAiCategoryDocument.
  ///
  /// In en, this message translates to:
  /// **'Documents and screens'**
  String get photosAiCategoryDocument;

  /// No description provided for @photosDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get photosDescription;

  /// No description provided for @photosDeleteTagFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete tag'**
  String get photosDeleteTagFailed;

  /// No description provided for @photosAddTag.
  ///
  /// In en, this message translates to:
  /// **'Add Tag'**
  String get photosAddTag;

  /// No description provided for @photosTagNameInput.
  ///
  /// In en, this message translates to:
  /// **'Enter tag name'**
  String get photosTagNameInput;

  /// No description provided for @photosAddTagFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add tag'**
  String get photosAddTagFailed;

  /// No description provided for @photosNoAlbumsCreateFirst.
  ///
  /// In en, this message translates to:
  /// **'No albums yet, please create one first'**
  String get photosNoAlbumsCreateFirst;

  /// No description provided for @photosAddedToAlbum.
  ///
  /// In en, this message translates to:
  /// **'Added to album'**
  String get photosAddedToAlbum;

  /// No description provided for @photosAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add, please try again later'**
  String get photosAddFailed;

  /// No description provided for @photosNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes made'**
  String get photosNoChanges;

  /// No description provided for @photosEditSaved.
  ///
  /// In en, this message translates to:
  /// **'Edit saved'**
  String get photosEditSaved;

  /// No description provided for @photosRevertOriginal.
  ///
  /// In en, this message translates to:
  /// **'Revert to original'**
  String get photosRevertOriginal;

  /// No description provided for @photosRevertOriginalTitle.
  ///
  /// In en, this message translates to:
  /// **'Revert to the original photo?'**
  String get photosRevertOriginalTitle;

  /// No description provided for @photosRevertOriginalBody.
  ///
  /// In en, this message translates to:
  /// **'This clears the current edit. You can still reapply edits from version history.'**
  String get photosRevertOriginalBody;

  /// No description provided for @photosRevertOriginalDone.
  ///
  /// In en, this message translates to:
  /// **'Original photo restored'**
  String get photosRevertOriginalDone;

  /// No description provided for @photosSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed, please try again later'**
  String get photosSaveFailed;

  /// No description provided for @photosEditSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Original file is unavailable for editing'**
  String get photosEditSourceUnavailable;

  /// No description provided for @photosEditorCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get photosEditorCancel;

  /// No description provided for @photosEditorUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get photosEditorUndo;

  /// No description provided for @photosEditorRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get photosEditorRedo;

  /// No description provided for @photosEditorDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get photosEditorDone;

  /// No description provided for @photosEditorRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get photosEditorRemove;

  /// No description provided for @photosEditorBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get photosEditorBack;

  /// No description provided for @photosEditorMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get photosEditorMore;

  /// No description provided for @photosEditorDoneLoadingMsg.
  ///
  /// In en, this message translates to:
  /// **'Changes are being applied'**
  String get photosEditorDoneLoadingMsg;

  /// No description provided for @photosEditorImportStateHistoryMsg.
  ///
  /// In en, this message translates to:
  /// **'Initialize Editor'**
  String get photosEditorImportStateHistoryMsg;

  /// No description provided for @photosEditorLoadingDialogMsg.
  ///
  /// In en, this message translates to:
  /// **'Please wait...'**
  String get photosEditorLoadingDialogMsg;

  /// No description provided for @photosEditorCloseWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Close Image Editor?'**
  String get photosEditorCloseWarningTitle;

  /// No description provided for @photosEditorCloseWarningMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to close the Image Editor? Your changes will not be saved.'**
  String get photosEditorCloseWarningMessage;

  /// No description provided for @photosEditorCloseWarningConfirm.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get photosEditorCloseWarningConfirm;

  /// No description provided for @photosEditorPaintBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Paint'**
  String get photosEditorPaintBottomNav;

  /// No description provided for @photosEditorPaintMoveAndZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get photosEditorPaintMoveAndZoom;

  /// No description provided for @photosEditorPaintFreestyle.
  ///
  /// In en, this message translates to:
  /// **'Freestyle'**
  String get photosEditorPaintFreestyle;

  /// No description provided for @photosEditorPaintArrow.
  ///
  /// In en, this message translates to:
  /// **'Arrow'**
  String get photosEditorPaintArrow;

  /// No description provided for @photosEditorPaintLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get photosEditorPaintLine;

  /// No description provided for @photosEditorPaintRectangle.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get photosEditorPaintRectangle;

  /// No description provided for @photosEditorPaintCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get photosEditorPaintCircle;

  /// No description provided for @photosEditorPaintDashLine.
  ///
  /// In en, this message translates to:
  /// **'Dash line'**
  String get photosEditorPaintDashLine;

  /// No description provided for @photosEditorPaintDashDotLine.
  ///
  /// In en, this message translates to:
  /// **'Dash-dot line'**
  String get photosEditorPaintDashDotLine;

  /// No description provided for @photosEditorPaintHexagon.
  ///
  /// In en, this message translates to:
  /// **'Hexagon'**
  String get photosEditorPaintHexagon;

  /// No description provided for @photosEditorPaintPolygon.
  ///
  /// In en, this message translates to:
  /// **'Polygon'**
  String get photosEditorPaintPolygon;

  /// No description provided for @photosEditorPaintBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get photosEditorPaintBlur;

  /// No description provided for @photosEditorPaintPixelate.
  ///
  /// In en, this message translates to:
  /// **'Pixelate'**
  String get photosEditorPaintPixelate;

  /// No description provided for @photosEditorLineWidth.
  ///
  /// In en, this message translates to:
  /// **'Line width'**
  String get photosEditorLineWidth;

  /// No description provided for @photosEditorEraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get photosEditorEraser;

  /// No description provided for @photosEditorToggleFill.
  ///
  /// In en, this message translates to:
  /// **'Toggle fill'**
  String get photosEditorToggleFill;

  /// No description provided for @photosEditorChangeOpacity.
  ///
  /// In en, this message translates to:
  /// **'Change opacity'**
  String get photosEditorChangeOpacity;

  /// No description provided for @photosEditorOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get photosEditorOpacity;

  /// No description provided for @photosEditorColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get photosEditorColor;

  /// No description provided for @photosEditorStrokeWidth.
  ///
  /// In en, this message translates to:
  /// **'Stroke Width'**
  String get photosEditorStrokeWidth;

  /// No description provided for @photosEditorFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get photosEditorFill;

  /// No description provided for @photosEditorTextInputHint.
  ///
  /// In en, this message translates to:
  /// **'Enter text'**
  String get photosEditorTextInputHint;

  /// No description provided for @photosEditorTextBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get photosEditorTextBottomNav;

  /// No description provided for @photosEditorTextAlign.
  ///
  /// In en, this message translates to:
  /// **'Align text'**
  String get photosEditorTextAlign;

  /// No description provided for @photosEditorFontScale.
  ///
  /// In en, this message translates to:
  /// **'Font scale'**
  String get photosEditorFontScale;

  /// No description provided for @photosEditorTextBackgroundMode.
  ///
  /// In en, this message translates to:
  /// **'Background mode'**
  String get photosEditorTextBackgroundMode;

  /// No description provided for @photosEditorCropBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Crop/ Rotate'**
  String get photosEditorCropBottomNav;

  /// No description provided for @photosEditorCropRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get photosEditorCropRotate;

  /// No description provided for @photosEditorCropFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get photosEditorCropFlip;

  /// No description provided for @photosEditorCropTilt.
  ///
  /// In en, this message translates to:
  /// **'Tilt'**
  String get photosEditorCropTilt;

  /// No description provided for @photosEditorCropTiltHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get photosEditorCropTiltHorizontal;

  /// No description provided for @photosEditorCropTiltVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get photosEditorCropTiltVertical;

  /// No description provided for @photosEditorCropRatio.
  ///
  /// In en, this message translates to:
  /// **'Ratio'**
  String get photosEditorCropRatio;

  /// No description provided for @photosEditorCropReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get photosEditorCropReset;

  /// No description provided for @photosEditorRatioFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get photosEditorRatioFree;

  /// No description provided for @photosEditorRatioOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get photosEditorRatioOriginal;

  /// No description provided for @photosEditorTuneBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Tune'**
  String get photosEditorTuneBottomNav;

  /// No description provided for @photosEditorTuneBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get photosEditorTuneBrightness;

  /// No description provided for @photosEditorTuneContrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get photosEditorTuneContrast;

  /// No description provided for @photosEditorTuneSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get photosEditorTuneSaturation;

  /// No description provided for @photosEditorTuneExposure.
  ///
  /// In en, this message translates to:
  /// **'Exposure'**
  String get photosEditorTuneExposure;

  /// No description provided for @photosEditorTuneHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get photosEditorTuneHue;

  /// No description provided for @photosEditorTuneTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get photosEditorTuneTemperature;

  /// No description provided for @photosEditorTuneFade.
  ///
  /// In en, this message translates to:
  /// **'Fade'**
  String get photosEditorTuneFade;

  /// No description provided for @photosEditorTuneTint.
  ///
  /// In en, this message translates to:
  /// **'Tint'**
  String get photosEditorTuneTint;

  /// No description provided for @photosEditorFilterBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get photosEditorFilterBottomNav;

  /// No description provided for @photosEditorFilterNone.
  ///
  /// In en, this message translates to:
  /// **'No Filter'**
  String get photosEditorFilterNone;

  /// No description provided for @photosEditorBlurBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get photosEditorBlurBottomNav;

  /// No description provided for @photosEditorEmojiBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get photosEditorEmojiBottomNav;

  /// No description provided for @photosEditorEmojiSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get photosEditorEmojiSearch;

  /// No description provided for @photosEditorEmojiRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get photosEditorEmojiRecent;

  /// No description provided for @photosEditorEmojiSmileys.
  ///
  /// In en, this message translates to:
  /// **'Smileys & People'**
  String get photosEditorEmojiSmileys;

  /// No description provided for @photosEditorEmojiAnimals.
  ///
  /// In en, this message translates to:
  /// **'Animals & Nature'**
  String get photosEditorEmojiAnimals;

  /// No description provided for @photosEditorEmojiFood.
  ///
  /// In en, this message translates to:
  /// **'Food & Drink'**
  String get photosEditorEmojiFood;

  /// No description provided for @photosEditorEmojiActivities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get photosEditorEmojiActivities;

  /// No description provided for @photosEditorEmojiTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel & Places'**
  String get photosEditorEmojiTravel;

  /// No description provided for @photosEditorEmojiObjects.
  ///
  /// In en, this message translates to:
  /// **'Objects'**
  String get photosEditorEmojiObjects;

  /// No description provided for @photosEditorEmojiSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get photosEditorEmojiSymbols;

  /// No description provided for @photosEditorEmojiFlags.
  ///
  /// In en, this message translates to:
  /// **'Flags'**
  String get photosEditorEmojiFlags;

  /// No description provided for @photosEditorStickerBottomNav.
  ///
  /// In en, this message translates to:
  /// **'Stickers'**
  String get photosEditorStickerBottomNav;

  /// No description provided for @photosEditorLayerEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get photosEditorLayerEdit;

  /// No description provided for @photosEditorLayerRotateScale.
  ///
  /// In en, this message translates to:
  /// **'Rotate and Scale'**
  String get photosEditorLayerRotateScale;

  /// No description provided for @photosRolledBack.
  ///
  /// In en, this message translates to:
  /// **'Rolled back to specified version'**
  String get photosRolledBack;

  /// No description provided for @photosRollbackFailed.
  ///
  /// In en, this message translates to:
  /// **'Rollback failed'**
  String get photosRollbackFailed;

  /// No description provided for @photosEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit - {title}'**
  String photosEditTitle(Object title);

  /// No description provided for @photosVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version History'**
  String get photosVersionHistory;

  /// No description provided for @photosSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get photosSave;

  /// No description provided for @photosCropDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to select crop area'**
  String get photosCropDragHint;

  /// No description provided for @photosConfirmCrop.
  ///
  /// In en, this message translates to:
  /// **'Confirm Crop'**
  String get photosConfirmCrop;

  /// No description provided for @photosEditVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'Edit Version History'**
  String get photosEditVersionHistory;

  /// No description provided for @photosNoEditHistory.
  ///
  /// In en, this message translates to:
  /// **'No edit history'**
  String get photosNoEditHistory;

  /// No description provided for @photosRollback.
  ///
  /// In en, this message translates to:
  /// **'Rollback'**
  String get photosRollback;

  /// No description provided for @photosConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get photosConfirm;

  /// No description provided for @photosPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosPhotoCount(Object count);

  /// No description provided for @photosOpenPhotoPreview.
  ///
  /// In en, this message translates to:
  /// **'Open full-size preview'**
  String get photosOpenPhotoPreview;

  /// No description provided for @photosSharedAlbumAccessError.
  ///
  /// In en, this message translates to:
  /// **'Cannot access shared album: {error}'**
  String photosSharedAlbumAccessError(Object error);

  /// No description provided for @photosSharedAlbumLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load more photos: {message}'**
  String photosSharedAlbumLoadMoreFailed(Object message);

  /// No description provided for @photosSharedAlbumPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'This album requires password access'**
  String get photosSharedAlbumPasswordRequired;

  /// No description provided for @photosSharedAlbumPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter share password to view album content'**
  String get photosSharedAlbumPasswordHint;

  /// No description provided for @photosEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get photosEnterPassword;

  /// No description provided for @photosAccess.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get photosAccess;

  /// No description provided for @photosAlbumEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photos in this album'**
  String get photosAlbumEmpty;

  /// No description provided for @photosAlbumEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Pick photos from your library to add to this album.'**
  String get photosAlbumEmptyHint;

  /// No description provided for @photosAddPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get photosAddPhotos;

  /// No description provided for @photosPickerAddCount.
  ///
  /// In en, this message translates to:
  /// **'Add {count}'**
  String photosPickerAddCount(Object count);

  /// No description provided for @photosPickerAddSuccess.
  ///
  /// In en, this message translates to:
  /// **'Added {count} photos'**
  String photosPickerAddSuccess(Object count);

  /// No description provided for @photosPickerNoCandidates.
  ///
  /// In en, this message translates to:
  /// **'No photos available to add'**
  String get photosPickerNoCandidates;

  /// No description provided for @photosSharePhoto.
  ///
  /// In en, this message translates to:
  /// **'Share Photo'**
  String get photosSharePhoto;

  /// No description provided for @photosSharedItemPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'This share requires password access'**
  String get photosSharedItemPasswordRequired;

  /// No description provided for @photosLiveBadge.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get photosLiveBadge;

  /// No description provided for @photosLiveBadgeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Tap to play the motion photo, long-press the photo for a quick preview'**
  String get photosLiveBadgeTooltip;

  /// No description provided for @photosMotionPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to play motion video'**
  String get photosMotionPlayFailed;

  /// No description provided for @photosShareEyebrow.
  ///
  /// In en, this message translates to:
  /// **'SHARE'**
  String get photosShareEyebrow;

  /// No description provided for @photosShareLinkEyebrow.
  ///
  /// In en, this message translates to:
  /// **'LINK'**
  String get photosShareLinkEyebrow;

  /// No description provided for @photosShareCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get photosShareCopy;

  /// No description provided for @photosShareCopied.
  ///
  /// In en, this message translates to:
  /// **'✓ Copied'**
  String get photosShareCopied;

  /// No description provided for @photosShareToEyebrow.
  ///
  /// In en, this message translates to:
  /// **'SHARE TO'**
  String get photosShareToEyebrow;

  /// No description provided for @photosShareToMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get photosShareToMessages;

  /// No description provided for @photosShareToMail.
  ///
  /// In en, this message translates to:
  /// **'Mail'**
  String get photosShareToMail;

  /// No description provided for @photosShareToInstagram.
  ///
  /// In en, this message translates to:
  /// **'Instagram'**
  String get photosShareToInstagram;

  /// No description provided for @photosShareToWeChat.
  ///
  /// In en, this message translates to:
  /// **'WeChat'**
  String get photosShareToWeChat;

  /// No description provided for @photosShareToQr.
  ///
  /// In en, this message translates to:
  /// **'QR code'**
  String get photosShareToQr;

  /// No description provided for @photosShareWeChatCopiedFallback.
  ///
  /// In en, this message translates to:
  /// **'Link copied. Paste it into WeChat to send.'**
  String get photosShareWeChatCopiedFallback;

  /// No description provided for @photosShareOptionLocation.
  ///
  /// In en, this message translates to:
  /// **'Include location'**
  String get photosShareOptionLocation;

  /// No description provided for @photosShareOptionOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original quality'**
  String get photosShareOptionOriginal;

  /// No description provided for @photosShareOptionOriginalFull.
  ///
  /// In en, this message translates to:
  /// **'Full resolution'**
  String get photosShareOptionOriginalFull;

  /// No description provided for @photosShareLocationHidesOriginal.
  ///
  /// In en, this message translates to:
  /// **'To avoid EXIF location leaks, turning off location shares preview images only.'**
  String get photosShareLocationHidesOriginal;

  /// No description provided for @photosShareManage.
  ///
  /// In en, this message translates to:
  /// **'Manage existing links'**
  String get photosShareManage;

  /// No description provided for @photosShareDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get photosShareDone;

  /// No description provided for @photosShareSettingsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'LINK SETTINGS'**
  String get photosShareSettingsEyebrow;

  /// No description provided for @photosShareExpiryOption.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get photosShareExpiryOption;

  /// No description provided for @photosSharePasswordOption.
  ///
  /// In en, this message translates to:
  /// **'Password protection'**
  String get photosSharePasswordOption;

  /// No description provided for @photosSharePasswordNone.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get photosSharePasswordNone;

  /// No description provided for @photosSharePasswordOn.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get photosSharePasswordOn;

  /// No description provided for @photosShareCreatedHint.
  ///
  /// In en, this message translates to:
  /// **'Link created and copied to clipboard'**
  String get photosShareCreatedHint;

  /// No description provided for @photosShareAlbum.
  ///
  /// In en, this message translates to:
  /// **'Share Album'**
  String get photosShareAlbum;

  /// No description provided for @photosSharePassword.
  ///
  /// In en, this message translates to:
  /// **'Access Password (optional)'**
  String get photosSharePassword;

  /// No description provided for @photosSharePasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for no password'**
  String get photosSharePasswordHint;

  /// No description provided for @photosShareExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get photosShareExpiry;

  /// No description provided for @photosShareExpiry1d.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get photosShareExpiry1d;

  /// No description provided for @photosShareExpiry7d.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get photosShareExpiry7d;

  /// No description provided for @photosShareExpiry30d.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get photosShareExpiry30d;

  /// No description provided for @photosShareExpiryNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get photosShareExpiryNever;

  /// No description provided for @photosExistingShareLinks.
  ///
  /// In en, this message translates to:
  /// **'Existing Share Links'**
  String get photosExistingShareLinks;

  /// No description provided for @photosShareRevokeAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get photosShareRevokeAll;

  /// No description provided for @photosShareRevokeAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear share links'**
  String get photosShareRevokeAllConfirmTitle;

  /// No description provided for @photosShareRevokeAllConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This revokes every active share link for this item; links already sent stop working immediately.'**
  String get photosShareRevokeAllConfirmBody;

  /// No description provided for @photosShareRevokeAllDone.
  ///
  /// In en, this message translates to:
  /// **'Revoked {count} links'**
  String photosShareRevokeAllDone(Object count);

  /// No description provided for @photosShareAccessCount.
  ///
  /// In en, this message translates to:
  /// **'Accessed {count} times'**
  String photosShareAccessCount(Object count);

  /// No description provided for @photosShareLinkNoExpiry.
  ///
  /// In en, this message translates to:
  /// **'Never expires'**
  String get photosShareLinkNoExpiry;

  /// No description provided for @photosShareLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get photosShareLinkExpired;

  /// No description provided for @photosShareLinkExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String photosShareLinkExpiresOn(Object date);

  /// No description provided for @photosShareCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating'**
  String get photosShareCreating;

  /// No description provided for @photosCreateLink.
  ///
  /// In en, this message translates to:
  /// **'Create Link'**
  String get photosCreateLink;

  /// No description provided for @photosShareNoLinkYet.
  ///
  /// In en, this message translates to:
  /// **'No link yet'**
  String get photosShareNoLinkYet;

  /// No description provided for @photosShareOtherLinksHint.
  ///
  /// In en, this message translates to:
  /// **'{count} other links'**
  String photosShareOtherLinksHint(Object count);

  /// No description provided for @photosShareSummaryPassword.
  ///
  /// In en, this message translates to:
  /// **'Password set'**
  String get photosShareSummaryPassword;

  /// No description provided for @photosShareLinkCreated.
  ///
  /// In en, this message translates to:
  /// **'Share link created: {link}'**
  String photosShareLinkCreated(Object link);

  /// No description provided for @photosShareLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create share link'**
  String get photosShareLinkFailed;

  /// No description provided for @photosShareUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update share link'**
  String get photosShareUpdateFailed;

  /// No description provided for @photosRemoveFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'Remove from Album'**
  String get photosRemoveFromAlbum;

  /// No description provided for @photosRemoveFromAlbumConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove \"{title}\" from the album? The photo itself will not be deleted.'**
  String photosRemoveFromAlbumConfirm(Object title);

  /// No description provided for @photosRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get photosRemove;

  /// No description provided for @photosRemovedFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{title}\" from album'**
  String photosRemovedFromAlbum(Object title);

  /// No description provided for @photosAlbumPhotoCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosAlbumPhotoCountLabel(Object count);

  /// No description provided for @photosDeleteAlbumTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete Album'**
  String get photosDeleteAlbumTooltip;

  /// No description provided for @photosAllPhotos.
  ///
  /// In en, this message translates to:
  /// **'All Photos'**
  String get photosAllPhotos;

  /// No description provided for @photosNoGroupData.
  ///
  /// In en, this message translates to:
  /// **'No group data'**
  String get photosNoGroupData;

  /// No description provided for @photosBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get photosBrightness;

  /// No description provided for @photosContrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get photosContrast;

  /// No description provided for @photosCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get photosCrop;

  /// No description provided for @photosRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get photosRotate;

  /// No description provided for @photosFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get photosFilter;

  /// No description provided for @photosFilterOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get photosFilterOriginal;

  /// No description provided for @photosFilterGrayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get photosFilterGrayscale;

  /// No description provided for @photosFilterSepia.
  ///
  /// In en, this message translates to:
  /// **'Sepia'**
  String get photosFilterSepia;

  /// No description provided for @photosFilterBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get photosFilterBlur;

  /// No description provided for @photosFilterSharpen.
  ///
  /// In en, this message translates to:
  /// **'Sharpen'**
  String get photosFilterSharpen;

  /// No description provided for @musicDeckTitle.
  ///
  /// In en, this message translates to:
  /// **'Music Space'**
  String get musicDeckTitle;

  /// No description provided for @musicDeckHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get musicDeckHome;

  /// No description provided for @musicDeckLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get musicDeckLibrary;

  /// No description provided for @musicDeckPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get musicDeckPlaylists;

  /// No description provided for @musicDeckFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get musicDeckFavorites;

  /// No description provided for @musicMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get musicMute;

  /// No description provided for @musicUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get musicUnmute;

  /// No description provided for @musicDeckRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get musicDeckRecent;

  /// No description provided for @musicDeckLocalManagement.
  ///
  /// In en, this message translates to:
  /// **'Local resources'**
  String get musicDeckLocalManagement;

  /// No description provided for @musicDeckMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get musicDeckMore;

  /// No description provided for @musicDeckSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get musicDeckSources;

  /// No description provided for @musicDeckSourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get musicDeckSourceLocal;

  /// No description provided for @musicDeckSourceNetease.
  ///
  /// In en, this message translates to:
  /// **'NetEase'**
  String get musicDeckSourceNetease;

  /// No description provided for @musicDailyRecommendationSection.
  ///
  /// In en, this message translates to:
  /// **'Recommended today'**
  String get musicDailyRecommendationSection;

  /// No description provided for @musicDailyRecommendationTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily recommended tracks'**
  String get musicDailyRecommendationTitle;

  /// No description provided for @musicDailyRecommendationTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks · Updated daily'**
  String musicDailyRecommendationTrackCount(Object count);

  /// No description provided for @musicLibraryAlbumsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No albums yet'**
  String get musicLibraryAlbumsEmptyTitle;

  /// No description provided for @musicLibraryAlbumsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Albums will appear here after importing local music or connecting an online platform.'**
  String get musicLibraryAlbumsEmptyMessage;

  /// No description provided for @musicLibraryArtistsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No artists yet'**
  String get musicLibraryArtistsEmptyTitle;

  /// No description provided for @musicLibraryArtistsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Artists will appear here after importing local music or connecting an online platform.'**
  String get musicLibraryArtistsEmptyMessage;

  /// No description provided for @musicDailyRecommendationEmpty.
  ///
  /// In en, this message translates to:
  /// **'Today\'s recommendations are unavailable. Try again later.'**
  String get musicDailyRecommendationEmpty;

  /// No description provided for @musicDailyRecommendationLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load daily recommendations. Try again.'**
  String get musicDailyRecommendationLoadFailed;

  /// No description provided for @musicDeckAccounts.
  ///
  /// In en, this message translates to:
  /// **'Platform accounts'**
  String get musicDeckAccounts;

  /// No description provided for @musicDeckManageAccounts.
  ///
  /// In en, this message translates to:
  /// **'Manage platform accounts'**
  String get musicDeckManageAccounts;

  /// No description provided for @musicDeckManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get musicDeckManage;

  /// No description provided for @musicLocalManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage local metadata, covers, lyrics, and storage scans.'**
  String get musicLocalManagementSubtitle;

  /// No description provided for @musicStartScan.
  ///
  /// In en, this message translates to:
  /// **'Scan storage'**
  String get musicStartScan;

  /// No description provided for @musicCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get musicCreatePlaylist;

  /// No description provided for @musicPlaylistName.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get musicPlaylistName;

  /// No description provided for @musicPlaylistNameDuplicate.
  ///
  /// In en, this message translates to:
  /// **'A playlist with this name already exists.'**
  String get musicPlaylistNameDuplicate;

  /// No description provided for @musicPlaylistDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get musicPlaylistDescription;

  /// No description provided for @musicCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get musicCreate;

  /// No description provided for @musicEditPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Edit playlist'**
  String get musicEditPlaylist;

  /// No description provided for @musicDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get musicDeletePlaylist;

  /// No description provided for @musicDeleteLocalTrack.
  ///
  /// In en, this message translates to:
  /// **'Delete local track'**
  String get musicDeleteLocalTrack;

  /// No description provided for @musicDeleteLocalTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete local track?'**
  String get musicDeleteLocalTrackTitle;

  /// No description provided for @musicDeleteLocalTrackMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" and its source file will be permanently deleted. This cannot be undone.'**
  String musicDeleteLocalTrackMessage(Object title);

  /// No description provided for @musicDeleteLocalTrackSuccess.
  ///
  /// In en, this message translates to:
  /// **'Local track permanently deleted'**
  String get musicDeleteLocalTrackSuccess;

  /// No description provided for @musicDeleteLocalTrackFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed. Please try again later.'**
  String get musicDeleteLocalTrackFailed;

  /// No description provided for @musicRemoveFromPlaylistSuccess.
  ///
  /// In en, this message translates to:
  /// **'Removed from playlist'**
  String get musicRemoveFromPlaylistSuccess;

  /// No description provided for @musicRemoveFromPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove, please retry later'**
  String get musicRemoveFromPlaylistFailed;

  /// No description provided for @musicDeletePlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this playlist?'**
  String get musicDeletePlaylistTitle;

  /// No description provided for @musicDeletePlaylistMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? Songs in the playlist will not be deleted.'**
  String musicDeletePlaylistMessage(Object name);

  /// No description provided for @musicPlaylistCoverPick.
  ///
  /// In en, this message translates to:
  /// **'Choose cover'**
  String get musicPlaylistCoverPick;

  /// No description provided for @musicPlaylistCoverChange.
  ///
  /// In en, this message translates to:
  /// **'Change cover'**
  String get musicPlaylistCoverChange;

  /// No description provided for @musicPlaylistCoverHint.
  ///
  /// In en, this message translates to:
  /// **'Uses the first song cover when no image is selected'**
  String get musicPlaylistCoverHint;

  /// No description provided for @musicPlaylistCoverTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Cover image must be 8 MB or smaller'**
  String get musicPlaylistCoverTooLarge;

  /// No description provided for @musicPlaylistSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save playlist: {error}'**
  String musicPlaylistSaveFailed(Object error);

  /// No description provided for @musicPlaylistDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete playlist: {error}'**
  String musicPlaylistDeleteFailed(Object error);

  /// No description provided for @musicDeckConnectedSources.
  ///
  /// In en, this message translates to:
  /// **'Connected sources'**
  String get musicDeckConnectedSources;

  /// No description provided for @musicDeckSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Enter at least two characters to filter by song, artist, or album'**
  String get musicDeckSearchPrompt;

  /// No description provided for @musicDeckNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching songs'**
  String get musicDeckNoSearchResults;

  /// No description provided for @musicDeckSelectTrack.
  ///
  /// In en, this message translates to:
  /// **'Select a song to start listening'**
  String get musicDeckSelectTrack;

  /// No description provided for @musicDeckPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get musicDeckPrevious;

  /// No description provided for @musicDeckNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get musicDeckNext;

  /// No description provided for @musicDeckNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get musicDeckNowPlaying;

  /// No description provided for @musicDeckLibraryReady.
  ///
  /// In en, this message translates to:
  /// **'Library ready'**
  String get musicDeckLibraryReady;

  /// No description provided for @musicDeckLibrarySummary.
  ///
  /// In en, this message translates to:
  /// **'{trackCount} songs · {albumCount} albums'**
  String musicDeckLibrarySummary(Object trackCount, Object albumCount);

  /// No description provided for @musicDeckTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String musicDeckTrackCount(Object count);

  /// No description provided for @musicDeckContinueListening.
  ///
  /// In en, this message translates to:
  /// **'Continue listening'**
  String get musicDeckContinueListening;

  /// No description provided for @musicDeckYourCollections.
  ///
  /// In en, this message translates to:
  /// **'Your playlists'**
  String get musicDeckYourCollections;

  /// No description provided for @musicDeckRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Recently played content will appear here after you play a song.'**
  String get musicDeckRecentEmpty;

  /// No description provided for @musicDeckPartialSourceFailure.
  ///
  /// In en, this message translates to:
  /// **'Some online sources are temporarily unavailable. Local music and other sources remain usable.'**
  String get musicDeckPartialSourceFailure;

  /// No description provided for @musicDeckLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse local music and known songs from your connected accounts.'**
  String get musicDeckLibrarySubtitle;

  /// No description provided for @musicDeckPlaylistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local and connected-platform playlists share one organized space.'**
  String get musicDeckPlaylistsSubtitle;

  /// No description provided for @musicDeckFavoritesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local favorites and liked songs from connected platforms.'**
  String get musicDeckFavoritesSubtitle;

  /// No description provided for @musicDeckRecentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Continue with recently accessed local content.'**
  String get musicDeckRecentSubtitle;

  /// No description provided for @musicDeckLocalPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Local playlist'**
  String get musicDeckLocalPlaylist;

  /// No description provided for @musicDeckRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get musicDeckRetry;

  /// No description provided for @musicNavSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get musicNavSongs;

  /// No description provided for @musicNavAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get musicNavAlbums;

  /// No description provided for @musicNavArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get musicNavArtists;

  /// No description provided for @musicNavPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get musicNavPlaylists;

  /// No description provided for @musicNavFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get musicNavFavorites;

  /// No description provided for @musicSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get musicSearch;

  /// No description provided for @musicSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Music'**
  String get musicSearchTitle;

  /// No description provided for @musicSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter song name, artist or album'**
  String get musicSearchHint;

  /// No description provided for @musicClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get musicClose;

  /// No description provided for @musicGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get musicGotIt;

  /// No description provided for @musicPlaybackError.
  ///
  /// In en, this message translates to:
  /// **'Audio playback failed, the codec may not be supported'**
  String get musicPlaybackError;

  /// No description provided for @musicCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get musicCancel;

  /// No description provided for @musicSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get musicSave;

  /// No description provided for @musicSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get musicSaving;

  /// No description provided for @musicEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get musicEdit;

  /// No description provided for @musicApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get musicApply;

  /// No description provided for @musicApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying'**
  String get musicApplying;

  /// No description provided for @musicNoLyrics.
  ///
  /// In en, this message translates to:
  /// **'No lyrics'**
  String get musicNoLyrics;

  /// No description provided for @musicNowPlayingArtwork.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get musicNowPlayingArtwork;

  /// No description provided for @musicNowPlayingLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get musicNowPlayingLyrics;

  /// No description provided for @musicNowPlayingAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get musicNowPlayingAbout;

  /// No description provided for @musicEditDetailsLyrics.
  ///
  /// In en, this message translates to:
  /// **'Edit details & lyrics'**
  String get musicEditDetailsLyrics;

  /// No description provided for @musicEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit Metadata'**
  String get musicEditMetadata;

  /// No description provided for @musicEditTrack.
  ///
  /// In en, this message translates to:
  /// **'Edit track'**
  String get musicEditTrack;

  /// No description provided for @musicMetadataEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get musicMetadataEyebrow;

  /// No description provided for @musicTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title cannot be empty'**
  String get musicTitleRequired;

  /// No description provided for @musicMetadataSaved.
  ///
  /// In en, this message translates to:
  /// **'Metadata saved'**
  String get musicMetadataSaved;

  /// No description provided for @musicMetadataRestored.
  ///
  /// In en, this message translates to:
  /// **'Original metadata restored'**
  String get musicMetadataRestored;

  /// No description provided for @musicRestoreOriginal.
  ///
  /// In en, this message translates to:
  /// **'Restore original'**
  String get musicRestoreOriginal;

  /// No description provided for @musicCoverUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTP or HTTPS image URL'**
  String get musicCoverUrlInvalid;

  /// No description provided for @musicMetadataScopeNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to this library only. The original file is never modified.'**
  String get musicMetadataScopeNote;

  /// No description provided for @musicSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String musicSaveFailed(Object error);

  /// No description provided for @musicFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get musicFieldTitle;

  /// No description provided for @musicFieldArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get musicFieldArtist;

  /// No description provided for @musicFieldAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get musicFieldAlbum;

  /// No description provided for @musicCoverImageUrl.
  ///
  /// In en, this message translates to:
  /// **'Cover image URL'**
  String get musicCoverImageUrl;

  /// No description provided for @musicFieldDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get musicFieldDuration;

  /// No description provided for @musicFieldFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get musicFieldFormat;

  /// No description provided for @musicFieldBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get musicFieldBitrate;

  /// No description provided for @musicFieldSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get musicFieldSampleRate;

  /// No description provided for @musicFieldFileSize.
  ///
  /// In en, this message translates to:
  /// **'File size'**
  String get musicFieldFileSize;

  /// No description provided for @musicFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get musicFieldGenre;

  /// No description provided for @musicCoverImage.
  ///
  /// In en, this message translates to:
  /// **'Cover Image'**
  String get musicCoverImage;

  /// No description provided for @musicCoverSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected: {name}'**
  String musicCoverSelected(Object name);

  /// No description provided for @musicCoverPick.
  ///
  /// In en, this message translates to:
  /// **'Select Cover Image'**
  String get musicCoverPick;

  /// No description provided for @musicCoverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove Cover'**
  String get musicCoverRemove;

  /// No description provided for @musicLyricsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear Lyrics'**
  String get musicLyricsClear;

  /// No description provided for @musicLyricsFile.
  ///
  /// In en, this message translates to:
  /// **'Lyrics File'**
  String get musicLyricsFile;

  /// No description provided for @musicLyricsPick.
  ///
  /// In en, this message translates to:
  /// **'Select Lyrics File (LRC / TXT / SRT / VTT)'**
  String get musicLyricsPick;

  /// No description provided for @musicLyricsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit lyrics'**
  String get musicLyricsSheetTitle;

  /// No description provided for @musicLyricsUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload lyrics file'**
  String get musicLyricsUpload;

  /// No description provided for @musicLyricsReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace lyrics file'**
  String get musicLyricsReplace;

  /// No description provided for @musicLyricsSupportHint.
  ///
  /// In en, this message translates to:
  /// **'Supports .lrc / .txt; timestamps are stripped'**
  String get musicLyricsSupportHint;

  /// No description provided for @musicLyricsPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get musicLyricsPreview;

  /// No description provided for @musicLyricsNoLinesFound.
  ///
  /// In en, this message translates to:
  /// **'No lyrics found in that file'**
  String get musicLyricsNoLinesFound;

  /// No description provided for @musicLyricsSaved.
  ///
  /// In en, this message translates to:
  /// **'Lyrics saved'**
  String get musicLyricsSaved;

  /// No description provided for @musicLyricsRemoved.
  ///
  /// In en, this message translates to:
  /// **'Lyrics removed'**
  String get musicLyricsRemoved;

  /// No description provided for @musicLyricsEditHint.
  ///
  /// In en, this message translates to:
  /// **'One line per row. Lines are spread evenly over the track.'**
  String get musicLyricsEditHint;

  /// No description provided for @musicLyricsLineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} lines'**
  String musicLyricsLineCount(Object count);

  /// No description provided for @musicLyricsEdited.
  ///
  /// In en, this message translates to:
  /// **'Unsaved lyrics edits'**
  String get musicLyricsEdited;

  /// No description provided for @musicCoverReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the selected cover image'**
  String get musicCoverReadFailed;

  /// No description provided for @musicLyricsTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Lyrics files must be 2 MB or smaller'**
  String get musicLyricsTooLarge;

  /// No description provided for @musicLyricsReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the selected lyrics file'**
  String get musicLyricsReadFailed;

  /// No description provided for @musicAddToPlaylistSuccess.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\"'**
  String musicAddToPlaylistSuccess(Object name);

  /// No description provided for @musicAddToPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add to playlist'**
  String get musicAddToPlaylistFailed;

  /// No description provided for @musicScrapeMatch.
  ///
  /// In en, this message translates to:
  /// **'Match Online'**
  String get musicScrapeMatch;

  /// No description provided for @musicScrapeCandidatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Match Results'**
  String get musicScrapeCandidatesTitle;

  /// No description provided for @musicScrapeNoCandidates.
  ///
  /// In en, this message translates to:
  /// **'No matching candidates found'**
  String get musicScrapeNoCandidates;

  /// No description provided for @musicScrapeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get musicScrapeApply;

  /// No description provided for @musicScrapeApplied.
  ///
  /// In en, this message translates to:
  /// **'Matched metadata applied'**
  String get musicScrapeApplied;

  /// No description provided for @musicScrapeLibrary.
  ///
  /// In en, this message translates to:
  /// **'Rescrape Library'**
  String get musicScrapeLibrary;

  /// No description provided for @musicScrapeLibraryConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescrape entire library?'**
  String get musicScrapeLibraryConfirmTitle;

  /// No description provided for @musicScrapeLibraryConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Every local track will be re-matched online, including already scraped ones. Continue?'**
  String get musicScrapeLibraryConfirmMessage;

  /// No description provided for @musicQualityHint.
  ///
  /// In en, this message translates to:
  /// **'Playback falls back automatically to tiers your connected platforms support'**
  String get musicQualityHint;

  /// No description provided for @musicQualityUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Not supported by connected platforms'**
  String get musicQualityUnsupported;

  /// No description provided for @musicQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback Quality'**
  String get musicQualityTitle;

  /// No description provided for @musicQualityJymaster.
  ///
  /// In en, this message translates to:
  /// **'Master'**
  String get musicQualityJymaster;

  /// No description provided for @musicQualityJyeffect.
  ///
  /// In en, this message translates to:
  /// **'HD Surround'**
  String get musicQualityJyeffect;

  /// No description provided for @musicQualitySky.
  ///
  /// In en, this message translates to:
  /// **'Immersive Surround'**
  String get musicQualitySky;

  /// No description provided for @musicQualityDolby.
  ///
  /// In en, this message translates to:
  /// **'Dolby Atmos'**
  String get musicQualityDolby;

  /// No description provided for @musicQualityHires.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res'**
  String get musicQualityHires;

  /// No description provided for @musicQualityLossless.
  ///
  /// In en, this message translates to:
  /// **'Lossless'**
  String get musicQualityLossless;

  /// No description provided for @musicQualityExhigh.
  ///
  /// In en, this message translates to:
  /// **'Very High'**
  String get musicQualityExhigh;

  /// No description provided for @musicQualityHigher.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get musicQualityHigher;

  /// No description provided for @musicQualityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get musicQualityStandard;

  /// No description provided for @musicPlatformLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Platform Accounts'**
  String get musicPlatformLoginTitle;

  /// No description provided for @musicPlatformNeteaseName.
  ///
  /// In en, this message translates to:
  /// **'Netease Cloud Music'**
  String get musicPlatformNeteaseName;

  /// No description provided for @musicPlatformNeteaseQrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code with the Netease Cloud Music app to log in'**
  String get musicPlatformNeteaseQrHint;

  /// No description provided for @musicPlatformQrGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating QR code...'**
  String get musicPlatformQrGenerating;

  /// No description provided for @musicPlatformQrPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing QR code…'**
  String get musicPlatformQrPreparing;

  /// No description provided for @musicPlatformQrAction.
  ///
  /// In en, this message translates to:
  /// **'Scan QR Login'**
  String get musicPlatformQrAction;

  /// No description provided for @musicPlatformAnonymousUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get musicPlatformAnonymousUser;

  /// No description provided for @musicPlatformVipBadge.
  ///
  /// In en, this message translates to:
  /// **'VIP'**
  String get musicPlatformVipBadge;

  /// No description provided for @musicPlatformUserId.
  ///
  /// In en, this message translates to:
  /// **'ID: {userId}'**
  String musicPlatformUserId(Object userId);

  /// No description provided for @musicPlatformLogout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get musicPlatformLogout;

  /// No description provided for @musicPlatformLogoutBusy.
  ///
  /// In en, this message translates to:
  /// **'Logging out…'**
  String get musicPlatformLogoutBusy;

  /// No description provided for @musicPlatformLogoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect this account?'**
  String get musicPlatformLogoutConfirmTitle;

  /// No description provided for @musicPlatformLogoutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The connection and its cached playlists will be removed, and tracks of this platform will be dropped from the play queue.'**
  String get musicPlatformLogoutConfirmMessage;

  /// No description provided for @musicPlatformLogoutSuccess.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get musicPlatformLogoutSuccess;

  /// No description provided for @musicPlatformLogoutQueuePurged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No queued tracks needed removal} other{{count} queued track(s) from this platform were removed}}'**
  String musicPlatformLogoutQueuePurged(num count);

  /// No description provided for @musicHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Play History'**
  String get musicHistoryTitle;

  /// No description provided for @musicHistoryTrackUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Track is no longer available in your library'**
  String get musicHistoryTrackUnavailable;

  /// No description provided for @musicHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No plays in the last 7 days'**
  String get musicHistoryEmpty;

  /// No description provided for @musicHistoryLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get musicHistoryLoadMore;

  /// No description provided for @musicHistoryToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get musicHistoryToday;

  /// No description provided for @musicHistoryYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get musicHistoryYesterday;

  /// No description provided for @musicHistoryViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get musicHistoryViewAll;

  /// No description provided for @musicLyricsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search Lyrics'**
  String get musicLyricsSearch;

  /// No description provided for @musicLyricsApply.
  ///
  /// In en, this message translates to:
  /// **'Apply Lyrics'**
  String get musicLyricsApply;

  /// No description provided for @musicLyricsNoResult.
  ///
  /// In en, this message translates to:
  /// **'No matching lyrics found'**
  String get musicLyricsNoResult;

  /// No description provided for @musicLyricsOnlineSource.
  ///
  /// In en, this message translates to:
  /// **'Online lyrics'**
  String get musicLyricsOnlineSource;

  /// No description provided for @musicLyricsExisting.
  ///
  /// In en, this message translates to:
  /// **'Existing lyrics (replaceable)'**
  String get musicLyricsExisting;

  /// No description provided for @musicLyricsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load lyrics'**
  String get musicLyricsLoadFailed;

  /// No description provided for @musicLyricsApplied.
  ///
  /// In en, this message translates to:
  /// **'Lyrics applied to \"{title}\"'**
  String musicLyricsApplied(Object title);

  /// No description provided for @musicScanConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Audio files in your music directories will be scanned into the library; existing files are skipped or updated.'**
  String get musicScanConfirmMessage;

  /// No description provided for @musicScanPollTimeout.
  ///
  /// In en, this message translates to:
  /// **'The job is still running in the background; progress display has stopped. Refresh later to check.'**
  String get musicScanPollTimeout;

  /// No description provided for @musicSelectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String musicSelectionCount(Object count);

  /// No description provided for @musicSelectionSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get musicSelectionSelectAll;

  /// No description provided for @musicSelectionExit.
  ///
  /// In en, this message translates to:
  /// **'Exit selection'**
  String get musicSelectionExit;

  /// No description provided for @musicBatchAddedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Added {count} tracks to \"{name}\"'**
  String musicBatchAddedToPlaylist(Object count, Object name);

  /// No description provided for @musicBatchPartial.
  ///
  /// In en, this message translates to:
  /// **'{success} succeeded, {failed} failed'**
  String musicBatchPartial(Object success, Object failed);

  /// No description provided for @musicBatchEnqueued.
  ///
  /// In en, this message translates to:
  /// **'Added {count} tracks to the play queue'**
  String musicBatchEnqueued(Object count);

  /// No description provided for @musicPlaybackSettings.
  ///
  /// In en, this message translates to:
  /// **'Playback Settings'**
  String get musicPlaybackSettings;

  /// No description provided for @musicNpSheetAppearanceHint.
  ///
  /// In en, this message translates to:
  /// **'Background and lyric style'**
  String get musicNpSheetAppearanceHint;

  /// No description provided for @musicNpSheetLyricsEditHint.
  ///
  /// In en, this message translates to:
  /// **'Type, paste or load an .lrc file'**
  String get musicNpSheetLyricsEditHint;

  /// No description provided for @musicNpSheetMetadataHint.
  ///
  /// In en, this message translates to:
  /// **'Title · artist · album · lyrics'**
  String get musicNpSheetMetadataHint;

  /// No description provided for @musicNpSheetPlaybackHint.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer · speed · quality'**
  String get musicNpSheetPlaybackHint;

  /// No description provided for @musicNpSheetQueueHint.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String musicNpSheetQueueHint(Object count);

  /// No description provided for @musicNpSheetFavoriteHint.
  ///
  /// In en, this message translates to:
  /// **'Add to your favorites'**
  String get musicNpSheetFavoriteHint;

  /// No description provided for @musicNpSheetShareHint.
  ///
  /// In en, this message translates to:
  /// **'Copy a link'**
  String get musicNpSheetShareHint;

  /// No description provided for @musicSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get musicSleepTimer;

  /// No description provided for @musicSleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String musicSleepMinutes(Object minutes);

  /// No description provided for @musicSleepAfterCurrentTrack.
  ///
  /// In en, this message translates to:
  /// **'After current track'**
  String get musicSleepAfterCurrentTrack;

  /// No description provided for @musicSleepOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off timer'**
  String get musicSleepOff;

  /// No description provided for @musicSleepRemaining.
  ///
  /// In en, this message translates to:
  /// **'Pausing in {minutes}:{seconds}'**
  String musicSleepRemaining(Object minutes, Object seconds);

  /// No description provided for @musicPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get musicPlaybackSpeed;

  /// No description provided for @musicSpeedApplyHint.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to the current track immediately'**
  String get musicSpeedApplyHint;

  /// No description provided for @musicNavGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get musicNavGenres;

  /// No description provided for @musicGenresEmpty.
  ///
  /// In en, this message translates to:
  /// **'No genre info on local tracks yet; add it in metadata editing'**
  String get musicGenresEmpty;

  /// No description provided for @musicGenresPickHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a genre to browse its tracks'**
  String get musicGenresPickHint;

  /// No description provided for @taskNotifyTitleCompleted.
  ///
  /// In en, this message translates to:
  /// **'Task Completed'**
  String get taskNotifyTitleCompleted;

  /// No description provided for @taskNotifyTitleFailed.
  ///
  /// In en, this message translates to:
  /// **'Task Failed'**
  String get taskNotifyTitleFailed;

  /// No description provided for @profileTaskSystemNotifications.
  ///
  /// In en, this message translates to:
  /// **'System Notifications'**
  String get profileTaskSystemNotifications;

  /// No description provided for @profileTaskSystemNotificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Send a system notification when tasks complete or fail'**
  String get profileTaskSystemNotificationsHint;

  /// No description provided for @settingsCheckUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for Updates'**
  String get settingsCheckUpdate;

  /// No description provided for @settingsCheckUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Check for updates failed: {error}'**
  String settingsCheckUpdateFailed(Object error);

  /// No description provided for @settingsAlreadyLatest.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version'**
  String get settingsAlreadyLatest;

  /// No description provided for @settingsNewVersionFound.
  ///
  /// In en, this message translates to:
  /// **'New version {version} available'**
  String settingsNewVersionFound(Object version);

  /// No description provided for @settingsOpenDownloadPage.
  ///
  /// In en, this message translates to:
  /// **'Open download page'**
  String get settingsOpenDownloadPage;

  /// No description provided for @filesOpRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh file list'**
  String get filesOpRefresh;

  /// No description provided for @filesOpSwitchSpace.
  ///
  /// In en, this message translates to:
  /// **'Switch space'**
  String get filesOpSwitchSpace;

  /// No description provided for @filesOpLoadRecent.
  ///
  /// In en, this message translates to:
  /// **'Load recent files'**
  String get filesOpLoadRecent;

  /// No description provided for @filesOpLoadFavorites.
  ///
  /// In en, this message translates to:
  /// **'Load favorite files'**
  String get filesOpLoadFavorites;

  /// No description provided for @filesOpLoadRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Load recycle bin'**
  String get filesOpLoadRecycleBin;

  /// No description provided for @filesOpLoadShared.
  ///
  /// In en, this message translates to:
  /// **'Load shared files'**
  String get filesOpLoadShared;

  /// No description provided for @filesOpLoadSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Load shared space'**
  String get filesOpLoadSharedSpace;

  /// No description provided for @filesOpOpenSharedFolder.
  ///
  /// In en, this message translates to:
  /// **'Open shared folder'**
  String get filesOpOpenSharedFolder;

  /// No description provided for @filesOpNavigateSharedUp.
  ///
  /// In en, this message translates to:
  /// **'Navigate up in shared space'**
  String get filesOpNavigateSharedUp;

  /// No description provided for @filesOpMoveToSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Move to shared space'**
  String get filesOpMoveToSharedSpace;

  /// No description provided for @filesOpMoveToPersonalSpace.
  ///
  /// In en, this message translates to:
  /// **'Move to personal space'**
  String get filesOpMoveToPersonalSpace;

  /// No description provided for @filesOpCreateSharedFolder.
  ///
  /// In en, this message translates to:
  /// **'Create shared folder'**
  String get filesOpCreateSharedFolder;

  /// No description provided for @filesOpDeleteSharedFile.
  ///
  /// In en, this message translates to:
  /// **'Delete shared file'**
  String get filesOpDeleteSharedFile;

  /// No description provided for @filesOpLoadMyShares.
  ///
  /// In en, this message translates to:
  /// **'Load my shares'**
  String get filesOpLoadMyShares;

  /// No description provided for @filesOpLoadShareLinks.
  ///
  /// In en, this message translates to:
  /// **'Load share links'**
  String get filesOpLoadShareLinks;

  /// No description provided for @filesOpLoadStorageStats.
  ///
  /// In en, this message translates to:
  /// **'Load storage stats'**
  String get filesOpLoadStorageStats;

  /// No description provided for @filesOpLoadUploadQueue.
  ///
  /// In en, this message translates to:
  /// **'Load upload queue'**
  String get filesOpLoadUploadQueue;

  /// No description provided for @filesOpLoadExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Load external storage'**
  String get filesOpLoadExternalStorage;

  /// No description provided for @filesOpOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get filesOpOpenFolder;

  /// No description provided for @filesOpNavigateToRoot.
  ///
  /// In en, this message translates to:
  /// **'Navigate to root'**
  String get filesOpNavigateToRoot;

  /// No description provided for @filesOpChangeDirectory.
  ///
  /// In en, this message translates to:
  /// **'Change directory'**
  String get filesOpChangeDirectory;

  /// No description provided for @filesOpFilterFileType.
  ///
  /// In en, this message translates to:
  /// **'Filter file type'**
  String get filesOpFilterFileType;

  /// No description provided for @filesOpCreateFolder.
  ///
  /// In en, this message translates to:
  /// **'Create folder'**
  String get filesOpCreateFolder;

  /// No description provided for @filesOpRename.
  ///
  /// In en, this message translates to:
  /// **'Rename file'**
  String get filesOpRename;

  /// No description provided for @filesOpCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy file'**
  String get filesOpCopy;

  /// No description provided for @filesOpMove.
  ///
  /// In en, this message translates to:
  /// **'Move file'**
  String get filesOpMove;

  /// No description provided for @filesOpMoveToRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Move to recycle bin'**
  String get filesOpMoveToRecycleBin;

  /// No description provided for @filesOpRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore file'**
  String get filesOpRestore;

  /// No description provided for @filesOpPurge.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get filesOpPurge;

  /// No description provided for @filesOpAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add favorite'**
  String get filesOpAddFavorite;

  /// No description provided for @filesOpRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove favorite'**
  String get filesOpRemoveFavorite;

  /// No description provided for @filesOpBatchMoveToRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Move selection to recycle bin'**
  String get filesOpBatchMoveToRecycleBin;

  /// No description provided for @filesOpBatchRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore selection'**
  String get filesOpBatchRestore;

  /// No description provided for @filesOpBatchPurge.
  ///
  /// In en, this message translates to:
  /// **'Delete selection permanently'**
  String get filesOpBatchPurge;

  /// No description provided for @filesOpBatchMove.
  ///
  /// In en, this message translates to:
  /// **'Move selection'**
  String get filesOpBatchMove;

  /// No description provided for @filesOpBatchAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add selection to favorites'**
  String get filesOpBatchAddFavorite;

  /// No description provided for @filesOpBatchRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove selection from favorites'**
  String get filesOpBatchRemoveFavorite;

  /// No description provided for @filesOpCreateShareLink.
  ///
  /// In en, this message translates to:
  /// **'Create share link'**
  String get filesOpCreateShareLink;

  /// No description provided for @filesOpRevokeShare.
  ///
  /// In en, this message translates to:
  /// **'Revoke share'**
  String get filesOpRevokeShare;

  /// No description provided for @filesOpUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload files'**
  String get filesOpUpload;

  /// No description provided for @filesOpResumeUpload.
  ///
  /// In en, this message translates to:
  /// **'Resume upload'**
  String get filesOpResumeUpload;

  /// No description provided for @filesOpDeleteUploadTask.
  ///
  /// In en, this message translates to:
  /// **'Delete upload task'**
  String get filesOpDeleteUploadTask;

  /// No description provided for @filesOpAddExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Add external storage'**
  String get filesOpAddExternalStorage;

  /// No description provided for @filesOpDisableExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Disable external storage'**
  String get filesOpDisableExternalStorage;

  /// No description provided for @filesOpDeleteMount.
  ///
  /// In en, this message translates to:
  /// **'Delete mount'**
  String get filesOpDeleteMount;

  /// No description provided for @filesOpUpdateExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Update external storage'**
  String get filesOpUpdateExternalStorage;

  /// No description provided for @filesOpBrowseRemoteDirectory.
  ///
  /// In en, this message translates to:
  /// **'Browse remote directory'**
  String get filesOpBrowseRemoteDirectory;

  /// No description provided for @filesOpOpenRemoteSubdirectory.
  ///
  /// In en, this message translates to:
  /// **'Open remote subdirectory'**
  String get filesOpOpenRemoteSubdirectory;

  /// No description provided for @filesOpMkdirExternalStorage.
  ///
  /// In en, this message translates to:
  /// **'Create remote folder'**
  String get filesOpMkdirExternalStorage;

  /// No description provided for @filesOpDeleteExternalFile.
  ///
  /// In en, this message translates to:
  /// **'Delete remote file'**
  String get filesOpDeleteExternalFile;

  /// No description provided for @filesOpRenameExternalFile.
  ///
  /// In en, this message translates to:
  /// **'Rename remote file'**
  String get filesOpRenameExternalFile;

  /// No description provided for @filesOpCreateImportTask.
  ///
  /// In en, this message translates to:
  /// **'Create import task'**
  String get filesOpCreateImportTask;

  /// No description provided for @filesOpLoadImportTasks.
  ///
  /// In en, this message translates to:
  /// **'Load import tasks'**
  String get filesOpLoadImportTasks;

  /// No description provided for @filesOpCancelImportTask.
  ///
  /// In en, this message translates to:
  /// **'Cancel import task'**
  String get filesOpCancelImportTask;

  /// No description provided for @filesOpDeleteImportTask.
  ///
  /// In en, this message translates to:
  /// **'Delete import task'**
  String get filesOpDeleteImportTask;

  /// No description provided for @filesOpImportMedia.
  ///
  /// In en, this message translates to:
  /// **'Import media'**
  String get filesOpImportMedia;

  /// No description provided for @filesOpDeleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get filesOpDeleteFile;

  /// No description provided for @musicQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Play Queue'**
  String get musicQueueTitle;

  /// No description provided for @musicQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Play queue is empty'**
  String get musicQueueEmpty;

  /// No description provided for @musicQueueSourceLibrary.
  ///
  /// In en, this message translates to:
  /// **'Local library'**
  String get musicQueueSourceLibrary;

  /// No description provided for @musicQueueClear.
  ///
  /// In en, this message translates to:
  /// **'Clear Queue'**
  String get musicQueueClear;

  /// No description provided for @musicPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get musicPlayNext;

  /// No description provided for @musicQueueReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder the queue'**
  String get musicQueueReorderHint;

  /// No description provided for @musicPlayNextAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to play queue'**
  String get musicPlayNextAdded;

  /// No description provided for @musicShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get musicShuffle;

  /// No description provided for @musicPlayModeSequential.
  ///
  /// In en, this message translates to:
  /// **'Sequential playback'**
  String get musicPlayModeSequential;

  /// No description provided for @musicRepeatAll.
  ///
  /// In en, this message translates to:
  /// **'Loop All'**
  String get musicRepeatAll;

  /// No description provided for @musicRepeatOne.
  ///
  /// In en, this message translates to:
  /// **'Loop Single'**
  String get musicRepeatOne;

  /// No description provided for @musicPlaylistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your local playlists.'**
  String get musicPlaylistsSubtitle;

  /// No description provided for @musicPlaylistsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Create playlists to manage them here.'**
  String get musicPlaylistsEmptyHint;

  /// No description provided for @musicOpenPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Open Playlist'**
  String get musicOpenPlaylist;

  /// No description provided for @musicPlaylistEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add songs from the song list to see them here.'**
  String get musicPlaylistEmptyHint;

  /// No description provided for @musicAlbumNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks in this album.'**
  String get musicAlbumNoTracks;

  /// No description provided for @musicArtistNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks for this artist.'**
  String get musicArtistNoTracks;

  /// No description provided for @musicRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from Playlist'**
  String get musicRemoveFromPlaylist;

  /// No description provided for @musicViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All ({count})'**
  String musicViewAll(Object count);

  /// No description provided for @musicPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get musicPause;

  /// No description provided for @musicPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get musicPlay;

  /// No description provided for @musicNotPlaying.
  ///
  /// In en, this message translates to:
  /// **'Not playing'**
  String get musicNotPlaying;

  /// No description provided for @musicRecommendedArtist.
  ///
  /// In en, this message translates to:
  /// **'Recommended Artist'**
  String get musicRecommendedArtist;

  /// No description provided for @musicExploreMusic.
  ///
  /// In en, this message translates to:
  /// **'Explore Music'**
  String get musicExploreMusic;

  /// No description provided for @musicPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play Now'**
  String get musicPlayNow;

  /// No description provided for @musicTrendingArtists.
  ///
  /// In en, this message translates to:
  /// **'Trending Artists'**
  String get musicTrendingArtists;

  /// No description provided for @musicViewAllSimple.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get musicViewAllSimple;

  /// No description provided for @musicNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks yet'**
  String get musicNoTracks;

  /// No description provided for @musicTracksHint.
  ///
  /// In en, this message translates to:
  /// **'Tracks will appear here after music scanning.'**
  String get musicTracksHint;

  /// No description provided for @musicAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get musicAddToPlaylist;

  /// No description provided for @musicUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get musicUnfavorite;

  /// No description provided for @musicFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get musicFavorite;

  /// No description provided for @musicNoAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums yet'**
  String get musicNoAlbums;

  /// No description provided for @musicAlbumsHint.
  ///
  /// In en, this message translates to:
  /// **'Albums are automatically aggregated after music scanning.'**
  String get musicAlbumsHint;

  /// No description provided for @musicAlbumsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse your local music library by album.'**
  String get musicAlbumsSubtitle;

  /// No description provided for @musicArtistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Aggregate songs and albums by artist.'**
  String get musicArtistsSubtitle;

  /// No description provided for @musicNoArtists.
  ///
  /// In en, this message translates to:
  /// **'No artists yet'**
  String get musicNoArtists;

  /// No description provided for @musicArtistsHint.
  ///
  /// In en, this message translates to:
  /// **'Artists will appear after song tag parsing.'**
  String get musicArtistsHint;

  /// No description provided for @musicSidebarViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All ({count})'**
  String musicSidebarViewAll(Object count);

  /// No description provided for @musicScanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan audio files in the file library, parse tags, albums, artists and covers.'**
  String get musicScanSubtitle;

  /// No description provided for @musicNoScanTask.
  ///
  /// In en, this message translates to:
  /// **'No new scan tasks.'**
  String get musicNoScanTask;

  /// No description provided for @musicScanScannedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} files scanned'**
  String musicScanScannedFiles(Object count);

  /// No description provided for @musicScanIdleHint.
  ///
  /// In en, this message translates to:
  /// **'No scan has run yet.'**
  String get musicScanIdleHint;

  /// No description provided for @musicScanStartConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Scans the local music directories again and updates the library.'**
  String get musicScanStartConfirmMessage;

  /// No description provided for @musicScanStatus.
  ///
  /// In en, this message translates to:
  /// **'Task {id} · {status} · {progress}% · {files} files scanned'**
  String musicScanStatus(
    Object id,
    Object status,
    Object progress,
    Object files,
  );

  /// No description provided for @musicMetadataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review song titles, artists, albums and quality tags.'**
  String get musicMetadataSubtitle;

  /// No description provided for @musicNoMetadataHint.
  ///
  /// In en, this message translates to:
  /// **'After music scanning, you can complete MusicBrainz metadata here.'**
  String get musicNoMetadataHint;

  /// No description provided for @musicCandidate.
  ///
  /// In en, this message translates to:
  /// **'Candidate'**
  String get musicCandidate;

  /// No description provided for @musicBrainzCandidates.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Candidates'**
  String get musicBrainzCandidates;

  /// No description provided for @musicCandidateFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch candidates'**
  String get musicCandidateFetchFailed;

  /// No description provided for @musicNoCandidates.
  ///
  /// In en, this message translates to:
  /// **'No candidates found'**
  String get musicNoCandidates;

  /// No description provided for @musicNoCandidatesHint.
  ///
  /// In en, this message translates to:
  /// **'Try improving the local title, artist or album, then retry.'**
  String get musicNoCandidatesHint;

  /// No description provided for @photoRegenerateThumbnails.
  ///
  /// In en, this message translates to:
  /// **'Regenerate Thumbnails'**
  String get photoRegenerateThumbnails;

  /// No description provided for @photoRegenerateQueued.
  ///
  /// In en, this message translates to:
  /// **'Thumbnail rebuild queued. Track progress in the task center.'**
  String get photoRegenerateQueued;

  /// No description provided for @photosActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Action failed. Try again later.'**
  String get photosActionFailed;

  /// No description provided for @photoImportCandidates.
  ///
  /// In en, this message translates to:
  /// **'Import Candidates'**
  String get photoImportCandidates;

  /// No description provided for @photoNoImportCandidates.
  ///
  /// In en, this message translates to:
  /// **'No pending photos to import'**
  String get photoNoImportCandidates;

  /// No description provided for @importFiles.
  ///
  /// In en, this message translates to:
  /// **'Import Files'**
  String get importFiles;

  /// No description provided for @importToPersonalSpace.
  ///
  /// In en, this message translates to:
  /// **'Personal Space'**
  String get importToPersonalSpace;

  /// No description provided for @importToSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Shared Space'**
  String get importToSharedSpace;

  /// No description provided for @importSpaceSelectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Import Destination'**
  String get importSpaceSelectorTitle;

  /// No description provided for @importSpaceSelectorDesc.
  ///
  /// In en, this message translates to:
  /// **'Select where to import files'**
  String get importSpaceSelectorDesc;

  /// No description provided for @importPersonalSpaceDesc.
  ///
  /// In en, this message translates to:
  /// **'Only you can see these files'**
  String get importPersonalSpaceDesc;

  /// No description provided for @importSharedSpaceDesc.
  ///
  /// In en, this message translates to:
  /// **'All users can see these files'**
  String get importSharedSpaceDesc;

  /// No description provided for @importUploading.
  ///
  /// In en, this message translates to:
  /// **'Importing...'**
  String get importUploading;

  /// No description provided for @importComplete.
  ///
  /// In en, this message translates to:
  /// **'{count} files imported successfully'**
  String importComplete(Object count);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get importFailed;

  /// No description provided for @importRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Import completed, but the list could not be refreshed.'**
  String get importRefreshFailed;

  /// No description provided for @importProcessing.
  ///
  /// In en, this message translates to:
  /// **'{count} files uploaded; processing is still in progress.'**
  String importProcessing(Object count);

  /// No description provided for @importUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file format: {files}. Supported formats: {extensions}.'**
  String importUnsupportedFormat(Object files, Object extensions);

  /// No description provided for @readerPortal.
  ///
  /// In en, this message translates to:
  /// **'Portal'**
  String get readerPortal;

  /// No description provided for @readerCenter.
  ///
  /// In en, this message translates to:
  /// **'Reader Center'**
  String get readerCenter;

  /// No description provided for @readerSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get readerSortRecent;

  /// No description provided for @readerSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get readerSortTitle;

  /// No description provided for @readerTypeNovel.
  ///
  /// In en, this message translates to:
  /// **'Novel'**
  String get readerTypeNovel;

  /// No description provided for @readerTypeLiterature.
  ///
  /// In en, this message translates to:
  /// **'Literature'**
  String get readerTypeLiterature;

  /// No description provided for @readerTypeAcademic.
  ///
  /// In en, this message translates to:
  /// **'Academic'**
  String get readerTypeAcademic;

  /// No description provided for @readerTypeTechnical.
  ///
  /// In en, this message translates to:
  /// **'Technical'**
  String get readerTypeTechnical;

  /// No description provided for @readerTypePoetry.
  ///
  /// In en, this message translates to:
  /// **'Poetry'**
  String get readerTypePoetry;

  /// No description provided for @readerTypeEssay.
  ///
  /// In en, this message translates to:
  /// **'Essay'**
  String get readerTypeEssay;

  /// No description provided for @readerNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get readerNotStarted;

  /// No description provided for @readerUnknownTime.
  ///
  /// In en, this message translates to:
  /// **'Unknown time'**
  String get readerUnknownTime;

  /// No description provided for @readerChapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String readerChapterNumber(Object number);

  /// No description provided for @readerProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Progress {progress}'**
  String readerProgressLabel(Object progress);

  /// No description provided for @readerRestoreProgress.
  ///
  /// In en, this message translates to:
  /// **'Restore Reading Progress'**
  String get readerRestoreProgress;

  /// No description provided for @readerRestoreProgressConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore to this version\'s reading progress? Current progress will be overwritten.'**
  String get readerRestoreProgressConfirm;

  /// No description provided for @readerConfirmRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get readerConfirmRestore;

  /// No description provided for @readerProgressRestored.
  ///
  /// In en, this message translates to:
  /// **'Reading progress restored'**
  String get readerProgressRestored;

  /// No description provided for @readerRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String readerRestoreFailed(Object error);

  /// No description provided for @readerVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version History'**
  String get readerVersionHistory;

  /// No description provided for @readerNoVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'No version history'**
  String get readerNoVersionHistory;

  /// No description provided for @readerVersionHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Versions are automatically recorded when reading progress changes'**
  String get readerVersionHistoryHint;

  /// No description provided for @readerRestoreThisVersion.
  ///
  /// In en, this message translates to:
  /// **'Restore this version'**
  String get readerRestoreThisVersion;

  /// No description provided for @videoImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import subtitle file'**
  String get videoImportSubtitle;

  /// No description provided for @videoImportedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Imported subtitle'**
  String get videoImportedSubtitle;

  /// No description provided for @videoLocalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local subtitle'**
  String get videoLocalSubtitle;

  /// No description provided for @videoSubtitleImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subtitle loaded'**
  String get videoSubtitleImportSuccess;

  /// No description provided for @videoSubtitleImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to read the subtitle file'**
  String get videoSubtitleImportFailed;

  /// No description provided for @videoSubtitleFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Subtitle files must be 2 MB or smaller'**
  String get videoSubtitleFileTooLarge;

  /// No description provided for @videoSubtitleNoCues.
  ///
  /// In en, this message translates to:
  /// **'No supported timed captions were found in this file'**
  String get videoSubtitleNoCues;

  /// No description provided for @videoAudioTrackNumber.
  ///
  /// In en, this message translates to:
  /// **'Audio track {index}'**
  String videoAudioTrackNumber(int index);

  /// No description provided for @videoLanguageTrackNumber.
  ///
  /// In en, this message translates to:
  /// **'Language {index}'**
  String videoLanguageTrackNumber(int index);

  /// No description provided for @videoSubtitleTrackNumber.
  ///
  /// In en, this message translates to:
  /// **'Subtitle track {index}'**
  String videoSubtitleTrackNumber(int index);

  /// No description provided for @videoMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get videoMute;

  /// No description provided for @videoUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get videoUnmute;

  /// No description provided for @videoPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get videoPause;

  /// No description provided for @videoEnterFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Enter fullscreen'**
  String get videoEnterFullscreen;

  /// No description provided for @videoExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get videoExitFullscreen;

  /// No description provided for @videoSeekBackwardSeconds.
  ///
  /// In en, this message translates to:
  /// **'Back {seconds}s'**
  String videoSeekBackwardSeconds(int seconds);

  /// No description provided for @videoSeekForwardSeconds.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds}s'**
  String videoSeekForwardSeconds(int seconds);

  /// No description provided for @videoNoAudioTracks.
  ///
  /// In en, this message translates to:
  /// **'No audio tracks available'**
  String get videoNoAudioTracks;

  /// No description provided for @videoSelectAudioTrack.
  ///
  /// In en, this message translates to:
  /// **'Select audio track'**
  String get videoSelectAudioTrack;

  /// No description provided for @videoNoLanguages.
  ///
  /// In en, this message translates to:
  /// **'No languages available'**
  String get videoNoLanguages;

  /// No description provided for @videoSelectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select language'**
  String get videoSelectLanguage;

  /// No description provided for @videoVolumeValue.
  ///
  /// In en, this message translates to:
  /// **'Volume {volume}%'**
  String videoVolumeValue(int volume);

  /// No description provided for @videoVolumeMutedValue.
  ///
  /// In en, this message translates to:
  /// **'Volume {volume}% (muted)'**
  String videoVolumeMutedValue(int volume);

  /// No description provided for @videoSeasonEpisodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Season {season} · Episode {episode}'**
  String videoSeasonEpisodeLabel(int season, int episode);

  /// No description provided for @videoHeroFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get videoHeroFeatured;

  /// No description provided for @videoHeroMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get videoHeroMovie;

  /// No description provided for @videoHeroTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get videoHeroTv;

  /// No description provided for @videoHeroWatchNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get videoHeroWatchNow;

  /// No description provided for @videoHeroFallbackOverview.
  ///
  /// In en, this message translates to:
  /// **'This local title is ready to play.'**
  String get videoHeroFallbackOverview;

  /// No description provided for @videoHeroCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Media Library'**
  String get videoHeroCenterTitle;

  /// No description provided for @videoHeroCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select a title to view its details and start playback.'**
  String get videoHeroCenterSubtitle;

  /// No description provided for @filePurgeDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete?'**
  String get filePurgeDeleteTitle;

  /// No description provided for @filePurgeDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete {name} and its stored file? This action cannot be undone.'**
  String filePurgeDeleteMessage(String name);

  /// No description provided for @filePurgeImpactTitle.
  ///
  /// In en, this message translates to:
  /// **'This file is still in use'**
  String get filePurgeImpactTitle;

  /// No description provided for @filePurgeImpactMessage.
  ///
  /// In en, this message translates to:
  /// **'This operation affects {fileCount} file nodes and {referenceCount} references in other modules. Continue with cascade deletion?'**
  String filePurgeImpactMessage(int fileCount, int referenceCount);

  /// No description provided for @filePurgeCascadeDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete all references'**
  String get filePurgeCascadeDelete;

  /// No description provided for @videoLocalLibrarySources.
  ///
  /// In en, this message translates to:
  /// **'Local direct media libraries'**
  String get videoLocalLibrarySources;

  /// No description provided for @videoLocalLibrarySourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reference read-only deployment mounts directly; original movies are not copied to object storage.'**
  String get videoLocalLibrarySourcesSubtitle;

  /// No description provided for @videoLibrarySourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Media sources'**
  String get videoLibrarySourcesTitle;

  /// No description provided for @videoLibrarySourceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sources'**
  String videoLibrarySourceCount(int count);

  /// No description provided for @videoLibraryLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading media library'**
  String get videoLibraryLoading;

  /// No description provided for @videoRefreshSources.
  ///
  /// In en, this message translates to:
  /// **'Refresh media library sources'**
  String get videoRefreshSources;

  /// No description provided for @videoAddLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get videoAddLibrarySource;

  /// No description provided for @videoEditLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Edit source'**
  String get videoEditLibrarySource;

  /// No description provided for @videoStorageLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Storage locations could not be loaded'**
  String get videoStorageLocationUnavailable;

  /// No description provided for @videoNoStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'No local storage location is available'**
  String get videoNoStorageLocation;

  /// No description provided for @videoNoStorageLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a system administrator to configure and enable a read-only local mount in Storage Management.'**
  String get videoNoStorageLocationHint;

  /// No description provided for @videoLoadSourcesFailed.
  ///
  /// In en, this message translates to:
  /// **'Library sources could not be loaded'**
  String get videoLoadSourcesFailed;

  /// No description provided for @videoNoLibrarySources.
  ///
  /// In en, this message translates to:
  /// **'No local media library source has been configured.'**
  String get videoNoLibrarySources;

  /// No description provided for @videoLibraryType.
  ///
  /// In en, this message translates to:
  /// **'Library type'**
  String get videoLibraryType;

  /// No description provided for @videoLibraryTypeHint.
  ///
  /// In en, this message translates to:
  /// **'The type selects the scanner and hierarchy; existing sources cannot change it directly.'**
  String get videoLibraryTypeHint;

  /// No description provided for @videoLibraryTypeMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get videoLibraryTypeMovie;

  /// No description provided for @videoLibraryTypeTvSeries.
  ///
  /// In en, this message translates to:
  /// **'TV Series'**
  String get videoLibraryTypeTvSeries;

  /// No description provided for @videoLibraryTypeAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get videoLibraryTypeAnime;

  /// No description provided for @videoLibraryTypeRoot.
  ///
  /// In en, this message translates to:
  /// **'Mixed root'**
  String get videoLibraryTypeRoot;

  /// No description provided for @videoStorageAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get videoStorageAvailable;

  /// No description provided for @videoStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get videoStorageUnavailable;

  /// No description provided for @videoStorageDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get videoStorageDisabled;

  /// No description provided for @videoDeleteLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Delete media source'**
  String get videoDeleteLibrarySource;

  /// No description provided for @videoDeleteLibrarySourceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete source “{name}”? Imported media is not deleted; deletion is rejected while media references remain.'**
  String videoDeleteLibrarySourceConfirm(String name);

  /// No description provided for @videoDeleteLibrarySourceDone.
  ///
  /// In en, this message translates to:
  /// **'Media source deleted'**
  String get videoDeleteLibrarySourceDone;

  /// No description provided for @videoUnknownStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'Unknown storage location'**
  String get videoUnknownStorageLocation;

  /// No description provided for @videoSourceScanSummary.
  ///
  /// In en, this message translates to:
  /// **'Last discovery found {count} videos with {created} awaiting review'**
  String videoSourceScanSummary(int count, int created);

  /// No description provided for @videoSourceMissingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unavailable'**
  String videoSourceMissingCount(int count);

  /// No description provided for @videoSourceDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get videoSourceDisabled;

  /// No description provided for @videoScanThisSource.
  ///
  /// In en, this message translates to:
  /// **'Discover updates'**
  String get videoScanThisSource;

  /// No description provided for @videoReviewLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Review discoveries and add selected media'**
  String get videoReviewLibrarySource;

  /// No description provided for @videoBrowseRelativeDirectory.
  ///
  /// In en, this message translates to:
  /// **'Browse safe directories'**
  String get videoBrowseRelativeDirectory;

  /// No description provided for @videoChooseThisDirectory.
  ///
  /// In en, this message translates to:
  /// **'Choose this directory'**
  String get videoChooseThisDirectory;

  /// No description provided for @videoDirectoryRoot.
  ///
  /// In en, this message translates to:
  /// **'Root directory'**
  String get videoDirectoryRoot;

  /// No description provided for @videoSourceFromMount.
  ///
  /// In en, this message translates to:
  /// **'Direct from trusted mount'**
  String get videoSourceFromMount;

  /// No description provided for @videoTrustedMountLabel.
  ///
  /// In en, this message translates to:
  /// **'Trusted mount'**
  String get videoTrustedMountLabel;

  /// No description provided for @videoNoTrustedMount.
  ///
  /// In en, this message translates to:
  /// **'No trusted mount available'**
  String get videoNoTrustedMount;

  /// No description provided for @videoNoTrustedMountHint.
  ///
  /// In en, this message translates to:
  /// **'Register a mount in deployment config first and make sure it is available. The mount root is registered as a storage location automatically on creation.'**
  String get videoNoTrustedMountHint;

  /// No description provided for @videoBrowseMountDirectory.
  ///
  /// In en, this message translates to:
  /// **'Browse mount directories'**
  String get videoBrowseMountDirectory;

  /// No description provided for @videoDiscoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Discovery and import'**
  String get videoDiscoveryTitle;

  /// No description provided for @videoReviewSelectionHint.
  ///
  /// In en, this message translates to:
  /// **'Select a series, season, or episode. Only confirmed selections are added to the library.'**
  String get videoReviewSelectionHint;

  /// No description provided for @videoLocalDiscoveryTask.
  ///
  /// In en, this message translates to:
  /// **'Local media discovery'**
  String get videoLocalDiscoveryTask;

  /// No description provided for @videoLocalImportTask.
  ///
  /// In en, this message translates to:
  /// **'Selected media import'**
  String get videoLocalImportTask;

  /// No description provided for @videoAwaitingReview.
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get videoAwaitingReview;

  /// No description provided for @videoDiscoveryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No discovery result yet. Discovering creates candidates without immediately adding them.'**
  String get videoDiscoveryEmpty;

  /// No description provided for @videoDiscoveryRunning.
  ///
  /// In en, this message translates to:
  /// **'Discovering media files. Leaving this screen does not stop the background task.'**
  String get videoDiscoveryRunning;

  /// No description provided for @videoDiscoveryFailed.
  ///
  /// In en, this message translates to:
  /// **'Discovery failed. Check source health and try again.'**
  String get videoDiscoveryFailed;

  /// No description provided for @videoDiscoveryCancelled.
  ///
  /// In en, this message translates to:
  /// **'The discovery or import task was cancelled.'**
  String get videoDiscoveryCancelled;

  /// No description provided for @videoDiscoveryCandidates.
  ///
  /// In en, this message translates to:
  /// **'{count} candidates'**
  String videoDiscoveryCandidates(int count);

  /// No description provided for @videoDiscoverySelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String videoDiscoverySelected(int count);

  /// No description provided for @videoDiscoveryIssues.
  ///
  /// In en, this message translates to:
  /// **'{count} issues'**
  String videoDiscoveryIssues(int count);

  /// No description provided for @videoSelectAllCandidates.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get videoSelectAllCandidates;

  /// No description provided for @videoClearCandidateSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get videoClearCandidateSelection;

  /// No description provided for @videoAddSelectedToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add to media library'**
  String get videoAddSelectedToLibrary;

  /// No description provided for @videoPauseImport.
  ///
  /// In en, this message translates to:
  /// **'Pause import'**
  String get videoPauseImport;

  /// No description provided for @videoCancelDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Cancel task'**
  String get videoCancelDiscovery;

  /// No description provided for @videoBackToParentNode.
  ///
  /// In en, this message translates to:
  /// **'Back to parent'**
  String get videoBackToParentNode;

  /// No description provided for @videoLoadTreeFailed.
  ///
  /// In en, this message translates to:
  /// **'Candidate tree could not be loaded'**
  String get videoLoadTreeFailed;

  /// No description provided for @videoNoCandidates.
  ///
  /// In en, this message translates to:
  /// **'There are no candidates at this level.'**
  String get videoNoCandidates;

  /// No description provided for @videoCandidateExisting.
  ///
  /// In en, this message translates to:
  /// **'Already in library'**
  String get videoCandidateExisting;

  /// No description provided for @videoCandidateChanged.
  ///
  /// In en, this message translates to:
  /// **'File changed'**
  String get videoCandidateChanged;

  /// No description provided for @videoCandidateUnmatched.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized'**
  String get videoCandidateUnmatched;

  /// No description provided for @videoCandidateNew.
  ///
  /// In en, this message translates to:
  /// **'New candidate'**
  String get videoCandidateNew;

  /// No description provided for @videoUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Unavailable items'**
  String get videoUnavailableTitle;

  /// No description provided for @videoLibraryRecordsExpand.
  ///
  /// In en, this message translates to:
  /// **'Show more records'**
  String get videoLibraryRecordsExpand;

  /// No description provided for @videoLibraryRecordsCollapse.
  ///
  /// In en, this message translates to:
  /// **'Show fewer records'**
  String get videoLibraryRecordsCollapse;

  /// No description provided for @photosPrevPhoto.
  ///
  /// In en, this message translates to:
  /// **'Previous photo'**
  String get photosPrevPhoto;

  /// No description provided for @photosNextPhoto.
  ///
  /// In en, this message translates to:
  /// **'Next photo'**
  String get photosNextPhoto;

  /// No description provided for @photosViewerPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} of {total}'**
  String photosViewerPosition(Object index, Object total);

  /// No description provided for @photosViewerPositionTime.
  ///
  /// In en, this message translates to:
  /// **'{index} of {total} · {taken}'**
  String photosViewerPositionTime(Object index, Object total, Object taken);

  /// No description provided for @videoUnavailableEmpty.
  ///
  /// In en, this message translates to:
  /// **'No local media is currently missing or unreadable.'**
  String get videoUnavailableEmpty;

  /// No description provided for @videoUnavailableCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items need attention'**
  String videoUnavailableCount(int count);

  /// No description provided for @videoUnavailableLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unavailable items could not be loaded'**
  String get videoUnavailableLoadFailed;

  /// No description provided for @videoMissingPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting missing confirmation'**
  String get videoMissingPending;

  /// No description provided for @videoMissingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'File missing'**
  String get videoMissingConfirmed;

  /// No description provided for @videoFileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'File unavailable'**
  String get videoFileUnavailable;

  /// No description provided for @videoSourceOffline.
  ///
  /// In en, this message translates to:
  /// **'Source offline'**
  String get videoSourceOffline;

  /// No description provided for @videoSourceDegraded.
  ///
  /// In en, this message translates to:
  /// **'Partially unavailable'**
  String get videoSourceDegraded;

  /// No description provided for @videoSourceName.
  ///
  /// In en, this message translates to:
  /// **'Source name'**
  String get videoSourceName;

  /// No description provided for @videoStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'Storage location'**
  String get videoStorageLocation;

  /// No description provided for @videoSelectLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Select library source'**
  String get videoSelectLibrarySource;

  /// No description provided for @videoNoAvailableStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'No storage location available'**
  String get videoNoAvailableStorageLocation;

  /// No description provided for @videoNoAvailableStorageLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Add a local storage location and ensure it is enabled before creating a library source.'**
  String get videoNoAvailableStorageLocationHint;

  /// No description provided for @videoRelativeDirectory.
  ///
  /// In en, this message translates to:
  /// **'Relative directory'**
  String get videoRelativeDirectory;

  /// No description provided for @videoRelativeDirectoryHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a path within the storage location, for example Movies/4K'**
  String get videoRelativeDirectoryHint;

  /// No description provided for @videoSourceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable this source'**
  String get videoSourceEnabled;

  /// No description provided for @videoSourceRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Enter a source name and relative directory'**
  String get videoSourceRequiredFields;

  /// No description provided for @videoNeverScanned.
  ///
  /// In en, this message translates to:
  /// **'Never scanned'**
  String get videoNeverScanned;

  /// No description provided for @adminAddLocalStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'Add mount location'**
  String get adminAddLocalStorageLocation;

  /// No description provided for @adminLocalStorageLocations.
  ///
  /// In en, this message translates to:
  /// **'Storage locations'**
  String get adminLocalStorageLocations;

  /// No description provided for @adminReadOnlyMediaMounts.
  ///
  /// In en, this message translates to:
  /// **'Read-only media mounts'**
  String get adminReadOnlyMediaMounts;

  /// No description provided for @adminLocalStorageLocationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage local read-only mounts, external S3 object storage, and Rclone cloud locations.'**
  String get adminLocalStorageLocationsSubtitle;

  /// No description provided for @adminNoLocalStorageLocations.
  ///
  /// In en, this message translates to:
  /// **'No read-only local storage location has been configured.'**
  String get adminNoLocalStorageLocations;

  /// No description provided for @adminDeleteLocalStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'Delete storage location'**
  String get adminDeleteLocalStorageLocation;

  /// No description provided for @adminMountKey.
  ///
  /// In en, this message translates to:
  /// **'Mount key'**
  String get adminMountKey;

  /// No description provided for @adminMountKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Must match a key under file.local-media.mounts in application.yml'**
  String get adminMountKeyHint;

  /// No description provided for @adminAutoCreateLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Create video library source'**
  String get adminAutoCreateLibrarySource;

  /// No description provided for @adminAutoCreateLibrarySourceHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically create a matching video library source after the mount location is created'**
  String get adminAutoCreateLibrarySourceHint;

  /// No description provided for @adminRelativeRoot.
  ///
  /// In en, this message translates to:
  /// **'Relative root'**
  String get adminRelativeRoot;

  /// No description provided for @adminRelativeRootHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a directory inside the mount; use . for the mount root'**
  String get adminRelativeRootHint;

  /// No description provided for @adminLocalStorageSecurityHint.
  ///
  /// In en, this message translates to:
  /// **'Absolute paths are supplied by deployment configuration; this screen can only select a relative directory in an approved mount.'**
  String get adminLocalStorageSecurityHint;

  /// No description provided for @adminLocalStorageRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Enter a name, mount key, and relative root'**
  String get adminLocalStorageRequiredFields;

  /// No description provided for @adminCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get adminCancel;

  /// No description provided for @photosTaskNotFound.
  ///
  /// In en, this message translates to:
  /// **'This task is no longer available.'**
  String get photosTaskNotFound;

  /// No description provided for @photosTaskMonitorTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Status monitoring timed out. The background task may still be running.'**
  String get photosTaskMonitorTimedOut;

  /// No description provided for @photosRetryStatus.
  ///
  /// In en, this message translates to:
  /// **'Retry status'**
  String get photosRetryStatus;

  /// No description provided for @musicQrLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Netease Cloud Music login'**
  String get musicQrLoginTitle;

  /// No description provided for @musicQrLoginInstruction.
  ///
  /// In en, this message translates to:
  /// **'Open the Netease Cloud Music app and scan this QR code.'**
  String get musicQrLoginInstruction;

  /// No description provided for @musicQrWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for scan…'**
  String get musicQrWaiting;

  /// No description provided for @musicQrScanned.
  ///
  /// In en, this message translates to:
  /// **'Scanned — confirm on your phone'**
  String get musicQrScanned;

  /// No description provided for @musicQrConfirmedSyncing.
  ///
  /// In en, this message translates to:
  /// **'Confirmed — syncing your library…'**
  String get musicQrConfirmedSyncing;

  /// No description provided for @musicQrExpired.
  ///
  /// In en, this message translates to:
  /// **'The QR code expired. Start login again to get a new code.'**
  String get musicQrExpired;

  /// No description provided for @musicQrStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to refresh login status. Check the connection and retry.'**
  String get musicQrStatusFailed;

  /// No description provided for @musicQrRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get musicQrRetry;

  /// No description provided for @musicQrRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate a new QR code'**
  String get musicQrRegenerate;

  /// No description provided for @musicQrUnknownStatus.
  ///
  /// In en, this message translates to:
  /// **'Status: {status}'**
  String musicQrUnknownStatus(String status);

  /// No description provided for @videoLibraryOverviewTab.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get videoLibraryOverviewTab;

  /// No description provided for @videoLibraryScanReviewTab.
  ///
  /// In en, this message translates to:
  /// **'Scan and review'**
  String get videoLibraryScanReviewTab;

  /// No description provided for @videoLibraryAccessTab.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get videoLibraryAccessTab;

  /// No description provided for @videoLibraryVisibilityPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get videoLibraryVisibilityPrivate;

  /// No description provided for @videoLibraryVisibilityPrivateHint.
  ///
  /// In en, this message translates to:
  /// **'Only the creator sees this library in media views. Administrators can still manage it here.'**
  String get videoLibraryVisibilityPrivateHint;

  /// No description provided for @videoLibraryVisibilitySelected.
  ///
  /// In en, this message translates to:
  /// **'Selected users'**
  String get videoLibraryVisibilitySelected;

  /// No description provided for @videoLibraryVisibilitySelectedHint.
  ///
  /// In en, this message translates to:
  /// **'Only the users selected below can browse and play this library.'**
  String get videoLibraryVisibilitySelectedHint;

  /// No description provided for @videoLibraryVisibilityMembers.
  ///
  /// In en, this message translates to:
  /// **'All members'**
  String get videoLibraryVisibilityMembers;

  /// No description provided for @videoLibraryVisibilityMembersHint.
  ///
  /// In en, this message translates to:
  /// **'Members and administrators with media read access are included. Guests are not included automatically.'**
  String get videoLibraryVisibilityMembersHint;

  /// No description provided for @videoLibraryAccessSearch.
  ///
  /// In en, this message translates to:
  /// **'Search username or display name'**
  String get videoLibraryAccessSearch;

  /// No description provided for @videoLibraryAccessNoUsers.
  ///
  /// In en, this message translates to:
  /// **'No matching users'**
  String get videoLibraryAccessNoUsers;

  /// No description provided for @videoLibraryAccessSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} users selected'**
  String videoLibraryAccessSelectedCount(int count);

  /// No description provided for @videoLibraryAccessSave.
  ///
  /// In en, this message translates to:
  /// **'Save access'**
  String get videoLibraryAccessSave;

  /// No description provided for @videoLibraryAccessSaved.
  ///
  /// In en, this message translates to:
  /// **'Access settings saved'**
  String get videoLibraryAccessSaved;

  /// No description provided for @videoLibraryAccessLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load access settings'**
  String get videoLibraryAccessLoadFailed;

  /// No description provided for @videoLibraryAccessUsersFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load users'**
  String get videoLibraryAccessUsersFailed;

  /// No description provided for @videoLibrarySourceVisibilityLabel.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get videoLibrarySourceVisibilityLabel;

  /// No description provided for @videoLibrarySourceLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage location'**
  String get videoLibrarySourceLocationLabel;

  /// No description provided for @videoLibrarySourcePathLabel.
  ///
  /// In en, this message translates to:
  /// **'Relative folder'**
  String get videoLibrarySourcePathLabel;

  /// No description provided for @videoLibrarySourceTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Media type'**
  String get videoLibrarySourceTypeLabel;

  /// No description provided for @adminTrustedMountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No configured mount is available. Check application.yml or the environment variables, then restart the backend.'**
  String get adminTrustedMountUnavailable;

  /// No description provided for @adminChooseRelativeFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose relative folder'**
  String get adminChooseRelativeFolder;

  /// No description provided for @adminUseCurrentFolder.
  ///
  /// In en, this message translates to:
  /// **'Use current folder'**
  String get adminUseCurrentFolder;

  /// No description provided for @adminOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get adminOpenFolder;

  /// No description provided for @adminNoSubfolders.
  ///
  /// In en, this message translates to:
  /// **'This folder has no browsable subfolders'**
  String get adminNoSubfolders;

  /// No description provided for @readerComicCatalogItems.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String readerComicCatalogItems(int count);

  /// No description provided for @readerComicExpandAll.
  ///
  /// In en, this message translates to:
  /// **'Expand all'**
  String get readerComicExpandAll;

  /// No description provided for @readerComicCollapseAll.
  ///
  /// In en, this message translates to:
  /// **'Collapse all'**
  String get readerComicCollapseAll;

  /// No description provided for @photosViewSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch view'**
  String get photosViewSwitch;

  /// No description provided for @photosViewGridDay.
  ///
  /// In en, this message translates to:
  /// **'By day'**
  String get photosViewGridDay;

  /// No description provided for @photosViewGridMonth.
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get photosViewGridMonth;

  /// No description provided for @photosViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get photosViewTimeline;

  /// No description provided for @photosGroupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Years & months'**
  String get photosGroupsTitle;

  /// No description provided for @photosGroupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse your photo timeline'**
  String get photosGroupsSubtitle;

  /// No description provided for @photosGroupsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Months and photo counts appear here once you have photos.'**
  String get photosGroupsEmptyHint;

  /// No description provided for @photosViewGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get photosViewGroups;

  /// No description provided for @photosToggleSelection.
  ///
  /// In en, this message translates to:
  /// **'Toggle selection'**
  String get photosToggleSelection;

  /// No description provided for @photosTrashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} items · automatically deleted after 30 days'**
  String photosTrashSubtitle(Object count);

  /// No description provided for @photosEmptyTrash.
  ///
  /// In en, this message translates to:
  /// **'Empty Trash'**
  String get photosEmptyTrash;

  /// No description provided for @photosRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get photosRestore;

  /// No description provided for @photosDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete Forever'**
  String get photosDeleteForever;

  /// No description provided for @photosEmptyTrashConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty Trash?'**
  String get photosEmptyTrashConfirmTitle;

  /// No description provided for @photosEmptyTrashConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'All {count} photos in the trash will be permanently deleted. This cannot be undone.'**
  String photosEmptyTrashConfirmBody(Object count);

  /// No description provided for @photosDeleteForeverConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Forever?'**
  String get photosDeleteForeverConfirmTitle;

  /// No description provided for @photosDeleteForeverConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This photo will be permanently deleted. This cannot be undone.'**
  String get photosDeleteForeverConfirmBody;

  /// No description provided for @photosMoveToTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash?'**
  String get photosMoveToTrashTitle;

  /// No description provided for @photosMoveToTrashBody.
  ///
  /// In en, this message translates to:
  /// **'{count} photos will be moved to the Trash. You can restore them within 30 days.'**
  String photosMoveToTrashBody(Object count);

  /// No description provided for @photosMoveToTrashBodyOne.
  ///
  /// In en, this message translates to:
  /// **'This photo will be moved to the Trash. You can restore it within 30 days.'**
  String get photosMoveToTrashBodyOne;

  /// No description provided for @photosMoveToTrashAction.
  ///
  /// In en, this message translates to:
  /// **'Move to Trash'**
  String get photosMoveToTrashAction;

  /// No description provided for @photosTrashRestored.
  ///
  /// In en, this message translates to:
  /// **'Photo restored'**
  String get photosTrashRestored;

  /// No description provided for @photosTrashPurged.
  ///
  /// In en, this message translates to:
  /// **'Deleted permanently'**
  String get photosTrashPurged;

  /// No description provided for @photosTrashMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved to Trash'**
  String get photosTrashMoved;

  /// No description provided for @photosBackToPhotos.
  ///
  /// In en, this message translates to:
  /// **'Back to Photos'**
  String get photosBackToPhotos;

  /// No description provided for @photosPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get photosPlay;

  /// No description provided for @photosPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get photosPause;

  /// No description provided for @photosFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get photosFullscreen;

  /// No description provided for @photosStripHide.
  ///
  /// In en, this message translates to:
  /// **'HIDE'**
  String get photosStripHide;

  /// No description provided for @photosStripShow.
  ///
  /// In en, this message translates to:
  /// **'STRIP'**
  String get photosStripShow;

  /// No description provided for @photosIso.
  ///
  /// In en, this message translates to:
  /// **'ISO'**
  String get photosIso;

  /// No description provided for @photosTagsSelectHint.
  ///
  /// In en, this message translates to:
  /// **'Select a tag to browse its photos'**
  String get photosTagsSelectHint;

  /// No description provided for @photosTagsPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosTagsPhotoCount(int count);

  /// No description provided for @photosLocationsBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Locations'**
  String get photosLocationsBack;

  /// No description provided for @photosLocationsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown location'**
  String get photosLocationsUnknown;

  /// No description provided for @photosGeocodeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve the photo location. Check the offline place database and try again.'**
  String get photosGeocodeUnavailable;

  /// No description provided for @photosDeleteShort.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get photosDeleteShort;

  /// No description provided for @photosSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get photosSaturation;

  /// No description provided for @photosModuleDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Lightbox'**
  String get photosModuleDisplayName;

  /// No description provided for @photosSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get photosSelectAll;

  /// No description provided for @photosSelectDay.
  ///
  /// In en, this message translates to:
  /// **'Select this day'**
  String get photosSelectDay;

  /// No description provided for @photosDeselectDay.
  ///
  /// In en, this message translates to:
  /// **'Deselect this day'**
  String get photosDeselectDay;

  /// No description provided for @photosItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String photosItemCount(Object count);

  /// No description provided for @photosGroupSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String photosGroupSelectedCount(Object selected, Object total);

  /// No description provided for @photosDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get photosDeselectAll;

  /// No description provided for @photosFrameNavPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photosFrameNavPhotos;

  /// No description provided for @photosFrameNavLocations.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get photosFrameNavLocations;

  /// No description provided for @photosFrameNavTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get photosFrameNavTags;

  /// No description provided for @photosFrameNavTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get photosFrameNavTrash;

  /// No description provided for @photosFrameLocationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No locations yet'**
  String get photosFrameLocationsEmpty;

  /// No description provided for @photosFrameLocationsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Photos with location details will appear here'**
  String get photosFrameLocationsEmptyHint;

  /// No description provided for @photosFrameTagsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get photosFrameTagsEmpty;

  /// No description provided for @photosFrameTagsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Photos you tag will appear here'**
  String get photosFrameTagsEmptyHint;

  /// No description provided for @photosFrameTrashEmpty.
  ///
  /// In en, this message translates to:
  /// **'Trash is empty'**
  String get photosFrameTrashEmpty;

  /// No description provided for @photosFrameTrashEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Deleted photos stay here for 30 days'**
  String get photosFrameTrashEmptyHint;

  /// No description provided for @photosFrameStatsPhotos.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String photosFrameStatsPhotos(Object count);

  /// No description provided for @photosFrameStatsMeta.
  ///
  /// In en, this message translates to:
  /// **'{albums} albums · {trash} in trash'**
  String photosFrameStatsMeta(Object albums, Object trash);

  /// No description provided for @photosInsightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Relationship insights'**
  String get photosInsightsTitle;

  /// No description provided for @photosAlbumsManage.
  ///
  /// In en, this message translates to:
  /// **'Manage albums'**
  String get photosAlbumsManage;

  /// No description provided for @photosExpandAlbums.
  ///
  /// In en, this message translates to:
  /// **'Show albums'**
  String get photosExpandAlbums;

  /// No description provided for @photosScrollToTop.
  ///
  /// In en, this message translates to:
  /// **'Back to top'**
  String get photosScrollToTop;

  /// No description provided for @photosRelCooccur.
  ///
  /// In en, this message translates to:
  /// **'{count} co-occurring photos'**
  String photosRelCooccur(Object count);

  /// No description provided for @photosRelOthers.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String photosRelOthers(Object count);

  /// No description provided for @photosRelRelated.
  ///
  /// In en, this message translates to:
  /// **'Related to \"{name}\"'**
  String photosRelRelated(Object name);

  /// No description provided for @photosRelCooccurTitle.
  ///
  /// In en, this message translates to:
  /// **'Related entities'**
  String get photosRelCooccurTitle;

  /// No description provided for @photosRelHint.
  ///
  /// In en, this message translates to:
  /// **'Tap an entity to inspect relations; View all filters the library by that entity.'**
  String get photosRelHint;

  /// No description provided for @videoRedesignItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String videoRedesignItemsCount(int count);

  /// No description provided for @videoRedesignStatusMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get videoRedesignStatusMatched;

  /// No description provided for @videoRedesignStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get videoRedesignStatusPending;

  /// No description provided for @videoRedesignStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get videoRedesignStatusFailed;

  /// No description provided for @videoRedesignFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get videoRedesignFilterAll;

  /// No description provided for @videoRedesignFilterMatched.
  ///
  /// In en, this message translates to:
  /// **'Complete info'**
  String get videoRedesignFilterMatched;

  /// No description provided for @videoRedesignFilterPending.
  ///
  /// In en, this message translates to:
  /// **'Needs organizing'**
  String get videoRedesignFilterPending;

  /// No description provided for @videoRedesignFilterFailed.
  ///
  /// In en, this message translates to:
  /// **'Has issues'**
  String get videoRedesignFilterFailed;

  /// No description provided for @videoRedesignDetail.
  ///
  /// In en, this message translates to:
  /// **'Detail'**
  String get videoRedesignDetail;

  /// No description provided for @videoRedesignPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get videoRedesignPlayNow;

  /// No description provided for @videoRedesignNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching items'**
  String get videoRedesignNoMatches;

  /// No description provided for @videoRedesignAdjustFilters.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting the filters'**
  String get videoRedesignAdjustFilters;

  /// No description provided for @videoRedesignSubMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get videoRedesignSubMovies;

  /// No description provided for @videoRedesignSubTvShows.
  ///
  /// In en, this message translates to:
  /// **'TV Series'**
  String get videoRedesignSubTvShows;

  /// No description provided for @videoRedesignSubAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get videoRedesignSubAnime;

  /// No description provided for @videoRedesignSubCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get videoRedesignSubCollections;

  /// No description provided for @videoRedesignSubRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get videoRedesignSubRecent;

  /// No description provided for @videoRedesignSubContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get videoRedesignSubContinue;

  /// No description provided for @videoRedesignSubFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get videoRedesignSubFavorites;

  /// No description provided for @videoRedesignSubHistory.
  ///
  /// In en, this message translates to:
  /// **'Watch History'**
  String get videoRedesignSubHistory;

  /// No description provided for @videoRedesignSubAdmin.
  ///
  /// In en, this message translates to:
  /// **'Library Management'**
  String get videoRedesignSubAdmin;

  /// No description provided for @videoRedesignSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search {section}…'**
  String videoRedesignSearchHint(Object section);

  /// No description provided for @videoRedesignNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get videoRedesignNoFavorites;

  /// No description provided for @videoRedesignNoFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the favorite button while playing'**
  String get videoRedesignNoFavoritesHint;

  /// No description provided for @videoRedesignNoHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Your watch records will appear here'**
  String get videoRedesignNoHistoryHint;

  /// No description provided for @videoRedesignSubtitlesEn.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get videoRedesignSubtitlesEn;

  /// No description provided for @videoRedesignUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload subtitle'**
  String get videoRedesignUploadSubtitle;

  /// No description provided for @videoRedesignNoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'No subtitles'**
  String get videoRedesignNoSubtitles;

  /// No description provided for @videoRedesignSubtitleEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded'**
  String get videoRedesignSubtitleEmbedded;

  /// No description provided for @videoRedesignSubtitleExternal.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get videoRedesignSubtitleExternal;

  /// No description provided for @videoRedesignVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get videoRedesignVersions;

  /// No description provided for @videoRedesignVersionsEn.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get videoRedesignVersionsEn;

  /// No description provided for @videoRedesignOriginalVersion.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get videoRedesignOriginalVersion;

  /// No description provided for @videoRedesignLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get videoRedesignLanguage;

  /// No description provided for @videoRedesignConfirmUpload.
  ///
  /// In en, this message translates to:
  /// **'Confirm upload'**
  String get videoRedesignConfirmUpload;

  /// No description provided for @videoRedesignStatTotal.
  ///
  /// In en, this message translates to:
  /// **'Total items'**
  String get videoRedesignStatTotal;

  /// No description provided for @videoRedesignStatTotalEn.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get videoRedesignStatTotalEn;

  /// No description provided for @fontScaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontScaleTitle;

  /// No description provided for @fontScaleFollowSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get fontScaleFollowSystem;

  /// No description provided for @fontScaleCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get fontScaleCompact;

  /// No description provided for @fontScaleStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get fontScaleStandard;

  /// No description provided for @fontScaleComfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get fontScaleComfortable;

  /// No description provided for @fontScaleLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get fontScaleLarge;

  /// No description provided for @fontScaleResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get fontScaleResetDefault;

  /// No description provided for @fontScalePreviewSample.
  ///
  /// In en, this message translates to:
  /// **'Hello, OmniNest'**
  String get fontScalePreviewSample;

  /// No description provided for @videoDetailBack.
  ///
  /// In en, this message translates to:
  /// **'BACK'**
  String get videoDetailBack;

  /// No description provided for @videoDetailEdit.
  ///
  /// In en, this message translates to:
  /// **'EDIT'**
  String get videoDetailEdit;

  /// No description provided for @videoDetailSave.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get videoDetailSave;

  /// No description provided for @videoDetailPlay.
  ///
  /// In en, this message translates to:
  /// **'PLAY'**
  String get videoDetailPlay;

  /// No description provided for @videoDetailContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get videoDetailContinueWatching;

  /// No description provided for @videoDetailPlayNextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Play next episode'**
  String get videoDetailPlayNextEpisode;

  /// No description provided for @videoDetailNoPlayableEpisode.
  ///
  /// In en, this message translates to:
  /// **'No playable episodes in this series'**
  String get videoDetailNoPlayableEpisode;

  /// No description provided for @videoEpisodeFileMissing.
  ///
  /// In en, this message translates to:
  /// **'File missing'**
  String get videoEpisodeFileMissing;

  /// No description provided for @videoEpisodeFileChanged.
  ///
  /// In en, this message translates to:
  /// **'File changed'**
  String get videoEpisodeFileChanged;

  /// No description provided for @videoEpisodeSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Source unavailable'**
  String get videoEpisodeSourceUnavailable;

  /// No description provided for @videoEpisodeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get videoEpisodeAvailable;

  /// No description provided for @videoSubtitleEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded'**
  String get videoSubtitleEmbedded;

  /// No description provided for @videoSubtitleExternal.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get videoSubtitleExternal;

  /// No description provided for @videoEpisodeCheckLibrarySource.
  ///
  /// In en, this message translates to:
  /// **'Check library source'**
  String get videoEpisodeCheckLibrarySource;

  /// No description provided for @videoProgressSyncDeferred.
  ///
  /// In en, this message translates to:
  /// **'Progress was not synced. It will retry when online.'**
  String get videoProgressSyncDeferred;

  /// No description provided for @videoAutoplayCountdown.
  ///
  /// In en, this message translates to:
  /// **'Next episode in {seconds}s'**
  String videoAutoplayCountdown(int seconds);

  /// No description provided for @readerTtsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Read aloud is unavailable. Check system TTS or try again later'**
  String get readerTtsUnavailable;

  /// No description provided for @videoEmptyImportMedia.
  ///
  /// In en, this message translates to:
  /// **'Import media'**
  String get videoEmptyImportMedia;

  /// No description provided for @videoSearchScopeLoadedOnly.
  ///
  /// In en, this message translates to:
  /// **'Filtering only {count} loaded titles'**
  String videoSearchScopeLoadedOnly(int count);

  /// No description provided for @videoSearchNoHitsLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Not found in loaded results. Load more or clear filters'**
  String get videoSearchNoHitsLoadMore;

  /// No description provided for @videoSeriesLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get videoSeriesLoadMore;

  /// No description provided for @videoSeriesLoadedCount.
  ///
  /// In en, this message translates to:
  /// **'{loaded} of {total} series loaded'**
  String videoSeriesLoadedCount(Object loaded, Object total);

  /// No description provided for @readerGoToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Go to library'**
  String get readerGoToLibrary;

  /// No description provided for @readerSearchTruncated.
  ///
  /// In en, this message translates to:
  /// **'Showing first 60 matches only. Narrow your search'**
  String get readerSearchTruncated;

  /// No description provided for @readerShortcutsTouchTitle.
  ///
  /// In en, this message translates to:
  /// **'Touch gestures'**
  String get readerShortcutsTouchTitle;

  /// No description provided for @readerShortcutTapSides.
  ///
  /// In en, this message translates to:
  /// **'Tap left/right edges to turn pages'**
  String get readerShortcutTapSides;

  /// No description provided for @readerShortcutDragScroll.
  ///
  /// In en, this message translates to:
  /// **'Drag to scroll content'**
  String get readerShortcutDragScroll;

  /// No description provided for @videoContinueViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get videoContinueViewAll;

  /// No description provided for @videoEpisodeShortLabel.
  ///
  /// In en, this message translates to:
  /// **'S{season}E{episode}'**
  String videoEpisodeShortLabel(int season, int episode);

  /// No description provided for @videoDetailTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get videoDetailTabOverview;

  /// No description provided for @videoDetailTabVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get videoDetailTabVersions;

  /// No description provided for @videoDetailTabSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get videoDetailTabSubtitles;

  /// No description provided for @videoDetailCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get videoDetailCast;

  /// No description provided for @videoDetailDirector.
  ///
  /// In en, this message translates to:
  /// **'DIR.'**
  String get videoDetailDirector;

  /// No description provided for @videoDetailNoVersions.
  ///
  /// In en, this message translates to:
  /// **'No versions available.'**
  String get videoDetailNoVersions;

  /// No description provided for @videoDetailUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'UPLOAD SUBTITLE'**
  String get videoDetailUploadSubtitle;

  /// No description provided for @videoDetailSeasonCount.
  ///
  /// In en, this message translates to:
  /// **'{count} seasons'**
  String videoDetailSeasonCount(int count);

  /// No description provided for @videoDetailEpisodesHeader.
  ///
  /// In en, this message translates to:
  /// **'EPISODES'**
  String get videoDetailEpisodesHeader;

  /// No description provided for @videoMetaEditDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get videoMetaEditDetails;

  /// No description provided for @videoMetaEyebrow.
  ///
  /// In en, this message translates to:
  /// **'METADATA'**
  String get videoMetaEyebrow;

  /// No description provided for @videoMetaFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get videoMetaFieldTitle;

  /// No description provided for @videoMetaFieldOriginalTitle.
  ///
  /// In en, this message translates to:
  /// **'Original title'**
  String get videoMetaFieldOriginalTitle;

  /// No description provided for @videoMetaFieldYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get videoMetaFieldYear;

  /// No description provided for @videoMetaFieldRuntimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'Runtime (minutes)'**
  String get videoMetaFieldRuntimeMinutes;

  /// No description provided for @videoMetaFieldRuntime.
  ///
  /// In en, this message translates to:
  /// **'Runtime'**
  String get videoMetaFieldRuntime;

  /// No description provided for @videoMetaFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get videoMetaFieldGenre;

  /// No description provided for @videoMetaFieldRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get videoMetaFieldRating;

  /// No description provided for @videoMetaFieldCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get videoMetaFieldCast;

  /// No description provided for @videoMetaCommaSeparated.
  ///
  /// In en, this message translates to:
  /// **'Comma separated'**
  String get videoMetaCommaSeparated;

  /// No description provided for @videoMetaFieldPosterUrl.
  ///
  /// In en, this message translates to:
  /// **'Poster image URL'**
  String get videoMetaFieldPosterUrl;

  /// No description provided for @videoMetaPosterUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTP or HTTPS poster URL'**
  String get videoMetaPosterUrlInvalid;

  /// No description provided for @videoMetaRuntimeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter runtime as minutes or in the format 2h 14m'**
  String get videoMetaRuntimeInvalid;

  /// No description provided for @videoMetaFieldOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get videoMetaFieldOverview;

  /// No description provided for @videoMetaFieldSynopsis.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get videoMetaFieldSynopsis;

  /// No description provided for @videoMetadataScopeNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to this library only. The original file is never modified.'**
  String get videoMetadataScopeNote;

  /// No description provided for @readerComicManifestLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load the comic manifest, please retry later'**
  String get readerComicManifestLoadFailed;

  /// No description provided for @readerComicParseFailedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Comic parsing failed: {reason}'**
  String readerComicParseFailedWithReason(Object reason);

  /// No description provided for @readerComicParseFailed.
  ///
  /// In en, this message translates to:
  /// **'Comic parsing failed, retry sources on the detail page'**
  String get readerComicParseFailed;

  /// No description provided for @readerComicPartialFailedWithReason.
  ///
  /// In en, this message translates to:
  /// **'Some comic sources failed to parse: {reason}'**
  String readerComicPartialFailedWithReason(Object reason);

  /// No description provided for @readerComicPartialFailed.
  ///
  /// In en, this message translates to:
  /// **'Some comic sources failed to parse, handle failed sources on the detail page'**
  String get readerComicPartialFailed;

  /// No description provided for @readerComicEmptyManifest.
  ///
  /// In en, this message translates to:
  /// **'Comic content is empty or the manifest has not been generated'**
  String get readerComicEmptyManifest;

  /// No description provided for @readerComicEmpty.
  ///
  /// In en, this message translates to:
  /// **'Comic content is empty'**
  String get readerComicEmpty;

  /// No description provided for @filesHomeLocations.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get filesHomeLocations;

  /// No description provided for @filesHomeSections.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get filesHomeSections;

  /// No description provided for @filesHomePersonalSpaceHint.
  ///
  /// In en, this message translates to:
  /// **'Your private files'**
  String get filesHomePersonalSpaceHint;

  /// No description provided for @filesHomeAllFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Browse all files and folders'**
  String get filesHomeAllFilesHint;

  /// No description provided for @filesHomeRecentHint.
  ///
  /// In en, this message translates to:
  /// **'Recently added or changed'**
  String get filesHomeRecentHint;

  /// No description provided for @filesHomeFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Starred files'**
  String get filesHomeFavoritesHint;

  /// No description provided for @filesHomeTrashHint.
  ///
  /// In en, this message translates to:
  /// **'Deleted items'**
  String get filesHomeTrashHint;

  /// No description provided for @errorInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid response from server'**
  String get errorInvalidResponse;

  /// No description provided for @errorEmptyResponse.
  ///
  /// In en, this message translates to:
  /// **'Server returned no result'**
  String get errorEmptyResponse;

  /// No description provided for @errorOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed'**
  String get errorOperationFailed;

  /// No description provided for @commonFailureWithReason.
  ///
  /// In en, this message translates to:
  /// **'{label}: {reason}'**
  String commonFailureWithReason(String label, String reason);

  /// No description provided for @errorNetworkTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out. Check your network and try again'**
  String get errorNetworkTimeout;

  /// No description provided for @errorNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Network error. Please try again later'**
  String get errorNetworkError;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get errorUnknown;

  /// No description provided for @errorPreferenceVersionConflict.
  ///
  /// In en, this message translates to:
  /// **'Preferences were updated elsewhere. Refresh and try again'**
  String get errorPreferenceVersionConflict;

  /// No description provided for @errorDownloadTicketInvalid.
  ///
  /// In en, this message translates to:
  /// **'The download link is invalid. Please retry'**
  String get errorDownloadTicketInvalid;

  /// No description provided for @errorDownloadRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'The server cannot resume this download. Please retry'**
  String get errorDownloadRangeInvalid;

  /// No description provided for @errorDownloadTicketChanged.
  ///
  /// In en, this message translates to:
  /// **'The file has changed. Please download it again'**
  String get errorDownloadTicketChanged;

  /// No description provided for @errorDownloadIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The download did not complete. Please retry'**
  String get errorDownloadIncomplete;

  /// No description provided for @errorDownloadSizeMismatch.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file size does not match. Please retry'**
  String get errorDownloadSizeMismatch;

  /// No description provided for @errorDownloadDigestMismatch.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file failed integrity verification. Please retry'**
  String get errorDownloadDigestMismatch;

  /// No description provided for @errorBookDownloadTimeout.
  ///
  /// In en, this message translates to:
  /// **'Book download timed out. Please retry'**
  String get errorBookDownloadTimeout;

  /// No description provided for @errorBookDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Book download failed. Please retry'**
  String get errorBookDownloadFailed;

  /// No description provided for @errorNeedPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter share password'**
  String get errorNeedPassword;

  /// No description provided for @errorPasswordInvalid.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password'**
  String get errorPasswordInvalid;

  /// No description provided for @errorOldPasswordInvalid.
  ///
  /// In en, this message translates to:
  /// **'Incorrect current password'**
  String get errorOldPasswordInvalid;

  /// No description provided for @errorShareSessionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid share session'**
  String get errorShareSessionInvalid;

  /// No description provided for @errorUnnamedFile.
  ///
  /// In en, this message translates to:
  /// **'Unnamed'**
  String get errorUnnamedFile;

  /// No description provided for @errorUnnamedResource.
  ///
  /// In en, this message translates to:
  /// **'Unnamed resource'**
  String get errorUnnamedResource;

  /// No description provided for @errorUploadUrlMissing.
  ///
  /// In en, this message translates to:
  /// **'Invalid upload URL'**
  String get errorUploadUrlMissing;

  /// No description provided for @filesVersionUploadIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The new version was not uploaded'**
  String get filesVersionUploadIncomplete;

  /// No description provided for @filesUploadNewVersion.
  ///
  /// In en, this message translates to:
  /// **'Upload new version'**
  String get filesUploadNewVersion;

  /// No description provided for @filesUploadNewVersionSuccess.
  ///
  /// In en, this message translates to:
  /// **'New version uploaded'**
  String get filesUploadNewVersionSuccess;

  /// No description provided for @errorSecurityScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Security scan did not finish. The file is kept; check the library later or import again.'**
  String get errorSecurityScanFailed;

  /// No description provided for @errorOtherCategory.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get errorOtherCategory;

  /// No description provided for @musicBatchFailedTitles.
  ///
  /// In en, this message translates to:
  /// **'Failed: {titles}'**
  String musicBatchFailedTitles(Object titles);

  /// No description provided for @readerPdfTitle.
  ///
  /// In en, this message translates to:
  /// **'PDF Reader'**
  String get readerPdfTitle;

  /// No description provided for @readerPdfLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load PDF'**
  String get readerPdfLoadFailed;

  /// No description provided for @readerPdfDataNotReady.
  ///
  /// In en, this message translates to:
  /// **'PDF data is not ready'**
  String get readerPdfDataNotReady;

  /// No description provided for @readerPdfPageIndicator.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String readerPdfPageIndicator(Object page, Object total);

  /// No description provided for @errorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Service temporarily unavailable. Please try again later; files remain safely isolated'**
  String get errorServiceUnavailable;

  /// No description provided for @errorCannotConnect.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the backend. Check that the service is running or your network'**
  String get errorCannotConnect;

  /// No description provided for @errorRequestCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get errorRequestCancelled;

  /// No description provided for @errorBadCertificate.
  ///
  /// In en, this message translates to:
  /// **'Backend certificate validation failed. Check service configuration'**
  String get errorBadCertificate;

  /// No description provided for @errorServerCode.
  ///
  /// In en, this message translates to:
  /// **'Server returned error {code}'**
  String errorServerCode(Object code);

  /// No description provided for @errorRequestFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Request failed. Please try again later'**
  String get errorRequestFailedRetry;

  /// No description provided for @errorWebPdfTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Web reader supports PDF files up to 128 MiB'**
  String get errorWebPdfTooLarge;

  /// No description provided for @errorWebBookTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Web reader supports EPUB or TXT files up to 32 MiB'**
  String get errorWebBookTooLarge;

  /// No description provided for @errorFileNotFound.
  ///
  /// In en, this message translates to:
  /// **'File not found'**
  String get errorFileNotFound;

  /// No description provided for @errorConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict. Please refresh and try again'**
  String get errorConflict;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Not signed in or session expired'**
  String get errorUnauthorized;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'Not allowed to perform this action'**
  String get errorForbidden;

  /// No description provided for @errorDownloadPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Downloading this file requires the download permission in the shared space'**
  String get errorDownloadPermissionRequired;

  /// No description provided for @errorParamError.
  ///
  /// In en, this message translates to:
  /// **'Invalid request parameters'**
  String get errorParamError;

  /// No description provided for @errorBadRequest.
  ///
  /// In en, this message translates to:
  /// **'The request could not be processed'**
  String get errorBadRequest;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please try again later'**
  String get errorRateLimited;

  /// No description provided for @errorDependencyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A required service is unavailable. Please try again later'**
  String get errorDependencyUnavailable;

  /// No description provided for @errorMediaProviderUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the metadata service. Check the server network or proxy settings'**
  String get errorMediaProviderUnreachable;

  /// No description provided for @errorMediaProviderAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'The metadata service rejected the credentials'**
  String get errorMediaProviderAuthFailed;

  /// No description provided for @errorMediaProviderRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The metadata service is rate limiting requests. Try again later'**
  String get errorMediaProviderRateLimited;

  /// No description provided for @errorMediaProviderConfigInvalid.
  ///
  /// In en, this message translates to:
  /// **'The metadata service configuration is invalid. Check the admin settings'**
  String get errorMediaProviderConfigInvalid;

  /// No description provided for @errorRegistrationDisabled.
  ///
  /// In en, this message translates to:
  /// **'Registration is disabled on this server'**
  String get errorRegistrationDisabled;

  /// No description provided for @errorInternalError.
  ///
  /// In en, this message translates to:
  /// **'Server error. Please try again later'**
  String get errorInternalError;

  /// No description provided for @errorTaskStatusIllegal.
  ///
  /// In en, this message translates to:
  /// **'This task cannot be changed in its current state'**
  String get errorTaskStatusIllegal;

  /// No description provided for @errorTaskAlreadyCompleted.
  ///
  /// In en, this message translates to:
  /// **'This task is already finished'**
  String get errorTaskAlreadyCompleted;

  /// No description provided for @errorTaskDependencyNotReady.
  ///
  /// In en, this message translates to:
  /// **'A dependent task has not finished yet'**
  String get errorTaskDependencyNotReady;

  /// No description provided for @errorConfigNotFound.
  ///
  /// In en, this message translates to:
  /// **'Configuration item not found'**
  String get errorConfigNotFound;

  /// No description provided for @errorConfigValueInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid configuration value'**
  String get errorConfigValueInvalid;

  /// No description provided for @errorFileUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Please try again'**
  String get errorFileUploadFailed;

  /// No description provided for @errorFileSizeExceeded.
  ///
  /// In en, this message translates to:
  /// **'The file is larger than the allowed limit'**
  String get errorFileSizeExceeded;

  /// No description provided for @errorFileQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage quota'**
  String get errorFileQuotaExceeded;

  /// No description provided for @errorFilePathInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid file path'**
  String get errorFilePathInvalid;

  /// No description provided for @errorFileObjectMissing.
  ///
  /// In en, this message translates to:
  /// **'The file content is missing'**
  String get errorFileObjectMissing;

  /// No description provided for @errorFileSecurityRejected.
  ///
  /// In en, this message translates to:
  /// **'The file did not pass the security scan'**
  String get errorFileSecurityRejected;

  /// No description provided for @errorMediaTranscodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Media conversion failed'**
  String get errorMediaTranscodeFailed;

  /// No description provided for @errorMusicRecommendationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Recommendations are temporarily unavailable'**
  String get errorMusicRecommendationUnavailable;

  /// No description provided for @errorMediaFormatUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This media format is not supported'**
  String get errorMediaFormatUnsupported;

  /// No description provided for @errorReadingProgressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Reading progress could not be saved'**
  String get errorReadingProgressInvalid;

  /// No description provided for @errorChapterTextUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Chapter text is unavailable'**
  String get errorChapterTextUnavailable;

  /// No description provided for @errorBackdropUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported wallpaper format'**
  String get errorBackdropUnsupportedFormat;

  /// No description provided for @errorBackdropQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper storage quota is full'**
  String get errorBackdropQuotaExceeded;

  /// No description provided for @errorBackdropFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The wallpaper file is too large'**
  String get errorBackdropFileTooLarge;

  /// No description provided for @errorBackdropScanUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Security scan is unavailable. Please try again later'**
  String get errorBackdropScanUnavailable;

  /// No description provided for @errorBackdropMalwareDetected.
  ///
  /// In en, this message translates to:
  /// **'Malware detected, upload rejected'**
  String get errorBackdropMalwareDetected;

  /// No description provided for @errorBackdropScanFailed.
  ///
  /// In en, this message translates to:
  /// **'The security scan failed, upload rejected'**
  String get errorBackdropScanFailed;

  /// No description provided for @errorTwoFactorInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'Incorrect verification code'**
  String get errorTwoFactorInvalidCode;

  /// No description provided for @errorTwoFactorNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Two-factor verification is not set up yet'**
  String get errorTwoFactorNotConfigured;

  /// No description provided for @errorTwoFactorAlreadyEnabled.
  ///
  /// In en, this message translates to:
  /// **'Two-factor verification is already enabled'**
  String get errorTwoFactorAlreadyEnabled;

  /// No description provided for @filesOpListVersions.
  ///
  /// In en, this message translates to:
  /// **'View versions'**
  String get filesOpListVersions;

  /// No description provided for @filesOpRestoreVersion.
  ///
  /// In en, this message translates to:
  /// **'Restore version'**
  String get filesOpRestoreVersion;

  /// No description provided for @filesOpSaveVersion.
  ///
  /// In en, this message translates to:
  /// **'Save as new version'**
  String get filesOpSaveVersion;

  /// No description provided for @filesVersionsTitle.
  ///
  /// In en, this message translates to:
  /// **'File versions'**
  String get filesVersionsTitle;

  /// No description provided for @filesVersionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No history versions yet'**
  String get filesVersionsEmpty;

  /// No description provided for @filesVersionCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get filesVersionCurrent;

  /// No description provided for @filesVersionRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get filesVersionRestore;

  /// No description provided for @filesVersionRestoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore to v{version}?'**
  String filesVersionRestoreConfirmTitle(Object version);

  /// No description provided for @filesVersionRestoreConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The current content of “{name}” will be replaced by this version.'**
  String filesVersionRestoreConfirmMessage(Object name);

  /// No description provided for @filesVersionsRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get filesVersionsRestore;

  /// No description provided for @filesVersionsCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get filesVersionsCurrent;

  /// No description provided for @filesVersionsRestored.
  ///
  /// In en, this message translates to:
  /// **'Version restored'**
  String get filesVersionsRestored;

  /// No description provided for @desktopCloseDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Close OmniNest'**
  String get desktopCloseDialogTitle;

  /// No description provided for @desktopCloseDialogBody.
  ///
  /// In en, this message translates to:
  /// **'When minimized to the tray, OmniNest keeps running in the background and the window can be restored from the tray at any time.'**
  String get desktopCloseDialogBody;

  /// No description provided for @desktopCloseDialogMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize to tray'**
  String get desktopCloseDialogMinimize;

  /// No description provided for @desktopCloseDialogExit.
  ///
  /// In en, this message translates to:
  /// **'Exit app'**
  String get desktopCloseDialogExit;

  /// No description provided for @desktopCloseDialogRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember my choice and don\'t ask again'**
  String get desktopCloseDialogRemember;

  /// No description provided for @desktopCloseBehaviorTitle.
  ///
  /// In en, this message translates to:
  /// **'Window close behavior'**
  String get desktopCloseBehaviorTitle;

  /// No description provided for @desktopCloseBehaviorAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get desktopCloseBehaviorAsk;

  /// No description provided for @desktopCloseBehaviorExit.
  ///
  /// In en, this message translates to:
  /// **'Exit directly'**
  String get desktopCloseBehaviorExit;

  /// No description provided for @trayShowMainWindow.
  ///
  /// In en, this message translates to:
  /// **'Show Main Window'**
  String get trayShowMainWindow;

  /// No description provided for @trayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get trayQuit;

  /// No description provided for @serverSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to your OmniNest'**
  String get serverSetupTitle;

  /// No description provided for @serverSetupMobileTitle.
  ///
  /// In en, this message translates to:
  /// **'Find your server'**
  String get serverSetupMobileTitle;

  /// No description provided for @serverSetupMobileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Point this device at the machine that keeps your media.'**
  String get serverSetupMobileSubtitle;

  /// No description provided for @serverSetupMobileAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced · WebSocket & web address'**
  String get serverSetupMobileAdvanced;

  /// No description provided for @serverSetupMobileFooter.
  ///
  /// In en, this message translates to:
  /// **'Checks reachability, then hands you to setup'**
  String get serverSetupMobileFooter;

  /// No description provided for @serverSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your self-hosted server address; first-time setup starts here'**
  String get serverSetupSubtitle;

  /// No description provided for @serverSetupAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverSetupAddressLabel;

  /// No description provided for @serverSetupAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.10:8080 or https://nest.example.com'**
  String get serverSetupAddressHint;

  /// No description provided for @serverSetupAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get serverSetupAdvanced;

  /// No description provided for @serverSetupWsLabel.
  ///
  /// In en, this message translates to:
  /// **'Realtime URL (optional)'**
  String get serverSetupWsLabel;

  /// No description provided for @serverSetupWsHint.
  ///
  /// In en, this message translates to:
  /// **'Derived from the server address by default'**
  String get serverSetupWsHint;

  /// No description provided for @serverSetupWebLabel.
  ///
  /// In en, this message translates to:
  /// **'Share page URL (optional)'**
  String get serverSetupWebLabel;

  /// No description provided for @serverSetupWebHint.
  ///
  /// In en, this message translates to:
  /// **'Derived from the server address by default'**
  String get serverSetupWebHint;

  /// No description provided for @serverSetupConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get serverSetupConnect;

  /// No description provided for @serverSetupConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get serverSetupConnecting;

  /// No description provided for @serverSetupWillConnect.
  ///
  /// In en, this message translates to:
  /// **'Will connect to: {url}'**
  String serverSetupWillConnect(String url);

  /// No description provided for @serverSetupHttpWarning.
  ///
  /// In en, this message translates to:
  /// **'This is a plaintext HTTP connection; HTTPS is recommended for public networks'**
  String get serverSetupHttpWarning;

  /// No description provided for @serverSetupErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'The address could not be parsed, please check and retry'**
  String get serverSetupErrorInvalid;

  /// No description provided for @serverSetupErrorHttpsOnly.
  ///
  /// In en, this message translates to:
  /// **'This build only allows HTTPS server addresses'**
  String get serverSetupErrorHttpsOnly;

  /// No description provided for @serverSetupErrorUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server, check the address and network'**
  String get serverSetupErrorUnreachable;

  /// No description provided for @serverSetupErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out, make sure the server is reachable'**
  String get serverSetupErrorTimeout;

  /// No description provided for @serverSetupErrorNotOmniNest.
  ///
  /// In en, this message translates to:
  /// **'The target is not an OmniNest server'**
  String get serverSetupErrorNotOmniNest;

  /// No description provided for @serverSetupErrorRejected.
  ///
  /// In en, this message translates to:
  /// **'The server returned an unexpected status, check the address'**
  String get serverSetupErrorRejected;

  /// No description provided for @profileSectionServer.
  ///
  /// In en, this message translates to:
  /// **'Server & connection'**
  String get profileSectionServer;

  /// No description provided for @serverPanelCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current server'**
  String get serverPanelCurrent;

  /// No description provided for @serverPanelBadgeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get serverPanelBadgeCustom;

  /// No description provided for @serverPanelBadgePreset.
  ///
  /// In en, this message translates to:
  /// **'Preset (unmodified)'**
  String get serverPanelBadgePreset;

  /// No description provided for @serverPanelBadgeUnconfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get serverPanelBadgeUnconfigured;

  /// No description provided for @serverPanelChange.
  ///
  /// In en, this message translates to:
  /// **'Change server'**
  String get serverPanelChange;

  /// No description provided for @serverPanelChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change server?'**
  String get serverPanelChangeTitle;

  /// No description provided for @serverPanelChangeBody.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out and local session data cleared, then re-enter the server address.'**
  String get serverPanelChangeBody;

  /// No description provided for @serverPanelChangeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out & change'**
  String get serverPanelChangeConfirm;

  /// No description provided for @serverPanelChangeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get serverPanelChangeCancel;

  /// No description provided for @adminAuditActionConfigUpdate.
  ///
  /// In en, this message translates to:
  /// **'Config updated'**
  String get adminAuditActionConfigUpdate;

  /// No description provided for @adminAuditActionExternalStorageCreate.
  ///
  /// In en, this message translates to:
  /// **'External storage created'**
  String get adminAuditActionExternalStorageCreate;

  /// No description provided for @adminAuditActionExternalStorageStatusUpdate.
  ///
  /// In en, this message translates to:
  /// **'External storage status updated'**
  String get adminAuditActionExternalStorageStatusUpdate;

  /// No description provided for @adminAuditActionExternalStorageDelete.
  ///
  /// In en, this message translates to:
  /// **'External storage deleted'**
  String get adminAuditActionExternalStorageDelete;

  /// No description provided for @adminAuditActionQuotaUpdate.
  ///
  /// In en, this message translates to:
  /// **'Quota updated'**
  String get adminAuditActionQuotaUpdate;

  /// No description provided for @adminAuditActionRolePermissionsUpdate.
  ///
  /// In en, this message translates to:
  /// **'Role permissions updated'**
  String get adminAuditActionRolePermissionsUpdate;

  /// No description provided for @adminAuditActionTaskRetry.
  ///
  /// In en, this message translates to:
  /// **'Task retried'**
  String get adminAuditActionTaskRetry;

  /// No description provided for @adminAuditActionUserCreate.
  ///
  /// In en, this message translates to:
  /// **'User created'**
  String get adminAuditActionUserCreate;

  /// No description provided for @adminAuditActionUserRolesUpdate.
  ///
  /// In en, this message translates to:
  /// **'User roles updated'**
  String get adminAuditActionUserRolesUpdate;

  /// No description provided for @adminAuditActionUserRoleUpdate.
  ///
  /// In en, this message translates to:
  /// **'User role changed'**
  String get adminAuditActionUserRoleUpdate;

  /// No description provided for @adminAuditActionUserStatusUpdate.
  ///
  /// In en, this message translates to:
  /// **'User status updated'**
  String get adminAuditActionUserStatusUpdate;

  /// No description provided for @adminAuditActionUserDelete.
  ///
  /// In en, this message translates to:
  /// **'User deleted'**
  String get adminAuditActionUserDelete;

  /// No description provided for @adminAuditActionSessionRevoke.
  ///
  /// In en, this message translates to:
  /// **'Session revoked'**
  String get adminAuditActionSessionRevoke;

  /// No description provided for @adminAuditActionSessionCleanup.
  ///
  /// In en, this message translates to:
  /// **'Session cleanup'**
  String get adminAuditActionSessionCleanup;

  /// No description provided for @adminAuditActionAuditLogCleanup.
  ///
  /// In en, this message translates to:
  /// **'Audit log cleanup'**
  String get adminAuditActionAuditLogCleanup;

  /// No description provided for @adminAuditActionLoginAuditCleanup.
  ///
  /// In en, this message translates to:
  /// **'Login log cleanup'**
  String get adminAuditActionLoginAuditCleanup;

  /// No description provided for @adminAuditActionUnknown.
  ///
  /// In en, this message translates to:
  /// **'System action'**
  String get adminAuditActionUnknown;

  /// No description provided for @adminAuditDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit detail'**
  String get adminAuditDetailTitle;

  /// No description provided for @adminAuditFieldAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get adminAuditFieldAction;

  /// No description provided for @adminAuditFieldTime.
  ///
  /// In en, this message translates to:
  /// **'Timestamp'**
  String get adminAuditFieldTime;

  /// No description provided for @adminAuditFieldActor.
  ///
  /// In en, this message translates to:
  /// **'Actor'**
  String get adminAuditFieldActor;

  /// No description provided for @adminAuditFieldIp.
  ///
  /// In en, this message translates to:
  /// **'Client IP'**
  String get adminAuditFieldIp;

  /// No description provided for @adminAuditChangeSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Change snapshot'**
  String get adminAuditChangeSnapshot;

  /// No description provided for @adminAuditOldValue.
  ///
  /// In en, this message translates to:
  /// **'Old value'**
  String get adminAuditOldValue;

  /// No description provided for @adminAuditNewValue.
  ///
  /// In en, this message translates to:
  /// **'New value'**
  String get adminAuditNewValue;

  /// No description provided for @adminAuditPayload.
  ///
  /// In en, this message translates to:
  /// **'Raw payload'**
  String get adminAuditPayload;

  /// No description provided for @adminAuditPayloadEmpty.
  ///
  /// In en, this message translates to:
  /// **'This entry has no extended payload.'**
  String get adminAuditPayloadEmpty;

  /// No description provided for @adminCleanupTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get adminCleanupTarget;

  /// No description provided for @adminCleanupRetention.
  ///
  /// In en, this message translates to:
  /// **'Retention'**
  String get adminCleanupRetention;

  /// No description provided for @adminCleanupPreviewCount.
  ///
  /// In en, this message translates to:
  /// **'Estimated rows'**
  String get adminCleanupPreviewCount;

  /// No description provided for @adminCleanupPhysicalWarning.
  ///
  /// In en, this message translates to:
  /// **'Records beyond the retention window are physically deleted and cannot be recovered.'**
  String get adminCleanupPhysicalWarning;

  /// No description provided for @adminCleanupExportHint.
  ///
  /// In en, this message translates to:
  /// **'Export the current page as CSV before cleanup to keep a copy.'**
  String get adminCleanupExportHint;

  /// No description provided for @adminCleanupSessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Only expired and revoked sessions are removed; active sessions are unaffected.'**
  String get adminCleanupSessionsHint;

  /// No description provided for @adminCleanupTargetSessions.
  ///
  /// In en, this message translates to:
  /// **'Expired & revoked sessions'**
  String get adminCleanupTargetSessions;

  /// No description provided for @adminTaskDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Task detail'**
  String get adminTaskDetailTitle;

  /// No description provided for @adminTaskFieldHandler.
  ///
  /// In en, this message translates to:
  /// **'Handler'**
  String get adminTaskFieldHandler;

  /// No description provided for @adminTaskFieldQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get adminTaskFieldQueue;

  /// No description provided for @adminTaskFieldRetryCount.
  ///
  /// In en, this message translates to:
  /// **'Retry rounds'**
  String get adminTaskFieldRetryCount;

  /// No description provided for @adminTaskCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel task'**
  String get adminTaskCancel;

  /// No description provided for @adminTaskCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this task'**
  String get adminTaskCancelConfirmTitle;

  /// No description provided for @adminTaskCancelConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The task will stop before execution and cannot be resumed.'**
  String get adminTaskCancelConfirmMessage;

  /// No description provided for @adminTaskDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get adminTaskDiscard;

  /// No description provided for @adminTaskDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard DLQ task'**
  String get adminTaskDiscardTitle;

  /// No description provided for @adminTaskDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'A discarded task reaches a terminal state and can never be retried.'**
  String get adminTaskDiscardMessage;

  /// No description provided for @adminTaskStatusDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Discarded'**
  String get adminTaskStatusDiscarded;

  /// No description provided for @adminTaskStatusRetryWait.
  ///
  /// In en, this message translates to:
  /// **'Retry waiting'**
  String get adminTaskStatusRetryWait;

  /// No description provided for @adminMetricQueuedReady.
  ///
  /// In en, this message translates to:
  /// **'Queued / ready'**
  String get adminMetricQueuedReady;

  /// No description provided for @adminMetricDlq.
  ///
  /// In en, this message translates to:
  /// **'Dead letter'**
  String get adminMetricDlq;

  /// No description provided for @adminSessionMetricRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get adminSessionMetricRevoked;

  /// No description provided for @adminSessionClientMix.
  ///
  /// In en, this message translates to:
  /// **'Client mix'**
  String get adminSessionClientMix;

  /// No description provided for @adminSessionPlatformWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get adminSessionPlatformWeb;

  /// No description provided for @adminSessionPlatformPc.
  ///
  /// In en, this message translates to:
  /// **'PC'**
  String get adminSessionPlatformPc;

  /// No description provided for @adminSessionPlatformMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get adminSessionPlatformMobile;

  /// No description provided for @notificationUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String notificationUnreadCount(Object count);

  /// No description provided for @notificationFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String notificationFilterAll(Object count);

  /// No description provided for @notificationFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread ({count})'**
  String notificationFilterUnread(Object count);

  /// No description provided for @notificationFilterAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'View all notifications'**
  String get notificationFilterAllTooltip;

  /// No description provided for @notificationFilterUnreadTooltip.
  ///
  /// In en, this message translates to:
  /// **'View unread notifications only'**
  String get notificationFilterUnreadTooltip;

  /// No description provided for @notificationTotalSummary.
  ///
  /// In en, this message translates to:
  /// **'TOTAL: {count} ITEMS'**
  String notificationTotalSummary(Object count);

  /// No description provided for @notificationPrevPage.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get notificationPrevPage;

  /// No description provided for @notificationNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get notificationNextPage;

  /// No description provided for @moduleMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get moduleMusicTitle;

  /// No description provided for @modulePhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get modulePhotosTitle;

  /// No description provided for @moduleMoviesTitle.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get moduleMoviesTitle;

  /// No description provided for @musicModuleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{trackCount} tracks · {albumCount} albums'**
  String musicModuleSubtitle(Object trackCount, Object albumCount);

  /// No description provided for @photosModuleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{photoCount} photos · {albumCount} albums'**
  String photosModuleSubtitle(Object photoCount, Object albumCount);

  /// No description provided for @moviesModuleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{titleCount} titles · {continueCount} in progress'**
  String moviesModuleSubtitle(Object titleCount, Object continueCount);

  /// No description provided for @notificationGroupToday.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get notificationGroupToday;

  /// No description provided for @notificationGroupYesterday.
  ///
  /// In en, this message translates to:
  /// **'YESTERDAY'**
  String get notificationGroupYesterday;

  /// No description provided for @notificationGroupEarlier.
  ///
  /// In en, this message translates to:
  /// **'EARLIER'**
  String get notificationGroupEarlier;

  /// No description provided for @notificationSubtitleAllRead.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get notificationSubtitleAllRead;

  /// No description provided for @notificationDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete this notification? This cannot be undone.'**
  String get notificationDeleteConfirmMessage;

  /// No description provided for @profileHeaderAccount.
  ///
  /// In en, this message translates to:
  /// **'Account Profile'**
  String get profileHeaderAccount;

  /// No description provided for @profileHeaderAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileHeaderAppearance;

  /// No description provided for @profileHeaderNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notification Preferences'**
  String get profileHeaderNotifications;

  /// No description provided for @profileHeaderSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security & Sessions'**
  String get profileHeaderSecurity;

  /// No description provided for @profileHeaderServer.
  ///
  /// In en, this message translates to:
  /// **'Server Configuration'**
  String get profileHeaderServer;

  /// No description provided for @profileHeaderAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileHeaderAbout;

  /// No description provided for @profileSectionAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your basic profile, avatar and account status.'**
  String get profileSectionAccountSubtitle;

  /// No description provided for @profileSectionAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust theme, language, font scale and local backdrop.'**
  String get profileSectionAppearanceSubtitle;

  /// No description provided for @profileSectionNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure notification types and foreground toasts.'**
  String get profileSectionNotificationsSubtitle;

  /// No description provided for @profileSectionSecuritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage password, two-factor authentication and active sessions.'**
  String get profileSectionSecuritySubtitle;

  /// No description provided for @profileSectionServerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View and switch the connected server.'**
  String get profileSectionServerSubtitle;

  /// No description provided for @profileSectionAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View system version and updates.'**
  String get profileSectionAboutSubtitle;

  /// No description provided for @profileGeneralInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'General Information'**
  String get profileGeneralInfoTitle;

  /// No description provided for @profileDisplayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get profileDisplayNameLabel;

  /// No description provided for @profileAvatarHint.
  ///
  /// In en, this message translates to:
  /// **'JPG/PNG/WebP up to 5MB'**
  String get profileAvatarHint;

  /// No description provided for @profileRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get profileRoleLabel;

  /// No description provided for @profilePasswordRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get profilePasswordRowTitle;

  /// No description provided for @profileCredentialsTitle.
  ///
  /// In en, this message translates to:
  /// **'Credentials & 2FA'**
  String get profileCredentialsTitle;

  /// No description provided for @profileTwoFactorManageAction.
  ///
  /// In en, this message translates to:
  /// **'Manage 2FA'**
  String get profileTwoFactorManageAction;

  /// No description provided for @profileActiveSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Sessions'**
  String get profileActiveSessionsTitle;

  /// No description provided for @profileSessionDeviceColumn.
  ///
  /// In en, this message translates to:
  /// **'Device / Browser'**
  String get profileSessionDeviceColumn;

  /// No description provided for @profileSessionIpColumn.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get profileSessionIpColumn;

  /// No description provided for @profileSessionLoginTimeColumn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get profileSessionLoginTimeColumn;

  /// No description provided for @profileSessionExpiresColumn.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get profileSessionExpiresColumn;

  /// No description provided for @profileSessionLastActiveColumn.
  ///
  /// In en, this message translates to:
  /// **'Last active'**
  String get profileSessionLastActiveColumn;

  /// No description provided for @profileSessionStatusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get profileSessionStatusColumn;

  /// No description provided for @profileSessionActionColumn.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get profileSessionActionColumn;

  /// No description provided for @profileSessionCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get profileSessionCurrent;

  /// No description provided for @notificationActionViewFiles.
  ///
  /// In en, this message translates to:
  /// **'View files'**
  String get notificationActionViewFiles;

  /// No description provided for @notificationActionOpenMedia.
  ///
  /// In en, this message translates to:
  /// **'Open media center'**
  String get notificationActionOpenMedia;

  /// No description provided for @notificationActionManageSessions.
  ///
  /// In en, this message translates to:
  /// **'Manage sessions'**
  String get notificationActionManageSessions;

  /// No description provided for @notificationActionViewShares.
  ///
  /// In en, this message translates to:
  /// **'View shares'**
  String get notificationActionViewShares;

  /// No description provided for @profileUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save profile'**
  String get profileUpdateFailed;

  /// No description provided for @profileUpdateSuccess.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get profileUpdateSuccess;

  /// No description provided for @notificationCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationCenterTitle;

  /// No description provided for @profileBreadcrumbTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile & Settings'**
  String get profileBreadcrumbTitle;

  /// No description provided for @videoAutoImportStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Import result could not be confirmed yet; check the notification and task center later'**
  String get videoAutoImportStatusUnknown;

  /// No description provided for @readerAnnotationSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save the annotation, please retry'**
  String get readerAnnotationSaveFailed;

  /// No description provided for @readerAnnotationDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete the annotation, please retry'**
  String get readerAnnotationDeleteFailed;

  /// No description provided for @musicFavoriteToggleFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to toggle favorite, please retry'**
  String get musicFavoriteToggleFailed;

  /// No description provided for @readerImportCandidatesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load import candidates'**
  String get readerImportCandidatesLoadFailed;

  /// No description provided for @syncReplayPendingWarning.
  ///
  /// In en, this message translates to:
  /// **'{count} offline operations are pending and will retry automatically when back online'**
  String syncReplayPendingWarning(Object count);

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @profileEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get profileEditProfile;

  /// No description provided for @profileEditProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get profileEditProfileTitle;

  /// No description provided for @profileSessionLoginAt.
  ///
  /// In en, this message translates to:
  /// **'Signed in {time}'**
  String profileSessionLoginAt(Object time);

  /// No description provided for @profileDisplayNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Display name must be 1-120 characters'**
  String get profileDisplayNameInvalid;

  /// No description provided for @profileEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid email format'**
  String get profileEmailInvalid;

  /// No description provided for @profileSessionExpiresAt.
  ///
  /// In en, this message translates to:
  /// **'Expires {time}'**
  String profileSessionExpiresAt(Object time);

  /// No description provided for @notificationTypeMediaImportCompleted.
  ///
  /// In en, this message translates to:
  /// **'Media import completed'**
  String get notificationTypeMediaImportCompleted;

  /// No description provided for @notificationTypeMediaImportCompletedDesc.
  ///
  /// In en, this message translates to:
  /// **'An uploaded file was imported into the library automatically'**
  String get notificationTypeMediaImportCompletedDesc;

  /// No description provided for @notificationTypeMediaImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Media import failed'**
  String get notificationTypeMediaImportFailed;

  /// No description provided for @notificationTypeMediaImportFailedDesc.
  ///
  /// In en, this message translates to:
  /// **'An uploaded file could not be imported automatically'**
  String get notificationTypeMediaImportFailedDesc;

  /// No description provided for @notificationMediaImportCompleted.
  ///
  /// In en, this message translates to:
  /// **'Media was imported into the library automatically'**
  String get notificationMediaImportCompleted;

  /// No description provided for @notificationMediaImportCompletedWithName.
  ///
  /// In en, this message translates to:
  /// **'File {fileName} was imported into the library automatically'**
  String notificationMediaImportCompletedWithName(Object fileName);

  /// No description provided for @notificationMediaImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Automatic media import failed; check the file and re-upload or import manually'**
  String get notificationMediaImportFailed;

  /// No description provided for @notificationMediaImportFailedWithName.
  ///
  /// In en, this message translates to:
  /// **'Automatic import of file {fileName} failed; check the file and re-upload or import manually'**
  String notificationMediaImportFailedWithName(Object fileName);

  /// No description provided for @favoriteAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites'**
  String get favoriteAdded;

  /// No description provided for @favoriteRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get favoriteRemoved;

  /// No description provided for @mobileNavLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get mobileNavLibrary;

  /// No description provided for @mobileSpaceLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your media, together'**
  String get mobileSpaceLibrarySubtitle;

  /// No description provided for @mobileSpaceReaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A quieter space'**
  String get mobileSpaceReaderSubtitle;

  /// No description provided for @mobileSpaceFilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your digital workspace'**
  String get mobileSpaceFilesSubtitle;

  /// No description provided for @toolsEntryLabel.
  ///
  /// In en, this message translates to:
  /// **'Workspace tools'**
  String get toolsEntryLabel;

  /// No description provided for @toolsEntrySub.
  ///
  /// In en, this message translates to:
  /// **'Low-frequency management pages'**
  String get toolsEntrySub;

  /// No description provided for @toolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Workspace tools'**
  String get toolsTitle;

  /// No description provided for @toolsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pages that have no first-level entry inside their module'**
  String get toolsSubtitle;

  /// No description provided for @toolsIntroEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Supplementary list'**
  String get toolsIntroEyebrow;

  /// No description provided for @toolsIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'The less-used entries, in one place.'**
  String get toolsIntroTitle;

  /// No description provided for @toolsIntroBody.
  ///
  /// In en, this message translates to:
  /// **'Manage files, films, music and this server without leaving the interface you already know.'**
  String get toolsIntroBody;

  /// No description provided for @toolsGroupFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get toolsGroupFiles;

  /// No description provided for @toolsGroupMedia.
  ///
  /// In en, this message translates to:
  /// **'Movies & music'**
  String get toolsGroupMedia;

  /// No description provided for @toolsGroupPhotosReader.
  ///
  /// In en, this message translates to:
  /// **'Photos & reader'**
  String get toolsGroupPhotosReader;

  /// No description provided for @toolsVideoCollectionsDetail.
  ///
  /// In en, this message translates to:
  /// **'Curated sets and seasons'**
  String get toolsVideoCollectionsDetail;

  /// No description provided for @toolsMusicScanDetail.
  ///
  /// In en, this message translates to:
  /// **'Sources, scans and matches'**
  String get toolsMusicScanDetail;

  /// No description provided for @toolsScraperDetail.
  ///
  /// In en, this message translates to:
  /// **'Matched, pending and failed'**
  String get toolsScraperDetail;

  /// No description provided for @accountSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSheetTitle;

  /// No description provided for @accountEntryNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get accountEntryNotifications;

  /// No description provided for @accountEntryDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get accountEntryDevices;

  /// No description provided for @accountEntryEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Backdrop library'**
  String get accountEntryEnvironment;

  /// No description provided for @accountEntrySettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get accountEntrySettings;

  /// No description provided for @accountManageAccount.
  ///
  /// In en, this message translates to:
  /// **'Manage account'**
  String get accountManageAccount;

  /// No description provided for @accountStatusHealthy.
  ///
  /// In en, this message translates to:
  /// **'OmniNest is healthy'**
  String get accountStatusHealthy;

  /// No description provided for @accountStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'OmniNest is offline'**
  String get accountStatusOffline;

  /// No description provided for @librarySegmentAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get librarySegmentAll;

  /// No description provided for @libraryBannerEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Recent album'**
  String get libraryBannerEyebrow;

  /// No description provided for @libraryBannerPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String libraryBannerPhotoCount(int count);

  /// No description provided for @libraryOpenAlbum.
  ///
  /// In en, this message translates to:
  /// **'View album'**
  String get libraryOpenAlbum;

  /// No description provided for @libraryRecentPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent photos'**
  String get libraryRecentPhotosTitle;

  /// No description provided for @libraryJustInEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Just in'**
  String get libraryJustInEyebrow;

  /// No description provided for @libraryCollectionEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Your collection'**
  String get libraryCollectionEyebrow;

  /// No description provided for @librarySectionFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorite photos'**
  String get librarySectionFavorites;

  /// No description provided for @libraryNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite photos yet'**
  String get libraryNoFavorites;

  /// No description provided for @libraryPhotosMore.
  ///
  /// In en, this message translates to:
  /// **'+{count}'**
  String libraryPhotosMore(int count);

  /// No description provided for @libraryPickUpEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get libraryPickUpEyebrow;

  /// No description provided for @libraryContinueEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get libraryContinueEyebrow;

  /// No description provided for @libraryContinueWatchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get libraryContinueWatchingTitle;

  /// No description provided for @libraryNoMovies.
  ///
  /// In en, this message translates to:
  /// **'Nothing to watch yet'**
  String get libraryNoMovies;

  /// No description provided for @libraryMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String libraryMinutesLeft(int minutes);

  /// No description provided for @libraryMadeForNowEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Made for this moment'**
  String get libraryMadeForNowEyebrow;

  /// No description provided for @libraryRecentListeningTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent listening'**
  String get libraryRecentListeningTitle;

  /// No description provided for @libraryEveningListeningTitle.
  ///
  /// In en, this message translates to:
  /// **'Evening listening'**
  String get libraryEveningListeningTitle;

  /// No description provided for @libraryNoMusic.
  ///
  /// In en, this message translates to:
  /// **'No music in your library yet'**
  String get libraryNoMusic;

  /// No description provided for @searchMobilePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get searchMobilePlaceholder;

  /// No description provided for @searchScopesTitle.
  ///
  /// In en, this message translates to:
  /// **'Search across OmniNest'**
  String get searchScopesTitle;

  /// No description provided for @searchRecentQueries.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecentQueries;

  /// No description provided for @searchLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Search is unavailable right now'**
  String get searchLoadFailed;

  /// No description provided for @searchCommandHome.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get searchCommandHome;

  /// No description provided for @searchCommandLibrary.
  ///
  /// In en, this message translates to:
  /// **'Go to Library'**
  String get searchCommandLibrary;

  /// No description provided for @searchCommandReader.
  ///
  /// In en, this message translates to:
  /// **'Go to Reader'**
  String get searchCommandReader;

  /// No description provided for @searchCommandFiles.
  ///
  /// In en, this message translates to:
  /// **'Go to Files'**
  String get searchCommandFiles;

  /// No description provided for @searchCommandPhotos.
  ///
  /// In en, this message translates to:
  /// **'Open Photos'**
  String get searchCommandPhotos;

  /// No description provided for @searchCommandMovies.
  ///
  /// In en, this message translates to:
  /// **'Open Movies'**
  String get searchCommandMovies;

  /// No description provided for @searchCommandMusic.
  ///
  /// In en, this message translates to:
  /// **'Open Music'**
  String get searchCommandMusic;

  /// No description provided for @spatialFocusEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Continue where you left off'**
  String get spatialFocusEyebrow;

  /// No description provided for @spatialNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get spatialNowPlaying;

  /// No description provided for @spatialResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get spatialResume;

  /// No description provided for @spatialPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get spatialPlay;

  /// No description provided for @spatialRecentlyEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Recently'**
  String get spatialRecentlyEyebrow;

  /// No description provided for @spatialRecentlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently touched'**
  String get spatialRecentlyTitle;

  /// No description provided for @spatialActionFind.
  ///
  /// In en, this message translates to:
  /// **'Find anything'**
  String get spatialActionFind;

  /// No description provided for @spatialActionAddMedia.
  ///
  /// In en, this message translates to:
  /// **'Add media'**
  String get spatialActionAddMedia;

  /// No description provided for @spatialViewLibrary.
  ///
  /// In en, this message translates to:
  /// **'View library'**
  String get spatialViewLibrary;

  /// No description provided for @spatialFocusReadingSub.
  ///
  /// In en, this message translates to:
  /// **'Chapter {chapter} · {percent}%'**
  String spatialFocusReadingSub(String chapter, int percent);

  /// No description provided for @spatialFocusWatchingSub.
  ///
  /// In en, this message translates to:
  /// **'{percent}% watched'**
  String spatialFocusWatchingSub(int percent);

  /// No description provided for @spatialRecentPhotos.
  ///
  /// In en, this message translates to:
  /// **'New photos'**
  String get spatialRecentPhotos;

  /// No description provided for @spatialRecentFiles.
  ///
  /// In en, this message translates to:
  /// **'Recent files'**
  String get spatialRecentFiles;

  /// No description provided for @readerSpaceContinueEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get readerSpaceContinueEyebrow;

  /// No description provided for @readerSpaceInsightEyebrow.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get readerSpaceInsightEyebrow;

  /// No description provided for @readerInsightFocus.
  ///
  /// In en, this message translates to:
  /// **'Reading activity'**
  String get readerInsightFocus;

  /// No description provided for @readerInsightInProgressCount.
  ///
  /// In en, this message translates to:
  /// **'{count} in progress'**
  String readerInsightInProgressCount(int count);

  /// No description provided for @readerInsightFinishedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} finished'**
  String readerInsightFinishedCount(int count);

  /// No description provided for @readerInsightStreak.
  ///
  /// In en, this message translates to:
  /// **'{count}-day streak'**
  String readerInsightStreak(int count);

  /// No description provided for @readerInsightBooksFinished.
  ///
  /// In en, this message translates to:
  /// **'{count} books finished in total'**
  String readerInsightBooksFinished(int count);

  /// No description provided for @readerReadNextEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Your shelves'**
  String get readerReadNextEyebrow;

  /// No description provided for @readerReadNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Read next'**
  String get readerReadNextTitle;

  /// No description provided for @readerSpaceFreshEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Just imported'**
  String get readerSpaceFreshEyebrow;

  /// No description provided for @readerSpaceFreshTitle.
  ///
  /// In en, this message translates to:
  /// **'New in your library'**
  String get readerSpaceFreshTitle;

  /// No description provided for @readerSpaceRecentEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get readerSpaceRecentEyebrow;

  /// No description provided for @readerSpaceLibraryEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Every title'**
  String get readerSpaceLibraryEyebrow;

  /// No description provided for @readerSpaceRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Books you open will show up here.'**
  String get readerSpaceRecentEmpty;

  /// No description provided for @readerSpaceAllBooks.
  ///
  /// In en, this message translates to:
  /// **'All books'**
  String get readerSpaceAllBooks;

  /// No description provided for @filesStorageQuotaLine.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} used'**
  String filesStorageQuotaLine(String used, String total);

  /// No description provided for @spatialFocusMorning.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE YOUR MORNING'**
  String get spatialFocusMorning;

  /// No description provided for @spatialFocusAfternoon.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE YOUR AFTERNOON'**
  String get spatialFocusAfternoon;

  /// No description provided for @spatialFocusEvening.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE YOUR EVENING'**
  String get spatialFocusEvening;

  /// No description provided for @spatialPlayingFrom.
  ///
  /// In en, this message translates to:
  /// **'Playing from {source}'**
  String spatialPlayingFrom(String source);

  /// No description provided for @filesHomeTabMyFiles.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get filesHomeTabMyFiles;

  /// No description provided for @filesViewList.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get filesViewList;

  /// No description provided for @filesViewGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get filesViewGrid;

  /// No description provided for @weatherSheetLocationEyebrow.
  ///
  /// In en, this message translates to:
  /// **'{city} · LOCAL WEATHER'**
  String weatherSheetLocationEyebrow(String city);

  /// No description provided for @weatherSheetHourRange.
  ///
  /// In en, this message translates to:
  /// **'Between {low}° and {high}° over the next {count} hours.'**
  String weatherSheetHourRange(int count, int low, int high);

  /// No description provided for @weatherHumidityDry.
  ///
  /// In en, this message translates to:
  /// **'Dry'**
  String get weatherHumidityDry;

  /// No description provided for @weatherHumidityComfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get weatherHumidityComfortable;

  /// No description provided for @weatherHumidityHumid.
  ///
  /// In en, this message translates to:
  /// **'Humid'**
  String get weatherHumidityHumid;

  /// No description provided for @weatherHourNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get weatherHourNow;

  /// No description provided for @weatherMetricWind.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get weatherMetricWind;

  /// No description provided for @weatherMetricHumidity.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get weatherMetricHumidity;

  /// No description provided for @weatherMetricAirQuality.
  ///
  /// In en, this message translates to:
  /// **'Air quality'**
  String get weatherMetricAirQuality;

  /// No description provided for @weatherMetricSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get weatherMetricSunset;

  /// No description provided for @weatherSunsetIn.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min away'**
  String weatherSunsetIn(int minutes);

  /// No description provided for @weatherForecastTitle.
  ///
  /// In en, this message translates to:
  /// **'Next three days'**
  String get weatherForecastTitle;

  /// No description provided for @weatherSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Visual environment'**
  String get weatherSettingsAction;

  /// No description provided for @weatherDayTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get weatherDayTomorrow;

  /// No description provided for @weatherSheetEnvironmentNote.
  ///
  /// In en, this message translates to:
  /// **'Your visual environment is following local light and weather.'**
  String get weatherSheetEnvironmentNote;

  /// No description provided for @bookDetailInLibrary.
  ///
  /// In en, this message translates to:
  /// **'IN YOUR LIBRARY'**
  String get bookDetailInLibrary;

  /// No description provided for @bookDetailHeader.
  ///
  /// In en, this message translates to:
  /// **'Book details'**
  String get bookDetailHeader;

  /// No description provided for @readerDetailActionMetadataDesc.
  ///
  /// In en, this message translates to:
  /// **'Title, author, cover and summary'**
  String get readerDetailActionMetadataDesc;

  /// No description provided for @readerDetailActionReparseDesc.
  ///
  /// In en, this message translates to:
  /// **'Rebuild cover, metadata and chapters'**
  String get readerDetailActionReparseDesc;

  /// No description provided for @bookDetailMeta.
  ///
  /// In en, this message translates to:
  /// **'{type} · added {year}'**
  String bookDetailMeta(String type, int year);

  /// No description provided for @bookDetailContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get bookDetailContinue;

  /// No description provided for @bookDetailStart.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get bookDetailStart;

  /// No description provided for @bookDetailMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get bookDetailMetadata;

  /// No description provided for @bookDetailProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get bookDetailProgressLabel;

  /// No description provided for @bookDetailLastOpened.
  ///
  /// In en, this message translates to:
  /// **'Last opened {date}'**
  String bookDetailLastOpened(String date);

  /// No description provided for @bookDetailAbout.
  ///
  /// In en, this message translates to:
  /// **'About this book'**
  String get bookDetailAbout;

  /// No description provided for @bookDetailShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get bookDetailShowMore;

  /// No description provided for @bookDetailShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get bookDetailShowLess;

  /// No description provided for @bookDetailContents.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get bookDetailContents;

  /// No description provided for @bookDetailChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get bookDetailChapters;

  /// No description provided for @readerComicVolumesAndPages.
  ///
  /// In en, this message translates to:
  /// **'Volumes & pages'**
  String get readerComicVolumesAndPages;

  /// No description provided for @readerSeriesVolumeCount.
  ///
  /// In en, this message translates to:
  /// **'{count} volumes'**
  String readerSeriesVolumeCount(int count);

  /// No description provided for @bookDetailChapterCount.
  ///
  /// In en, this message translates to:
  /// **'{count} chapters'**
  String bookDetailChapterCount(int count);

  /// No description provided for @bookDetailChapterPages.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String bookDetailChapterPages(int count);

  /// No description provided for @accountStatusSyncNote.
  ///
  /// In en, this message translates to:
  /// **'Last synced just now'**
  String get accountStatusSyncNote;

  /// No description provided for @accountStatusOfflineNote.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting when network returns'**
  String get accountStatusOfflineNote;

  /// No description provided for @accountEntryNotificationsSub.
  ///
  /// In en, this message translates to:
  /// **'{count} new updates'**
  String accountEntryNotificationsSub(int count);

  /// No description provided for @accountEntryNotificationsNone.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get accountEntryNotificationsNone;

  /// No description provided for @accountEntryDevicesSub.
  ///
  /// In en, this message translates to:
  /// **'{count} devices online'**
  String accountEntryDevicesSub(int count);

  /// No description provided for @accountEntryEnvironmentDefault.
  ///
  /// In en, this message translates to:
  /// **'Default environment'**
  String get accountEntryEnvironmentDefault;

  /// No description provided for @accountEntrySettingsSub.
  ///
  /// In en, this message translates to:
  /// **'Appearance, privacy, storage'**
  String get accountEntrySettingsSub;

  /// No description provided for @libraryEmptyPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'No photos yet'**
  String get libraryEmptyPhotosTitle;

  /// No description provided for @libraryEmptyPhotosMessage.
  ///
  /// In en, this message translates to:
  /// **'Import or upload to see your moments here.'**
  String get libraryEmptyPhotosMessage;

  /// No description provided for @libraryEmptyFavoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get libraryEmptyFavoritesTitle;

  /// No description provided for @libraryEmptyFavoritesMessage.
  ///
  /// In en, this message translates to:
  /// **'Long-press a photo to favorite it.'**
  String get libraryEmptyFavoritesMessage;

  /// No description provided for @libraryEmptyMoviesTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to watch'**
  String get libraryEmptyMoviesTitle;

  /// No description provided for @libraryEmptyMoviesMessage.
  ///
  /// In en, this message translates to:
  /// **'Register a library source and scan to build your cinema.'**
  String get libraryEmptyMoviesMessage;

  /// No description provided for @libraryEmptyMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'No music yet'**
  String get libraryEmptyMusicTitle;

  /// No description provided for @libraryEmptyMusicMessage.
  ///
  /// In en, this message translates to:
  /// **'Import tracks and they will land right here.'**
  String get libraryEmptyMusicMessage;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches yet'**
  String get searchEmptyTitle;

  /// No description provided for @searchEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Try a broader search across OmniNest.'**
  String get searchEmptyMessage;

  /// No description provided for @filesPaginationTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String filesPaginationTotal(Object count);

  /// No description provided for @filesLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String filesLoadMore(Object loaded, Object total);

  /// No description provided for @filesPaginationEnd.
  ///
  /// In en, this message translates to:
  /// **'End of list'**
  String get filesPaginationEnd;

  /// No description provided for @filesLoadMoreAction.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get filesLoadMoreAction;

  /// No description provided for @readerContinueChapter.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get readerContinueChapter;

  /// No description provided for @libraryEmptyBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'No books yet'**
  String get libraryEmptyBooksTitle;

  /// No description provided for @libraryEmptyBooksMessage.
  ///
  /// In en, this message translates to:
  /// **'Import EPUB or comics to fill your shelves.'**
  String get libraryEmptyBooksMessage;

  /// No description provided for @readerRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently read'**
  String get readerRecentTitle;

  /// No description provided for @readerNotesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Recent notes'**
  String get readerNotesEyebrow;

  /// No description provided for @readerNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Ideas worth returning to'**
  String get readerNotesTitle;

  /// No description provided for @weatherSheetLocalFallback.
  ///
  /// In en, this message translates to:
  /// **'Local weather'**
  String get weatherSheetLocalFallback;

  /// No description provided for @weatherStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Weather is disabled. Ask an administrator to enable it in the config center.'**
  String get weatherStatusDisabled;

  /// No description provided for @weatherSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get weatherSettingsTitle;

  /// No description provided for @weatherSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a city for the local forecast, or use this device\'s location.'**
  String get weatherSettingsSubtitle;

  /// No description provided for @weatherSettingsLocation.
  ///
  /// In en, this message translates to:
  /// **'Preferred city'**
  String get weatherSettingsLocation;

  /// No description provided for @weatherSettingsLocationHint.
  ///
  /// In en, this message translates to:
  /// **'City or region name'**
  String get weatherSettingsLocationHint;

  /// No description provided for @weatherSettingsSaveLocation.
  ///
  /// In en, this message translates to:
  /// **'Save location'**
  String get weatherSettingsSaveLocation;

  /// No description provided for @weatherSettingsUseDevice.
  ///
  /// In en, this message translates to:
  /// **'Use device location'**
  String get weatherSettingsUseDevice;

  /// No description provided for @weatherSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Weather location saved'**
  String get weatherSettingsSaved;

  /// No description provided for @weatherSettingsCurrentConditions.
  ///
  /// In en, this message translates to:
  /// **'Current conditions'**
  String get weatherSettingsCurrentConditions;

  /// No description provided for @weatherSettingsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading weather…'**
  String get weatherSettingsLoading;

  /// No description provided for @weatherStatusLocationMissing.
  ///
  /// In en, this message translates to:
  /// **'Location not found. Update your preferred city in settings.'**
  String get weatherStatusLocationMissing;

  /// No description provided for @weatherStatusUpstreamFailed.
  ///
  /// In en, this message translates to:
  /// **'Weather request failed. Please try again later.'**
  String get weatherStatusUpstreamFailed;

  /// No description provided for @weatherStatusRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get weatherStatusRetry;

  /// No description provided for @weatherSheetFeelsLike.
  ///
  /// In en, this message translates to:
  /// **'Feels like {temp}°'**
  String weatherSheetFeelsLike(int temp);

  /// No description provided for @musicNowPlayingMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get musicNowPlayingMoreActions;

  /// No description provided for @musicSourceSyncError.
  ///
  /// In en, this message translates to:
  /// **'Platform sync failed; the local library keeps playing.'**
  String get musicSourceSyncError;

  /// No description provided for @musicImmersiveEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Music · Immersive'**
  String get musicImmersiveEyebrow;

  /// No description provided for @musicNowPlayingEyebrow.
  ///
  /// In en, this message translates to:
  /// **'NOW PLAYING'**
  String get musicNowPlayingEyebrow;

  /// No description provided for @musicLiveLyrics.
  ///
  /// In en, this message translates to:
  /// **'LIVE LYRICS'**
  String get musicLiveLyrics;

  /// No description provided for @musicFullLyrics.
  ///
  /// In en, this message translates to:
  /// **'Full lyrics'**
  String get musicFullLyrics;

  /// No description provided for @spatialStartListening.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing yet'**
  String get spatialStartListening;

  /// No description provided for @spatialStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Start listening'**
  String get spatialStartTitle;

  /// No description provided for @spatialStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off, or begin something new'**
  String get spatialStartSubtitle;

  /// No description provided for @searchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count} RESULTS ACROSS OMNINEST'**
  String searchResultCount(int count);

  /// No description provided for @desktopToggleSidebar.
  ///
  /// In en, this message translates to:
  /// **'Toggle sidebar'**
  String get desktopToggleSidebar;

  /// No description provided for @desktopBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get desktopBack;

  /// No description provided for @desktopForward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get desktopForward;

  /// No description provided for @desktopSearchPill.
  ///
  /// In en, this message translates to:
  /// **'Search library, files, or run a command'**
  String get desktopSearchPill;

  /// No description provided for @desktopToggleTheme.
  ///
  /// In en, this message translates to:
  /// **'Toggle theme'**
  String get desktopToggleTheme;

  /// No description provided for @desktopBackgroundTasks.
  ///
  /// In en, this message translates to:
  /// **'Background tasks'**
  String get desktopBackgroundTasks;

  /// No description provided for @desktopNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get desktopNotifications;

  /// No description provided for @desktopDetailsPanel.
  ///
  /// In en, this message translates to:
  /// **'Details panel'**
  String get desktopDetailsPanel;

  /// No description provided for @desktopAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get desktopAccount;

  /// No description provided for @desktopMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get desktopMinimize;

  /// No description provided for @desktopMaximize.
  ///
  /// In en, this message translates to:
  /// **'Maximize'**
  String get desktopMaximize;

  /// No description provided for @desktopRestoreWindow.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get desktopRestoreWindow;

  /// No description provided for @desktopCloseWindow.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get desktopCloseWindow;

  /// No description provided for @desktopRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get desktopRoleOwner;

  /// No description provided for @desktopRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get desktopRoleAdmin;

  /// No description provided for @desktopRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get desktopRoleMember;

  /// No description provided for @desktopNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get desktopNavHome;

  /// No description provided for @desktopNavMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get desktopNavMovies;

  /// No description provided for @desktopNavPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get desktopNavPhotos;

  /// No description provided for @desktopNavMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get desktopNavMusic;

  /// No description provided for @desktopNavReader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get desktopNavReader;

  /// No description provided for @desktopNavFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get desktopNavFiles;

  /// No description provided for @desktopNavAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get desktopNavAdmin;

  /// No description provided for @desktopNavSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get desktopNavSettings;

  /// No description provided for @desktopPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get desktopPinned;

  /// No description provided for @desktopPinnedEveningDrift.
  ///
  /// In en, this message translates to:
  /// **'Evening Drift'**
  String get desktopPinnedEveningDrift;

  /// No description provided for @desktopPinnedGoldenHour.
  ///
  /// In en, this message translates to:
  /// **'Golden hour'**
  String get desktopPinnedGoldenHour;

  /// No description provided for @desktopPinnedContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get desktopPinnedContinue;

  /// No description provided for @desktopPinnedFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get desktopPinnedFavorites;

  /// No description provided for @desktopPinnedRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get desktopPinnedRecent;

  /// No description provided for @desktopStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get desktopStorage;

  /// No description provided for @desktopStorageCloudTitle.
  ///
  /// In en, this message translates to:
  /// **'OmniCloud'**
  String get desktopStorageCloudTitle;

  /// No description provided for @desktopStorageUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total}'**
  String desktopStorageUsage(String used, String total);

  /// No description provided for @desktopStorageUnlimited.
  ///
  /// In en, this message translates to:
  /// **'{used} used · no quota'**
  String desktopStorageUnlimited(String used);

  /// No description provided for @desktopStorageNoQuota.
  ///
  /// In en, this message translates to:
  /// **'No quota'**
  String get desktopStorageNoQuota;

  /// No description provided for @desktopStorageVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get desktopStorageVideo;

  /// No description provided for @desktopStoragePhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get desktopStoragePhotos;

  /// No description provided for @desktopStorageMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get desktopStorageMusic;

  /// No description provided for @desktopStorageDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get desktopStorageDocuments;

  /// No description provided for @desktopStorageFindDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Find duplicates'**
  String get desktopStorageFindDuplicates;

  /// No description provided for @desktopStorageDuplicatesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Duplicate scanning is not available in this build.'**
  String get desktopStorageDuplicatesUnavailable;

  /// No description provided for @desktopStorageDuplicateScanFound.
  ///
  /// In en, this message translates to:
  /// **'Found {size} of duplicates'**
  String desktopStorageDuplicateScanFound(String size);

  /// No description provided for @desktopStorageDuplicateScanNone.
  ///
  /// In en, this message translates to:
  /// **'No duplicate files found.'**
  String get desktopStorageDuplicateScanNone;

  /// No description provided for @desktopStorageDuplicateScanNonePartial.
  ///
  /// In en, this message translates to:
  /// **'No duplicates found among files with verified hashes.'**
  String get desktopStorageDuplicateScanNonePartial;

  /// No description provided for @desktopStorageDuplicateScanSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count} files could not be checked because their verified content hash is missing.'**
  String desktopStorageDuplicateScanSkipped(String count);

  /// No description provided for @desktopStorageNoBreakdown.
  ///
  /// In en, this message translates to:
  /// **'No storage categories are available.'**
  String get desktopStorageNoBreakdown;

  /// No description provided for @desktopOfflineBar.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Playback progress and reading position are saved locally and sync when you reconnect.'**
  String get desktopOfflineBar;

  /// No description provided for @desktopDockDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get desktopDockDetails;

  /// No description provided for @desktopDockQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get desktopDockQueue;

  /// No description provided for @desktopDockEmpty.
  ///
  /// In en, this message translates to:
  /// **'Select a title, track, or file to see its details here.'**
  String get desktopDockEmpty;

  /// No description provided for @desktopDockNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get desktopDockNowPlaying;

  /// No description provided for @desktopDockClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get desktopDockClear;

  /// No description provided for @desktopDockQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'The queue is empty.'**
  String get desktopDockQueueEmpty;

  /// No description provided for @desktopDockQueueClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove every track from the play queue?'**
  String get desktopDockQueueClearConfirm;

  /// No description provided for @desktopClosePanel.
  ///
  /// In en, this message translates to:
  /// **'Close panel'**
  String get desktopClosePanel;

  /// No description provided for @desktopCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get desktopCast;

  /// No description provided for @desktopFileSection.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get desktopFileSection;

  /// No description provided for @desktopPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get desktopPlayNext;

  /// No description provided for @desktopAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get desktopAddToQueue;

  /// No description provided for @desktopStartReading.
  ///
  /// In en, this message translates to:
  /// **'Start reading'**
  String get desktopStartReading;

  /// No description provided for @desktopWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Watchlist'**
  String get desktopWatchlist;

  /// No description provided for @desktopPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get desktopPlay;

  /// No description provided for @desktopPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get desktopPause;

  /// No description provided for @desktopPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get desktopPrevious;

  /// No description provided for @desktopNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get desktopNext;

  /// No description provided for @desktopFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get desktopFavorite;

  /// No description provided for @desktopMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get desktopMute;

  /// No description provided for @desktopVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get desktopVolume;

  /// No description provided for @desktopOpenNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing'**
  String get desktopOpenNowPlaying;

  /// No description provided for @desktopExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get desktopExpand;

  /// No description provided for @desktopPlayInOrder.
  ///
  /// In en, this message translates to:
  /// **'Play in order'**
  String get desktopPlayInOrder;

  /// No description provided for @desktopShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get desktopShuffle;

  /// No description provided for @desktopRepeatAll.
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get desktopRepeatAll;

  /// No description provided for @desktopRepeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get desktopRepeatOne;

  /// No description provided for @desktopClickToSwitch.
  ///
  /// In en, this message translates to:
  /// **'click to switch'**
  String get desktopClickToSwitch;

  /// No description provided for @desktopNothingPlaying.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get desktopNothingPlaying;

  /// No description provided for @desktopNothingPlayingHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a track in Music to start.'**
  String get desktopNothingPlayingHint;

  /// No description provided for @desktopMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get desktopMarkAllRead;

  /// No description provided for @desktopUnreadSummary.
  ///
  /// In en, this message translates to:
  /// **'{n} unread'**
  String desktopUnreadSummary(int n);

  /// No description provided for @desktopFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get desktopFilterAll;

  /// No description provided for @desktopFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get desktopFilterUnread;

  /// No description provided for @desktopGroupToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get desktopGroupToday;

  /// No description provided for @desktopGroupEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get desktopGroupEarlier;

  /// No description provided for @desktopNothingUnread.
  ///
  /// In en, this message translates to:
  /// **'Nothing unread. Quiet is good.'**
  String get desktopNothingUnread;

  /// No description provided for @desktopNotificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Choose which types you get'**
  String get desktopNotificationSettings;

  /// No description provided for @desktopClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get desktopClearAll;

  /// No description provided for @desktopAllTasks.
  ///
  /// In en, this message translates to:
  /// **'All tasks'**
  String get desktopAllTasks;

  /// No description provided for @desktopTasksSummary.
  ///
  /// In en, this message translates to:
  /// **'{active} active · {failed} failed'**
  String desktopTasksSummary(int active, int failed);

  /// No description provided for @desktopNothingRunning.
  ///
  /// In en, this message translates to:
  /// **'Nothing running.'**
  String get desktopNothingRunning;

  /// No description provided for @desktopRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get desktopRetry;

  /// No description provided for @desktopKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get desktopKeyboardShortcuts;

  /// No description provided for @desktopBackdropLibrary.
  ///
  /// In en, this message translates to:
  /// **'Backdrop library'**
  String get desktopBackdropLibrary;

  /// No description provided for @desktopSecuritySessions.
  ///
  /// In en, this message translates to:
  /// **'Security & sessions'**
  String get desktopSecuritySessions;

  /// No description provided for @desktopAdminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin console'**
  String get desktopAdminConsole;

  /// No description provided for @desktopSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get desktopSignOut;

  /// No description provided for @desktopReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get desktopReference;

  /// No description provided for @desktopTaskStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get desktopTaskStatusRunning;

  /// No description provided for @desktopTaskStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'queued'**
  String get desktopTaskStatusQueued;

  /// No description provided for @desktopTaskStatusPending.
  ///
  /// In en, this message translates to:
  /// **'pending'**
  String get desktopTaskStatusPending;

  /// No description provided for @desktopTaskStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'succeeded'**
  String get desktopTaskStatusCompleted;

  /// No description provided for @desktopTaskStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get desktopTaskStatusFailed;

  /// No description provided for @desktopTaskStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'cancelled'**
  String get desktopTaskStatusCancelled;

  /// No description provided for @desktopCommandPalette.
  ///
  /// In en, this message translates to:
  /// **'Command palette'**
  String get desktopCommandPalette;

  /// No description provided for @desktopPaletteHint.
  ///
  /// In en, this message translates to:
  /// **'Search or type a command…'**
  String get desktopPaletteHint;

  /// No description provided for @desktopSearchScope.
  ///
  /// In en, this message translates to:
  /// **'Search scope'**
  String get desktopSearchScope;

  /// No description provided for @desktopScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get desktopScopeAll;

  /// No description provided for @desktopScopeMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get desktopScopeMovies;

  /// No description provided for @desktopScopePhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get desktopScopePhotos;

  /// No description provided for @desktopScopeMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get desktopScopeMusic;

  /// No description provided for @desktopScopeFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get desktopScopeFiles;

  /// No description provided for @desktopScopeReader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get desktopScopeReader;

  /// No description provided for @desktopGroupGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get desktopGroupGoTo;

  /// No description provided for @desktopGroupActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get desktopGroupActions;

  /// No description provided for @desktopPaletteEmpty.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”'**
  String desktopPaletteEmpty(String query);

  /// No description provided for @desktopPaletteIdleEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this scope yet.'**
  String get desktopPaletteIdleEmpty;

  /// No description provided for @desktopSearchEverything.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get desktopSearchEverything;

  /// No description provided for @desktopPaletteNavigate.
  ///
  /// In en, this message translates to:
  /// **'navigate'**
  String get desktopPaletteNavigate;

  /// No description provided for @desktopPaletteOpen.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get desktopPaletteOpen;

  /// No description provided for @desktopPaletteClose.
  ///
  /// In en, this message translates to:
  /// **'close'**
  String get desktopPaletteClose;

  /// No description provided for @desktopActionToggleSidebar.
  ///
  /// In en, this message translates to:
  /// **'Toggle sidebar'**
  String get desktopActionToggleSidebar;

  /// No description provided for @desktopActionToggleDetails.
  ///
  /// In en, this message translates to:
  /// **'Toggle details panel'**
  String get desktopActionToggleDetails;

  /// No description provided for @desktopActionSwitchToLight.
  ///
  /// In en, this message translates to:
  /// **'Switch to light theme'**
  String get desktopActionSwitchToLight;

  /// No description provided for @desktopActionSwitchToDark.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark theme'**
  String get desktopActionSwitchToDark;

  /// No description provided for @desktopActionOpenAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance settings'**
  String get desktopActionOpenAppearance;

  /// No description provided for @desktopActionPlaybackToggle.
  ///
  /// In en, this message translates to:
  /// **'Play / pause'**
  String get desktopActionPlaybackToggle;

  /// No description provided for @desktopActionNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get desktopActionNextTrack;

  /// No description provided for @desktopActionOpenNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Open Now Playing'**
  String get desktopActionOpenNowPlaying;

  /// No description provided for @desktopActionShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get desktopActionShortcuts;

  /// No description provided for @desktopActionSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get desktopActionSignOut;

  /// No description provided for @desktopShortcutsNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get desktopShortcutsNavigation;

  /// No description provided for @desktopShortcutsInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get desktopShortcutsInterface;

  /// No description provided for @desktopShortcutsPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get desktopShortcutsPlayback;

  /// No description provided for @desktopShortcutsFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get desktopShortcutsFiles;

  /// No description provided for @desktopShortcutPalette.
  ///
  /// In en, this message translates to:
  /// **'Command palette'**
  String get desktopShortcutPalette;

  /// No description provided for @desktopShortcutGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to Home … Files'**
  String get desktopShortcutGoTo;

  /// No description provided for @desktopShortcutSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get desktopShortcutSettings;

  /// No description provided for @desktopShortcutBackForward.
  ///
  /// In en, this message translates to:
  /// **'Back / Forward'**
  String get desktopShortcutBackForward;

  /// No description provided for @desktopShortcutSidebar.
  ///
  /// In en, this message translates to:
  /// **'Toggle sidebar'**
  String get desktopShortcutSidebar;

  /// No description provided for @desktopShortcutDetails.
  ///
  /// In en, this message translates to:
  /// **'Toggle details panel'**
  String get desktopShortcutDetails;

  /// No description provided for @desktopShortcutThisSheet.
  ///
  /// In en, this message translates to:
  /// **'This sheet'**
  String get desktopShortcutThisSheet;

  /// No description provided for @desktopShortcutCloseOverlay.
  ///
  /// In en, this message translates to:
  /// **'Close overlay'**
  String get desktopShortcutCloseOverlay;

  /// No description provided for @desktopShortcutPlayPause.
  ///
  /// In en, this message translates to:
  /// **'Play / pause'**
  String get desktopShortcutPlayPause;

  /// No description provided for @desktopShortcutNextPrev.
  ///
  /// In en, this message translates to:
  /// **'Next / previous track'**
  String get desktopShortcutNextPrev;

  /// No description provided for @desktopShortcutFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get desktopShortcutFullscreen;

  /// No description provided for @desktopShortcutSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get desktopShortcutSelectAll;

  /// No description provided for @desktopShortcutRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get desktopShortcutRename;

  /// No description provided for @desktopShortcutDelete.
  ///
  /// In en, this message translates to:
  /// **'Move to recycle'**
  String get desktopShortcutDelete;

  /// No description provided for @desktopShortcutOpenItem.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get desktopShortcutOpenItem;

  /// No description provided for @desktopGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get desktopGreetingMorning;

  /// No description provided for @desktopGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get desktopGreetingAfternoon;

  /// No description provided for @desktopGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get desktopGreetingEvening;

  /// No description provided for @desktopGreetingNight.
  ///
  /// In en, this message translates to:
  /// **'Still up'**
  String get desktopGreetingNight;

  /// No description provided for @desktopGreeting.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String desktopGreeting(String greeting, String name);

  /// No description provided for @desktopHomeLeadResume.
  ///
  /// In en, this message translates to:
  /// **'{count} items in your library. “{title}” is ready to resume.'**
  String desktopHomeLeadResume(int count, String title);

  /// No description provided for @desktopHomeLeadQuiet.
  ///
  /// In en, this message translates to:
  /// **'{count} items in your library, all quiet and in order.'**
  String desktopHomeLeadQuiet(int count);

  /// No description provided for @desktopResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Resume {title}'**
  String desktopResumeTitle(String title);

  /// No description provided for @desktopHeroResumeMeta.
  ///
  /// In en, this message translates to:
  /// **'Resume · {percent}% left'**
  String desktopHeroResumeMeta(int percent);

  /// No description provided for @desktopHeroPlayMeta.
  ///
  /// In en, this message translates to:
  /// **'Play · {artist}'**
  String desktopHeroPlayMeta(String artist);

  /// No description provided for @desktopStartListening.
  ///
  /// In en, this message translates to:
  /// **'Start listening'**
  String get desktopStartListening;

  /// No description provided for @desktopStatLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get desktopStatLibrary;

  /// No description provided for @desktopStatListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get desktopStatListening;

  /// No description provided for @desktopStatReading.
  ///
  /// In en, this message translates to:
  /// **'Reading streak'**
  String get desktopStatReading;

  /// No description provided for @desktopStatDays.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get desktopStatDays;

  /// No description provided for @desktopStatLongestStreakCaption.
  ///
  /// In en, this message translates to:
  /// **'Longest: {days} days'**
  String desktopStatLongestStreakCaption(int days);

  /// No description provided for @desktopStatStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get desktopStatStorage;

  /// No description provided for @desktopStatItems.
  ///
  /// In en, this message translates to:
  /// **'{n} items'**
  String desktopStatItems(int n);

  /// No description provided for @desktopStatThisWeek.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get desktopStatThisWeek;

  /// No description provided for @desktopStatInProgress.
  ///
  /// In en, this message translates to:
  /// **'{n} in progress'**
  String desktopStatInProgress(int n);

  /// No description provided for @desktopStatOfTotal.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String desktopStatOfTotal(String total);

  /// No description provided for @desktopStatNoQuota.
  ///
  /// In en, this message translates to:
  /// **'no quota'**
  String get desktopStatNoQuota;

  /// No description provided for @desktopContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get desktopContinueWatching;

  /// No description provided for @desktopAllMovies.
  ///
  /// In en, this message translates to:
  /// **'All movies'**
  String get desktopAllMovies;

  /// No description provided for @desktopEveningListening.
  ///
  /// In en, this message translates to:
  /// **'Made for this moment'**
  String get desktopEveningListening;

  /// No description provided for @desktopOpenMusic.
  ///
  /// In en, this message translates to:
  /// **'Open music'**
  String get desktopOpenMusic;

  /// No description provided for @desktopCurrentlyReading.
  ///
  /// In en, this message translates to:
  /// **'Currently reading'**
  String get desktopCurrentlyReading;

  /// No description provided for @desktopOpenReader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get desktopOpenReader;

  /// No description provided for @desktopRecentPhotos.
  ///
  /// In en, this message translates to:
  /// **'Recent photos'**
  String get desktopRecentPhotos;

  /// No description provided for @desktopOpenPhotos.
  ///
  /// In en, this message translates to:
  /// **'Open Photos'**
  String get desktopOpenPhotos;

  /// No description provided for @desktopRecentFiles.
  ///
  /// In en, this message translates to:
  /// **'Recent files'**
  String get desktopRecentFiles;

  /// No description provided for @desktopOpenFiles.
  ///
  /// In en, this message translates to:
  /// **'Open Files'**
  String get desktopOpenFiles;

  /// No description provided for @desktopActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get desktopActivity;

  /// No description provided for @desktopFreshArrivals.
  ///
  /// In en, this message translates to:
  /// **'Fresh arrivals'**
  String get desktopFreshArrivals;

  /// No description provided for @desktopPickUpWhereYouLeft.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left'**
  String get desktopPickUpWhereYouLeft;

  /// No description provided for @desktopBooksEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get desktopBooksEyebrow;

  /// No description provided for @desktopContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get desktopContinue;

  /// No description provided for @desktopProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{n}%'**
  String desktopProgressPercent(int n);

  /// No description provided for @desktopPercentLeft.
  ///
  /// In en, this message translates to:
  /// **'{n}% left'**
  String desktopPercentLeft(int n);

  /// No description provided for @desktopChapterLabel.
  ///
  /// In en, this message translates to:
  /// **'Chapter · {title}'**
  String desktopChapterLabel(String title);

  /// No description provided for @desktopHomeEmptyContinue.
  ///
  /// In en, this message translates to:
  /// **'Nothing in progress. Open Movies to start something.'**
  String get desktopHomeEmptyContinue;

  /// No description provided for @desktopHomeEmptyPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos yet.'**
  String get desktopHomeEmptyPhotos;

  /// No description provided for @desktopHomeEmptyFiles.
  ///
  /// In en, this message translates to:
  /// **'No recent files.'**
  String get desktopHomeEmptyFiles;

  /// No description provided for @desktopHomeEmptyActivity.
  ///
  /// In en, this message translates to:
  /// **'No recent activity.'**
  String get desktopHomeEmptyActivity;

  /// No description provided for @desktopHomeEmptyMusic.
  ///
  /// In en, this message translates to:
  /// **'No tracks yet. Scan your music library to begin.'**
  String get desktopHomeEmptyMusic;

  /// No description provided for @desktopHomeEmptyBook.
  ///
  /// In en, this message translates to:
  /// **'Nothing on the shelf yet.'**
  String get desktopHomeEmptyBook;

  /// No description provided for @desktopWeatherUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Weather unavailable'**
  String get desktopWeatherUnavailable;

  /// No description provided for @desktopWeatherReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the sky…'**
  String get desktopWeatherReading;

  /// No description provided for @desktopWeatherLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get desktopWeatherLive;

  /// No description provided for @desktopWeatherStale.
  ///
  /// In en, this message translates to:
  /// **'Offline · cached'**
  String get desktopWeatherStale;

  /// No description provided for @desktopWeatherRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh weather'**
  String get desktopWeatherRefresh;

  /// No description provided for @desktopWeatherHighLow.
  ///
  /// In en, this message translates to:
  /// **'H {hi}° · L {lo}°'**
  String desktopWeatherHighLow(int hi, int lo);

  /// No description provided for @desktopWeatherFeels.
  ///
  /// In en, this message translates to:
  /// **'Feels like {n}°'**
  String desktopWeatherFeels(int n);

  /// No description provided for @desktopWeatherDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get desktopWeatherDay;

  /// No description provided for @desktopWeatherNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get desktopWeatherNight;

  /// No description provided for @desktopWeatherWind.
  ///
  /// In en, this message translates to:
  /// **'{value} km/h'**
  String desktopWeatherWind(String value);

  /// No description provided for @desktopWeatherHumidity.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String desktopWeatherHumidity(String value);

  /// No description provided for @desktopItemCount.
  ///
  /// In en, this message translates to:
  /// **'{n} items'**
  String desktopItemCount(int n);

  /// No description provided for @desktopFolderItemCount.
  ///
  /// In en, this message translates to:
  /// **'{n} items'**
  String desktopFolderItemCount(int n);

  /// No description provided for @desktopPlayTitle.
  ///
  /// In en, this message translates to:
  /// **'Play {title}'**
  String desktopPlayTitle(String title);

  /// No description provided for @desktopOpenDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get desktopOpenDetails;

  /// No description provided for @desktopQuickLook.
  ///
  /// In en, this message translates to:
  /// **'Quick look in side panel'**
  String get desktopQuickLook;

  /// No description provided for @desktopMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get desktopMoreActions;

  /// No description provided for @desktopAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get desktopAppearance;

  /// No description provided for @desktopAppearanceHint.
  ///
  /// In en, this message translates to:
  /// **'Theme, accent and atmosphere for this device.'**
  String get desktopAppearanceHint;

  /// No description provided for @mobileChromeAtmosphereLabel.
  ///
  /// In en, this message translates to:
  /// **'Atmosphere'**
  String get mobileChromeAtmosphereLabel;

  /// No description provided for @mobileChromeSurfaceLabel.
  ///
  /// In en, this message translates to:
  /// **'Surface style'**
  String get mobileChromeSurfaceLabel;

  /// No description provided for @mobileChromeSurfaceHint.
  ///
  /// In en, this message translates to:
  /// **'Glass blurs what is behind; Solid is opaque and calmer.'**
  String get mobileChromeSurfaceHint;

  /// No description provided for @mobileChromeSurfaceGlass.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get mobileChromeSurfaceGlass;

  /// No description provided for @mobileChromeSurfaceSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get mobileChromeSurfaceSolid;

  /// No description provided for @desktopTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get desktopTheme;

  /// No description provided for @desktopThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get desktopThemeDark;

  /// No description provided for @desktopThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get desktopThemeLight;

  /// No description provided for @desktopThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get desktopThemeSystem;

  /// No description provided for @desktopAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get desktopAccent;

  /// No description provided for @desktopAccentSage.
  ///
  /// In en, this message translates to:
  /// **'Sage'**
  String get desktopAccentSage;

  /// No description provided for @desktopAccentMist.
  ///
  /// In en, this message translates to:
  /// **'Mist'**
  String get desktopAccentMist;

  /// No description provided for @desktopAccentCopper.
  ///
  /// In en, this message translates to:
  /// **'Copper'**
  String get desktopAccentCopper;

  /// No description provided for @desktopAccentIris.
  ///
  /// In en, this message translates to:
  /// **'Iris'**
  String get desktopAccentIris;

  /// No description provided for @desktopUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get desktopUndo;

  /// No description provided for @desktopShortcutSeek.
  ///
  /// In en, this message translates to:
  /// **'Seek 5s'**
  String get desktopShortcutSeek;

  /// No description provided for @desktopAccentHint.
  ///
  /// In en, this message translates to:
  /// **'Soft, low-saturation tones tuned for long sessions.'**
  String get desktopAccentHint;

  /// No description provided for @desktopAtmosphere.
  ///
  /// In en, this message translates to:
  /// **'Atmosphere'**
  String get desktopAtmosphere;

  /// No description provided for @desktopDynamicBackground.
  ///
  /// In en, this message translates to:
  /// **'Artwork-tinted backgrounds'**
  String get desktopDynamicBackground;

  /// No description provided for @desktopDynamicBackgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Home, Movies, Photos, Music and Reader take their colour from covers and pictures. Off gives a calm, plain surface.'**
  String get desktopDynamicBackgroundHint;

  /// No description provided for @desktopAmbientLight.
  ///
  /// In en, this message translates to:
  /// **'Ambient light'**
  String get desktopAmbientLight;

  /// No description provided for @desktopAmbientHint.
  ///
  /// In en, this message translates to:
  /// **'Blurred artwork glow behind the interface'**
  String get desktopAmbientHint;

  /// No description provided for @desktopReduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get desktopReduceMotion;

  /// No description provided for @desktopReduceMotionHint.
  ///
  /// In en, this message translates to:
  /// **'Disable parallax and floating drift'**
  String get desktopReduceMotionHint;

  /// No description provided for @desktopCompactDensity.
  ///
  /// In en, this message translates to:
  /// **'Compact density'**
  String get desktopCompactDensity;

  /// No description provided for @desktopCompactHint.
  ///
  /// In en, this message translates to:
  /// **'Tighter rows and smaller sidebar'**
  String get desktopCompactHint;

  /// No description provided for @desktopLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get desktopLanguage;

  /// No description provided for @desktopLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Applies at once, no restart'**
  String get desktopLanguageHint;

  /// No description provided for @desktopLanguageAndText.
  ///
  /// In en, this message translates to:
  /// **'Language & text'**
  String get desktopLanguageAndText;

  /// No description provided for @desktopLanguageChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Simplified)'**
  String get desktopLanguageChinese;

  /// No description provided for @desktopLanguageChanged.
  ///
  /// In en, this message translates to:
  /// **'Language changed'**
  String get desktopLanguageChanged;

  /// No description provided for @desktopProfileDisplayNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Display name must be 1–40 characters'**
  String get desktopProfileDisplayNameInvalid;

  /// No description provided for @desktopProfileAvatarSizeError.
  ///
  /// In en, this message translates to:
  /// **'Photos must be under 2 MB'**
  String get desktopProfileAvatarSizeError;

  /// No description provided for @desktopTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get desktopTextSize;

  /// No description provided for @desktopTextSizeHint.
  ///
  /// In en, this message translates to:
  /// **'Scales the whole interface'**
  String get desktopTextSizeHint;

  /// No description provided for @desktopDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get desktopDone;

  /// No description provided for @desktopCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get desktopCancel;

  /// No description provided for @desktopPercentValue.
  ///
  /// In en, this message translates to:
  /// **'{n}%'**
  String desktopPercentValue(int n);

  /// No description provided for @desktopWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get desktopWelcomeBack;

  /// No description provided for @desktopSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get desktopSignIn;

  /// No description provided for @desktopUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get desktopUsername;

  /// No description provided for @desktopPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get desktopPassword;

  /// No description provided for @desktopAuthArtTitle.
  ///
  /// In en, this message translates to:
  /// **'Everything you keep, quietly in one place.'**
  String get desktopAuthArtTitle;

  /// No description provided for @desktopAuthArtSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Movies, photos, music, books and files from your own server.'**
  String get desktopAuthArtSubtitle;

  /// No description provided for @desktopSetUpNewServer.
  ///
  /// In en, this message translates to:
  /// **'Set up a new server'**
  String get desktopSetUpNewServer;

  /// No description provided for @desktopTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Two-factor'**
  String get desktopTwoFactor;

  /// No description provided for @desktopEnterYourCode.
  ///
  /// In en, this message translates to:
  /// **'Enter your code'**
  String get desktopEnterYourCode;

  /// No description provided for @desktopAuthCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Open your authenticator app and type the 6-digit code.'**
  String get desktopAuthCodeHint;

  /// No description provided for @desktopBackToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get desktopBackToSignIn;

  /// No description provided for @desktopVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying…'**
  String get desktopVerifying;

  /// No description provided for @desktopRouteError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on this page.'**
  String get desktopRouteError;

  /// No description provided for @desktopRouteRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get desktopRouteRetry;

  /// No description provided for @desktopQueueHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder · double-click to play'**
  String get desktopQueueHint;

  /// No description provided for @desktopStatLibrarySub.
  ///
  /// In en, this message translates to:
  /// **'{photos} photos · {movies} titles'**
  String desktopStatLibrarySub(int photos, int movies);

  /// No description provided for @desktopStatListeningSub.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get desktopStatListeningSub;

  /// No description provided for @desktopStatHours.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get desktopStatHours;

  /// No description provided for @desktopStatLibraryAddedToday.
  ///
  /// In en, this message translates to:
  /// **'+{count} today'**
  String desktopStatLibraryAddedToday(int count);

  /// No description provided for @desktopForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get desktopForYou;

  /// No description provided for @desktopSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get desktopSortRecent;

  /// No description provided for @desktopSortRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get desktopSortRating;

  /// No description provided for @desktopSortYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get desktopSortYear;

  /// No description provided for @desktopToastQueueCleared.
  ///
  /// In en, this message translates to:
  /// **'Queue cleared'**
  String get desktopToastQueueCleared;

  /// No description provided for @desktopToastAllRead.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get desktopToastAllRead;

  /// No description provided for @desktopToastNotificationsCleared.
  ///
  /// In en, this message translates to:
  /// **'Notifications cleared'**
  String get desktopToastNotificationsCleared;

  /// No description provided for @desktopPhotosLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get desktopPhotosLibrary;

  /// No description provided for @desktopPhotosCount.
  ///
  /// In en, this message translates to:
  /// **'{photos} photos · {videos} videos'**
  String desktopPhotosCount(int photos, int videos);

  /// No description provided for @desktopPhotosAlbumDetailCaption.
  ///
  /// In en, this message translates to:
  /// **'{count} photos · an album is a collection; deleting it keeps the photos.'**
  String desktopPhotosAlbumDetailCaption(int count);

  /// No description provided for @desktopPhotosAlbumDuplicate.
  ///
  /// In en, this message translates to:
  /// **'An album with this name already exists'**
  String get desktopPhotosAlbumDuplicate;

  /// No description provided for @desktopPhotosAlbumCreatedWithPhotos.
  ///
  /// In en, this message translates to:
  /// **'Album \"{name}\" created with {count} photos'**
  String desktopPhotosAlbumCreatedWithPhotos(String name, int count);

  /// No description provided for @desktopPhotosAlbumCollectionNote.
  ///
  /// In en, this message translates to:
  /// **'An album is a collection. Deleting it never deletes the photos.'**
  String get desktopPhotosAlbumCollectionNote;

  /// No description provided for @desktopMusicHeadline.
  ///
  /// In en, this message translates to:
  /// **'{tracks} tracks · {albums} albums'**
  String desktopMusicHeadline(int tracks, int albums);

  /// No description provided for @desktopMusicTracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get desktopMusicTracks;

  /// No description provided for @desktopRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get desktopRecentlyAdded;

  /// No description provided for @desktopMusicLibraryEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get desktopMusicLibraryEyebrow;

  /// No description provided for @desktopSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get desktopSeeAll;

  /// No description provided for @desktopMoviesFeatureFilms.
  ///
  /// In en, this message translates to:
  /// **'Feature films'**
  String get desktopMoviesFeatureFilms;

  /// No description provided for @desktopMoviesTitlesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} TITLES'**
  String desktopMoviesTitlesCount(int count);

  /// No description provided for @desktopUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get desktopUpNext;

  /// No description provided for @desktopOpenQueue.
  ///
  /// In en, this message translates to:
  /// **'Open queue'**
  String get desktopOpenQueue;

  /// No description provided for @desktopSeeAllCount.
  ///
  /// In en, this message translates to:
  /// **'See all ({count})'**
  String desktopSeeAllCount(int count);

  /// No description provided for @musicNoFavoritesYet.
  ///
  /// In en, this message translates to:
  /// **'No favourites yet'**
  String get musicNoFavoritesYet;

  /// No description provided for @musicNoFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Heart a track to keep it here.'**
  String get musicNoFavoritesHint;

  /// No description provided for @desktopMusicPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing now'**
  String get desktopMusicPlaying;

  /// No description provided for @desktopMusicPlayingFrom.
  ///
  /// In en, this message translates to:
  /// **'Playing from'**
  String get desktopMusicPlayingFrom;

  /// No description provided for @desktopMusicPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get desktopMusicPaused;

  /// No description provided for @desktopColTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get desktopColTitle;

  /// No description provided for @desktopColAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get desktopColAlbum;

  /// No description provided for @desktopMusicSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Filter tracks, artists, albums'**
  String get desktopMusicSearchHint;

  /// No description provided for @desktopMusicNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks match your filters.'**
  String get desktopMusicNoTracks;

  /// No description provided for @desktopReaderHeadline.
  ///
  /// In en, this message translates to:
  /// **'{titles} titles · {reading} in progress'**
  String desktopReaderHeadline(int titles, int reading);

  /// No description provided for @desktopReaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quiet time, well kept.'**
  String get desktopReaderSubtitle;

  /// No description provided for @desktopReaderContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get desktopReaderContinue;

  /// No description provided for @desktopReaderContinueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get desktopReaderContinueAction;

  /// No description provided for @desktopReaderBookPage.
  ///
  /// In en, this message translates to:
  /// **'Book page'**
  String get desktopReaderBookPage;

  /// No description provided for @desktopReaderLibrary.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get desktopReaderLibrary;

  /// No description provided for @desktopReaderEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing on the shelf yet.'**
  String get desktopReaderEmpty;

  /// No description provided for @desktopFilterInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get desktopFilterInProgress;

  /// No description provided for @desktopFilterFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get desktopFilterFinished;

  /// No description provided for @desktopOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get desktopOwner;

  /// No description provided for @desktopRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get desktopRole;

  /// No description provided for @desktopServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get desktopServer;

  /// No description provided for @desktopSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance, account and storage for this workspace.'**
  String get desktopSettingsSubtitle;

  /// No description provided for @desktopFilesHeadline.
  ///
  /// In en, this message translates to:
  /// **'{files} files · {used} used'**
  String desktopFilesHeadline(int files, String used);

  /// No description provided for @desktopFilesListView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get desktopFilesListView;

  /// No description provided for @desktopFilesGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get desktopFilesGridView;

  /// No description provided for @desktopFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty.'**
  String get desktopFilesEmpty;

  /// No description provided for @desktopFilesRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get desktopFilesRecent;

  /// No description provided for @desktopFilesFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get desktopFilesFavorites;

  /// No description provided for @desktopFilesRecycle.
  ///
  /// In en, this message translates to:
  /// **'Recycle'**
  String get desktopFilesRecycle;

  /// No description provided for @desktopFilesAll.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get desktopFilesAll;

  /// No description provided for @desktopFilesSharedByMe.
  ///
  /// In en, this message translates to:
  /// **'Shared by me'**
  String get desktopFilesSharedByMe;

  /// No description provided for @desktopFilesModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get desktopFilesModified;

  /// No description provided for @desktopFilesSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get desktopFilesSize;

  /// No description provided for @desktopFilesUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get desktopFilesUpload;

  /// No description provided for @desktopFilesClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get desktopFilesClear;

  /// No description provided for @desktopFilesDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get desktopFilesDeleteForever;

  /// No description provided for @desktopFilesPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get desktopFilesPrivate;

  /// No description provided for @desktopFilesSharedBadge.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get desktopFilesSharedBadge;

  /// No description provided for @desktopFilesFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get desktopFilesFilterAll;

  /// No description provided for @desktopFilesFilterFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get desktopFilesFilterFolders;

  /// No description provided for @desktopFilesFilterDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get desktopFilesFilterDocuments;

  /// No description provided for @desktopFilesFilterImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get desktopFilesFilterImages;

  /// No description provided for @desktopFilesFilterMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get desktopFilesFilterMedia;

  /// No description provided for @desktopFilesSelectRow.
  ///
  /// In en, this message translates to:
  /// **'Select this row'**
  String get desktopFilesSelectRow;

  /// No description provided for @desktopFilesClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get desktopFilesClearSearch;

  /// No description provided for @desktopFilesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search in {scope}'**
  String desktopFilesSearchHint(String scope);

  /// No description provided for @desktopFilesFilesGroup.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get desktopFilesFilesGroup;

  /// No description provided for @desktopFilesItemsGroup.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get desktopFilesItemsGroup;

  /// No description provided for @desktopFilesTransfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get desktopFilesTransfers;

  /// No description provided for @desktopFilesActiveTransfers.
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String desktopFilesActiveTransfers(int count);

  /// No description provided for @desktopFilesDropToUpload.
  ///
  /// In en, this message translates to:
  /// **'Drop to upload'**
  String get desktopFilesDropToUpload;

  /// No description provided for @desktopFilesDropTarget.
  ///
  /// In en, this message translates to:
  /// **'to {target}'**
  String desktopFilesDropTarget(String target);

  /// No description provided for @desktopFilesEmptyFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty. Drop files here or press Upload.'**
  String get desktopFilesEmptyFolder;

  /// No description provided for @desktopFilesEmptyFilter.
  ///
  /// In en, this message translates to:
  /// **'No items match this filter.'**
  String get desktopFilesEmptyFilter;

  /// No description provided for @desktopFilesClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get desktopFilesClearFilters;

  /// No description provided for @desktopFilesRecycleNotice.
  ///
  /// In en, this message translates to:
  /// **'Items are removed automatically after 30 days.'**
  String get desktopFilesRecycleNotice;

  /// No description provided for @desktopFilesRecycleNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'Restore to bring them back, or delete permanently to free space now.'**
  String get desktopFilesRecycleNoticeBody;

  /// No description provided for @desktopFilesShareDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get desktopFilesShareDialogTitle;

  /// No description provided for @desktopFilesCreateLink.
  ///
  /// In en, this message translates to:
  /// **'Create link'**
  String get desktopFilesCreateLink;

  /// No description provided for @desktopFilesLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied to clipboard'**
  String get desktopFilesLinkCopied;

  /// No description provided for @desktopFilesRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get desktopFilesRevoke;

  /// No description provided for @desktopFilesOwner.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String desktopFilesOwner(String name);

  /// No description provided for @desktopFilesAddedBy.
  ///
  /// In en, this message translates to:
  /// **'Added by {name}'**
  String desktopFilesAddedBy(String name);

  /// No description provided for @desktopFilesDetails.
  ///
  /// In en, this message translates to:
  /// **'Details & versions'**
  String get desktopFilesDetails;

  /// No description provided for @desktopFilesVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get desktopFilesVersions;

  /// No description provided for @desktopFilesMoveToRecycle.
  ///
  /// In en, this message translates to:
  /// **'Move to Recycle'**
  String get desktopFilesMoveToRecycle;

  /// No description provided for @desktopFilesEmptyRecycle.
  ///
  /// In en, this message translates to:
  /// **'Empty recycle'**
  String get desktopFilesEmptyRecycle;

  /// No description provided for @desktopFilesPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get desktopFilesPaused;

  /// No description provided for @desktopFilesDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get desktopFilesDisable;

  /// No description provided for @desktopFilesItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String desktopFilesItemCount(int count);

  /// No description provided for @desktopFilesRenameHint.
  ///
  /// In en, this message translates to:
  /// **'New name'**
  String get desktopFilesRenameHint;

  /// No description provided for @desktopFilesFolderNameHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get desktopFilesFolderNameHint;

  /// No description provided for @desktopFilesSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get desktopFilesSave;

  /// No description provided for @desktopFilesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get desktopFilesOpen;

  /// No description provided for @desktopFilesUploadDone.
  ///
  /// In en, this message translates to:
  /// **'Uploaded {done} of {total}'**
  String desktopFilesUploadDone(int done, int total);

  /// No description provided for @desktopFilesMovedToRecycle.
  ///
  /// In en, this message translates to:
  /// **'Moved to Recycle'**
  String get desktopFilesMovedToRecycle;

  /// No description provided for @desktopFilesRemovedFromSharedSpace.
  ///
  /// In en, this message translates to:
  /// **'Removed from shared space'**
  String get desktopFilesRemovedFromSharedSpace;

  /// No description provided for @desktopFilesRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get desktopFilesRestored;

  /// No description provided for @desktopFilesShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Share links need the web base URL configured on the server.'**
  String get desktopFilesShareUnavailable;

  /// No description provided for @desktopFilesLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more ({loaded} of {total})'**
  String desktopFilesLoadMore(int loaded, int total);

  /// No description provided for @desktopFilesGroupLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get desktopFilesGroupLibrary;

  /// No description provided for @desktopFilesGroupSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get desktopFilesGroupSharing;

  /// No description provided for @desktopFilesGroupSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get desktopFilesGroupSources;

  /// No description provided for @desktopFilesGroupStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get desktopFilesGroupStorage;

  /// No description provided for @desktopFilesStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} of {quota} used'**
  String desktopFilesStorageUsed(String used, String quota);

  /// No description provided for @desktopFilesShareVisits.
  ///
  /// In en, this message translates to:
  /// **'{count} visits'**
  String desktopFilesShareVisits(int count);

  /// No description provided for @desktopFilesKindFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get desktopFilesKindFolder;

  /// No description provided for @desktopFilesKindDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get desktopFilesKindDocument;

  /// No description provided for @desktopFilesKindImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get desktopFilesKindImage;

  /// No description provided for @desktopFilesKindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get desktopFilesKindVideo;

  /// No description provided for @desktopFilesKindAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get desktopFilesKindAudio;

  /// No description provided for @desktopFilesKindArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get desktopFilesKindArchive;

  /// No description provided for @desktopFilesKindText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get desktopFilesKindText;

  /// No description provided for @desktopFilesKindOther.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get desktopFilesKindOther;

  /// No description provided for @desktopFilesDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get desktopFilesDateToday;

  /// No description provided for @desktopFilesDateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get desktopFilesDateYesterday;

  /// No description provided for @desktopPhotosIndex.
  ///
  /// In en, this message translates to:
  /// **'{index} of {total}'**
  String desktopPhotosIndex(int index, int total);

  /// No description provided for @desktopPhotosSingleCapture.
  ///
  /// In en, this message translates to:
  /// **'Single capture'**
  String get desktopPhotosSingleCapture;

  /// No description provided for @desktopPhotosInfo.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get desktopPhotosInfo;

  /// No description provided for @desktopPhotosTaken.
  ///
  /// In en, this message translates to:
  /// **'Taken'**
  String get desktopPhotosTaken;

  /// No description provided for @desktopPhotosLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get desktopPhotosLocation;

  /// No description provided for @desktopPhotosCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get desktopPhotosCamera;

  /// No description provided for @desktopPhotosExposure.
  ///
  /// In en, this message translates to:
  /// **'Exposure'**
  String get desktopPhotosExposure;

  /// No description provided for @desktopPhotosDimensions.
  ///
  /// In en, this message translates to:
  /// **'Dimensions'**
  String get desktopPhotosDimensions;

  /// No description provided for @desktopPhotosZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get desktopPhotosZoom;

  /// No description provided for @desktopPhotosPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get desktopPhotosPrevious;

  /// No description provided for @desktopPhotosNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get desktopPhotosNext;

  /// No description provided for @desktopPhotosDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get desktopPhotosDownload;

  /// No description provided for @desktopPhotosTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get desktopPhotosTags;

  /// No description provided for @desktopMoviesRuntime.
  ///
  /// In en, this message translates to:
  /// **'Runtime'**
  String get desktopMoviesRuntime;

  /// No description provided for @desktopMoviesMoreLikeThis.
  ///
  /// In en, this message translates to:
  /// **'More like this'**
  String get desktopMoviesMoreLikeThis;

  /// No description provided for @desktopMoviesYouMayAlsoLike.
  ///
  /// In en, this message translates to:
  /// **'You may also like'**
  String get desktopMoviesYouMayAlsoLike;

  /// No description provided for @desktopMoviesStory.
  ///
  /// In en, this message translates to:
  /// **'Story'**
  String get desktopMoviesStory;

  /// No description provided for @desktopMoviesCastVoices.
  ///
  /// In en, this message translates to:
  /// **'Cast & voices'**
  String get desktopMoviesCastVoices;

  /// No description provided for @desktopSeriesEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get desktopSeriesEpisodes;

  /// No description provided for @desktopSeriesFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get desktopSeriesFiles;

  /// No description provided for @desktopSeriesSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get desktopSeriesSubtitles;

  /// No description provided for @desktopSeriesSeasonCount.
  ///
  /// In en, this message translates to:
  /// **'{count} seasons'**
  String desktopSeriesSeasonCount(Object count);

  /// No description provided for @desktopSeriesSeasonCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get desktopSeriesSeasonCountLabel;

  /// No description provided for @desktopMoviesCastCrew.
  ///
  /// In en, this message translates to:
  /// **'Cast & crew'**
  String get desktopMoviesCastCrew;

  /// No description provided for @videoDetailTabFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get videoDetailTabFiles;

  /// No description provided for @desktopMoviesReadMore.
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get desktopMoviesReadMore;

  /// No description provided for @desktopMoviesShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get desktopMoviesShowLess;

  /// No description provided for @desktopMoviesNoCastCrew.
  ///
  /// In en, this message translates to:
  /// **'Cast and crew metadata unavailable'**
  String get desktopMoviesNoCastCrew;

  /// No description provided for @desktopMoviesDirector.
  ///
  /// In en, this message translates to:
  /// **'Director'**
  String get desktopMoviesDirector;

  /// No description provided for @desktopMoviesWriter.
  ///
  /// In en, this message translates to:
  /// **'Writer'**
  String get desktopMoviesWriter;

  /// No description provided for @desktopMoviesLead.
  ///
  /// In en, this message translates to:
  /// **'Lead'**
  String get desktopMoviesLead;

  /// No description provided for @desktopMoviesCastMember.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get desktopMoviesCastMember;

  /// No description provided for @desktopMoviesPrimaryFile.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get desktopMoviesPrimaryFile;

  /// No description provided for @desktopMoviesAlternateFile.
  ///
  /// In en, this message translates to:
  /// **'Alternate'**
  String get desktopMoviesAlternateFile;

  /// No description provided for @desktopMoviesTranscoding.
  ///
  /// In en, this message translates to:
  /// **'Transcoding'**
  String get desktopMoviesTranscoding;

  /// No description provided for @desktopMoviesTranscodingEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Enabled by an administrator. Create a lighter copy for slow networks.'**
  String get desktopMoviesTranscodingEnabledDescription;

  /// No description provided for @desktopMoviesTranscodingDisabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Off for this server. Direct play only. An administrator can enable it in Admin → Config.'**
  String get desktopMoviesTranscodingDisabledDescription;

  /// No description provided for @desktopMoviesTranscodeQueued.
  ///
  /// In en, this message translates to:
  /// **'Transcode queued'**
  String get desktopMoviesTranscodeQueued;

  /// No description provided for @desktopMoviesFileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Media file details unavailable'**
  String get desktopMoviesFileUnavailable;

  /// No description provided for @desktopSeriesEpisodesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No episodes available'**
  String get desktopSeriesEpisodesEmpty;

  /// No description provided for @seriesUpNextEyebrow.
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get seriesUpNextEyebrow;

  /// No description provided for @seriesAllCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'ALL CAUGHT UP'**
  String get seriesAllCaughtUp;

  /// No description provided for @seriesEpisodesListView.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get seriesEpisodesListView;

  /// No description provided for @seriesEpisodesGridView.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get seriesEpisodesGridView;

  /// No description provided for @seriesEpisodeAriaLabel.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get seriesEpisodeAriaLabel;

  /// No description provided for @seriesEpisodesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'EPISODES'**
  String get seriesEpisodesEyebrow;

  /// No description provided for @seriesSeasonsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} seasons'**
  String seriesSeasonsCount(Object count);

  /// No description provided for @seriesAllEpisodes.
  ///
  /// In en, this message translates to:
  /// **'All episodes'**
  String get seriesAllEpisodes;

  /// No description provided for @seriesEpisodeWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get seriesEpisodeWatched;

  /// No description provided for @seriesMarkAsWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as watched'**
  String get seriesMarkAsWatched;

  /// No description provided for @seriesMarkAsUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as unwatched'**
  String get seriesMarkAsUnwatched;

  /// No description provided for @seriesSeasonPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get seriesSeasonPickerTitle;

  /// No description provided for @seriesUpNextTag.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get seriesUpNextTag;

  /// No description provided for @seriesSeasonWatchedCount.
  ///
  /// In en, this message translates to:
  /// **'{watched} / {total} episodes'**
  String seriesSeasonWatchedCount(Object watched, Object total);

  /// No description provided for @desktopSeriesSpecials.
  ///
  /// In en, this message translates to:
  /// **'Specials'**
  String get desktopSeriesSpecials;

  /// No description provided for @desktopSeriesSeasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Season {season}'**
  String desktopSeriesSeasonTitle(Object season);

  /// No description provided for @desktopSeriesFilesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No media files available'**
  String get desktopSeriesFilesEmpty;

  /// No description provided for @desktopSeriesFileDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Media details unavailable'**
  String get desktopSeriesFileDetailsUnavailable;

  /// No description provided for @desktopSeriesNoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'No subtitles for this episode'**
  String get desktopSeriesNoSubtitles;

  /// No description provided for @desktopMoviesNoOverview.
  ///
  /// In en, this message translates to:
  /// **'No overview yet.'**
  String get desktopMoviesNoOverview;

  /// No description provided for @desktopMoviesEditDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get desktopMoviesEditDetails;

  /// No description provided for @desktopMoviesMatchMetadata.
  ///
  /// In en, this message translates to:
  /// **'Match info'**
  String get desktopMoviesMatchMetadata;

  /// No description provided for @desktopMoviesRematchMetadata.
  ///
  /// In en, this message translates to:
  /// **'Re-match'**
  String get desktopMoviesRematchMetadata;

  /// No description provided for @desktopMoviesReprobe.
  ///
  /// In en, this message translates to:
  /// **'Re-probe'**
  String get desktopMoviesReprobe;

  /// No description provided for @desktopMoviesExportNfo.
  ///
  /// In en, this message translates to:
  /// **'Export NFO'**
  String get desktopMoviesExportNfo;

  /// No description provided for @desktopMoviesGallery.
  ///
  /// In en, this message translates to:
  /// **'Stills & Previews'**
  String get desktopMoviesGallery;

  /// No description provided for @desktopMoviesSpecsArchive.
  ///
  /// In en, this message translates to:
  /// **'Media & Specs'**
  String get desktopMoviesSpecsArchive;

  /// No description provided for @desktopMoviesSetDefaultVersion.
  ///
  /// In en, this message translates to:
  /// **'Set default'**
  String get desktopMoviesSetDefaultVersion;

  /// No description provided for @desktopMoviesDefaultVersionUpdated.
  ///
  /// In en, this message translates to:
  /// **'Default playback version updated'**
  String get desktopMoviesDefaultVersionUpdated;

  /// No description provided for @desktopMoviesPlayVersion.
  ///
  /// In en, this message translates to:
  /// **'Play version'**
  String get desktopMoviesPlayVersion;

  /// No description provided for @desktopMoviesMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the right match'**
  String get desktopMoviesMatchTitle;

  /// No description provided for @desktopMoviesMatchLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading candidates…'**
  String get desktopMoviesMatchLoading;

  /// No description provided for @desktopMoviesMatchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No candidate matches found.'**
  String get desktopMoviesMatchEmpty;

  /// No description provided for @desktopMoviesMatchQueued.
  ///
  /// In en, this message translates to:
  /// **'Applying metadata from the selected match…'**
  String get desktopMoviesMatchQueued;

  /// No description provided for @desktopMoviesProbeDone.
  ///
  /// In en, this message translates to:
  /// **'Media info updated'**
  String get desktopMoviesProbeDone;

  /// No description provided for @desktopMoviesNfoExported.
  ///
  /// In en, this message translates to:
  /// **'NFO exported next to the media file'**
  String get desktopMoviesNfoExported;

  /// No description provided for @desktopMoviesNotScraped.
  ///
  /// In en, this message translates to:
  /// **'Not scraped'**
  String get desktopMoviesNotScraped;

  /// No description provided for @desktopMoviesNoMetadataHint.
  ///
  /// In en, this message translates to:
  /// **'No metadata yet. Match this title against TMDB to fill in the synopsis, cast and artwork.'**
  String get desktopMoviesNoMetadataHint;

  /// No description provided for @desktopMoviesWatched.
  ///
  /// In en, this message translates to:
  /// **'{percent}% watched'**
  String desktopMoviesWatched(int percent);

  /// No description provided for @desktopMoviesFromStart.
  ///
  /// In en, this message translates to:
  /// **'From start'**
  String get desktopMoviesFromStart;

  /// No description provided for @photosTabPlaces.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get photosTabPlaces;

  /// No description provided for @photosNoPlaces.
  ///
  /// In en, this message translates to:
  /// **'No locations yet. Photos with GPS data show up here.'**
  String get photosNoPlaces;

  /// No description provided for @desktopPhotosPlaceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} photos'**
  String desktopPhotosPlaceCount(int count);

  /// No description provided for @desktopPhotosOrderSaved.
  ///
  /// In en, this message translates to:
  /// **'Photo order saved'**
  String get desktopPhotosOrderSaved;

  /// No description provided for @desktopPhotosMovedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Moved 1 photo} other{Moved {count} photos}}'**
  String desktopPhotosMovedCount(int count);

  /// No description provided for @desktopPhotosOrderReset.
  ///
  /// In en, this message translates to:
  /// **'Photo order reset'**
  String get desktopPhotosOrderReset;

  /// No description provided for @desktopPhotosResetOrder.
  ///
  /// In en, this message translates to:
  /// **'Reset order'**
  String get desktopPhotosResetOrder;

  /// No description provided for @desktopPhotosOrderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save photo order. Try again.'**
  String get desktopPhotosOrderSaveFailed;

  /// No description provided for @desktopPhotosSelect.
  ///
  /// In en, this message translates to:
  /// **'Select photo'**
  String get desktopPhotosSelect;

  /// No description provided for @desktopPhotosClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get desktopPhotosClearSelection;

  /// No description provided for @desktopPhotosFavorited.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 photo to favorites} other{Added {count} photos to favorites}}'**
  String desktopPhotosFavorited(int count);

  /// No description provided for @desktopPhotosMovedToTrash.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Moved 1 photo to the trash} other{Moved {count} photos to the trash}}'**
  String desktopPhotosMovedToTrash(int count);

  /// No description provided for @desktopPhotosRestoredFromTrash.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Restored 1 photo} other{Restored {count} photos}}'**
  String desktopPhotosRestoredFromTrash(int count);

  /// No description provided for @photosTabTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get photosTabTrash;

  /// No description provided for @photosTrashHint.
  ///
  /// In en, this message translates to:
  /// **'Items in Trash are kept until you delete them permanently.'**
  String get photosTrashHint;

  /// No description provided for @desktopHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get desktopHistory;

  /// No description provided for @desktopSettingsUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version.'**
  String get desktopSettingsUpToDate;

  /// No description provided for @desktopSettingsForegroundBanner.
  ///
  /// In en, this message translates to:
  /// **'Foreground banners'**
  String get desktopSettingsForegroundBanner;

  /// No description provided for @desktopSettingsServerVersion.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get desktopSettingsServerVersion;

  /// No description provided for @desktopConnectedServices.
  ///
  /// In en, this message translates to:
  /// **'Connected services'**
  String get desktopConnectedServices;

  /// No description provided for @desktopServicesRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get desktopServicesRefresh;

  /// No description provided for @desktopReaderOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get desktopReaderOverview;

  /// No description provided for @desktopReaderLibraryView.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get desktopReaderLibraryView;

  /// No description provided for @desktopReaderSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title, author, series or tag'**
  String get desktopReaderSearchHint;

  /// No description provided for @desktopReaderTitleCount.
  ///
  /// In en, this message translates to:
  /// **'{count} titles'**
  String desktopReaderTitleCount(int count);

  /// No description provided for @desktopReaderClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get desktopReaderClearFilters;

  /// No description provided for @desktopSortProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get desktopSortProgress;

  /// No description provided for @desktopSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get desktopSortTitle;

  /// No description provided for @desktopSortAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get desktopSortAuthor;

  /// No description provided for @desktopSortAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get desktopSortAdded;

  /// No description provided for @desktopReaderSortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get desktopReaderSortLabel;

  /// No description provided for @desktopReaderSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently read'**
  String get desktopReaderSortRecent;

  /// No description provided for @profileRemoveAvatar.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get profileRemoveAvatar;

  /// No description provided for @profileAvatarRemoved.
  ///
  /// In en, this message translates to:
  /// **'Profile photo removed'**
  String get profileAvatarRemoved;

  /// No description provided for @weatherCitySearching.
  ///
  /// In en, this message translates to:
  /// **'Searching places…'**
  String get weatherCitySearching;

  /// No description provided for @weatherCityNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching places.'**
  String get weatherCityNoMatches;

  /// No description provided for @weatherCitySearchOffline.
  ///
  /// In en, this message translates to:
  /// **'Search needs an internet connection.'**
  String get weatherCitySearchOffline;

  /// No description provided for @filesShareOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get filesShareOff;

  /// No description provided for @filesSharePasscode.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get filesSharePasscode;

  /// No description provided for @filesSharePasscodeHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to generate a passcode'**
  String get filesSharePasscodeHint;

  /// No description provided for @filesShareRecipients.
  ///
  /// In en, this message translates to:
  /// **'Recipients'**
  String get filesShareRecipients;

  /// No description provided for @filesShareRecipientsHint.
  ///
  /// In en, this message translates to:
  /// **'Search people by name or username'**
  String get filesShareRecipientsHint;

  /// No description provided for @filesSharingDisabled.
  ///
  /// In en, this message translates to:
  /// **'Sharing turned off'**
  String get filesSharingDisabled;

  /// No description provided for @videoHistoryRestored.
  ///
  /// In en, this message translates to:
  /// **'Watch history restored'**
  String get videoHistoryRestored;

  /// No description provided for @setupStatusErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Setup status unavailable'**
  String get setupStatusErrorTitle;

  /// No description provided for @setupBrandFiles.
  ///
  /// In en, this message translates to:
  /// **'Files · multiple storage'**
  String get setupBrandFiles;

  /// No description provided for @setupBrandMedia.
  ///
  /// In en, this message translates to:
  /// **'Movies · music · photos'**
  String get setupBrandMedia;

  /// No description provided for @setupBrandReading.
  ///
  /// In en, this message translates to:
  /// **'Reading · offline sync'**
  String get setupBrandReading;

  /// No description provided for @twoFactorEnrollCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all codes'**
  String get twoFactorEnrollCopyAll;

  /// No description provided for @desktopSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'First-time setup'**
  String get desktopSetupTitle;

  /// No description provided for @desktopSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create the super administrator for this OmniNest instance.'**
  String get desktopSetupSubtitle;

  /// No description provided for @adminUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get adminUsers;

  /// No description provided for @adminItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get adminItems;

  /// No description provided for @adminSystemHealth.
  ///
  /// In en, this message translates to:
  /// **'System health'**
  String get adminSystemHealth;

  /// No description provided for @adminViewLogs.
  ///
  /// In en, this message translates to:
  /// **'View logs'**
  String get adminViewLogs;

  /// No description provided for @adminStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get adminStatus;

  /// No description provided for @adminAllRoles.
  ///
  /// In en, this message translates to:
  /// **'All roles'**
  String get adminAllRoles;

  /// No description provided for @adminQuotaUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get adminQuotaUnlimited;

  /// No description provided for @adminUsersTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} users'**
  String adminUsersTotal(int count);

  /// No description provided for @desktopNpAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get desktopNpAppearance;

  /// No description provided for @desktopNpPresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get desktopNpPresets;

  /// No description provided for @desktopNpBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get desktopNpBackground;

  /// No description provided for @desktopNpMask.
  ///
  /// In en, this message translates to:
  /// **'Mask'**
  String get desktopNpMask;

  /// No description provided for @desktopNpDarkness.
  ///
  /// In en, this message translates to:
  /// **'Darkness'**
  String get desktopNpDarkness;

  /// No description provided for @desktopNpBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get desktopNpBlur;

  /// No description provided for @desktopNpLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get desktopNpLyrics;

  /// No description provided for @desktopNpSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get desktopNpSize;

  /// No description provided for @desktopNpGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get desktopNpGlow;

  /// No description provided for @desktopNpReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get desktopNpReset;

  /// No description provided for @desktopNpCover.
  ///
  /// In en, this message translates to:
  /// **'Blurred cover'**
  String get desktopNpCover;

  /// No description provided for @desktopNpAurora.
  ///
  /// In en, this message translates to:
  /// **'Aurora'**
  String get desktopNpAurora;

  /// No description provided for @desktopNpSpectrum.
  ///
  /// In en, this message translates to:
  /// **'Spectrum pulse'**
  String get desktopNpSpectrum;

  /// No description provided for @desktopNpGradient.
  ///
  /// In en, this message translates to:
  /// **'Gradient'**
  String get desktopNpGradient;

  /// No description provided for @desktopNpPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get desktopNpPlain;

  /// No description provided for @desktopNpLibrary.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper library'**
  String get desktopNpLibrary;

  /// No description provided for @desktopNpWallEmpty.
  ///
  /// In en, this message translates to:
  /// **'No wallpapers yet. Upload one to get started.'**
  String get desktopNpWallEmpty;

  /// No description provided for @desktopNpManageLibrary.
  ///
  /// In en, this message translates to:
  /// **'Manage library'**
  String get desktopNpManageLibrary;

  /// No description provided for @desktopNpPresetAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get desktopNpPresetAuto;

  /// No description provided for @desktopNpPresetSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get desktopNpPresetSunset;

  /// No description provided for @desktopNpPresetOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get desktopNpPresetOcean;

  /// No description provided for @desktopNpPresetForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get desktopNpPresetForest;

  /// No description provided for @desktopNpPresetRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get desktopNpPresetRose;

  /// No description provided for @desktopNpPresetMono.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get desktopNpPresetMono;

  /// No description provided for @desktopNotifToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get desktopNotifToday;

  /// No description provided for @desktopNotifEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get desktopNotifEarlier;

  /// No description provided for @desktopConfigDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get desktopConfigDiscard;

  /// No description provided for @desktopConfigSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get desktopConfigSaveChanges;

  /// No description provided for @desktopConfigUnsaved.
  ///
  /// In en, this message translates to:
  /// **'{count} unsaved'**
  String desktopConfigUnsaved(int count);

  /// No description provided for @desktopConfigOverview.
  ///
  /// In en, this message translates to:
  /// **'{count} parameters · {modified} changed from defaults'**
  String desktopConfigOverview(int count, int modified);

  /// No description provided for @desktopConfigRestoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get desktopConfigRestoreDefaults;

  /// No description provided for @desktopConfigSecretRollbackUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The previous secret is hidden and cannot be restored here.'**
  String get desktopConfigSecretRollbackUnavailable;

  /// No description provided for @adminConfigReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get adminConfigReadOnly;

  /// No description provided for @adminConfigOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get adminConfigOn;

  /// No description provided for @adminConfigOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get adminConfigOff;

  /// No description provided for @adminConfigSaved.
  ///
  /// In en, this message translates to:
  /// **'{count} settings saved'**
  String adminConfigSaved(String count);

  /// No description provided for @desktopBookProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get desktopBookProgress;

  /// No description provided for @desktopBookChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get desktopBookChapters;

  /// No description provided for @desktopBookAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get desktopBookAdded;

  /// No description provided for @desktopBookFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get desktopBookFormat;

  /// No description provided for @desktopConfigReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} change(s) to apply'**
  String desktopConfigReviewTitle(int count);

  /// No description provided for @desktopConfigReviewHint.
  ///
  /// In en, this message translates to:
  /// **'These values are written to the server when you save.'**
  String get desktopConfigReviewHint;

  /// No description provided for @desktopConfigHistoryTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} change(s)'**
  String desktopConfigHistoryTotal(int count);

  /// No description provided for @desktopConfigExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get desktopConfigExport;

  /// No description provided for @desktopConfigExported.
  ///
  /// In en, this message translates to:
  /// **'Configuration exported'**
  String get desktopConfigExported;

  /// No description provided for @desktopConfigSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, key or description'**
  String get desktopConfigSearchHint;

  /// No description provided for @desktopConfigFilterModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get desktopConfigFilterModified;

  /// No description provided for @desktopConfigFilterSecrets.
  ///
  /// In en, this message translates to:
  /// **'Secrets'**
  String get desktopConfigFilterSecrets;

  /// No description provided for @desktopConfigNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No parameters match your filters.'**
  String get desktopConfigNoMatch;

  /// No description provided for @desktopConfigReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get desktopConfigReview;

  /// No description provided for @desktopConfigHistory.
  ///
  /// In en, this message translates to:
  /// **'Change history'**
  String get desktopConfigHistory;

  /// No description provided for @desktopConfigHistoryScope.
  ///
  /// In en, this message translates to:
  /// **'This session'**
  String get desktopConfigHistoryScope;

  /// No description provided for @desktopConfigHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No changes this session.'**
  String get desktopConfigHistoryEmpty;

  /// No description provided for @desktopConfigRolledBack.
  ///
  /// In en, this message translates to:
  /// **'Rolled back'**
  String get desktopConfigRolledBack;

  /// No description provided for @desktopConfigResetRow.
  ///
  /// In en, this message translates to:
  /// **'Reset to the saved value'**
  String get desktopConfigResetRow;

  /// No description provided for @desktopConfigSensitiveTag.
  ///
  /// In en, this message translates to:
  /// **'sensitive'**
  String get desktopConfigSensitiveTag;

  /// No description provided for @desktopBookNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get desktopBookNotes;

  /// No description provided for @desktopBookActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get desktopBookActivity;

  /// No description provided for @desktopBookEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get desktopBookEditMetadata;

  /// No description provided for @desktopBookTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get desktopBookTags;

  /// No description provided for @desktopBookTagsHint.
  ///
  /// In en, this message translates to:
  /// **'Comma separated'**
  String get desktopBookTagsHint;

  /// No description provided for @desktopBookType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get desktopBookType;

  /// No description provided for @desktopBookTypeBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get desktopBookTypeBook;

  /// No description provided for @desktopBookTypeComic.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get desktopBookTypeComic;

  /// No description provided for @desktopBookTypeManga.
  ///
  /// In en, this message translates to:
  /// **'Manga'**
  String get desktopBookTypeManga;

  /// No description provided for @desktopBookSeries.
  ///
  /// In en, this message translates to:
  /// **'Series name'**
  String get desktopBookSeries;

  /// No description provided for @desktopBookVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume number'**
  String get desktopBookVolume;

  /// No description provided for @desktopBookVolumeHint.
  ///
  /// In en, this message translates to:
  /// **'1'**
  String get desktopBookVolumeHint;

  /// No description provided for @desktopBookVolumeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a volume number from 1 to 999'**
  String get desktopBookVolumeInvalid;

  /// No description provided for @desktopBookCoverUrl.
  ///
  /// In en, this message translates to:
  /// **'Cover image URL'**
  String get desktopBookCoverUrl;

  /// No description provided for @desktopBookCoverUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for the library cover'**
  String get desktopBookCoverUrlHint;

  /// No description provided for @desktopBookRestoreOriginal.
  ///
  /// In en, this message translates to:
  /// **'Restore original'**
  String get desktopBookRestoreOriginal;

  /// No description provided for @desktopBookMetadataRestored.
  ///
  /// In en, this message translates to:
  /// **'Original metadata restored'**
  String get desktopBookMetadataRestored;

  /// No description provided for @desktopBookReparse.
  ///
  /// In en, this message translates to:
  /// **'Re-parse'**
  String get desktopBookReparse;

  /// No description provided for @desktopBookRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get desktopBookRemove;

  /// No description provided for @desktopBookDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get desktopBookDetails;

  /// No description provided for @desktopBookContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get desktopBookContent;

  /// No description provided for @desktopBookPublisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get desktopBookPublisher;

  /// No description provided for @desktopBookLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get desktopBookLanguage;

  /// No description provided for @desktopBookParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing'**
  String get desktopBookParsing;

  /// No description provided for @desktopBookReadable.
  ///
  /// In en, this message translates to:
  /// **'Readable'**
  String get desktopBookReadable;

  /// No description provided for @desktopBookNoChapters.
  ///
  /// In en, this message translates to:
  /// **'No chapters parsed yet.'**
  String get desktopBookNoChapters;

  /// No description provided for @desktopBookNoNotes.
  ///
  /// In en, this message translates to:
  /// **'Highlights, notes and bookmarks you make while reading appear here.'**
  String get desktopBookNoNotes;

  /// No description provided for @desktopBookNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No reading activity yet.'**
  String get desktopBookNoActivity;

  /// No description provided for @desktopBookActivityScope.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days · all books'**
  String get desktopBookActivityScope;

  /// No description provided for @desktopBookRelated.
  ///
  /// In en, this message translates to:
  /// **'More on your shelf'**
  String get desktopBookRelated;

  /// No description provided for @desktopBookHighlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get desktopBookHighlight;

  /// No description provided for @desktopBookBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get desktopBookBookmark;

  /// No description provided for @desktopBookTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get desktopBookTitle;

  /// No description provided for @desktopBookAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get desktopBookAuthor;

  /// No description provided for @desktopBookDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get desktopBookDescription;

  /// No description provided for @desktopBookTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'A title is required'**
  String get desktopBookTitleRequired;

  /// No description provided for @desktopFieldChars.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character} other{{count} characters}}'**
  String desktopFieldChars(int count);

  /// No description provided for @setupTokenRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the setup token'**
  String get setupTokenRequired;

  /// No description provided for @setupTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Install token'**
  String get setupTokenLabel;

  /// No description provided for @setupPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters, up to 64'**
  String get setupPasswordHint;

  /// No description provided for @setupEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get setupEmailInvalid;

  /// No description provided for @setupFixHighlightedFields.
  ///
  /// In en, this message translates to:
  /// **'Please fix the highlighted fields to continue.'**
  String get setupFixHighlightedFields;

  /// No description provided for @desktopBookMetadataSaved.
  ///
  /// In en, this message translates to:
  /// **'Metadata saved'**
  String get desktopBookMetadataSaved;

  /// No description provided for @desktopBookReparseConfirm.
  ///
  /// In en, this message translates to:
  /// **'This rebuilds chapters and the reading cache. Progress is kept.'**
  String get desktopBookReparseConfirm;

  /// No description provided for @desktopBookReparsed.
  ///
  /// In en, this message translates to:
  /// **'Re-parse queued'**
  String get desktopBookReparsed;

  /// No description provided for @desktopBookRemoveMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes the book from your shelf and deletes highlights, notes and progress. The source file stays in your storage.'**
  String get desktopBookRemoveMessage;

  /// No description provided for @desktopBookRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get desktopBookRemoved;

  /// No description provided for @desktopBookActivitySummary.
  ///
  /// In en, this message translates to:
  /// **'{done} finished · {reading} in progress'**
  String desktopBookActivitySummary(int done, int reading);

  /// No description provided for @filesShareUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get filesShareUnlimited;

  /// No description provided for @videoStudio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get videoStudio;

  /// No description provided for @videoVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoVideo;

  /// No description provided for @videoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get videoSubtitles;

  /// No description provided for @musicAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get musicAddToQueue;

  /// No description provided for @adminEditUser.
  ///
  /// In en, this message translates to:
  /// **'Edit user'**
  String get adminEditUser;

  /// No description provided for @adminUserSaved.
  ///
  /// In en, this message translates to:
  /// **'User updated'**
  String get adminUserSaved;

  /// No description provided for @desktopNpWordFill.
  ///
  /// In en, this message translates to:
  /// **'Word fill'**
  String get desktopNpWordFill;

  /// No description provided for @desktopNpBrush.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get desktopNpBrush;

  /// No description provided for @desktopNpPaint.
  ///
  /// In en, this message translates to:
  /// **'Lyric paint'**
  String get desktopNpPaint;

  /// No description provided for @desktopNpWholeLine.
  ///
  /// In en, this message translates to:
  /// **'Whole line'**
  String get desktopNpWholeLine;

  /// No description provided for @desktopNpHalves.
  ///
  /// In en, this message translates to:
  /// **'Upper / lower halves'**
  String get desktopNpHalves;

  /// No description provided for @desktopNpLowerBrush.
  ///
  /// In en, this message translates to:
  /// **'Lower half'**
  String get desktopNpLowerBrush;

  /// No description provided for @desktopNpSplitPos.
  ///
  /// In en, this message translates to:
  /// **'Split position'**
  String get desktopNpSplitPos;

  /// No description provided for @desktopBackdropUse.
  ///
  /// In en, this message translates to:
  /// **'Use a custom backdrop'**
  String get desktopBackdropUse;

  /// No description provided for @desktopBackdropUseOn.
  ///
  /// In en, this message translates to:
  /// **'Your wallpaper replaces the ambient glow and the Home sky.'**
  String get desktopBackdropUseOn;

  /// No description provided for @desktopBackdropUseOff.
  ///
  /// In en, this message translates to:
  /// **'Off - OmniNest keeps its default ambient light and live sky.'**
  String get desktopBackdropUseOff;

  /// No description provided for @desktopBackdropDefaultScene.
  ///
  /// In en, this message translates to:
  /// **'Default ambient scene'**
  String get desktopBackdropDefaultScene;

  /// No description provided for @desktopBackdropBuiltin.
  ///
  /// In en, this message translates to:
  /// **'Built in, works offline'**
  String get desktopBackdropBuiltin;

  /// No description provided for @desktopBackdropLibraryDesc.
  ///
  /// In en, this message translates to:
  /// **'Upload JPG, PNG, WebP, GIF, MP4, WebM or MOV. Synced with your account and shared across devices.'**
  String get desktopBackdropLibraryDesc;

  /// No description provided for @desktopBackdropFilterStatic.
  ///
  /// In en, this message translates to:
  /// **'Static'**
  String get desktopBackdropFilterStatic;

  /// No description provided for @desktopBackdropFilterMotion.
  ///
  /// In en, this message translates to:
  /// **'Motion'**
  String get desktopBackdropFilterMotion;

  /// No description provided for @desktopBackdropFilterMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get desktopBackdropFilterMine;

  /// No description provided for @desktopBackdropClearUploads.
  ///
  /// In en, this message translates to:
  /// **'Clear my uploads'**
  String get desktopBackdropClearUploads;

  /// No description provided for @desktopBackdropClearUploadsBody.
  ///
  /// In en, this message translates to:
  /// **'{count} uploaded backdrops will be deleted from your library. Built-in wallpapers stay.'**
  String desktopBackdropClearUploadsBody(int count);

  /// No description provided for @desktopBackdropNoUploads.
  ///
  /// In en, this message translates to:
  /// **'Nothing uploaded yet. Videos and GIFs play as live wallpapers.'**
  String get desktopBackdropNoUploads;

  /// No description provided for @desktopBackdropPresentation.
  ///
  /// In en, this message translates to:
  /// **'Presentation'**
  String get desktopBackdropPresentation;

  /// No description provided for @desktopBackdropReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get desktopBackdropReset;

  /// No description provided for @desktopBackdropResetDone.
  ///
  /// In en, this message translates to:
  /// **'Presentation reset'**
  String get desktopBackdropResetDone;

  /// No description provided for @desktopBackdropApplyTo.
  ///
  /// In en, this message translates to:
  /// **'Apply to'**
  String get desktopBackdropApplyTo;

  /// No description provided for @desktopBackdropApplyDesc.
  ///
  /// In en, this message translates to:
  /// **'Where the wallpaper is allowed to show, this device only'**
  String get desktopBackdropApplyDesc;

  /// No description provided for @desktopBackdropEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Everywhere'**
  String get desktopBackdropEverywhere;

  /// No description provided for @desktopBackdropHomeMusic.
  ///
  /// In en, this message translates to:
  /// **'Home & Music'**
  String get desktopBackdropHomeMusic;

  /// No description provided for @desktopBackdropHomeOnly.
  ///
  /// In en, this message translates to:
  /// **'Home only'**
  String get desktopBackdropHomeOnly;

  /// No description provided for @desktopBackdropKindImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get desktopBackdropKindImage;

  /// No description provided for @desktopBackdropKindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get desktopBackdropKindVideo;

  /// No description provided for @desktopBackdropKindGif.
  ///
  /// In en, this message translates to:
  /// **'GIF'**
  String get desktopBackdropKindGif;

  /// No description provided for @desktopPhotosEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Photos you add or import will show up here.'**
  String get desktopPhotosEmptyBody;

  /// No description provided for @desktopMoviesEmptyFavoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'No favourites yet'**
  String get desktopMoviesEmptyFavoritesTitle;

  /// No description provided for @desktopMoviesEmptyFavoritesBody.
  ///
  /// In en, this message translates to:
  /// **'Heart a title on its page to keep it here.'**
  String get desktopMoviesEmptyFavoritesBody;

  /// No description provided for @desktopMoviesEmptyHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get desktopMoviesEmptyHistoryTitle;

  /// No description provided for @desktopMoviesEmptyHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'Titles you start watching will show up here.'**
  String get desktopMoviesEmptyHistoryBody;

  /// No description provided for @desktopMoviesEmptyLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your movie library is empty'**
  String get desktopMoviesEmptyLibraryTitle;

  /// No description provided for @desktopMoviesEmptyLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Import a film or series and it will show up here.'**
  String get desktopMoviesEmptyLibraryBody;

  /// No description provided for @desktopMoviesWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Watchlist'**
  String get desktopMoviesWatchlist;

  /// No description provided for @desktopMoviesEmptyWatchlistTitle.
  ///
  /// In en, this message translates to:
  /// **'Your watchlist is empty'**
  String get desktopMoviesEmptyWatchlistTitle;

  /// No description provided for @desktopMoviesEmptyWatchlistBody.
  ///
  /// In en, this message translates to:
  /// **'Use “Add to watchlist” on a title to save it for later.'**
  String get desktopMoviesEmptyWatchlistBody;

  /// No description provided for @desktopMoviesAddWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Add to watchlist'**
  String get desktopMoviesAddWatchlist;

  /// No description provided for @desktopMoviesRemoveWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Remove from watchlist'**
  String get desktopMoviesRemoveWatchlist;

  /// No description provided for @desktopMoviesAddedWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Added to Watchlist'**
  String get desktopMoviesAddedWatchlist;

  /// No description provided for @desktopMoviesRemovedWatchlist.
  ///
  /// In en, this message translates to:
  /// **'Removed from Watchlist'**
  String get desktopMoviesRemovedWatchlist;

  /// No description provided for @desktopMoviesMarkWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as watched'**
  String get desktopMoviesMarkWatched;

  /// No description provided for @desktopMoviesMarkUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark as unwatched'**
  String get desktopMoviesMarkUnwatched;

  /// No description provided for @desktopMoviesMarkedWatched.
  ///
  /// In en, this message translates to:
  /// **'Marked “{title}” as watched'**
  String desktopMoviesMarkedWatched(String title);

  /// No description provided for @desktopMoviesMarkedUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Marked “{title}” as unwatched'**
  String desktopMoviesMarkedUnwatched(String title);

  /// No description provided for @photosDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get photosDownload;

  /// No description provided for @photosSavedCount.
  ///
  /// In en, this message translates to:
  /// **'Saved {count}'**
  String photosSavedCount(int count);

  /// No description provided for @photosDownloadNeedsOriginal.
  ///
  /// In en, this message translates to:
  /// **'Open a photo first - list data has no original file URL'**
  String get photosDownloadNeedsOriginal;

  /// No description provided for @adminSortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get adminSortLabel;

  /// No description provided for @adminSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get adminSortName;

  /// No description provided for @adminSortStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'Storage used'**
  String get adminSortStorageUsed;

  /// No description provided for @adminSortLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active'**
  String get adminSortLastActive;

  /// No description provided for @adminGeneratePassword.
  ///
  /// In en, this message translates to:
  /// **'Generate password'**
  String get adminGeneratePassword;

  /// No description provided for @adminShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get adminShowPassword;

  /// No description provided for @adminHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get adminHidePassword;

  /// No description provided for @adminAccountEnabled.
  ///
  /// In en, this message translates to:
  /// **'Account enabled'**
  String get adminAccountEnabled;

  /// No description provided for @adminDisabledAccountsCannotSignIn.
  ///
  /// In en, this message translates to:
  /// **'Disabled accounts cannot sign in.'**
  String get adminDisabledAccountsCannotSignIn;

  /// No description provided for @adminUserCreated.
  ///
  /// In en, this message translates to:
  /// **'User created'**
  String get adminUserCreated;

  /// No description provided for @adminRoleCreated.
  ///
  /// In en, this message translates to:
  /// **'Role created'**
  String get adminRoleCreated;

  /// No description provided for @desktopMoviesEmptySeriesTitle.
  ///
  /// In en, this message translates to:
  /// **'No series yet'**
  String get desktopMoviesEmptySeriesTitle;

  /// No description provided for @desktopMoviesEmptySeriesBody.
  ///
  /// In en, this message translates to:
  /// **'Series added to your library will appear here.'**
  String get desktopMoviesEmptySeriesBody;

  /// No description provided for @desktopMoviesEmptyAnimeTitle.
  ///
  /// In en, this message translates to:
  /// **'No anime yet'**
  String get desktopMoviesEmptyAnimeTitle;

  /// No description provided for @desktopMoviesEmptyAnimeBody.
  ///
  /// In en, this message translates to:
  /// **'Anime series added to your library will appear here.'**
  String get desktopMoviesEmptyAnimeBody;

  /// No description provided for @desktopMoviesQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get desktopMoviesQuality;

  /// No description provided for @desktopMoviesDetailLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get desktopMoviesDetailLibrary;

  /// No description provided for @desktopMoviesDetailVisibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get desktopMoviesDetailVisibility;

  /// No description provided for @desktopMoviesDetailDirectPlay.
  ///
  /// In en, this message translates to:
  /// **'Direct play'**
  String get desktopMoviesDetailDirectPlay;

  /// No description provided for @filesLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Local library'**
  String get filesLocalLibrary;

  /// No description provided for @musicScanStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get musicScanStatusLabel;

  /// No description provided for @musicScanQueued.
  ///
  /// In en, this message translates to:
  /// **'Music scan started'**
  String get musicScanQueued;

  /// No description provided for @desktopServicesOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get desktopServicesOther;

  /// No description provided for @desktopLastFmScrobbling.
  ///
  /// In en, this message translates to:
  /// **'Last.fm scrobbling'**
  String get desktopLastFmScrobbling;

  /// No description provided for @desktopLastFmUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Last.fm scrobbling is not available on this server.'**
  String get desktopLastFmUnavailable;

  /// No description provided for @adminNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get adminNotConfigured;

  /// No description provided for @adminSystemLogs.
  ///
  /// In en, this message translates to:
  /// **'System logs'**
  String get adminSystemLogs;

  /// No description provided for @adminSystemLogSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get adminSystemLogSource;

  /// No description provided for @adminSystemLogMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get adminSystemLogMessage;

  /// No description provided for @adminSystemLogsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'System log streaming is not available from this server.'**
  String get adminSystemLogsUnavailable;

  /// No description provided for @desktopMediaImportMoviesTitle.
  ///
  /// In en, this message translates to:
  /// **'Add movies and shows'**
  String get desktopMediaImportMoviesTitle;

  /// No description provided for @desktopMediaImportMoviesHint.
  ///
  /// In en, this message translates to:
  /// **'MKV, MP4, MOV and AVI files in My files. Match titles with metadata after import.'**
  String get desktopMediaImportMoviesHint;

  /// No description provided for @desktopMediaImportPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Add photos and videos'**
  String get desktopMediaImportPhotosTitle;

  /// No description provided for @desktopMediaImportPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'JPG, HEIC, PNG, RAW and video files in My files. Existing files are deduplicated when imported.'**
  String get desktopMediaImportPhotosHint;

  /// No description provided for @desktopMediaImportMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'Add music'**
  String get desktopMediaImportMusicTitle;

  /// No description provided for @desktopMediaImportMusicHint.
  ///
  /// In en, this message translates to:
  /// **'FLAC, MP3, AAC and WAV files in My files. Tags and cover art are read during import.'**
  String get desktopMediaImportMusicHint;

  /// No description provided for @desktopMediaImportFromFiles.
  ///
  /// In en, this message translates to:
  /// **'From My files'**
  String get desktopMediaImportFromFiles;

  /// No description provided for @desktopMediaImportFromDevice.
  ///
  /// In en, this message translates to:
  /// **'From this device'**
  String get desktopMediaImportFromDevice;

  /// No description provided for @desktopMediaImportDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Choose files from this computer. They are uploaded to My files first, then imported.'**
  String get desktopMediaImportDeviceHint;

  /// No description provided for @desktopMediaImportChooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files'**
  String get desktopMediaImportChooseFiles;

  /// No description provided for @desktopMediaImportTaskMovies.
  ///
  /// In en, this message translates to:
  /// **'Reading media info'**
  String get desktopMediaImportTaskMovies;

  /// No description provided for @desktopMediaImportTaskPhotos.
  ///
  /// In en, this message translates to:
  /// **'Generating thumbnails'**
  String get desktopMediaImportTaskPhotos;

  /// No description provided for @desktopMediaImportTaskMusic.
  ///
  /// In en, this message translates to:
  /// **'Scanning audio'**
  String get desktopMediaImportTaskMusic;

  /// No description provided for @desktopViewTasks.
  ///
  /// In en, this message translates to:
  /// **'View tasks'**
  String get desktopViewTasks;

  /// No description provided for @desktopSessionSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out {device}'**
  String desktopSessionSignedOut(String device);

  /// No description provided for @desktopMediaImportQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 import queued} other{{count} imports queued}}'**
  String desktopMediaImportQueued(int count);

  /// No description provided for @desktopMediaImportNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files chosen yet.'**
  String get desktopMediaImportNoFiles;

  /// No description provided for @desktopMediaImportNoCompatibleFiles.
  ///
  /// In en, this message translates to:
  /// **'No compatible files in this folder.'**
  String get desktopMediaImportNoCompatibleFiles;

  /// No description provided for @desktopMediaImportMatchMetadata.
  ///
  /// In en, this message translates to:
  /// **'Match metadata after import'**
  String get desktopMediaImportMatchMetadata;

  /// No description provided for @desktopMediaImportMetadataHint.
  ///
  /// In en, this message translates to:
  /// **'Fetch posters, synopsis and cast details after import.'**
  String get desktopMediaImportMetadataHint;

  /// No description provided for @desktopMediaImportBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'Add books and comics'**
  String get desktopMediaImportBooksTitle;

  /// No description provided for @desktopMediaImportBooksHint.
  ///
  /// In en, this message translates to:
  /// **'EPUB, TXT, CBZ, PDF and ZIP files in My files. Duplicates are detected by content and skipped.'**
  String get desktopMediaImportBooksHint;

  /// No description provided for @desktopMediaImportTaskBooks.
  ///
  /// In en, this message translates to:
  /// **'Parsing'**
  String get desktopMediaImportTaskBooks;

  /// No description provided for @desktopMediaImportImportTo.
  ///
  /// In en, this message translates to:
  /// **'Import to'**
  String get desktopMediaImportImportTo;

  /// No description provided for @desktopMediaImportPersonalDesc.
  ///
  /// In en, this message translates to:
  /// **'Only you can see it. Counts toward your quota.'**
  String get desktopMediaImportPersonalDesc;

  /// No description provided for @desktopMediaImportSharedDesc.
  ///
  /// In en, this message translates to:
  /// **'Everyone in the household can browse it.'**
  String get desktopMediaImportSharedDesc;

  /// No description provided for @desktopMediaImportSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get desktopMediaImportSelectAll;

  /// No description provided for @desktopMediaImportClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get desktopMediaImportClearSelection;

  /// No description provided for @desktopMediaImportFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter files'**
  String get desktopMediaImportFilter;

  /// No description provided for @desktopMediaImportNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching files.'**
  String get desktopMediaImportNoMatches;

  /// No description provided for @desktopMediaImportSharedTaskSuffix.
  ///
  /// In en, this message translates to:
  /// **' → Shared space'**
  String get desktopMediaImportSharedTaskSuffix;

  /// No description provided for @desktopSidebarWorkspace.
  ///
  /// In en, this message translates to:
  /// **'WORKSPACE'**
  String get desktopSidebarWorkspace;

  /// No description provided for @desktopHomeQuietSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A little space for everything you love.\nSettle in. Make yourself at home.'**
  String get desktopHomeQuietSubtitle;

  /// No description provided for @desktopHomeQuietResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get desktopHomeQuietResumeTitle;

  /// No description provided for @desktopHomeQuietFromMovies.
  ///
  /// In en, this message translates to:
  /// **'FROM YOUR MOVIES'**
  String get desktopHomeQuietFromMovies;

  /// No description provided for @desktopHomeQuietMoment.
  ///
  /// In en, this message translates to:
  /// **'A quiet moment'**
  String get desktopHomeQuietMoment;

  /// No description provided for @desktopHomeQuietUnitTitles.
  ///
  /// In en, this message translates to:
  /// **'titles'**
  String get desktopHomeQuietUnitTitles;

  /// No description provided for @desktopHomeQuietUnitTracks.
  ///
  /// In en, this message translates to:
  /// **'tracks'**
  String get desktopHomeQuietUnitTracks;

  /// No description provided for @desktopHomeQuietUnitPhotos.
  ///
  /// In en, this message translates to:
  /// **'photos'**
  String get desktopHomeQuietUnitPhotos;

  /// No description provided for @desktopHomeQuietUnitBooks.
  ///
  /// In en, this message translates to:
  /// **'books'**
  String get desktopHomeQuietUnitBooks;

  /// No description provided for @desktopHomeQuietMoviesDetail.
  ///
  /// In en, this message translates to:
  /// **'{count} in progress · stories worth staying in for'**
  String desktopHomeQuietMoviesDetail(int count);

  /// No description provided for @desktopHomeQuietMusicDetail.
  ///
  /// In en, this message translates to:
  /// **'{hours} h this week · find your frequency'**
  String desktopHomeQuietMusicDetail(String hours);

  /// No description provided for @desktopHomeQuietPhotosDetail.
  ///
  /// In en, this message translates to:
  /// **'+{count} today · keep the fleeting moments'**
  String desktopHomeQuietPhotosDetail(int count);

  /// No description provided for @desktopHomeQuietReaderDetail.
  ///
  /// In en, this message translates to:
  /// **'{days}-day streak · a world between the lines'**
  String desktopHomeQuietReaderDetail(int days);

  /// No description provided for @desktopHomeQuietInProgress.
  ///
  /// In en, this message translates to:
  /// **'IN PROGRESS'**
  String get desktopHomeQuietInProgress;

  /// No description provided for @desktopHomeQuietMadeForMoment.
  ///
  /// In en, this message translates to:
  /// **'MADE FOR THIS MOMENT'**
  String get desktopHomeQuietMadeForMoment;

  /// No description provided for @desktopWeatherFeelsLabel.
  ///
  /// In en, this message translates to:
  /// **'Feels like'**
  String get desktopWeatherFeelsLabel;

  /// No description provided for @desktopWeatherHighLowLabel.
  ///
  /// In en, this message translates to:
  /// **'High / Low'**
  String get desktopWeatherHighLowLabel;

  /// No description provided for @desktopWeatherHumidityLabel.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get desktopWeatherHumidityLabel;

  /// No description provided for @desktopWeatherWindLabel.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get desktopWeatherWindLabel;

  /// No description provided for @desktopHoverPreviewTag.
  ///
  /// In en, this message translates to:
  /// **'PREVIEW'**
  String get desktopHoverPreviewTag;

  /// No description provided for @desktopSlideshowStarted.
  ///
  /// In en, this message translates to:
  /// **'Slideshow started · Space to pause · Esc to exit'**
  String get desktopSlideshowStarted;

  /// No description provided for @desktopSlideshowPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get desktopSlideshowPaused;

  /// No description provided for @desktopPhotosMoveToFront.
  ///
  /// In en, this message translates to:
  /// **'Move to front'**
  String get desktopPhotosMoveToFront;

  /// No description provided for @desktopPhotosRemoveFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'Remove from this album'**
  String get desktopPhotosRemoveFromAlbum;

  /// No description provided for @desktopPhotosShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get desktopPhotosShareLink;

  /// No description provided for @desktopPhotosNoMatchingPlaces.
  ///
  /// In en, this message translates to:
  /// **'No matching places'**
  String get desktopPhotosNoMatchingPlaces;

  /// No description provided for @desktopPhotosSearchPlaces.
  ///
  /// In en, this message translates to:
  /// **'Search places…'**
  String get desktopPhotosSearchPlaces;

  /// No description provided for @desktopGlobeAutoRotate.
  ///
  /// In en, this message translates to:
  /// **'Auto-rotate'**
  String get desktopGlobeAutoRotate;

  /// No description provided for @desktopGlobeRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get desktopGlobeRoute;

  /// No description provided for @desktopGlobeFlyRoute.
  ///
  /// In en, this message translates to:
  /// **'Fly route'**
  String get desktopGlobeFlyRoute;

  /// No description provided for @desktopGlobeStopFlight.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get desktopGlobeStopFlight;

  /// No description provided for @desktopReaderSessionSaved.
  ///
  /// In en, this message translates to:
  /// **'Reading session saved · {minutes} min'**
  String desktopReaderSessionSaved(int minutes);

  /// No description provided for @desktopSettingsUnits.
  ///
  /// In en, this message translates to:
  /// **'Temperature units'**
  String get desktopSettingsUnits;

  /// No description provided for @desktopSettingsAboutDesktopTitle.
  ///
  /// In en, this message translates to:
  /// **'OmniNest Desktop'**
  String get desktopSettingsAboutDesktopTitle;

  /// No description provided for @desktopMusicAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist…'**
  String get desktopMusicAddToPlaylist;

  /// No description provided for @desktopMusicRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get desktopMusicRemoveFromPlaylist;

  /// No description provided for @desktopMusicBrowseTracks.
  ///
  /// In en, this message translates to:
  /// **'Browse tracks'**
  String get desktopMusicBrowseTracks;

  /// No description provided for @desktopMusicPlaylistEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty'**
  String get desktopMusicPlaylistEmptyTitle;

  /// No description provided for @desktopFilesSaveToMyFiles.
  ///
  /// In en, this message translates to:
  /// **'Save to My files'**
  String get desktopFilesSaveToMyFiles;

  /// No description provided for @desktopMetaLocalOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'Changes apply to this library only. The original file is never modified.'**
  String get desktopMetaLocalOnlyNote;

  /// No description provided for @desktopSeriesSeasonWatched.
  ///
  /// In en, this message translates to:
  /// **'{watched}/{total} watched'**
  String desktopSeriesSeasonWatched(int watched, int total);

  /// No description provided for @desktopSeriesEpisodesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} episodes'**
  String desktopSeriesEpisodesCount(int count);

  /// No description provided for @adminLibraryAdjustReviewMode.
  ///
  /// In en, this message translates to:
  /// **'Adjust review mode'**
  String get adminLibraryAdjustReviewMode;

  /// No description provided for @adminLibraryReviewManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual review'**
  String get adminLibraryReviewManualTitle;

  /// No description provided for @adminLibraryReviewManualHint.
  ///
  /// In en, this message translates to:
  /// **'New scans enter a pending queue so an admin can review metadata matches first.'**
  String get adminLibraryReviewManualHint;

  /// No description provided for @adminLibraryReviewAutoTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-match & publish'**
  String get adminLibraryReviewAutoTitle;

  /// No description provided for @adminLibraryReviewAutoHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically accept confident matches and publish directly to the library.'**
  String get adminLibraryReviewAutoHint;

  /// No description provided for @adminLibraryReviewMetadataOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-add all matches'**
  String get adminLibraryReviewMetadataOnlyTitle;

  /// No description provided for @adminLibraryReviewMetadataOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Publish all matched candidates directly to the library without manual review.'**
  String get adminLibraryReviewMetadataOnlyHint;

  /// No description provided for @desktopMusicEmptyAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums yet'**
  String get desktopMusicEmptyAlbums;

  /// No description provided for @desktopMusicEmptyAlbumsHint.
  ///
  /// In en, this message translates to:
  /// **'Albums will appear here once tracks with album metadata are scanned or imported.'**
  String get desktopMusicEmptyAlbumsHint;

  /// No description provided for @desktopMusicEmptyPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get desktopMusicEmptyPlaylists;

  /// No description provided for @desktopMusicEmptyPlaylistsHint.
  ///
  /// In en, this message translates to:
  /// **'Create a playlist to collect your favorite tracks in one place.'**
  String get desktopMusicEmptyPlaylistsHint;

  /// No description provided for @desktopMusicEmptyQueue.
  ///
  /// In en, this message translates to:
  /// **'Up next is empty'**
  String get desktopMusicEmptyQueue;

  /// No description provided for @desktopMusicEmptyQueueHint.
  ///
  /// In en, this message translates to:
  /// **'Double-click any track or start an album to line up upcoming songs here.'**
  String get desktopMusicEmptyQueueHint;

  /// No description provided for @readerPdfNoOutline.
  ///
  /// In en, this message translates to:
  /// **'This PDF has no outline'**
  String get readerPdfNoOutline;

  /// No description provided for @readerPdfSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get readerPdfSearching;

  /// No description provided for @desktopDockFolderOverview.
  ///
  /// In en, this message translates to:
  /// **'FOLDER OVERVIEW'**
  String get desktopDockFolderOverview;

  /// No description provided for @desktopDockFolderCounts.
  ///
  /// In en, this message translates to:
  /// **'{folders} folders · {files} files'**
  String desktopDockFolderCounts(int folders, int files);

  /// No description provided for @desktopDockSpace.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get desktopDockSpace;

  /// No description provided for @desktopDockPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get desktopDockPath;

  /// No description provided for @desktopDockFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Select any file or folder to inspect preview, metadata, sharing, and version history.'**
  String get desktopDockFilesHint;

  /// No description provided for @desktopDockLibraryOverview.
  ///
  /// In en, this message translates to:
  /// **'LIBRARY OVERVIEW'**
  String get desktopDockLibraryOverview;

  /// No description provided for @desktopDockOpenLatestPhoto.
  ///
  /// In en, this message translates to:
  /// **'Open latest'**
  String get desktopDockOpenLatestPhoto;

  /// No description provided for @desktopDockLibraryStats.
  ///
  /// In en, this message translates to:
  /// **'LIBRARY STATS'**
  String get desktopDockLibraryStats;

  /// No description provided for @desktopDockPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get desktopDockPhotoCount;

  /// No description provided for @desktopDockVideoCount.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get desktopDockVideoCount;

  /// No description provided for @desktopDockDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get desktopDockDateRange;

  /// No description provided for @desktopDockLoadedSize.
  ///
  /// In en, this message translates to:
  /// **'Loaded size'**
  String get desktopDockLoadedSize;

  /// No description provided for @desktopDockPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'Select photos, click the card info badge, or right-click to inspect EXIF details.'**
  String get desktopDockPhotosHint;

  /// No description provided for @desktopDockAudioQuality.
  ///
  /// In en, this message translates to:
  /// **'Audio quality'**
  String get desktopDockAudioQuality;

  /// No description provided for @desktopDockMusicHint.
  ///
  /// In en, this message translates to:
  /// **'Click any track to inspect audio metadata, or double-click to play.'**
  String get desktopDockMusicHint;

  /// No description provided for @desktopDockMoviesHint.
  ///
  /// In en, this message translates to:
  /// **'Click any title to open details, or right-click for quick look.'**
  String get desktopDockMoviesHint;

  /// No description provided for @desktopDockReaderHint.
  ///
  /// In en, this message translates to:
  /// **'Click a book to read, or right-click to inspect reading progress.'**
  String get desktopDockReaderHint;

  /// No description provided for @desktopDockInspectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Inspector'**
  String get desktopDockInspectorTitle;

  /// No description provided for @desktopDockInspectorHint.
  ///
  /// In en, this message translates to:
  /// **'Select a file, photo, or track to inspect preview, metadata, and quick actions.'**
  String get desktopDockInspectorHint;

  /// No description provided for @desktopDockContextInspector.
  ///
  /// In en, this message translates to:
  /// **'CONTEXT INSPECTOR'**
  String get desktopDockContextInspector;

  /// No description provided for @desktopDockQuickJump.
  ///
  /// In en, this message translates to:
  /// **'QUICK JUMP'**
  String get desktopDockQuickJump;

  /// No description provided for @desktopFilesSharedFolders.
  ///
  /// In en, this message translates to:
  /// **'Shared folders'**
  String get desktopFilesSharedFolders;

  /// No description provided for @desktopFilesAllShared.
  ///
  /// In en, this message translates to:
  /// **'All shared files'**
  String get desktopFilesAllShared;

  /// No description provided for @desktopFilesQuickViews.
  ///
  /// In en, this message translates to:
  /// **'Quick views'**
  String get desktopFilesQuickViews;

  /// No description provided for @desktopFilesRecentlyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recently updated'**
  String get desktopFilesRecentlyUpdated;

  /// No description provided for @desktopFilesUploadedByMe.
  ///
  /// In en, this message translates to:
  /// **'Uploaded by me'**
  String get desktopFilesUploadedByMe;

  /// No description provided for @desktopFilesCollaboration.
  ///
  /// In en, this message translates to:
  /// **'Collaboration'**
  String get desktopFilesCollaboration;

  /// No description provided for @desktopFilesManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get desktopFilesManage;

  /// No description provided for @desktopFilesNoSubfolders.
  ///
  /// In en, this message translates to:
  /// **'No subfolders yet'**
  String get desktopFilesNoSubfolders;

  /// No description provided for @desktopFilesNoMatchingFolders.
  ///
  /// In en, this message translates to:
  /// **'No matching folders'**
  String get desktopFilesNoMatchingFolders;

  /// No description provided for @desktopFilesFullPath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get desktopFilesFullPath;

  /// No description provided for @desktopSelectedItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items selected'**
  String desktopSelectedItemsCount(int count);

  /// No description provided for @desktopSelectedTotalSize.
  ///
  /// In en, this message translates to:
  /// **'Total {size}'**
  String desktopSelectedTotalSize(String size);

  /// No description provided for @desktopSelectionSummary.
  ///
  /// In en, this message translates to:
  /// **'SELECTION SUMMARY'**
  String get desktopSelectionSummary;

  /// No description provided for @desktopFilesLinkSharingHint.
  ///
  /// In en, this message translates to:
  /// **'Link & collaborator sharing'**
  String get desktopFilesLinkSharingHint;

  /// No description provided for @desktopFilesNoVersionHistory.
  ///
  /// In en, this message translates to:
  /// **'No version history yet'**
  String get desktopFilesNoVersionHistory;

  /// No description provided for @desktopMusicNoFavoritePermission.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to manage favorites'**
  String get desktopMusicNoFavoritePermission;

  /// No description provided for @desktopMusicLocalFavoriteOnly.
  ///
  /// In en, this message translates to:
  /// **'Only local tracks can be favorited'**
  String get desktopMusicLocalFavoriteOnly;

  /// No description provided for @desktopMusicBrowseMusic.
  ///
  /// In en, this message translates to:
  /// **'Browse music'**
  String get desktopMusicBrowseMusic;

  /// No description provided for @desktopMusicCurrentLyric.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get desktopMusicCurrentLyric;

  /// No description provided for @desktopMusicEmptyLyricsHint.
  ///
  /// In en, this message translates to:
  /// **'Add lyrics to this track and they will scroll in time with the music.'**
  String get desktopMusicEmptyLyricsHint;

  /// No description provided for @desktopMusicFieldBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get desktopMusicFieldBitrate;

  /// No description provided for @desktopMusicFieldSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get desktopMusicFieldSampleRate;

  /// No description provided for @desktopMusicFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get desktopMusicFieldGenre;

  /// No description provided for @desktopMusicOpenAlbum.
  ///
  /// In en, this message translates to:
  /// **'Open album'**
  String get desktopMusicOpenAlbum;

  /// No description provided for @desktopPhotosExifMetadata.
  ///
  /// In en, this message translates to:
  /// **'EXIF METADATA'**
  String get desktopPhotosExifMetadata;

  /// No description provided for @desktopPhotosCameraModel.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get desktopPhotosCameraModel;

  /// No description provided for @desktopPhotosLens.
  ///
  /// In en, this message translates to:
  /// **'Lens'**
  String get desktopPhotosLens;

  /// No description provided for @desktopPhotosResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get desktopPhotosResolution;

  /// No description provided for @desktopPhotosDateTaken.
  ///
  /// In en, this message translates to:
  /// **'Date taken'**
  String get desktopPhotosDateTaken;

  /// No description provided for @desktopPhotosPhotosLabel.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get desktopPhotosPhotosLabel;

  /// No description provided for @desktopPhotosVideosLabel.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get desktopPhotosVideosLabel;

  /// No description provided for @desktopPhotosShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get desktopPhotosShowMore;

  /// No description provided for @desktopBookUnderOneMinute.
  ///
  /// In en, this message translates to:
  /// **'< 1m'**
  String get desktopBookUnderOneMinute;

  /// No description provided for @desktopBookMinutesOnly.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String desktopBookMinutesOnly(int minutes);

  /// No description provided for @desktopBookHoursOnly.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String desktopBookHoursOnly(int hours);

  /// No description provided for @desktopBookHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String desktopBookHoursMinutes(int hours, int minutes);

  /// No description provided for @desktopBookFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get desktopBookFinished;

  /// No description provided for @desktopBookRemainingTime.
  ///
  /// In en, this message translates to:
  /// **'{duration} left'**
  String desktopBookRemainingTime(String duration);

  /// No description provided for @desktopBookWeeklyTotal.
  ///
  /// In en, this message translates to:
  /// **'{duration} read this week'**
  String desktopBookWeeklyTotal(String duration);

  /// No description provided for @desktopBookMarkedRead.
  ///
  /// In en, this message translates to:
  /// **'Marked as read'**
  String get desktopBookMarkedRead;

  /// No description provided for @desktopBookMarkedUnread.
  ///
  /// In en, this message translates to:
  /// **'Marked as unread'**
  String get desktopBookMarkedUnread;

  /// No description provided for @desktopBookMarkRead.
  ///
  /// In en, this message translates to:
  /// **'Mark Read'**
  String get desktopBookMarkRead;

  /// No description provided for @desktopBookMarkUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark Unread'**
  String get desktopBookMarkUnread;

  /// No description provided for @desktopPagerSummary.
  ///
  /// In en, this message translates to:
  /// **'Showing {from}–{to} of {total}'**
  String desktopPagerSummary(int from, int to, String total);

  /// No description provided for @desktopPagerFirst.
  ///
  /// In en, this message translates to:
  /// **'First page'**
  String get desktopPagerFirst;

  /// No description provided for @desktopPagerPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get desktopPagerPrev;

  /// No description provided for @desktopPagerNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get desktopPagerNext;

  /// No description provided for @desktopPagerLast.
  ///
  /// In en, this message translates to:
  /// **'Last page'**
  String get desktopPagerLast;

  /// No description provided for @desktopPagerRows.
  ///
  /// In en, this message translates to:
  /// **'Rows'**
  String get desktopPagerRows;

  /// No description provided for @desktopSubtitleCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 subtitle track} other{{count} subtitle tracks}}'**
  String desktopSubtitleCount(int count);

  /// No description provided for @desktopSubtitleDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete external subtitle \"{label}\"? This cannot be undone.'**
  String desktopSubtitleDeleteConfirm(String label);

  /// No description provided for @desktopSubtitleUnknownLang.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get desktopSubtitleUnknownLang;

  /// No description provided for @desktopSubtitleLangZhHans.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Simplified)'**
  String get desktopSubtitleLangZhHans;

  /// No description provided for @desktopSubtitleLangZhHant.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Traditional)'**
  String get desktopSubtitleLangZhHant;

  /// No description provided for @desktopColorRecent.
  ///
  /// In en, this message translates to:
  /// **'RECENT'**
  String get desktopColorRecent;

  /// No description provided for @desktopHomeNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get desktopHomeNewBadge;

  /// No description provided for @desktopMusicLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get desktopMusicLoadMore;

  /// No description provided for @desktopMusicQueueEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add tracks from your library to line up what plays next.'**
  String get desktopMusicQueueEmptyHint;

  /// No description provided for @desktopNpHideTranslation.
  ///
  /// In en, this message translates to:
  /// **'Hide translation'**
  String get desktopNpHideTranslation;

  /// No description provided for @desktopNpShowTranslation.
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get desktopNpShowTranslation;

  /// No description provided for @desktopNpTranslationBadge.
  ///
  /// In en, this message translates to:
  /// **'TR'**
  String get desktopNpTranslationBadge;

  /// No description provided for @desktopPhotosTripDays.
  ///
  /// In en, this message translates to:
  /// **'{rangeText} · {days} days'**
  String desktopPhotosTripDays(String rangeText, int days);

  /// No description provided for @desktopPhotosShowingCount.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}'**
  String desktopPhotosShowingCount(int shown, int total);

  /// No description provided for @desktopPhotosInspectInfo.
  ///
  /// In en, this message translates to:
  /// **'Open details'**
  String get desktopPhotosInspectInfo;

  /// No description provided for @desktopReaderNoReading.
  ///
  /// In en, this message translates to:
  /// **'No reading'**
  String get desktopReaderNoReading;

  /// No description provided for @desktopSeriesContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get desktopSeriesContinue;

  /// No description provided for @desktopSeriesWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get desktopSeriesWatched;

  /// No description provided for @desktopSeriesExportEpisodeNfo.
  ///
  /// In en, this message translates to:
  /// **'Export episode NFO'**
  String get desktopSeriesExportEpisodeNfo;

  /// No description provided for @desktopMediaImportSkippedDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Skipped {count} duplicate files'**
  String desktopMediaImportSkippedDuplicates(int count);

  /// No description provided for @desktopMediaImportSupportedWithHidden.
  ///
  /// In en, this message translates to:
  /// **'Supports {types} · {count} unsupported or empty hidden'**
  String desktopMediaImportSupportedWithHidden(String types, int count);

  /// No description provided for @desktopMediaImportSupportedOnly.
  ///
  /// In en, this message translates to:
  /// **'Supported formats: {types}'**
  String desktopMediaImportSupportedOnly(String types);

  /// No description provided for @desktopMediaImportImportableOnly.
  ///
  /// In en, this message translates to:
  /// **'Importable only'**
  String get desktopMediaImportImportableOnly;

  /// No description provided for @desktopMediaImportShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get desktopMediaImportShowAll;

  /// No description provided for @desktopMediaImportScanningDropped.
  ///
  /// In en, this message translates to:
  /// **'Scanning dropped files and folders…'**
  String get desktopMediaImportScanningDropped;

  /// No description provided for @desktopMediaImportDropFilesOrFolders.
  ///
  /// In en, this message translates to:
  /// **'Drop files or folders here'**
  String get desktopMediaImportDropFilesOrFolders;

  /// No description provided for @desktopMediaImportRecursiveHint.
  ///
  /// In en, this message translates to:
  /// **'Scans subfolders recursively · Formats: {types}'**
  String desktopMediaImportRecursiveHint(String types);

  /// No description provided for @desktopMediaImportChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get desktopMediaImportChooseFolder;

  /// No description provided for @desktopMediaImportFolderClickToOpen.
  ///
  /// In en, this message translates to:
  /// **'{folderLabel} · Click to open'**
  String desktopMediaImportFolderClickToOpen(String folderLabel);

  /// No description provided for @desktopMediaImportEmptyFile.
  ///
  /// In en, this message translates to:
  /// **'Empty file (0 B)'**
  String get desktopMediaImportEmptyFile;

  /// No description provided for @desktopMediaImportUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported'**
  String get desktopMediaImportUnsupported;

  /// No description provided for @desktopMediaImportFilteredItems.
  ///
  /// In en, this message translates to:
  /// **'Filtered out {count} unsupported items'**
  String desktopMediaImportFilteredItems(int count);

  /// No description provided for @desktopMediaImportUnsupportedExt.
  ///
  /// In en, this message translates to:
  /// **'Unsupported format .{ext}'**
  String desktopMediaImportUnsupportedExt(String ext);

  /// No description provided for @desktopMediaImportMoreItemsHidden.
  ///
  /// In en, this message translates to:
  /// **'{count} more items not shown'**
  String desktopMediaImportMoreItemsHidden(int count);

  /// No description provided for @desktopNpBgNoteLibrary.
  ///
  /// In en, this message translates to:
  /// **'Uses a wallpaper from your library. Videos, GIFs and live aurora keep moving without changing your desktop wallpaper.'**
  String get desktopNpBgNoteLibrary;

  /// No description provided for @desktopNpBgNoteDynamic.
  ///
  /// In en, this message translates to:
  /// **'Dynamic wallpaper is on: colours flow with the music and follow the playing state.'**
  String get desktopNpBgNoteDynamic;

  /// No description provided for @desktopNpBgNoteStatic.
  ///
  /// In en, this message translates to:
  /// **'Static background. Pick Aurora or Spectrum pulse for a dynamic wallpaper.'**
  String get desktopNpBgNoteStatic;

  /// No description provided for @desktopNpFollowCoverColor.
  ///
  /// In en, this message translates to:
  /// **'Follow cover colour'**
  String get desktopNpFollowCoverColor;

  /// No description provided for @desktopNpTopColor.
  ///
  /// In en, this message translates to:
  /// **'Top colour'**
  String get desktopNpTopColor;

  /// No description provided for @desktopNpBottomColor.
  ///
  /// In en, this message translates to:
  /// **'Bottom colour'**
  String get desktopNpBottomColor;

  /// No description provided for @desktopNpGradientDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get desktopNpGradientDirection;

  /// No description provided for @desktopNpDirectionTopToBottom.
  ///
  /// In en, this message translates to:
  /// **'Top to bottom'**
  String get desktopNpDirectionTopToBottom;

  /// No description provided for @desktopNpDirectionBottomToTop.
  ///
  /// In en, this message translates to:
  /// **'Bottom to top'**
  String get desktopNpDirectionBottomToTop;

  /// No description provided for @desktopNpDirectionDiagonal.
  ///
  /// In en, this message translates to:
  /// **'Diagonal'**
  String get desktopNpDirectionDiagonal;

  /// No description provided for @desktopNpWholeLineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One solid or gradient'**
  String get desktopNpWholeLineSubtitle;

  /// No description provided for @desktopNpHalvesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Two independent halves'**
  String get desktopNpHalvesSubtitle;

  /// No description provided for @desktopNpUpperHalf.
  ///
  /// In en, this message translates to:
  /// **'Upper half'**
  String get desktopNpUpperHalf;

  /// No description provided for @desktopNpLowerHalf.
  ///
  /// In en, this message translates to:
  /// **'Lower half'**
  String get desktopNpLowerHalf;

  /// No description provided for @desktopNpWholeLyric.
  ///
  /// In en, this message translates to:
  /// **'Whole lyric'**
  String get desktopNpWholeLyric;

  /// No description provided for @desktopNpSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get desktopNpSolid;

  /// No description provided for @desktopNpStartColor.
  ///
  /// In en, this message translates to:
  /// **'Start colour'**
  String get desktopNpStartColor;

  /// No description provided for @desktopNpColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get desktopNpColor;

  /// No description provided for @desktopNpEndColor.
  ///
  /// In en, this message translates to:
  /// **'End colour'**
  String get desktopNpEndColor;

  /// No description provided for @desktopNpSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get desktopNpSizeSmall;

  /// No description provided for @desktopNpSizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get desktopNpSizeMedium;

  /// No description provided for @desktopNpSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get desktopNpSizeLarge;

  /// No description provided for @desktopNpCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Current line'**
  String get desktopNpCurrentLine;

  /// No description provided for @desktopNpOtherLines.
  ///
  /// In en, this message translates to:
  /// **'Other lines'**
  String get desktopNpOtherLines;

  /// No description provided for @desktopNpOtherLinesOpacity.
  ///
  /// In en, this message translates to:
  /// **'Other lines opacity'**
  String get desktopNpOtherLinesOpacity;

  /// No description provided for @desktopNpTopBottomFade.
  ///
  /// In en, this message translates to:
  /// **'Top and bottom fade'**
  String get desktopNpTopBottomFade;

  /// No description provided for @desktopNpPreviewLine1.
  ///
  /// In en, this message translates to:
  /// **'Held in the glow of the morning'**
  String get desktopNpPreviewLine1;

  /// No description provided for @desktopNpPreviewLine2.
  ///
  /// In en, this message translates to:
  /// **'Breathing slowly into the quiet'**
  String get desktopNpPreviewLine2;

  /// No description provided for @desktopNpPreviewLine3.
  ///
  /// In en, this message translates to:
  /// **'Nothing left to carry'**
  String get desktopNpPreviewLine3;

  /// No description provided for @desktopGlobeClickZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Click to zoom in'**
  String get desktopGlobeClickZoomIn;

  /// No description provided for @desktopGlobeControlsHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to rotate · Pinch, Ctrl + scroll or double-click to zoom · ← → switch'**
  String get desktopGlobeControlsHint;

  /// No description provided for @desktopGlobePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get desktopGlobePaused;

  /// No description provided for @desktopGlobeStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get desktopGlobeStop;

  /// No description provided for @desktopGlobeZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get desktopGlobeZoomOut;

  /// No description provided for @desktopGlobeResetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset to 1.0× and center'**
  String get desktopGlobeResetZoom;

  /// No description provided for @desktopGlobeZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get desktopGlobeZoomIn;

  /// No description provided for @tasksCancelledToast.
  ///
  /// In en, this message translates to:
  /// **'Task cancelled'**
  String get tasksCancelledToast;

  /// No description provided for @tasksCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to cancel task'**
  String get tasksCancelFailed;

  /// No description provided for @readerPdfOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get readerPdfOutline;

  /// No description provided for @readerPdfJumpToPage.
  ///
  /// In en, this message translates to:
  /// **'Jump to page'**
  String get readerPdfJumpToPage;

  /// No description provided for @readerPdfFitWidth.
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get readerPdfFitWidth;

  /// No description provided for @readerPdfFitPage.
  ///
  /// In en, this message translates to:
  /// **'Fit page'**
  String get readerPdfFitPage;

  /// No description provided for @readerPdfResetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get readerPdfResetZoom;

  /// No description provided for @filesDuplicateGroupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate cleanup'**
  String get filesDuplicateGroupsTitle;

  /// No description provided for @filesDuplicateKeepOriginal.
  ///
  /// In en, this message translates to:
  /// **'Keep original'**
  String get filesDuplicateKeepOriginal;

  /// No description provided for @filesDuplicateGroupSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} copies · {size} reclaimable'**
  String filesDuplicateGroupSummary(int count, String size);

  /// No description provided for @filesDuplicateMoveToTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get filesDuplicateMoveToTrash;

  /// No description provided for @filesDuplicateTrashConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Move {count} selected duplicate copies to trash? One original copy per group will be kept.'**
  String filesDuplicateTrashConfirmMessage(int count);

  /// No description provided for @filesDuplicateMustKeepOne.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one copy in each duplicate group'**
  String get filesDuplicateMustKeepOne;

  /// No description provided for @photosBatchFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get photosBatchFavorite;

  /// No description provided for @photosBatchUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get photosBatchUnfavorite;

  /// No description provided for @photosBatchUnfavorited.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} photos from favorites'**
  String photosBatchUnfavorited(int count);

  /// No description provided for @videoBrightnessValue.
  ///
  /// In en, this message translates to:
  /// **'Brightness {percent}%'**
  String videoBrightnessValue(int percent);

  /// No description provided for @videoGestureLongPressSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playing at {speed}×'**
  String videoGestureLongPressSpeed(String speed);

  /// No description provided for @videoScreenLocked.
  ///
  /// In en, this message translates to:
  /// **'Screen locked'**
  String get videoScreenLocked;

  /// No description provided for @videoScreenUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Screen unlocked'**
  String get videoScreenUnlocked;

  /// No description provided for @settingsHapticsLabel.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get settingsHapticsLabel;

  /// No description provided for @settingsHapticsHint.
  ///
  /// In en, this message translates to:
  /// **'Subtle vibration on key actions'**
  String get settingsHapticsHint;

  /// No description provided for @settingsLowPerfLabel.
  ///
  /// In en, this message translates to:
  /// **'Performance mode'**
  String get settingsLowPerfLabel;

  /// No description provided for @coreEnabled.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get coreEnabled;

  /// No description provided for @coreDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get coreDisabled;

  /// No description provided for @musicVisualizerGroupMobileBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get musicVisualizerGroupMobileBackground;

  /// No description provided for @musicBackdropStyle.
  ///
  /// In en, this message translates to:
  /// **'Backdrop style'**
  String get musicBackdropStyle;

  /// No description provided for @musicBackdropAmbientGlow.
  ///
  /// In en, this message translates to:
  /// **'Ambient glow'**
  String get musicBackdropAmbientGlow;

  /// No description provided for @musicBackdropAlbumGradient.
  ///
  /// In en, this message translates to:
  /// **'Album gradient'**
  String get musicBackdropAlbumGradient;

  /// No description provided for @musicBackdropBlurCover.
  ///
  /// In en, this message translates to:
  /// **'Blurred cover'**
  String get musicBackdropBlurCover;

  /// No description provided for @musicBackdropBlurRadius.
  ///
  /// In en, this message translates to:
  /// **'Blur radius'**
  String get musicBackdropBlurRadius;

  /// No description provided for @musicBackdropDarkness.
  ///
  /// In en, this message translates to:
  /// **'Background dim'**
  String get musicBackdropDarkness;

  /// No description provided for @musicNpSheetShare.
  ///
  /// In en, this message translates to:
  /// **'Share this track'**
  String get musicNpSheetShare;

  /// No description provided for @musicNpSheetPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'Add to a local playlist'**
  String get musicNpSheetPlaylistHint;

  /// No description provided for @musicSleepOffShort.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get musicSleepOffShort;

  /// No description provided for @libraryPlacesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get libraryPlacesEyebrow;

  /// No description provided for @libraryMoviesTopPicksEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Highest rated'**
  String get libraryMoviesTopPicksEyebrow;

  /// No description provided for @libraryMoviesTopPicks.
  ///
  /// In en, this message translates to:
  /// **'Top picks'**
  String get libraryMoviesTopPicks;

  /// No description provided for @libraryYourCollectionsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Your collections'**
  String get libraryYourCollectionsEyebrow;

  /// No description provided for @libraryListenNowEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Listen now'**
  String get libraryListenNowEyebrow;

  /// No description provided for @libraryPeopleYouListenToEyebrow.
  ///
  /// In en, this message translates to:
  /// **'People you listen to'**
  String get libraryPeopleYouListenToEyebrow;

  /// No description provided for @libraryMoviesBadgeHdr.
  ///
  /// In en, this message translates to:
  /// **'4K · HDR'**
  String get libraryMoviesBadgeHdr;

  /// No description provided for @videoDetailShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get videoDetailShare;

  /// No description provided for @videoAspectFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get videoAspectFit;

  /// No description provided for @videoAspectFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get videoAspectFill;

  /// No description provided for @videoMuteToggle.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get videoMuteToggle;

  /// No description provided for @videoUnmuteToggle.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get videoUnmuteToggle;

  /// No description provided for @photosPlacesRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Travel route'**
  String get photosPlacesRouteTitle;

  /// No description provided for @photosPlacesAutoRotate.
  ///
  /// In en, this message translates to:
  /// **'Auto rotate'**
  String get photosPlacesAutoRotate;

  /// No description provided for @photosPlacesSlideshow.
  ///
  /// In en, this message translates to:
  /// **'Slideshow'**
  String get photosPlacesSlideshow;

  /// No description provided for @photosPlacesZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get photosPlacesZoomIn;

  /// No description provided for @photosPlacesZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get photosPlacesZoomOut;

  /// No description provided for @photosSelectDayAll.
  ///
  /// In en, this message translates to:
  /// **'Select all in day'**
  String get photosSelectDayAll;

  /// No description provided for @readerBadgeNew.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get readerBadgeNew;

  /// No description provided for @readerComicGestureHint.
  ///
  /// In en, this message translates to:
  /// **'Tap edges to flip · Tap center for controls'**
  String get readerComicGestureHint;

  /// No description provided for @bookDetailNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Your notes'**
  String get bookDetailNotesTitle;

  /// No description provided for @bookDetailNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Select text while reading to keep a highlight or note here.'**
  String get bookDetailNotesEmpty;

  /// No description provided for @bookDetailStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get bookDetailStatusLabel;

  /// No description provided for @filesInvertSelection.
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get filesInvertSelection;

  /// No description provided for @filesRestoreAll.
  ///
  /// In en, this message translates to:
  /// **'Restore all'**
  String get filesRestoreAll;

  /// No description provided for @adminTasksActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminTasksActive;

  /// No description provided for @adminTasksFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get adminTasksFailed;

  /// No description provided for @adminTasksHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get adminTasksHistory;

  /// No description provided for @adminFailedTasksBanner.
  ///
  /// In en, this message translates to:
  /// **'{count} failed background tasks'**
  String adminFailedTasksBanner(int count);

  /// No description provided for @adminHideSensitive.
  ///
  /// In en, this message translates to:
  /// **'Hide secrets'**
  String get adminHideSensitive;

  /// No description provided for @adminRevokeOtherSessions.
  ///
  /// In en, this message translates to:
  /// **'Revoke all others'**
  String get adminRevokeOtherSessions;

  /// No description provided for @musicHomeMadeForThisMoment.
  ///
  /// In en, this message translates to:
  /// **'MADE FOR THIS MOMENT'**
  String get musicHomeMadeForThisMoment;

  /// No description provided for @musicHomeFromYourQueue.
  ///
  /// In en, this message translates to:
  /// **'FROM YOUR QUEUE'**
  String get musicHomeFromYourQueue;

  /// No description provided for @musicHomeUpNext.
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get musicHomeUpNext;

  /// No description provided for @musicNewPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'Collect your favourites'**
  String get musicNewPlaylistHint;

  /// No description provided for @musicFavoritesHeadTitle.
  ///
  /// In en, this message translates to:
  /// **'Liked songs'**
  String get musicFavoritesHeadTitle;

  /// No description provided for @musicHistoryThisWeek.
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK'**
  String get musicHistoryThisWeek;

  /// No description provided for @musicCollectionEyebrowPlaylist.
  ///
  /// In en, this message translates to:
  /// **'PLAYLIST'**
  String get musicCollectionEyebrowPlaylist;

  /// No description provided for @musicCollectionEyebrowAlbum.
  ///
  /// In en, this message translates to:
  /// **'ALBUM'**
  String get musicCollectionEyebrowAlbum;

  /// No description provided for @musicSourcesAndAccounts.
  ///
  /// In en, this message translates to:
  /// **'Sources & accounts'**
  String get musicSourcesAndAccounts;

  /// No description provided for @musicVisualizerLyricGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get musicVisualizerLyricGlow;

  /// No description provided for @musicBackdropWallpaperLibrary.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper library'**
  String get musicBackdropWallpaperLibrary;

  /// No description provided for @musicBackdropPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get musicBackdropPlain;

  /// No description provided for @musicNpSheetAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get musicNpSheetAppearanceTitle;

  /// No description provided for @musicNpTabBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get musicNpTabBackground;

  /// No description provided for @musicNpTabLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get musicNpTabLyrics;

  /// No description provided for @musicNpPresetAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get musicNpPresetAuto;

  /// No description provided for @musicNpPresetSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get musicNpPresetSunset;

  /// No description provided for @musicNpPresetOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get musicNpPresetOcean;

  /// No description provided for @musicNpPresetForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get musicNpPresetForest;

  /// No description provided for @musicNpPresetRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get musicNpPresetRose;

  /// No description provided for @musicNpPresetMono.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get musicNpPresetMono;

  /// No description provided for @musicNpPreviewLineBefore.
  ///
  /// In en, this message translates to:
  /// **'The rake leaves lines in the gravel'**
  String get musicNpPreviewLineBefore;

  /// No description provided for @musicNpPreviewLine.
  ///
  /// In en, this message translates to:
  /// **'The garden is never finished'**
  String get musicNpPreviewLine;

  /// No description provided for @musicNpPreviewLineAfter.
  ///
  /// In en, this message translates to:
  /// **'only paused'**
  String get musicNpPreviewLineAfter;

  /// No description provided for @musicNpColourFor.
  ///
  /// In en, this message translates to:
  /// **'Colour for'**
  String get musicNpColourFor;

  /// No description provided for @musicNpCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Current line'**
  String get musicNpCurrentLine;

  /// No description provided for @musicNpOtherLines.
  ///
  /// In en, this message translates to:
  /// **'Other lines'**
  String get musicNpOtherLines;

  /// No description provided for @musicNpSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get musicNpSize;

  /// No description provided for @musicNpSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get musicNpSizeSmall;

  /// No description provided for @musicNpSizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get musicNpSizeMedium;

  /// No description provided for @musicNpSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get musicNpSizeLarge;

  /// No description provided for @musicNpFade.
  ///
  /// In en, this message translates to:
  /// **'Top and bottom fade'**
  String get musicNpFade;

  /// No description provided for @musicNpFollowCover.
  ///
  /// In en, this message translates to:
  /// **'Follow cover colour'**
  String get musicNpFollowCover;

  /// No description provided for @musicNpOtherOpacity.
  ///
  /// In en, this message translates to:
  /// **'Other lines opacity'**
  String get musicNpOtherOpacity;

  /// No description provided for @musicNpResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get musicNpResetDefault;

  /// No description provided for @musicNpActionQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get musicNpActionQueue;

  /// No description provided for @musicNpActionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get musicNpActionAppearance;

  /// No description provided for @musicNpMask.
  ///
  /// In en, this message translates to:
  /// **'Mask'**
  String get musicNpMask;

  /// No description provided for @musicPlaylistNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give your playlist a name'**
  String get musicPlaylistNameRequired;

  /// No description provided for @musicPlaylistNamePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'e.g. Late night'**
  String get musicPlaylistNamePlaceholder;

  /// No description provided for @musicClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get musicClear;

  /// No description provided for @libraryStatsMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get libraryStatsMovies;

  /// No description provided for @libraryFeatureFilmsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Feature films'**
  String get libraryFeatureFilmsEyebrow;

  /// No description provided for @libraryTvSeriesEyebrow.
  ///
  /// In en, this message translates to:
  /// **'TV series'**
  String get libraryTvSeriesEyebrow;

  /// No description provided for @libraryFromYourShelfEyebrow.
  ///
  /// In en, this message translates to:
  /// **'From your shelf'**
  String get libraryFromYourShelfEyebrow;

  /// No description provided for @libraryNewMoviesTitle.
  ///
  /// In en, this message translates to:
  /// **'New movies'**
  String get libraryNewMoviesTitle;

  /// No description provided for @libraryRecentlyAddedEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get libraryRecentlyAddedEyebrow;

  /// No description provided for @libraryHeartedEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Hearted'**
  String get libraryHeartedEyebrow;

  /// No description provided for @libraryTimelineEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get libraryTimelineEyebrow;

  /// No description provided for @libraryCollectionsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get libraryCollectionsEyebrow;

  /// No description provided for @libraryTravelEyebrow.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get libraryTravelEyebrow;

  /// No description provided for @libraryItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String libraryItemsCount(int count);

  /// No description provided for @libraryCreateFirstPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create your first playlist'**
  String get libraryCreateFirstPlaylist;

  /// No description provided for @libraryCollectYourFavourites.
  ///
  /// In en, this message translates to:
  /// **'Collect your favourites'**
  String get libraryCollectYourFavourites;

  /// No description provided for @photosDayItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String photosDayItemCount(int count);

  /// No description provided for @photosDaySelectedOf.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String photosDaySelectedOf(int selected, int total);

  /// No description provided for @readerDetailReadAgain.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get readerDetailReadAgain;

  /// No description provided for @readerDetailPageChip.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String readerDetailPageChip(int number);

  /// No description provided for @readerDetailOnBookshelf.
  ///
  /// In en, this message translates to:
  /// **'On bookshelf'**
  String get readerDetailOnBookshelf;

  /// No description provided for @readerDetailShowAllChapters.
  ///
  /// In en, this message translates to:
  /// **'Show all chapters'**
  String get readerDetailShowAllChapters;

  /// No description provided for @readerDetailShowFewerChapters.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get readerDetailShowFewerChapters;

  /// No description provided for @readerDetailReadingChapter.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get readerDetailReadingChapter;

  /// No description provided for @readerDetailPlates.
  ///
  /// In en, this message translates to:
  /// **'Plates'**
  String get readerDetailPlates;

  /// No description provided for @readerDetailVolumeContents.
  ///
  /// In en, this message translates to:
  /// **'Vol. {volume} · Contents'**
  String readerDetailVolumeContents(int volume);

  /// No description provided for @readerDetailChapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String readerDetailChapterNumber(int number);

  /// No description provided for @readerDetailVolumeChip.
  ///
  /// In en, this message translates to:
  /// **'Vol. {number}'**
  String readerDetailVolumeChip(int number);

  /// No description provided for @readerDetailDirectionRtl.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get readerDetailDirectionRtl;

  /// No description provided for @readerDetailDirectionLtr.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get readerDetailDirectionLtr;

  /// No description provided for @readerDetailRelatedSameSeries.
  ///
  /// In en, this message translates to:
  /// **'Same series & author'**
  String get readerDetailRelatedSameSeries;

  /// No description provided for @readerDetailRelatedSameAuthor.
  ///
  /// In en, this message translates to:
  /// **'More from this author'**
  String get readerDetailRelatedSameAuthor;

  /// No description provided for @readerDetailYouMayAlsoLike.
  ///
  /// In en, this message translates to:
  /// **'You may also like'**
  String get readerDetailYouMayAlsoLike;

  /// No description provided for @readerDetailManageBook.
  ///
  /// In en, this message translates to:
  /// **'Manage book'**
  String get readerDetailManageBook;

  /// No description provided for @readerDetailManageEditState.
  ///
  /// In en, this message translates to:
  /// **'Title, author, synopsis, tags'**
  String get readerDetailManageEditState;

  /// No description provided for @readerDetailManageReparseState.
  ///
  /// In en, this message translates to:
  /// **'Read the file again for pages and chapters'**
  String get readerDetailManageReparseState;

  /// No description provided for @readerDetailManageFilesState.
  ///
  /// In en, this message translates to:
  /// **'{format} · {pages} pages'**
  String readerDetailManageFilesState(String format, int pages);

  /// No description provided for @readerDetailFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get readerDetailFilesTitle;

  /// No description provided for @readerDetailFilePages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get readerDetailFilePages;

  /// No description provided for @readerDetailFileSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get readerDetailFileSource;

  /// No description provided for @readerDetailParsingReadable.
  ///
  /// In en, this message translates to:
  /// **'Readable'**
  String get readerDetailParsingReadable;

  /// No description provided for @readerDetailComicArchiveFormat.
  ///
  /// In en, this message translates to:
  /// **'Comic archive (CBZ)'**
  String get readerDetailComicArchiveFormat;

  /// No description provided for @readerDetailExportNotes.
  ///
  /// In en, this message translates to:
  /// **'Export notes'**
  String get readerDetailExportNotes;

  /// No description provided for @readerDetailNotesExported.
  ///
  /// In en, this message translates to:
  /// **'Notes exported'**
  String get readerDetailNotesExported;

  /// No description provided for @readerDetailCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get readerDetailCopied;

  /// No description provided for @readerDetailMarkFinished.
  ///
  /// In en, this message translates to:
  /// **'Mark as finished'**
  String get readerDetailMarkFinished;

  /// No description provided for @readerDetailMarkUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get readerDetailMarkUnread;

  /// No description provided for @readerDetailMarkedFinished.
  ///
  /// In en, this message translates to:
  /// **'Marked as finished'**
  String get readerDetailMarkedFinished;

  /// No description provided for @readerDetailResetToUnread.
  ///
  /// In en, this message translates to:
  /// **'Reset to unread'**
  String get readerDetailResetToUnread;

  /// No description provided for @readerDetailRemoveFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Remove from library'**
  String get readerDetailRemoveFromLibrary;

  /// No description provided for @readerDetailReparseQueued.
  ///
  /// In en, this message translates to:
  /// **'Re-parse queued'**
  String get readerDetailReparseQueued;

  /// No description provided for @readerDetailViewTasks.
  ///
  /// In en, this message translates to:
  /// **'View tasks'**
  String get readerDetailViewTasks;

  /// No description provided for @readerDetailFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get readerDetailFavorite;

  /// No description provided for @readerDetailHighlights.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get readerDetailHighlights;

  /// No description provided for @desktopMoviesManageMedia.
  ///
  /// In en, this message translates to:
  /// **'Manage media'**
  String get desktopMoviesManageMedia;

  /// No description provided for @desktopMoviesManageEditState.
  ///
  /// In en, this message translates to:
  /// **'Title, year, synopsis, cast'**
  String get desktopMoviesManageEditState;

  /// No description provided for @desktopMoviesManageNotMatched.
  ///
  /// In en, this message translates to:
  /// **'Not matched yet'**
  String get desktopMoviesManageNotMatched;

  /// No description provided for @desktopMoviesManageMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched with TMDB'**
  String get desktopMoviesManageMatched;

  /// No description provided for @desktopMoviesManageSubtitlesState.
  ///
  /// In en, this message translates to:
  /// **'{count} subtitles'**
  String desktopMoviesManageSubtitlesState(int count);

  /// No description provided for @desktopMoviesManageFilesState.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String desktopMoviesManageFilesState(int count);

  /// No description provided for @desktopMoviesManageExportNfoState.
  ///
  /// In en, this message translates to:
  /// **'Save title info as an .nfo file'**
  String get desktopMoviesManageExportNfoState;

  /// No description provided for @desktopSeriesManageSubtitlesState.
  ///
  /// In en, this message translates to:
  /// **'Subtitle tracks are managed per episode'**
  String get desktopSeriesManageSubtitlesState;

  /// No description provided for @desktopMoviesManageTranscodeOn.
  ///
  /// In en, this message translates to:
  /// **'Create a lighter copy for slow networks'**
  String get desktopMoviesManageTranscodeOn;

  /// No description provided for @desktopMoviesTranscodeAdminManaged.
  ///
  /// In en, this message translates to:
  /// **'Transcoding is managed by an administrator'**
  String get desktopMoviesTranscodeAdminManaged;

  /// No description provided for @desktopMoviesIssueNoMetadata.
  ///
  /// In en, this message translates to:
  /// **'No metadata yet'**
  String get desktopMoviesIssueNoMetadata;

  /// No description provided for @desktopMoviesIssueNoSubtitles.
  ///
  /// In en, this message translates to:
  /// **'No subtitles'**
  String get desktopMoviesIssueNoSubtitles;

  /// No description provided for @desktopMoviesIssueNoSubtitlesHint.
  ///
  /// In en, this message translates to:
  /// **'Upload an .srt or .vtt file to watch with subtitles.'**
  String get desktopMoviesIssueNoSubtitlesHint;

  /// No description provided for @desktopMoviesIssueMatchAction.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get desktopMoviesIssueMatchAction;

  /// No description provided for @desktopMoviesIssueAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get desktopMoviesIssueAddAction;

  /// No description provided for @desktopMoviesInWatchlist.
  ///
  /// In en, this message translates to:
  /// **'In watchlist'**
  String get desktopMoviesInWatchlist;

  /// No description provided for @desktopMoviesCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get desktopMoviesCopyLink;

  /// No description provided for @desktopMoviesRemovedFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Removed from history'**
  String get desktopMoviesRemovedFromHistory;

  /// No description provided for @desktopMoviesUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get desktopMoviesUndo;

  /// No description provided for @desktopMoviesProbeQueued.
  ///
  /// In en, this message translates to:
  /// **'Probe queued'**
  String get desktopMoviesProbeQueued;

  /// No description provided for @desktopMoviesViewTasks.
  ///
  /// In en, this message translates to:
  /// **'View tasks'**
  String get desktopMoviesViewTasks;

  /// No description provided for @desktopMoviesMarkAllWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark all as watched'**
  String get desktopMoviesMarkAllWatched;

  /// No description provided for @desktopMoviesMarkAllUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark all as unwatched'**
  String get desktopMoviesMarkAllUnwatched;

  /// No description provided for @desktopMoviesMarkSeasonWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark season as watched'**
  String get desktopMoviesMarkSeasonWatched;

  /// No description provided for @desktopMoviesMarkSeasonUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark season as unwatched'**
  String get desktopMoviesMarkSeasonUnwatched;

  /// No description provided for @desktopMoviesResumeAt.
  ///
  /// In en, this message translates to:
  /// **'Resume · {percent}%'**
  String desktopMoviesResumeAt(int percent);

  /// No description provided for @seriesEpisodesWatchedProgress.
  ///
  /// In en, this message translates to:
  /// **'{watched} / {total} episodes watched'**
  String seriesEpisodesWatchedProgress(int watched, int total);

  /// No description provided for @seriesEpisodesSeasonsSummary.
  ///
  /// In en, this message translates to:
  /// **'{total} episodes · {seasons} seasons'**
  String seriesEpisodesSeasonsSummary(int total, int seasons);

  /// No description provided for @desktopMoviesSubtitleRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this subtitle?'**
  String get desktopMoviesSubtitleRemoveConfirm;

  /// No description provided for @desktopMoviesSubtitleRemoveConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'The external subtitle file is detached from this title.'**
  String get desktopMoviesSubtitleRemoveConfirmHint;

  /// No description provided for @desktopMoviesSpecVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get desktopMoviesSpecVideo;

  /// No description provided for @desktopMoviesSpecAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get desktopMoviesSpecAudio;

  /// No description provided for @accountStatusTasksAttention.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks need attention'**
  String accountStatusTasksAttention(int count);

  /// No description provided for @videoExternalWebFallback.
  ///
  /// In en, this message translates to:
  /// **'External storage media does not support server transcoding, and this browser cannot decode the stream. Play on the desktop or mobile app, or copy to OmniNest first.'**
  String get videoExternalWebFallback;

  /// No description provided for @statusProviderS3External.
  ///
  /// In en, this message translates to:
  /// **'External S3'**
  String get statusProviderS3External;

  /// No description provided for @statusProviderRcloneExternal.
  ///
  /// In en, this message translates to:
  /// **'External Cloud (Rclone)'**
  String get statusProviderRcloneExternal;

  /// No description provided for @statusManagementReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-Only Reference'**
  String get statusManagementReadOnly;

  /// No description provided for @statusScopeSystem.
  ///
  /// In en, this message translates to:
  /// **'System-Wide'**
  String get statusScopeSystem;

  /// No description provided for @statusScopeUser.
  ///
  /// In en, this message translates to:
  /// **'User Only'**
  String get statusScopeUser;

  /// No description provided for @statusHealthOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get statusHealthOffline;

  /// No description provided for @adminStorageProviderLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage provider'**
  String get adminStorageProviderLabel;

  /// No description provided for @adminStorageExternalAccount.
  ///
  /// In en, this message translates to:
  /// **'External storage account'**
  String get adminStorageExternalAccount;

  /// No description provided for @adminStorageExternalAccountEmpty.
  ///
  /// In en, this message translates to:
  /// **'No active matching external storage account. Connect and activate one first.'**
  String get adminStorageExternalAccountEmpty;

  /// No description provided for @adminStorageRelativeRootHint.
  ///
  /// In en, this message translates to:
  /// **'Relative root directory (. for root, e.g. movies or media/4k)'**
  String get adminStorageRelativeRootHint;

  /// No description provided for @adminStorageDirectAccessible.
  ///
  /// In en, this message translates to:
  /// **'Allow direct presigned URL playback'**
  String get adminStorageDirectAccessible;

  /// No description provided for @adminStorageDirectAccessibleHint.
  ///
  /// In en, this message translates to:
  /// **'Clients stream directly from object storage to save server bandwidth. Ensure the bucket has HTTPS and CORS configured (GET/HEAD, Range/Content-Range) and review egress billing.'**
  String get adminStorageDirectAccessibleHint;

  /// No description provided for @adminStoragePresignTtlSeconds.
  ///
  /// In en, this message translates to:
  /// **'Presigned URL TTL (seconds)'**
  String get adminStoragePresignTtlSeconds;

  /// No description provided for @adminStoragePresignTtlHint.
  ///
  /// In en, this message translates to:
  /// **'Range 300–21600 seconds (default 7200s / 2h)'**
  String get adminStoragePresignTtlHint;

  /// No description provided for @adminStorageDirectPlayTag.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get adminStorageDirectPlayTag;

  /// No description provided for @adminStorageProxyPlayTag.
  ///
  /// In en, this message translates to:
  /// **'Proxied'**
  String get adminStorageProxyPlayTag;

  /// No description provided for @adminStorageSaveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get adminStorageSaveSettings;

  /// No description provided for @adminStorageUpdated.
  ///
  /// In en, this message translates to:
  /// **'Storage location updated'**
  String get adminStorageUpdated;

  /// No description provided for @videoSourceManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed'**
  String get videoSourceManaged;

  /// No description provided for @videoSourceLocalMount.
  ///
  /// In en, this message translates to:
  /// **'Local Mount'**
  String get videoSourceLocalMount;

  /// No description provided for @videoSourceExternalS3.
  ///
  /// In en, this message translates to:
  /// **'External S3'**
  String get videoSourceExternalS3;

  /// No description provided for @videoSourceExternalRclone.
  ///
  /// In en, this message translates to:
  /// **'External Cloud'**
  String get videoSourceExternalRclone;

  /// No description provided for @videoInfoStorageSource.
  ///
  /// In en, this message translates to:
  /// **'Storage Source'**
  String get videoInfoStorageSource;

  /// No description provided for @videoPromoteToManaged.
  ///
  /// In en, this message translates to:
  /// **'Copy to OmniNest'**
  String get videoPromoteToManaged;

  /// No description provided for @videoSaveToPersonalDrive.
  ///
  /// In en, this message translates to:
  /// **'Save to Personal Drive'**
  String get videoSaveToPersonalDrive;

  /// No description provided for @videoPromoteQueued.
  ///
  /// In en, this message translates to:
  /// **'Copy task submitted. Track progress in Tasks.'**
  String get videoPromoteQueued;

  /// No description provided for @videoExternalTranscodeHint.
  ///
  /// In en, this message translates to:
  /// **'External reference media streams directly without server transcoding. Copy to OmniNest first if transcoding is needed.'**
  String get videoExternalTranscodeHint;

  /// No description provided for @desktopBackdropTextOnWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Text on wallpaper'**
  String get desktopBackdropTextOnWallpaper;

  /// No description provided for @desktopBackdropTextOnWallpaperDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick one ink tone across the page to match bright or dark wallpapers'**
  String get desktopBackdropTextOnWallpaperDesc;

  /// No description provided for @desktopBackdropInkAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get desktopBackdropInkAuto;

  /// No description provided for @desktopBackdropInkLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get desktopBackdropInkLight;

  /// No description provided for @desktopBackdropInkDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get desktopBackdropInkDark;

  /// No description provided for @adminRoleColorLabel.
  ///
  /// In en, this message translates to:
  /// **'Role color'**
  String get adminRoleColorLabel;

  /// No description provided for @videoMetadataStatusManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get videoMetadataStatusManual;

  /// No description provided for @videoMetadataStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get videoMetadataStatusFailed;

  /// No description provided for @taskTypePhotoAiAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Photo AI Analysis'**
  String get taskTypePhotoAiAnalysis;

  /// No description provided for @taskTypeThumbnail.
  ///
  /// In en, this message translates to:
  /// **'Thumbnail Generation'**
  String get taskTypeThumbnail;

  /// No description provided for @taskTypeMediaAutoImport.
  ///
  /// In en, this message translates to:
  /// **'Media Auto Import'**
  String get taskTypeMediaAutoImport;

  /// No description provided for @taskTypeFileSecurityScan.
  ///
  /// In en, this message translates to:
  /// **'File Security Scan'**
  String get taskTypeFileSecurityScan;

  /// No description provided for @taskTypeComicParse.
  ///
  /// In en, this message translates to:
  /// **'Comic Parse'**
  String get taskTypeComicParse;

  /// No description provided for @taskTypeMusicScan.
  ///
  /// In en, this message translates to:
  /// **'Music Library Scan'**
  String get taskTypeMusicScan;

  /// No description provided for @taskTypeVideoScan.
  ///
  /// In en, this message translates to:
  /// **'Video Library Scan'**
  String get taskTypeVideoScan;

  /// No description provided for @taskTypeVideoTranscode.
  ///
  /// In en, this message translates to:
  /// **'Video Transcode'**
  String get taskTypeVideoTranscode;

  /// No description provided for @taskTypeBookParse.
  ///
  /// In en, this message translates to:
  /// **'Book Parse'**
  String get taskTypeBookParse;

  /// No description provided for @taskTypeStorageRecalculate.
  ///
  /// In en, this message translates to:
  /// **'Storage Recalculation'**
  String get taskTypeStorageRecalculate;

  /// No description provided for @taskTypeBackgroundDefault.
  ///
  /// In en, this message translates to:
  /// **'Background Task'**
  String get taskTypeBackgroundDefault;

  /// No description provided for @weekdayShortMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get weekdayShortMon;

  /// No description provided for @weekdayShortTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get weekdayShortTue;

  /// No description provided for @weekdayShortWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get weekdayShortWed;

  /// No description provided for @weekdayShortThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get weekdayShortThu;

  /// No description provided for @weekdayShortFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get weekdayShortFri;

  /// No description provided for @weekdayShortSat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get weekdayShortSat;

  /// No description provided for @weekdayShortSun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get weekdayShortSun;

  /// No description provided for @desktopPhraseConfirmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type \"{phrase}\" to confirm'**
  String desktopPhraseConfirmPrompt(String phrase);

  /// No description provided for @videoClearHistoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear your watch history? You can still undo immediately afterward.'**
  String get videoClearHistoryConfirm;

  /// No description provided for @adminRolePermissionAutoReadHint.
  ///
  /// In en, this message translates to:
  /// **'Write, admin and manage permissions automatically include read access to the same area.'**
  String get adminRolePermissionAutoReadHint;

  /// No description provided for @adminRoleBuiltinEditHint.
  ///
  /// In en, this message translates to:
  /// **'Built-in roles keep their name. You can fine-tune their module permissions and shared space capabilities here.'**
  String get adminRoleBuiltinEditHint;

  /// No description provided for @adminMatrixUnsavedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unsaved'**
  String adminMatrixUnsavedCount(int count);

  /// No description provided for @adminMatrixRevert.
  ///
  /// In en, this message translates to:
  /// **'Revert'**
  String get adminMatrixRevert;

  /// No description provided for @adminOtherLibraryMusicSummary.
  ///
  /// In en, this message translates to:
  /// **'{tracks} tracks · {albums} albums · {artists} artists'**
  String adminOtherLibraryMusicSummary(int tracks, int albums, int artists);

  /// No description provided for @adminOtherLibraryPhotoSummary.
  ///
  /// In en, this message translates to:
  /// **'{photos} photos · {videos} videos · {albums} albums'**
  String adminOtherLibraryPhotoSummary(int photos, int videos, int albums);

  /// No description provided for @adminOtherLibraryReaderSummary.
  ///
  /// In en, this message translates to:
  /// **'{total} indexed · {reading} reading'**
  String adminOtherLibraryReaderSummary(int total, int reading);

  /// No description provided for @desktopBackdropPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get desktopBackdropPreview;

  /// No description provided for @desktopBackdropUseAsBackdrop.
  ///
  /// In en, this message translates to:
  /// **'Use as backdrop'**
  String get desktopBackdropUseAsBackdrop;

  /// No description provided for @desktopBackdropQuotaUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} / {limit} used'**
  String desktopBackdropQuotaUsed(String used, String limit);

  /// No description provided for @desktopBackdropPlayVideoSound.
  ///
  /// In en, this message translates to:
  /// **'Play video sound'**
  String get desktopBackdropPlayVideoSound;

  /// No description provided for @desktopBackdropPlayVideoSoundDesc.
  ///
  /// In en, this message translates to:
  /// **'Unmute ambient audio for motion video backdrops'**
  String get desktopBackdropPlayVideoSoundDesc;

  /// No description provided for @desktopBackdropFitDesc.
  ///
  /// In en, this message translates to:
  /// **'Fill crops to cover the frame; Contain keeps the whole image visible'**
  String get desktopBackdropFitDesc;

  /// No description provided for @desktopBackdropAlignDesc.
  ///
  /// In en, this message translates to:
  /// **'Focal anchor used when the backdrop is cropped'**
  String get desktopBackdropAlignDesc;

  /// No description provided for @desktopBackdropDimDesc.
  ///
  /// In en, this message translates to:
  /// **'Adjusts scrim opacity so foreground text stays readable'**
  String get desktopBackdropDimDesc;

  /// No description provided for @desktopBackdropBlurDesc.
  ///
  /// In en, this message translates to:
  /// **'Softens wallpaper detail behind cards and chrome'**
  String get desktopBackdropBlurDesc;

  /// No description provided for @weatherSettingsStopDeviceLocation.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get weatherSettingsStopDeviceLocation;

  /// No description provided for @profileRemoveAvatarConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Your custom avatar will be removed and replaced with your initials.'**
  String get profileRemoveAvatarConfirmMessage;

  /// No description provided for @profileSessionRevokeConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Sign out \"{device}\"? That device will need to sign in again.'**
  String profileSessionRevokeConfirmMessage(String device);

  /// No description provided for @adminConfigInvalidBanner.
  ///
  /// In en, this message translates to:
  /// **'Fix invalid numeric or size values before saving.'**
  String get adminConfigInvalidBanner;

  /// No description provided for @adminConfigDependsOnParent.
  ///
  /// In en, this message translates to:
  /// **'Inactive while its parent setting is disabled.'**
  String get adminConfigDependsOnParent;

  /// No description provided for @adminRoleCreateCustomCard.
  ///
  /// In en, this message translates to:
  /// **'Create custom role'**
  String get adminRoleCreateCustomCard;

  /// No description provided for @adminRoleRestoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get adminRoleRestoreDefaults;

  /// No description provided for @adminLibraryViewLastScan.
  ///
  /// In en, this message translates to:
  /// **'View last scan'**
  String get adminLibraryViewLastScan;

  /// No description provided for @adminLibraryDisableSource.
  ///
  /// In en, this message translates to:
  /// **'Disable source'**
  String get adminLibraryDisableSource;

  /// No description provided for @adminLibraryEnableSource.
  ///
  /// In en, this message translates to:
  /// **'Enable source'**
  String get adminLibraryEnableSource;

  /// No description provided for @adminStorageProbeAction.
  ///
  /// In en, this message translates to:
  /// **'Probe'**
  String get adminStorageProbeAction;

  /// No description provided for @adminStorageProbeDone.
  ///
  /// In en, this message translates to:
  /// **'Storage health refreshed'**
  String get adminStorageProbeDone;

  /// No description provided for @adminStorageProbeReachable.
  ///
  /// In en, this message translates to:
  /// **'Reachable ({latencyMs} ms)'**
  String adminStorageProbeReachable(int latencyMs);

  /// No description provided for @adminStorageProbeUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Unreachable: {reason}'**
  String adminStorageProbeUnreachable(String reason);

  /// No description provided for @adminOAuthDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {provider} OAuth app?'**
  String adminOAuthDeleteTitle(String provider);

  /// No description provided for @adminOAuthDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Removes stored client credentials for {provider}. New OAuth authorizations will be unavailable until configured again.'**
  String adminOAuthDeleteMessage(String provider);

  /// No description provided for @adminOAuthDeleted.
  ///
  /// In en, this message translates to:
  /// **'{provider} OAuth app removed'**
  String adminOAuthDeleted(String provider);

  /// No description provided for @desktopSetupDoneBanner.
  ///
  /// In en, this message translates to:
  /// **'Setup complete. Sign in with your new administrator account.'**
  String get desktopSetupDoneBanner;

  /// No description provided for @desktopBookFromStart.
  ///
  /// In en, this message translates to:
  /// **'Read from start'**
  String get desktopBookFromStart;

  /// No description provided for @desktopComicPagePosition.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String desktopComicPagePosition(int current, int total);

  /// No description provided for @desktopBookActivityLast7.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get desktopBookActivityLast7;

  /// No description provided for @desktopBookActivityLast14.
  ///
  /// In en, this message translates to:
  /// **'14 days'**
  String get desktopBookActivityLast14;

  /// No description provided for @desktopBookActivityActiveDays.
  ///
  /// In en, this message translates to:
  /// **'{active}/{total} active days'**
  String desktopBookActivityActiveDays(int active, int total);

  /// No description provided for @desktopBookActivityDailyAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg {duration}/active day'**
  String desktopBookActivityDailyAvg(String duration);

  /// No description provided for @desktopBookActivityLongestStreak.
  ///
  /// In en, this message translates to:
  /// **'Longest {days}d'**
  String desktopBookActivityLongestStreak(int days);

  /// No description provided for @desktopBookActivityThisTitle.
  ///
  /// In en, this message translates to:
  /// **'This title'**
  String get desktopBookActivityThisTitle;

  /// No description provided for @desktopBookActivityCurrentPosition.
  ///
  /// In en, this message translates to:
  /// **'Current position'**
  String get desktopBookActivityCurrentPosition;

  /// No description provided for @desktopBookActivityReadingMode.
  ///
  /// In en, this message translates to:
  /// **'Reading mode'**
  String get desktopBookActivityReadingMode;

  /// No description provided for @desktopBookActivityNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started yet'**
  String get desktopBookActivityNotStarted;

  /// No description provided for @desktopBookActivityAlsoReading.
  ///
  /// In en, this message translates to:
  /// **'Also reading'**
  String get desktopBookActivityAlsoReading;

  /// No description provided for @desktopMoviesChannelSpotlight.
  ///
  /// In en, this message translates to:
  /// **'Spotlight'**
  String get desktopMoviesChannelSpotlight;

  /// No description provided for @desktopMoviesSurpriseMe.
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get desktopMoviesSurpriseMe;

  /// No description provided for @desktopMoviesFilterUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Unwatched'**
  String get desktopMoviesFilterUnwatched;

  /// No description provided for @desktopMoviesFilterTopRated.
  ///
  /// In en, this message translates to:
  /// **'8+ Rated'**
  String get desktopMoviesFilterTopRated;

  /// No description provided for @desktopMoviesFilter4k.
  ///
  /// In en, this message translates to:
  /// **'4K UHD'**
  String get desktopMoviesFilter4k;

  /// No description provided for @desktopMoviesFilterWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get desktopMoviesFilterWatching;

  /// No description provided for @desktopMoviesFilterOngoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get desktopMoviesFilterOngoing;

  /// No description provided for @desktopMoviesFilterEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get desktopMoviesFilterEnded;

  /// No description provided for @desktopMoviesDecadeAll.
  ///
  /// In en, this message translates to:
  /// **'All years'**
  String get desktopMoviesDecadeAll;

  /// No description provided for @desktopMoviesDecade2020s.
  ///
  /// In en, this message translates to:
  /// **'2020s'**
  String get desktopMoviesDecade2020s;

  /// No description provided for @desktopMoviesDecade2010s.
  ///
  /// In en, this message translates to:
  /// **'2010s'**
  String get desktopMoviesDecade2010s;

  /// No description provided for @desktopMoviesDecadeClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get desktopMoviesDecadeClassic;

  /// No description provided for @desktopMoviesViewPoster.
  ///
  /// In en, this message translates to:
  /// **'Posters'**
  String get desktopMoviesViewPoster;

  /// No description provided for @desktopMoviesViewShowcase.
  ///
  /// In en, this message translates to:
  /// **'Showcase'**
  String get desktopMoviesViewShowcase;

  /// No description provided for @desktopMoviesSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get desktopMoviesSortTitle;

  /// No description provided for @desktopMoviesContinueFilms.
  ///
  /// In en, this message translates to:
  /// **'Resume films'**
  String get desktopMoviesContinueFilms;

  /// No description provided for @desktopMoviesContinueSeries.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get desktopMoviesContinueSeries;

  /// No description provided for @desktopMoviesContinueAnime.
  ///
  /// In en, this message translates to:
  /// **'Watching anime'**
  String get desktopMoviesContinueAnime;

  /// No description provided for @desktopMoviesStatFilms.
  ///
  /// In en, this message translates to:
  /// **'{count} films'**
  String desktopMoviesStatFilms(int count);

  /// No description provided for @desktopMoviesStatSeries.
  ///
  /// In en, this message translates to:
  /// **'{count} series'**
  String desktopMoviesStatSeries(int count);

  /// No description provided for @desktopMoviesStatAnime.
  ///
  /// In en, this message translates to:
  /// **'{count} anime'**
  String desktopMoviesStatAnime(int count);

  /// No description provided for @desktopMoviesStat4k.
  ///
  /// In en, this message translates to:
  /// **'{count} in 4K'**
  String desktopMoviesStat4k(int count);

  /// No description provided for @desktopMoviesStatUnwatched.
  ///
  /// In en, this message translates to:
  /// **'{count} unwatched'**
  String desktopMoviesStatUnwatched(int count);

  /// No description provided for @desktopMoviesStatOngoing.
  ///
  /// In en, this message translates to:
  /// **'{count} ongoing'**
  String desktopMoviesStatOngoing(int count);

  /// No description provided for @desktopMoviesStatWatching.
  ///
  /// In en, this message translates to:
  /// **'{count} watching'**
  String desktopMoviesStatWatching(int count);

  /// No description provided for @desktopMoviesStatAvgRating.
  ///
  /// In en, this message translates to:
  /// **'Avg ★ {rating}'**
  String desktopMoviesStatAvgRating(String rating);

  /// No description provided for @desktopMoviesAllLibraryCount.
  ///
  /// In en, this message translates to:
  /// **'All titles · {count}'**
  String desktopMoviesAllLibraryCount(int count);

  /// No description provided for @desktopMoviesFacetStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get desktopMoviesFacetStatus;

  /// No description provided for @desktopMoviesFacetGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get desktopMoviesFacetGenre;

  /// No description provided for @desktopMoviesFacetRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get desktopMoviesFacetRegion;

  /// No description provided for @desktopMoviesFacetYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get desktopMoviesFacetYear;

  /// No description provided for @desktopMoviesDecade2000s.
  ///
  /// In en, this message translates to:
  /// **'2000s'**
  String get desktopMoviesDecade2000s;

  /// No description provided for @desktopMoviesToggleFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get desktopMoviesToggleFilters;

  /// No description provided for @desktopBookChaptersSortAsc.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get desktopBookChaptersSortAsc;

  /// No description provided for @desktopBookChaptersSortDesc.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get desktopBookChaptersSortDesc;

  /// No description provided for @desktopBookChaptersJumpCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get desktopBookChaptersJumpCurrent;

  /// No description provided for @desktopBookChaptersReadSummary.
  ///
  /// In en, this message translates to:
  /// **'{read}/{total} read'**
  String desktopBookChaptersReadSummary(int read, int total);

  /// No description provided for @desktopBookChaptersSubCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String desktopBookChaptersSubCount(int count);

  /// No description provided for @desktopBookChaptersShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more ({remaining} left)'**
  String desktopBookChaptersShowMore(int remaining);

  /// No description provided for @desktopBookChaptersNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching chapters'**
  String get desktopBookChaptersNoMatches;

  /// No description provided for @desktopBookChaptersStartHere.
  ///
  /// In en, this message translates to:
  /// **'Read from here'**
  String get desktopBookChaptersStartHere;

  /// No description provided for @desktopComicCatalogViewTree.
  ///
  /// In en, this message translates to:
  /// **'Tree'**
  String get desktopComicCatalogViewTree;

  /// No description provided for @desktopComicCatalogViewCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get desktopComicCatalogViewCards;

  /// No description provided for @desktopComicNodeSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get desktopComicNodeSeason;

  /// No description provided for @desktopComicNodeVolume.
  ///
  /// In en, this message translates to:
  /// **'Vol.'**
  String get desktopComicNodeVolume;

  /// No description provided for @desktopComicNodeChapter.
  ///
  /// In en, this message translates to:
  /// **'Ch.'**
  String get desktopComicNodeChapter;

  /// No description provided for @desktopComicNodeCollection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get desktopComicNodeCollection;

  /// No description provided for @desktopComicNodeExtra.
  ///
  /// In en, this message translates to:
  /// **'Extra'**
  String get desktopComicNodeExtra;

  /// No description provided for @readerAnnotationsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Select text while reading to highlight or add a note'**
  String get readerAnnotationsEmptyHint;

  /// No description provided for @readerBookmarksEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Click the bookmark button above to save your reading spot'**
  String get readerBookmarksEmptyHint;

  /// No description provided for @readerSettingsGroupAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Comfort'**
  String get readerSettingsGroupAppearance;

  /// No description provided for @readerSettingsGroupTypography.
  ///
  /// In en, this message translates to:
  /// **'Typography & Layout'**
  String get readerSettingsGroupTypography;

  /// No description provided for @readerSettingsGroupExperience.
  ///
  /// In en, this message translates to:
  /// **'Reading Experience'**
  String get readerSettingsGroupExperience;

  /// No description provided for @readerExtractLocalMetadata.
  ///
  /// In en, this message translates to:
  /// **'Re-extract local info'**
  String get readerExtractLocalMetadata;

  /// No description provided for @readerExtractLocalSuccess.
  ///
  /// In en, this message translates to:
  /// **'Local metadata refreshed'**
  String get readerExtractLocalSuccess;

  /// No description provided for @readerMatchMetadata.
  ///
  /// In en, this message translates to:
  /// **'Online match'**
  String get readerMatchMetadata;

  /// No description provided for @readerMatchMetadataTitle.
  ///
  /// In en, this message translates to:
  /// **'Match book info'**
  String get readerMatchMetadataTitle;

  /// No description provided for @readerMatchMetadataSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter title or author keywords'**
  String get readerMatchMetadataSearchHint;

  /// No description provided for @readerMatchMetadataIsbnHint.
  ///
  /// In en, this message translates to:
  /// **'ISBN (optional)'**
  String get readerMatchMetadataIsbnHint;

  /// No description provided for @readerMatchMetadataAllProviders.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get readerMatchMetadataAllProviders;

  /// No description provided for @readerMatchMetadataProviderCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom gateway'**
  String get readerMatchMetadataProviderCustom;

  /// No description provided for @readerMatchMetadataSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching enabled metadata sources…'**
  String get readerMatchMetadataSearching;

  /// No description provided for @readerMatchMetadataNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching candidates found. Try a shorter title, add an ISBN, or enable more providers in Config Center.'**
  String get readerMatchMetadataNoResults;

  /// No description provided for @readerMatchMetadataApply.
  ///
  /// In en, this message translates to:
  /// **'Apply selected'**
  String get readerMatchMetadataApply;

  /// No description provided for @readerMatchMetadataApplied.
  ///
  /// In en, this message translates to:
  /// **'Matched metadata applied'**
  String get readerMatchMetadataApplied;

  /// No description provided for @readerMatchMetadataFieldsTitle.
  ///
  /// In en, this message translates to:
  /// **'Fields to write (empty fields pre-selected)'**
  String get readerMatchMetadataFieldsTitle;

  /// No description provided for @readerMatchMetadataCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get readerMatchMetadataCover;

  /// No description provided for @readerMatchMetadataScore.
  ///
  /// In en, this message translates to:
  /// **'{score}% match'**
  String readerMatchMetadataScore(int score);

  /// No description provided for @readerMatchMetadataSelectCandidateHint.
  ///
  /// In en, this message translates to:
  /// **'Select a candidate to preview and choose fields to apply'**
  String get readerMatchMetadataSelectCandidateHint;

  /// No description provided for @readerBackfillLocalMetadata.
  ///
  /// In en, this message translates to:
  /// **'Backfill local metadata'**
  String get readerBackfillLocalMetadata;

  /// No description provided for @readerBackfillLocalQueued.
  ///
  /// In en, this message translates to:
  /// **'Local metadata backfill queued'**
  String get readerBackfillLocalQueued;

  /// No description provided for @readerBatchScrapeMetadata.
  ///
  /// In en, this message translates to:
  /// **'Batch online scrape'**
  String get readerBatchScrapeMetadata;

  /// No description provided for @readerBatchScrapeQueued.
  ///
  /// In en, this message translates to:
  /// **'Batch online scrape queued'**
  String get readerBatchScrapeQueued;

  /// No description provided for @readerDetailManageExtractLocalState.
  ///
  /// In en, this message translates to:
  /// **'Re-read embedded synopsis, tags, and publisher from file'**
  String get readerDetailManageExtractLocalState;

  /// No description provided for @readerDetailManageMatchState.
  ///
  /// In en, this message translates to:
  /// **'Search online by title or ISBN and apply selected fields'**
  String get readerDetailManageMatchState;

  /// No description provided for @adminConfigReaderLocalIntro.
  ///
  /// In en, this message translates to:
  /// **'Scan EPUB intro pages as fallback'**
  String get adminConfigReaderLocalIntro;

  /// No description provided for @adminConfigReaderLocalIntroDescription.
  ///
  /// In en, this message translates to:
  /// **'When EPUB OPF lacks a description, scan the first 3 sections for an explicit synopsis page.'**
  String get adminConfigReaderLocalIntroDescription;

  /// No description provided for @adminConfigReaderScrapeEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable online book metadata scraping'**
  String get adminConfigReaderScrapeEnabled;

  /// No description provided for @adminConfigReaderScrapeEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Allow online metadata lookup from Bangumi, Google Books, Open Library, or a custom gateway.'**
  String get adminConfigReaderScrapeEnabledDescription;

  /// No description provided for @adminConfigReaderScrapeAutoOnImport.
  ///
  /// In en, this message translates to:
  /// **'Auto-scrape on import'**
  String get adminConfigReaderScrapeAutoOnImport;

  /// No description provided for @adminConfigReaderScrapeAutoOnImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically queue online scraping when an imported book still lacks a description after local extraction.'**
  String get adminConfigReaderScrapeAutoOnImportDescription;

  /// No description provided for @adminConfigReaderScrapeProxyUrl.
  ///
  /// In en, this message translates to:
  /// **'Book scraper outbound proxy'**
  String get adminConfigReaderScrapeProxyUrl;

  /// No description provided for @adminConfigReaderScrapeProxyUrlDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional HTTP proxy URL (e.g. http://127.0.0.1:7897); leave empty for direct connection.'**
  String get adminConfigReaderScrapeProxyUrlDescription;

  /// No description provided for @adminConfigReaderBangumiEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable Bangumi provider'**
  String get adminConfigReaderBangumiEnabled;

  /// No description provided for @adminConfigReaderBangumiEnabledDescription.
  ///
  /// In en, this message translates to:
  /// **'Directly accessible in mainland China; well suited for manga, light novels, and Chinese books.'**
  String get adminConfigReaderBangumiEnabledDescription;

  /// No description provided for @adminConfigReaderBangumiUrl.
  ///
  /// In en, this message translates to:
  /// **'Bangumi API base URL'**
  String get adminConfigReaderBangumiUrl;

  /// No description provided for @adminConfigReaderCustomBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Custom book metadata gateway URL'**
  String get adminConfigReaderCustomBaseUrl;

  /// No description provided for @adminConfigReaderCustomBaseUrlDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional self-hosted book metadata gateway base URL (compatible with /search and /isbn).'**
  String get adminConfigReaderCustomBaseUrlDescription;

  /// No description provided for @adminConfigReaderCustomApiKey.
  ///
  /// In en, this message translates to:
  /// **'Custom book metadata gateway API key'**
  String get adminConfigReaderCustomApiKey;

  /// No description provided for @readerStatusLocalExtracted.
  ///
  /// In en, this message translates to:
  /// **'Local extracted'**
  String get readerStatusLocalExtracted;

  /// No description provided for @readerStatusUnmatched.
  ///
  /// In en, this message translates to:
  /// **'Unmatched'**
  String get readerStatusUnmatched;

  /// No description provided for @readerOverviewEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Re-extract embedded synopsis and tags from the file, or match online from book providers.'**
  String get readerOverviewEmptyHint;

  /// No description provided for @readerMatchFieldFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get readerMatchFieldFill;

  /// No description provided for @readerMatchFieldReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get readerMatchFieldReplace;

  /// No description provided for @readerMatchSelectEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty only'**
  String get readerMatchSelectEmpty;

  /// No description provided for @readerMatchSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get readerMatchSelectAll;

  /// No description provided for @readerMatchResultsCount.
  ///
  /// In en, this message translates to:
  /// **'Matches · {count}'**
  String readerMatchResultsCount(int count);

  /// No description provided for @readerMatchSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String readerMatchSelectedCount(int selected, int total);

  /// No description provided for @readerMatchFooterHint.
  ///
  /// In en, this message translates to:
  /// **'Original metadata snapshot is kept so you can restore anytime'**
  String get readerMatchFooterHint;

  /// No description provided for @readerMatchTabCandidates.
  ///
  /// In en, this message translates to:
  /// **'Matches ({count})'**
  String readerMatchTabCandidates(int count);

  /// No description provided for @readerMatchTabFields.
  ///
  /// In en, this message translates to:
  /// **'Fields ({selected}/{total})'**
  String readerMatchTabFields(int selected, int total);

  /// No description provided for @metadataMatchBackToCandidates.
  ///
  /// In en, this message translates to:
  /// **'Back to matches'**
  String get metadataMatchBackToCandidates;

  /// No description provided for @metadataMatchTapToInspect.
  ///
  /// In en, this message translates to:
  /// **'Tap a match to preview and confirm'**
  String get metadataMatchTapToInspect;

  /// No description provided for @metadataMatchLocalCurrent.
  ///
  /// In en, this message translates to:
  /// **'Local: {value}'**
  String metadataMatchLocalCurrent(String value);

  /// No description provided for @metadataMatchSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get metadataMatchSearch;

  /// No description provided for @metadataMatchAuxIsbn.
  ///
  /// In en, this message translates to:
  /// **'ISBN'**
  String get metadataMatchAuxIsbn;

  /// No description provided for @metadataMatchAuxYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get metadataMatchAuxYear;

  /// No description provided for @metadataMatchYearHint.
  ///
  /// In en, this message translates to:
  /// **'Release year (optional, e.g. 2017)'**
  String get metadataMatchYearHint;

  /// No description provided for @videoMatchSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by title or original name'**
  String get videoMatchSearchHint;

  /// No description provided for @videoMatchTitleMovie.
  ///
  /// In en, this message translates to:
  /// **'Match movie online'**
  String get videoMatchTitleMovie;

  /// No description provided for @videoMatchTitleSeries.
  ///
  /// In en, this message translates to:
  /// **'Match series online'**
  String get videoMatchTitleSeries;

  /// No description provided for @videoMatchAllProviders.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get videoMatchAllProviders;

  /// No description provided for @videoMatchConfirmScrape.
  ///
  /// In en, this message translates to:
  /// **'Confirm & scrape'**
  String get videoMatchConfirmScrape;

  /// No description provided for @videoMatchFooterHint.
  ///
  /// In en, this message translates to:
  /// **'Queues background scraping for posters, backdrops, and cast'**
  String get videoMatchFooterHint;

  /// No description provided for @videoMatchCompareHeading.
  ///
  /// In en, this message translates to:
  /// **'Match mapping'**
  String get videoMatchCompareHeading;

  /// No description provided for @videoMatchOverviewHeading.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get videoMatchOverviewHeading;

  /// No description provided for @videoMatchScopePosters.
  ///
  /// In en, this message translates to:
  /// **'Posters & backdrops'**
  String get videoMatchScopePosters;

  /// No description provided for @videoMatchScopeCast.
  ///
  /// In en, this message translates to:
  /// **'Cast & crew'**
  String get videoMatchScopeCast;

  /// No description provided for @videoMatchScopeRatings.
  ///
  /// In en, this message translates to:
  /// **'Ratings & genres'**
  String get videoMatchScopeRatings;

  /// No description provided for @videoMatchScopeEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Seasons & episodes'**
  String get videoMatchScopeEpisodes;

  /// No description provided for @videoMatchSelectCandidateHint.
  ///
  /// In en, this message translates to:
  /// **'Select a candidate to preview poster, synopsis, and release details'**
  String get videoMatchSelectCandidateHint;

  /// No description provided for @videoMatchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'No matches found. Try simplifying the title, using the original title, or clearing the year.'**
  String get videoMatchNoResultsHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
