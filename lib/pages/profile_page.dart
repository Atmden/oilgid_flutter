import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:oil_gid/core/api/app_api.dart';
import 'package:oil_gid/core/api/user_api.dart';
import 'package:oil_gid/core/api/auth_api.dart';
import 'package:oil_gid/core/storage/token_storage.dart';
import 'package:oil_gid/features/subscription/domain/entities/subscription_status.dart';
import 'package:oil_gid/includes/NavigationDrawer.dart';
import 'package:oil_gid/includes/main_app_bar.dart';
import 'package:oil_gid/themes/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _userApi = UserApi();
  final _authApi = AuthApi();
  final _tokenStorage = TokenStorage();
  final _subscriptionApi = AppApi().subscriptionApi;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _birthDateController = TextEditingController();

  bool _isLoading = true;
  bool _isLoggingOut = false;
  bool _isDeletingAccount = false;
  bool _isEditing = false;
  bool _isSavingProfile = false;
  String? _errorMessage;
  Map<String, dynamic>? _profile;
  SubscriptionStatus? _subscription;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _userApi.getProfile(),
        _subscriptionApi.getStatus().then<SubscriptionStatus?>((s) => s).catchError((_) => null),
      ]);
      final profile = results[0] as Map<String, dynamic>;
      final subscription = results[1] as SubscriptionStatus?;
      await _tokenStorage.saveUserProfile(profile);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _subscription = subscription;
        _errorMessage = null;
        _isEditing = false;
      });
      _fillEditControllers(profile);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _fillEditControllers(Map<String, dynamic> profile) {
    _nameController.text = _formatValue(profile['name']) == '—'
        ? ''
        : _formatValue(profile['name']);
    _emailController.text = _formatValue(profile['email']) == '—'
        ? ''
        : _formatValue(profile['email']);
    final rawBirthDate = _formatValue(profile['birth_date']);
    _birthDateController.text = rawBirthDate == '—'
        ? ''
        : _formatBirthDateForEdit(rawBirthDate);
  }

  String _formatBirthDateForEdit(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      return value;
    }
    return '${parsed.day}.${parsed.month}.${parsed.year}';
  }

  DateTime? _parseBirthDateInput(String value) {
    final text = value.trim();
    if (text.isEmpty) {
      return null;
    }

    final byDots = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(text);
    if (byDots != null) {
      final day = int.tryParse(byDots.group(1)!);
      final month = int.tryParse(byDots.group(2)!);
      final year = int.tryParse(byDots.group(3)!);
      if (day == null || month == null || year == null) return null;
      final candidate = DateTime(year, month, day);
      if (candidate.year == year &&
          candidate.month == month &&
          candidate.day == day) {
        return candidate;
      }
      return null;
    }

    return DateTime.tryParse(text);
  }

  String _toApiBirthDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  void _startEditing() {
    if (_profile == null) return;
    setState(() {
      _isEditing = true;
      _errorMessage = null;
    });
    _fillEditControllers(_profile!);
  }

  void _cancelEditing() {
    if (_profile == null) return;
    setState(() {
      _isEditing = false;
      _errorMessage = null;
    });
    _fillEditControllers(_profile!);
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final parsed = _parseBirthDateInput(_birthDateController.text);
    final initial = parsed ?? DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked == null) return;
    _birthDateController.text = '${picked.day}.${picked.month}.${picked.year}';
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final birthDateRaw = _birthDateController.text.trim();
    final parsedBirthDate = _parseBirthDateInput(birthDateRaw);

    if (name.isEmpty) {
      setState(() {
        _errorMessage = 'Введите имя.';
      });
      return;
    }
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _errorMessage = 'Введите корректный email.';
      });
      return;
    }
    if (birthDateRaw.isNotEmpty && parsedBirthDate == null) {
      setState(() {
        _errorMessage = 'Дата рождения должна быть в формате D.M.YYYY.';
      });
      return;
    }

    setState(() {
      _isSavingProfile = true;
      _errorMessage = null;
    });

    try {
      final updated = await _userApi.updateProfile(
        name: name,
        email: email.isEmpty ? null : email,
        birthDate: parsedBirthDate == null ? null : _toApiBirthDate(parsedBirthDate),
      );
      await _tokenStorage.saveUserProfile(updated);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _isEditing = false;
      });
      _fillEditControllers(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isSavingProfile = false;
      });
    }
  }

  Future<void> _logout() async {
    setState(() {
      _isLoggingOut = true;
      _errorMessage = null;
    });
    try {
      await _tokenStorage.clearUser();
      await _tokenStorage.clearUserProfile();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isLoggingOut = false;
      });
    }
  }

  Future<void> _requestLogout() async {
    if (_isLoggingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Выйти из аккаунта'),
        content: const Text('Вы действительно хотите выйти?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Выйти'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await _logout();
  }

  Future<void> _requestDeleteAccount() async {
    if (_isDeletingAccount) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить аккаунт'),
        content: const Text(
          'Аккаунт и ваши данные будут удалены без возможности восстановления',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await _deleteAccount();
  }

  Future<void> _deleteAccount() async {
    setState(() {
      _isDeletingAccount = true;
      _errorMessage = null;
    });

    var didNavigate = false;
    try {
      await _authApi.deleteAccount();

      // Удаляем локальные данные, которые относятся к авторизованному пользователю.
      await _tokenStorage.clearPhoneRegistrationData();
      try {
        final box = Hive.box('user_cars');
        await box.clear();
      } catch (_) {
        // Если box не открыт (или не существует) - игнорируем, т.к. очистка не критична.
      }

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      didNavigate = true;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (!mounted || didNavigate) return;
      setState(() {
        _isDeletingAccount = false;
      });
    }
  }

  Future<void> _openSubscriptionManagement() async {
    final Uri url;
    if (Platform.isIOS) {
      url = Uri.parse('https://apps.apple.com/account/subscriptions');
    } else {
      url = Uri.parse(
        'https://play.google.com/store/account/subscriptions'
        '?package=com.avtomastersoft.oilgid',
      );
    }
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  /// Блок подписки показываем, только если подписка продаётся, либо у
  /// пользователя ещё действует купленная (чтобы мог ею управлять).
  bool get _showSubscriptionSection {
    final sub = _subscription;
    if (sub == null) return false;
    return sub.subscriptionsEnabled || sub.isActive;
  }

  Widget _buildSubscriptionSection() {
    final sub = _subscription;
    final isActive = sub?.isActive == true;
    final expiresAt = sub?.expiresAt;

    String statusText;
    Color statusColor;
    if (isActive) {
      statusText = 'Активна';
      statusColor = AppColors.accentDark;
      if (expiresAt != null) {
        final d = expiresAt;
        statusText += ' до ${d.day}.${d.month}.${d.year}';
      }
    } else {
      statusText = 'Нет активной подписки';
      statusColor = Colors.black45;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Подписка',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                isActive ? Icons.workspace_premium : Icons.workspace_premium_outlined,
                size: 18,
                color: isActive ? AppColors.accentDark : Colors.black38,
              ),
              const SizedBox(width: 8),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: statusColor,
                ),
              ),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _openSubscriptionManagement,
                child: const Text('Управление подпиской'),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pushNamed(context, '/paywall')
                    .then((_) => _loadProfile()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Оформить подписку'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatValue(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? '—' : text;
  }

  String _formatBirthDate(dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) {
      return '—';
    }
    final parsed = DateTime.tryParse(text);
    if (parsed == null) {
      return text;
    }
    return '${parsed.day}.${parsed.month}.${parsed.year}';
  }

  Widget _buildInfoRow({
    required String label,
    required dynamic value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 4),
          Text(
            _formatValue(value),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_profile == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_errorMessage ?? 'Не удалось загрузить профиль.'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadProfile,
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }

    const avatarUrl = 'https://picsum.photos/200';
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isEditing && (_errorMessage ?? '').isNotEmpty) ...[
                  Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                Center(
                  child: CircleAvatar(
                    radius: 48,
                    child: ClipOval(
                      child: CachedNetworkImage(
                        imageUrl: avatarUrl,
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            const CircularProgressIndicator(strokeWidth: 2),
                        errorWidget: (context, url, error) =>
                            const Icon(Icons.error),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _formatValue(_profile!['name']),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatValue(_profile!['phone']),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: Colors.black54),
                ),
                const SizedBox(height: 24),
                if (!_isEditing) ...[
                  _buildInfoRow(label: 'Email', value: _profile!['email']),
                  _buildInfoRow(
                    label: 'Дата рождения',
                    value: _formatBirthDate(_profile!['birth_date']),
                  ),
                  _buildInfoRow(
                    label: 'Дата регистрации',
                    value: _profile!['created_at'],
                  ),
                ] else ...[
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Имя',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _birthDateController,
                    readOnly: true,
                    onTap: _pickBirthDate,
                    decoration: InputDecoration(
                      labelText: 'Дата рождения',
                      hintText: 'D.M.YYYY',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed: _pickBirthDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                      ),
                    ),
                  ),
                  if ((_errorMessage ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isSavingProfile ? null : _cancelEditing,
                          child: const Text('Отмена'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isSavingProfile ? null : _saveProfile,
                          child: _isSavingProfile
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Сохранить'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow(
                    label: 'Дата регистрации',
                    value: _profile!['created_at'],
                  ),
                ],
                if (_showSubscriptionSection) ...[
                  const SizedBox(height: 24),
                  _buildSubscriptionSection(),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        if (!_isEditing)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _isDeletingAccount ? null : _requestDeleteAccount,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
                child: _isDeletingAccount
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Удалить аккаунт',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const Navigationdrawer(),
      appBar: MainAppBar(
        title: 'Профиль',
        actions: [
          if (!_isEditing)
            IconButton(
              tooltip: 'Редактировать профиль',
              icon: const Icon(Icons.edit_outlined),
              onPressed: (_isSavingProfile || _isLoggingOut || _isDeletingAccount)
                  ? null
                  : _startEditing,
            ),
          if (!_isEditing)
            IconButton(
              tooltip: 'Выйти',
              icon: const Icon(Icons.logout),
              onPressed: (_isLoggingOut || _isDeletingAccount) ? null : _requestLogout,
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _buildBody(),
        ),
      ),
    );
  }
}
