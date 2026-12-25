part of 'initial_setup_page.dart';

/// 移动形态的初始化表单承载（对齐原型 `OwnerSetupScreen`, `App.tsx:877-899`）。
///
/// 平板横屏使用 `AuthSplitLayout`（左 `AuthArtPane` + 右 `AuthCardSurface`），
/// 卡片内全部字段改用 `AuthMobileField` / `AuthSegmented` / `AuthGroupLabel` /
/// `AuthPrimaryButton` 体系，消除桌面 Material 控件残留。
extension _InitialSetupMobileForm on _InitialSetupPageState {
  Widget _buildMobileForm(
    BuildContext context,
    AppLocalizations l10n,
    AuthViewportMode mode,
  ) {
    final metrics = AuthFieldMetrics.of(mode);
    final env = context.env;
    final card = AuthCardSurface(
      mode: mode,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: MobileLoginBrandMark(),
              ),
              const SizedBox(height: 14),
              AuthCardTitle(label: l10n.setupTitle, mode: mode),
              const SizedBox(height: 6),
              AuthCardDescription(label: l10n.setupSubtitle, mode: mode),
              const SizedBox(height: 8),
              AuthGroupLabel(l10n.setupSectionInstance),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _setupTokenController,
                metrics: metrics,
                hintText: l10n.setupToken,
                obscureText: true,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _invalidateTotpSetup(),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupTokenRequired
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _instanceNameController,
                metrics: metrics,
                hintText: l10n.setupInstanceName,
                maxLength: 48,
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupInstanceNameRequired
                            : null,
              ),
              AuthGroupLabel(l10n.setupDefaultLocale),
              AuthSegmented(
                // 对齐原型 App.tsx:883-886：移动首启语言分段顺序为 [简体中文, English]。
                labels: [
                  l10n.settingsLanguageChinese,
                  l10n.settingsLanguageEnglish,
                ],
                selectedIndex: _defaultLocale == 'zh-CN' ? 0 : 1,
                onChanged: (index) {
                  // ignore: invalid_use_of_protected_member
                  setState(() {
                    _defaultLocale = index == 0 ? 'zh-CN' : 'en-US';
                  });
                },
              ),
              AuthGroupLabel(l10n.setupDefaultTimezone),
              const SizedBox(height: 4),
              AppDropdown<String>(
                value: _defaultTimezone,
                items: [
                  for (final timezone in kCommonSetupTimezones)
                    AppDropdownItem(value: timezone, label: timezone),
                ],
                onChanged: (value) {
                  if (value != null) {
                    // ignore: invalid_use_of_protected_member
                    setState(() => _defaultTimezone = value);
                  }
                },
                label: l10n.setupDefaultTimezone,
              ),
              AuthGroupLabel(l10n.setupSectionAdmin),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _usernameController,
                metrics: metrics,
                hintText: l10n.loginUsername,
                maxLength: 32,
                autofillHints: const [AutofillHints.newUsername],
                textInputAction: TextInputAction.next,
                onChanged: (_) => _invalidateTotpSetup(),
                validator:
                    (value) =>
                        value == null ||
                                !RegExp(
                                  r'^[a-z][a-z0-9_.-]{2,31}$',
                                ).hasMatch(value.trim())
                            ? l10n.setupUsernameInvalid
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _displayNameController,
                metrics: metrics,
                hintText: l10n.setupDisplayName,
                maxLength: 48,
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupDisplayNameRequired
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _emailController,
                metrics: metrics,
                hintText: l10n.setupEmail,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isNotEmpty &&
                          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                      ? l10n.setupEmailInvalid
                      : null;
                },
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _passwordController,
                metrics: metrics,
                hintText: l10n.loginPassword,
                maxLength: 64,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                suffix: IconButton(
                  tooltip:
                      _obscurePassword
                          ? l10n.loginShowPassword
                          : l10n.loginHidePassword,
                  onPressed: () {
                    // ignore: invalid_use_of_protected_member
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon:
                      _obscurePassword
                          ? OmniIcon(
                            icon: OmniIcons.eye,
                            size: 18,
                            color: env.inkMuted,
                          )
                          : Icon(
                            Icons.visibility_off_outlined,
                            size: 18,
                            color: env.inkMuted,
                          ),
                ),
                validator: (value) {
                  if (value == null ||
                      value.length < 8 ||
                      value.length > 64 ||
                      utf8.encode(value).length > 72) {
                    return l10n.setupPasswordLength;
                  }
                  return null;
                },
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _confirmPasswordController,
                metrics: metrics,
                hintText: l10n.setupConfirmPassword,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                validator:
                    (value) =>
                        value != _passwordController.text
                            ? l10n.setupPasswordMismatch
                            : null,
                onSubmitted: (_) => _submitting ? null : _submit(),
              ),
              if (_twoFactorRequired)
                ..._twoFactorSection(l10n, desktop: false),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                _SetupFormError(message: _errorMessage!, mobile: true),
              ],
              const SizedBox(height: 16),
              AuthPrimaryButton(
                label: l10n.setupCreateAdmin,
                mode: mode,
                busy: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
              const SizedBox(height: 12),
              AuthCardFootnote(label: l10n.setupSecureNotice, mode: mode),
            ],
          ),
        ),
      ),
    );
    if (mode.isTabletLandscape) {
      // AuthSplitLayout 内部已提供纵向滚动，此处直接传入表单卡片避免嵌套双层滚动。
      return AuthSplitLayout(
        form: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: card,
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: mode.isTablet ? 28 : 16,
          vertical: mode.isShortLandscape ? 8 : 20,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: card,
        ),
      ),
    );
  }
}
