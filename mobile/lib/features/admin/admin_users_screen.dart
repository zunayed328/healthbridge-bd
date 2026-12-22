import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/tr.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../sos/emergency_helpers.dart';

/// Every account, without any health data, messages or passwords.
class AdminUsersScreen extends StatefulWidget {
  final AdminService? service;

  const AdminUsersScreen({super.key, this.service});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  final _search = TextEditingController();
  Timer? _typing;
  List<Map<String, dynamic>> _users = [];
  int _total = 0;
  String? _role;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _changingId;

  /// Answers to an older search or filter are dropped.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    setState(() {
      _loading = !more;
      _loadingMore = more;
      _error = null;
    });
    try {
      final page = await _service.getUsers(
        role: _role,
        query: _search.text.trim(),
        offset: more ? _users.length : 0,
      );
      if (!mounted || request != _request) return;
      final users = (page['users'] as List<dynamic>? ?? [])
          .map((user) => Map<String, dynamic>.from(user as Map))
          .toList();
      setState(() {
        _users = more ? [..._users, ...users] : users;
        _total = (page['total'] as num?)?.toInt() ?? _users.length;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      final message = ApiErrorMessage.clean(
        error,
        fallback: tr('তালিকা লোড করা যায়নি', 'Could not load users'),
      );
      more ? _say(message) : setState(() => _error = message);
    } finally {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _say(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  void _onSearch(String _) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), _load);
  }

  void _show(String? role) {
    if (role == _role) return;
    _role = role;
    _load();
  }

  Future<void> _change(Map<String, dynamic> user) async {
    final active = user['is_active'] != true;
    final name = user['name']?.toString() ?? '';
    final agreed = await confirmAction(
      context,
      title: active
          ? tr('সক্রিয় করবেন?', 'Activate this account?')
          : tr('স্থগিত করবেন?', 'Suspend this account?'),
      message: active
          ? tr('$name আবার লগইন করতে পারবেন।', '$name can sign in again.')
          : tr(
              '$name আর লগইন করতে পারবেন না এবং রোগীদের তালিকায় দেখা যাবেন না। তথ্য মুছবে না।',
              '$name can no longer sign in and is hidden from patients. No data is deleted.',
            ),
      confirm:
          active ? tr('সক্রিয় করুন', 'Activate') : tr('স্থগিত', 'Suspend'),
    );
    if (!agreed || !mounted) return;
    setState(() => _changingId = user['id']?.toString());
    try {
      await _service.setUserActive(user['id'].toString(), active: active);
      if (mounted) setState(() => user['is_active'] = active);
    } catch (error) {
      if (!mounted) return;
      _say(
        ApiErrorMessage.clean(
          error,
          fallback: tr('পরিবর্তন সংরক্ষণ হয়নি', 'The change was not saved'),
        ),
      );
    } finally {
      if (mounted) setState(() => _changingId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(tr('ব্যবহারকারী', 'Users')),
          actions: [
            IconButton(
              tooltip: tr('রিফ্রেশ', 'Refresh'),
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ResponsivePageContainer(
          maxWidth: 980,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: TextField(
                  key: const ValueKey('user-search'),
                  controller: _search,
                  onChanged: _onSearch,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr(
                      'নাম বা ইমেইল দিয়ে খুঁজুন',
                      'Search by name or email',
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final role in const [
                      null,
                      'patient',
                      'doctor',
                      'pharmacy',
                      'admin',
                    ])
                      ChoiceChip(
                        key: ValueKey('user-filter-${role ?? 'all'}'),
                        label: Text(
                          role == null ? tr('সব', 'All') : roleText(role),
                        ),
                        selected: _role == role,
                        onSelected: (_) => _show(role),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  tr(
                    'মোট $_total জন · স্বাস্থ্যতথ্য, বার্তা ও পাসওয়ার্ড এখানে দেখানো হয় না।',
                    '$_total accounts · Health records, messages and passwords are never shown here.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: ListStateView(
                  loading: _loading,
                  error: _error,
                  isEmpty: _users.isEmpty,
                  onRetry: _load,
                  emptyMessage: tr('কাউকে পাওয়া যায়নি', 'No users found'),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _users.length + (_users.length < _total ? 1 : 0),
                    itemBuilder: (_, index) => index < _users.length
                        ? _card(_users[index])
                        : Padding(
                            padding: const EdgeInsets.all(8),
                            child: OutlinedButton(
                              onPressed:
                                  _loadingMore ? null : () => _load(more: true),
                              child: Text(tr('আরও দেখুন', 'Show more')),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _card(Map<String, dynamic> user) {
    final theme = Theme.of(context);
    final id = user['id']?.toString() ?? '';
    final active = user['is_active'] == true;
    final name = user['name']?.toString().trim() ?? '';
    final lastLogin = timeAgo(user['last_login_at']);
    return Card(
      key: ValueKey('user-$id'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? tr('নাম নেই', 'No name') : name,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    user['email']?.toString() ?? '',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPillBadge(
                        label: roleText(user['role']),
                        showDot: false,
                        compact: true,
                      ),
                      StatusPillBadge(
                        label: active
                            ? tr('সক্রিয়', 'Active')
                            : tr('স্থগিত', 'Suspended'),
                        type: active
                            ? StatusPillType.inStock
                            : StatusPillType.emergency,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      tr(
                        'যোগদান: ${dayText(user['joined_at'])}',
                        'Joined: ${dayText(user['joined_at'])}',
                      ),
                      if (lastLogin.isNotEmpty)
                        tr('শেষ লগইন: $lastLogin', 'Last sign-in: $lastLogin'),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.mutedOn(context),
                    ),
                  ),
                ],
              ),
            ),
            if (user['can_change_status'] == true)
              TextButton(
                key: ValueKey('user-toggle-$id'),
                onPressed: _changingId == null ? () => _change(user) : null,
                child: Text(
                  active
                      ? tr('স্থগিত করুন', 'Suspend')
                      : tr('সক্রিয় করুন', 'Activate'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
