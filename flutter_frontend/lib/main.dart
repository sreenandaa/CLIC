import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';

void main() => runApp(const CampusApp());

const Color _background = Color(0xFF111214);
const Color _surface = Color(0xFF1C1E21);
const Color _raised = Color(0xFF282A2D);
const Color _accentSoft = Color(0xFFFFE57F);
const Color _accentMid = Color(0xFFFFD740);
const Color _accent = Color(0xFFFFC400);
const Color _accentDeep = Color(0xFFFFAB00);
const Color _text = Color(0xFFF5F1EC);
const Color _muted = Color(0xFF9C9A97);

enum CampusRole {
  visitor,
  chapterHead,
  reviewer,
  finalApprover,
  principal,
  administrator,
}

enum EventPhase { upcoming, happeningNow, past }

enum _EventLayoutMode { list, grid }

enum ApprovalState { pending, returned, approved, published, rejected }

enum ReviewDecision { returnForChanges, approve, reject }

String roleName(CampusRole role) => switch (role) {
  CampusRole.visitor => 'Student / visitor',
  CampusRole.chapterHead => 'Chapter head',
  CampusRole.reviewer => 'Reviewer',
  CampusRole.finalApprover => 'Final approver',
  CampusRole.principal => 'Principal',
  CampusRole.administrator => 'Administrator',
};

String stateName(ApprovalState state) => switch (state) {
  ApprovalState.pending => 'Pending review',
  ApprovalState.returned => 'Changes requested',
  ApprovalState.approved => 'Approved',
  ApprovalState.published => 'Published',
  ApprovalState.rejected => 'Rejected',
};

Color stateColor(ApprovalState state) => switch (state) {
  ApprovalState.pending => _accentSoft,
  ApprovalState.returned => const Color(0xFFF0C879),
  ApprovalState.approved => _accent,
  ApprovalState.published => const Color(0xFF8BC5A7),
  ApprovalState.rejected => const Color(0xFFE58989),
};

class ApprovalEntry {
  const ApprovalEntry({
    required this.actor,
    required this.action,
    required this.at,
    this.memo,
  });

  final String actor;
  final String action;
  final DateTime at;
  final String? memo;
}

class AccessRecord {
  const AccessRecord({
    required this.actor,
    required this.action,
    required this.at,
    required this.ipAddress,
  });

  final String actor;
  final String action;
  final DateTime at;
  final String ipAddress;
}

class CampusEvent {
  const CampusEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.startsAt,
    required this.endsAt,
    required this.venue,
    required this.host,
    required this.description,
    required this.registrationUrl,
    required this.state,
    required this.icon,
    required this.color,
    this.posterUrl,
    this.posterPreviewUrl,
    this.posterFullUrl,
    this.posterAsset,
    this.approvalHistory = const [],
    this.chapter = 'Campus community',
    this.isFeatured = false,
    this.categoryId,
    this.venueId,
    this.createdById,
    this.createdByName,
    this.reviewMemo = '',
  });

  final int id;
  final String title;
  final String category;
  final DateTime startsAt;
  final DateTime endsAt;
  final String venue;
  final String host;
  final String description;
  final String registrationUrl;
  final String? posterUrl;
  final String? posterPreviewUrl;
  final String? posterFullUrl;
  final String? posterAsset;
  final ApprovalState state;
  final IconData icon;
  final Color color;
  final List<ApprovalEntry> approvalHistory;
  final String chapter;
  final bool isFeatured;
  final int? categoryId;
  final int? venueId;
  final int? createdById;
  final String? createdByName;
  final String reviewMemo;

  factory CampusEvent.fromJson(JsonMap json) {
    final category = json['category_name'] as String? ?? 'General';
    final history = (json['approval_history'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(
          (entry) => ApprovalEntry(
            actor: entry['actor'] as String? ?? 'Staff',
            action: entry['action'] as String? ?? 'Updated event',
            at: DateTime.parse(entry['at'] as String).toLocal(),
            memo: entry['memo'] as String?,
          ),
        )
        .toList();
    return CampusEvent(
      id: json['id'] as int,
      title: json['title'] as String,
      category: category,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
      venue: json['venue_name'] as String? ?? '',
      host: json['host'] as String? ?? 'Campus community',
      description: json['description'] as String? ?? '',
      registrationUrl: json['registration_url'] as String? ?? '',
      posterUrl: json['poster_url'] as String?,
      posterPreviewUrl: json['poster_preview_url'] as String?,
      posterFullUrl: json['poster_full_url'] as String?,
      state: switch (json['status'] as String? ?? 'PENDING') {
        'RETURNED' => ApprovalState.returned,
        'APPROVED' => ApprovalState.approved,
        'PUBLISHED' => ApprovalState.published,
        'REJECTED' => ApprovalState.rejected,
        _ => ApprovalState.pending,
      },
      icon: _categoryIcon(category),
      color: _categoryColor(category),
      approvalHistory: history,
      chapter: json['chapter_name'] as String? ?? 'Campus community',
      isFeatured: json['is_featured'] as bool? ?? false,
      categoryId: json['category_id'] as int?,
      venueId: json['venue_id'] as int?,
      createdById: json['created_by_id'] as int?,
      createdByName: json['created_by_name'] as String?,
      reviewMemo: json['review_memo'] as String? ?? '',
    );
  }

  JsonMap toApiPayload() => {
    'title': title,
    'description': description,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'ends_at': endsAt.toUtc().toIso8601String(),
    'category_id': categoryId,
    'venue_id': venueId,
    'registration_url': registrationUrl,
    'poster_url': posterUrl ?? '',
  };

  EventPhase get phase {
    final now = DateTime.now();
    if (endsAt.isBefore(now)) return EventPhase.past;
    if (!startsAt.isAfter(now)) return EventPhase.happeningNow;
    return EventPhase.upcoming;
  }

  CampusEvent copyWith({
    String? title,
    String? category,
    DateTime? startsAt,
    DateTime? endsAt,
    String? venue,
    String? host,
    String? description,
    String? registrationUrl,
    String? posterUrl,
    String? posterAsset,
    String? chapter,
    ApprovalState? state,
    List<ApprovalEntry>? approvalHistory,
    bool? isFeatured,
    int? categoryId,
    int? venueId,
    int? createdById,
    String? createdByName,
    String? reviewMemo,
  }) {
    return CampusEvent(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      venue: venue ?? this.venue,
      host: host ?? this.host,
      description: description ?? this.description,
      registrationUrl: registrationUrl ?? this.registrationUrl,
      posterUrl: posterUrl ?? this.posterUrl,
      posterAsset: posterAsset ?? this.posterAsset,
      state: state ?? this.state,
      icon: icon,
      color: color,
      approvalHistory: approvalHistory ?? this.approvalHistory,
      chapter: chapter ?? this.chapter,
      isFeatured: isFeatured ?? this.isFeatured,
      categoryId: categoryId ?? this.categoryId,
      venueId: venueId ?? this.venueId,
      createdById: createdById ?? this.createdById,
      createdByName: createdByName ?? this.createdByName,
      reviewMemo: reviewMemo ?? this.reviewMemo,
    );
  }
}

List<CampusEvent> demoEventsForTesting() {
  final now = DateTime.now();
  DateTime at(int days, int hour, int minute) =>
      DateTime(now.year, now.month, now.day + days, hour, minute);
  final pastTime = now.subtract(const Duration(days: 2));
  final finishedTime = now.subtract(const Duration(minutes: 35));
  final activeStart = now.subtract(const Duration(minutes: 25));
  final activeEnd = now.add(const Duration(minutes: 55));

  return [
    CampusEvent(
      id: 1,
      title: 'Open Mic Night',
      category: 'Cultural',
      startsAt: at(2, 17, 0),
      endsAt: at(2, 20, 0),
      venue: 'College Open Stage',
      host: 'Arts & Culture Club',
      chapter: 'Arts & Culture Club',
      description: 'An evening for music, poetry, and stories from across campus. Bring a friend, find your spot, and enjoy the show.',
      registrationUrl: 'https://campus.example/events/open-mic',
      state: ApprovalState.published,
      icon: Icons.mic_rounded,
      color: const Color(0xFF9B4C35),
      isFeatured: true,
      approvalHistory: [
        ApprovalEntry(
          actor: 'Mira Thomas · Chapter Head',
          action: 'Event created',
          at: at(0, 9, 0),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Approved event',
          at: at(0, 11, 30),
          memo: 'Venue and event details reviewed.',
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Published event',
          at: at(0, 14, 15),
        ),
      ],
    ),
    CampusEvent(
      id: 2,
      title: 'Ideas in Motion',
      category: 'Academic',
      startsAt: activeStart,
      endsAt: activeEnd,
      venue: 'Main Auditorium',
      host: 'Research Forum',
      description: 'A lively campus talk on emerging research, creative problem-solving, and turning thoughtful ideas into action.',
      registrationUrl: 'https://campus.example/events/ideas-in-motion',
      state: ApprovalState.published,
      icon: Icons.lightbulb_outline_rounded,
      color: const Color(0xFF675447),
      approvalHistory: [
        ApprovalEntry(
          actor: 'Research Forum',
          action: 'Event created',
          at: now.subtract(const Duration(days: 7)),
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Fast-tracked and published',
          at: now.subtract(const Duration(days: 5)),
          memo: 'Approved for the campus research week.',
        ),
      ],
    ),
    CampusEvent(
      id: 3,
      title: 'Build Something Weekend',
      category: 'Technical',
      startsAt: at(4, 9, 30),
      endsAt: at(4, 16, 0),
      venue: 'Innovation Lab',
      host: 'Tech Community',
      description: 'Team up, learn by building, and share a working idea by the end of the day. All experience levels are welcome.',
      registrationUrl: 'https://campus.example/events/build-weekend',
      state: ApprovalState.published,
      icon: Icons.code_rounded,
      color: const Color(0xFF365F60),
      posterAsset: 'assets/demo_poster.jpg',
      approvalHistory: [
        ApprovalEntry(
          actor: 'Tech Community',
          action: 'Event created',
          at: at(0, 10, 0),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Approved event',
          at: at(0, 12, 30),
          memo: 'All required information is present.',
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Published event',
          at: at(0, 15, 0),
        ),
      ],
    ),
    CampusEvent(
      id: 4,
      title: 'Campus Sports Meet',
      category: 'Sports',
      startsAt: at(6, 8, 0),
      endsAt: at(6, 13, 0),
      venue: 'College Ground',
      host: 'Sports Council',
      description: 'A day of friendly competition, cheering, and campus spirit. Join a team or come support your friends.',
      registrationUrl: 'https://campus.example/events/sports-meet',
      state: ApprovalState.published,
      icon: Icons.sports_basketball_rounded,
      color: const Color(0xFF76562E),
      approvalHistory: [
        ApprovalEntry(
          actor: 'Sports Council',
          action: 'Event created',
          at: at(0, 8, 0),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Approved event',
          at: at(0, 13, 10),
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Published event',
          at: at(0, 16, 0),
        ),
      ],
    ),
    CampusEvent(
      id: 5,
      title: 'After Hours: Acoustic',
      category: 'Cultural',
      startsAt: at(8, 18, 30),
      endsAt: at(8, 21, 0),
      venue: 'Seminar Hall A',
      host: 'Music Society',
      description: 'A relaxed evening of acoustic sets and new campus talent. Doors open early; seating is limited.',
      registrationUrl: 'https://campus.example/events/acoustic',
      state: ApprovalState.published,
      icon: Icons.music_note_rounded,
      color: const Color(0xFF694552),
      approvalHistory: [
        ApprovalEntry(
          actor: 'Music Society',
          action: 'Event created',
          at: at(0, 8, 0),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Approved event',
          at: at(0, 11, 0),
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Published event',
          at: at(0, 14, 0),
        ),
      ],
    ),
    CampusEvent(
      id: 6,
      title: 'Designing for Everyone',
      category: 'Academic',
      startsAt: at(5, 14, 0),
      endsAt: at(5, 16, 0),
      venue: 'Seminar Hall B',
      host: 'Design Society',
      description: 'A practical workshop on inclusive design, with activities and a chance to learn from local practitioners.',
      registrationUrl: 'https://campus.example/events/inclusive-design',
      state: ApprovalState.pending,
      icon: Icons.design_services_outlined,
      color: const Color(0xFF555A77),
      chapter: 'Design Society',
      approvalHistory: [
        ApprovalEntry(
          actor: 'Nila Joseph · Chapter Head',
          action: 'Event created',
          at: now.subtract(const Duration(hours: 3)),
        ),
      ],
    ),
    CampusEvent(
      id: 7,
      title: 'Green Campus Drive',
      category: 'Community',
      startsAt: at(7, 9, 0),
      endsAt: at(7, 12, 0),
      venue: 'East Gate Lawn',
      host: 'Eco Club',
      description: 'A community clean-up and planting morning. Please bring a reusable water bottle and comfortable shoes.',
      registrationUrl: 'https://campus.example/events/green-campus',
      state: ApprovalState.returned,
      icon: Icons.eco_outlined,
      color: const Color(0xFF3D624E),
      chapter: 'Eco Club',
      approvalHistory: [
        ApprovalEntry(
          actor: 'Ravi Kumar · Chapter Head',
          action: 'Event created',
          at: now.subtract(const Duration(days: 1)),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Returned for changes',
          at: now.subtract(const Duration(hours: 4)),
          memo: 'Please confirm the facilities booking before resubmitting.',
        ),
      ],
    ),
    CampusEvent(
      id: 8,
      title: 'New Semester Welcome',
      category: 'Community',
      startsAt: pastTime,
      endsAt: finishedTime,
      venue: 'Central Courtyard',
      host: 'Student Council',
      description: 'A warm welcome for students returning to campus, with music, club stalls, and refreshments.',
      registrationUrl: 'https://campus.example/events/semester-welcome',
      state: ApprovalState.published,
      icon: Icons.celebration_outlined,
      color: const Color(0xFF675477),
      approvalHistory: [
        ApprovalEntry(
          actor: 'Student Council',
          action: 'Event created',
          at: now.subtract(const Duration(days: 15)),
        ),
        ApprovalEntry(
          actor: 'Arun Nair · Reviewer',
          action: 'Approved event',
          at: now.subtract(const Duration(days: 14)),
        ),
        ApprovalEntry(
          actor: 'Dr. Leena · Final Approver',
          action: 'Published event',
          at: now.subtract(const Duration(days: 13)),
        ),
      ],
    ),
  ];
}

class CampusApp extends StatelessWidget {
  const CampusApp({this.apiClient, super.key});

  final CampusApiClient? apiClient;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _background,
      colorScheme: const ColorScheme.dark(
        primary: _accent,
        secondary: _accentMid,
        tertiary: _accentSoft,
        surface: _surface,
        onSurface: _text,
      ),
    );

    return MaterialApp(
      title: 'TKM Campus Events',
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(bodyColor: _text, displayColor: _text),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: _background,
          indicatorColor: _accentMid.withValues(alpha: 0.15),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              color: states.contains(WidgetState.selected) ? _accent : _muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _raised,
          hintStyle: const TextStyle(color: _muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: const BorderSide(color: _accent),
          ),
        ),
      ),
      home: MainScreen(apiClient: apiClient ?? HttpCampusApiClient()),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({required this.apiClient, super.key});

  final CampusApiClient apiClient;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final List<CampusEvent> _events = [];
  final Set<int> _saved = {};
  final List<JsonMap> _categories = [];
  final List<JsonMap> _venues = [];
  final List<JsonMap> _chapters = [];
  final List<JsonMap> _accounts = [];
  final List<AccessRecord> _accessLog = [];
  JsonMap? _profile;
  CampusRole _role = CampusRole.visitor;
  int _selectedTab = 0;
  bool _requireFinalApproval = true;
  bool _allowFastTrack = true;
  bool _loadingEvents = true;
  String? _loadError;

  bool get _isStaff => _role != CampusRole.visitor;

  @override
  void initState() {
    super.initState();
    _loadPublicData();
    _restoreSession();
  }

  Future<void> _loadPublicData() async {
    setStateIfMounted(() {
      _loadingEvents = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.listEvents(),
        widget.apiClient.listCategories(),
        widget.apiClient.listVenues(),
      ]);
      if (!mounted) return;
      setState(() {
        _replaceEvents(results[0]);
        _categories
          ..clear()
          ..addAll(results[1]);
        _venues
          ..clear()
          ..addAll(results[2]);
        _loadingEvents = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingEvents = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _restoreSession() async {
    try {
      final profile = await widget.apiClient.restoreSession();
      if (profile == null || !mounted) return;
      setState(() {
        _profile = profile;
        _role = _roleFromApi(profile['role'] as String?);
      });
      await _loadPublicData();
      await _loadAdminData();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _loadAdminData() async {
    if (_role != CampusRole.administrator) return;
    try {
      final results = await Future.wait([
        widget.apiClient.listAccounts(),
        widget.apiClient.listAccessLogs(),
        widget.apiClient.getWorkflowSettings(),
        widget.apiClient.listChapters(),
      ]);
      if (!mounted) return;
      setState(() {
        _accounts
          ..clear()
          ..addAll(results[0] as List<JsonMap>);
        _accessLog
          ..clear()
          ..addAll(
            (results[1] as List<JsonMap>).map(
              (entry) => AccessRecord(
                actor: entry['actor'] as String? ?? 'Unknown staff member',
                action: entry['action'] as String? ?? 'Activity',
                at: DateTime.parse(entry['at'] as String).toLocal(),
                ipAddress: entry['ip_address'] as String? ?? 'Unavailable',
              ),
            ),
          );
        final settings = results[2] as JsonMap;
        _requireFinalApproval =
            settings['require_final_approval'] as bool? ?? true;
        _allowFastTrack = settings['allow_fast_track'] as bool? ?? true;
        _chapters
          ..clear()
          ..addAll(results[3] as List<JsonMap>);
      });
    } catch (error) {
      _showError(error);
    }
  }

  CampusRole _roleFromApi(String? role) => switch (role) {
    'CHAPTER_HEAD' => CampusRole.chapterHead,
    'APPROVER' => CampusRole.reviewer,
    'ADMIN' => CampusRole.administrator,
    _ => CampusRole.visitor,
  };

  void _replaceEvents(List<JsonMap> rawEvents) {
    _events
      ..clear()
      ..addAll(rawEvents.map(CampusEvent.fromJson));
  }

  void _upsertEvent(JsonMap rawEvent) {
    final event = CampusEvent.fromJson(rawEvent);
    final index = _events.indexWhere((item) => item.id == event.id);
    setState(() {
      if (index == -1) {
        _events.add(event);
      } else {
        _events[index] = event;
      }
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    if (error is CampusApiException && error.statusCode == 401 && _isStaff) {
      setState(() {
        _profile = null;
        _role = CampusRole.visitor;
        _selectedTab = 0;
        _accounts.clear();
        _accessLog.clear();
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _login() async {
    final credentials = await showDialog<JsonMap>(
      context: context,
      builder: (context) => const _StaffLoginDialog(),
    );
    if (credentials == null) return;
    try {
      final profile = await widget.apiClient.login(
        credentials['email'] as String,
        credentials['password'] as String,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _role = _roleFromApi(profile['role'] as String?);
        _selectedTab = 0;
      });
      await _loadPublicData();
      await _loadAdminData();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _logout() async {
    try {
      await widget.apiClient.logout();
    } catch (error) {
      _showError(error);
    }
    if (!mounted) return;
    setState(() {
      _profile = null;
      _role = CampusRole.visitor;
      _selectedTab = 0;
      _accounts.clear();
      _accessLog.clear();
    });
    await _loadPublicData();
  }

  Future<void> _showEventDetails(CampusEvent event) async {
    final viewport = MediaQuery.sizeOf(context);
    Widget detailsContent(BuildContext context, StateSetter setSheetState) =>
        EventDetailsSheet(
          event: event,
          isSaved: _saved.contains(event.id),
          onClose: () => Navigator.of(context).pop(),
          onSave: () {
            setState(() {
              if (!_saved.add(event.id)) _saved.remove(event.id);
            });
            setSheetState(() {});
          },
          onRegister: () async {
            final url = Uri.tryParse(event.registrationUrl);
            if (url == null || !await launchUrl(url)) {
              _showError('Could not open the event registration link.');
            }
          },
        );

    if (viewport.width >= 900) {
      await showDialog<void>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.7),
        builder: (context) => Dialog(
          backgroundColor: _surface,
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 1100,
              maxHeight: viewport.height - 48,
            ),
            child: SizedBox(
              width: viewport.width * 0.9,
              height: viewport.height * 0.84,
              child: StatefulBuilder(
                builder: (context, setSheetState) =>
                    detailsContent(context, setSheetState),
              ),
            ),
          ),
        ),
      );
    } else {
      await showGeneralDialog<void>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.7),
        barrierDismissible: true,
        barrierLabel: 'Dismiss event details',
        transitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (context, animation, secondaryAnimation) => Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: _surface,
            elevation: 18,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(27)),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: viewport.width,
              height: viewport.height * 0.92,
              child: StatefulBuilder(
                builder: (context, setSheetState) =>
                    detailsContent(context, setSheetState),
              ),
            ),
          ),
        ),
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curve),
            child: FadeTransition(opacity: curve, child: child),
          );
        },
      );
    }
  }

  Future<void> _editEvent([CampusEvent? existing]) async {
    final result = await showDialog<CampusEvent>(
      context: context,
      builder: (context) => EventEditorDialog(
        event: existing,
        categories: _categories,
        venues: _venues,
        chapterName: _profile?['chapter_name'] as String? ?? '',
      ),
    );
    if (result == null || !mounted) return;
    try {
      final payload = result.toApiPayload();
      final saved = existing == null
          ? await widget.apiClient.createEvent(payload)
          : await widget.apiClient.updateEvent(existing.id, payload);
      _upsertEvent(saved);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteEvent(CampusEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Delete event?'),
        content: Text(
          '“${event.title}” will be removed from your submissions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B4141),
            ),
            child: const Text('Delete event'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.apiClient.deleteEvent(event.id);
      if (!mounted) return;
      setState(() {
        _events.removeWhere((item) => item.id == event.id);
        _saved.remove(event.id);
      });
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _reviewEvent(CampusEvent event, ReviewDecision decision) async {
    final memo = await _memoDialog(decision);
    if (memo == null || !mounted) return;
    try {
      final action = switch (decision) {
        ReviewDecision.approve => EventReviewAction.approve,
        ReviewDecision.returnForChanges => EventReviewAction.returnForChanges,
        ReviewDecision.reject => EventReviewAction.reject,
      };
      _upsertEvent(
        await widget.apiClient.reviewEvent(event.id, action, memo: memo),
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<String?> _memoDialog(ReviewDecision decision) async {
    return showDialog<String>(
      context: context,
      builder: (context) => _ReviewMemoDialog(decision: decision),
    );
  }

  Future<void> _publishEvent(
    CampusEvent event, {
    required bool fastTrack,
  }) async {
    try {
      _upsertEvent(
        await widget.apiClient.publishEvent(event.id, fastTrack: fastTrack),
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _featureEvent(CampusEvent event, bool featured) async {
    try {
      _upsertEvent(await widget.apiClient.setFeatured(event.id, featured));
      await _loadPublicData();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _updateWorkflow(bool requireFinal, bool allowFastTrack) async {
    try {
      final settings = await widget.apiClient.updateWorkflowSettings({
        'require_final_approval': requireFinal,
        'allow_fast_track': allowFastTrack,
      });
      if (!mounted) return;
      setState(() {
        _requireFinalApproval =
            settings['require_final_approval'] as bool? ?? true;
        _allowFastTrack = settings['allow_fast_track'] as bool? ?? true;
      });
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _addAccount(JsonMap payload) async {
    try {
      final account = await widget.apiClient.createAccount(payload);
      if (mounted) setState(() => _accounts.add(account));
    } catch (error) {
      _showError(error);
    }
  }

  List<Widget> _pages() {
    final visibleEvents = _role == CampusRole.visitor
        ? _events
              .where((event) => event.state == ApprovalState.published)
              .toList()
        : _events;

    return [
      DiscoverPage(
        events: visibleEvents,
        role: _role,
        onLogin: _login,
        onLogout: _logout,
        onEventTap: _showEventDetails,
        savedEvents: _saved,
        onToggleSaved: (event) {
          setState(() {
            if (!_saved.add(event.id)) _saved.remove(event.id);
          });
        },
      ),
      SchedulePage(
        events: visibleEvents,
        onEventTap: _showEventDetails,
        savedEvents: _saved,
        onToggleSaved: (event) {
          setState(() {
            if (!_saved.add(event.id)) _saved.remove(event.id);
          });
        },
      ),
      if (_isStaff)
        StaffDashboard(
          role: _role,
          currentUserId: _profile?['user_id'] as int?,
          events: _events,
          accounts: _accounts,
          accessLog: _accessLog,
          chapters: _chapters,
          requireFinalApproval: _requireFinalApproval,
          allowFastTrack: _allowFastTrack,
          onCreate: _editEvent,
          onEdit: (event) => _editEvent(event),
          onDelete: _deleteEvent,
          onReview: _reviewEvent,
          onPublish: _publishEvent,
          onFeature: _featureEvent,
          onSettingsChanged: _updateWorkflow,
          onAddAccount: _addAccount,
        ),
      ProfilePage(
        role: _role,
        profile: _profile,
        savedCount: _saved.length,
        onLogin: _login,
        onLogout: _logout,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.explore_outlined),
        selectedIcon: Icon(Icons.explore_rounded, color: _accent),
        label: 'Discover',
      ),
      const NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month_rounded, color: _accent),
        label: 'Schedule',
      ),
      if (_isStaff)
        const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard_rounded, color: _accent),
          label: 'Staff',
        ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded, color: _accent),
        label: 'Profile',
      ),
    ];
    final pages = _pages();
    final pageIndex = _selectedTab.clamp(0, pages.length - 1);

    return Scaffold(
      body: Column(
        children: [
          if (_loadError != null)
            MaterialBanner(
              content: Text('Could not load events: $_loadError'),
              actions: [
                TextButton(
                  onPressed: _loadPublicData,
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: _loadingEvents && _events.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: _accent),
                    )
                  : IndexedStack(index: pageIndex, children: pages),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 68,
        selectedIndex: pageIndex,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: destinations,
      ),
    );
  }

  void setStateIfMounted(VoidCallback callback) {
    if (mounted) setState(callback);
  }
}

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    required this.events,
    required this.role,
    required this.onLogin,
    required this.onLogout,
    required this.onEventTap,
    required this.savedEvents,
    required this.onToggleSaved,
    super.key,
  });

  final List<CampusEvent> events;
  final CampusRole role;
  final VoidCallback onLogin;
  final VoidCallback onLogout;
  final ValueChanged<CampusEvent> onEventTap;
  final Set<int> savedEvents;
  final ValueChanged<CampusEvent> onToggleSaved;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String _category = 'All';
  EventPhase _phase = EventPhase.upcoming;
  _EventLayoutMode _layoutMode = _EventLayoutMode.list;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phaseEvents =
        widget.events
            .where((event) => event.phase == _phase)
            .where((event) {
              final query = _search.trim().toLowerCase();
              return query.isEmpty ||
                  event.title.toLowerCase().contains(query) ||
                  event.host.toLowerCase().contains(query) ||
                  event.description.toLowerCase().contains(query) ||
                  event.venue.toLowerCase().contains(query);
            })
            .where((event) => _category == 'All' || event.category == _category)
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return LayoutBuilder(
      builder: (context, viewportConstraints) {
        final horizontalInset = viewportConstraints.maxWidth > 1160
            ? (viewportConstraints.maxWidth - 1120) / 2
            : 20.0;
        return CustomScrollView(
          key: const PageStorageKey('discover'),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalInset,
                16,
                horizontalInset,
                28,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _BrandHeader(
                    role: widget.role,
                    onLogin: widget.onLogin,
                    onLogout: widget.onLogout,
                  ),
                  const SizedBox(height: 27),
                  Text(
                    _greeting(),
                    style: const TextStyle(
                      color: _accentSoft,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    widget.role == CampusRole.visitor
                        ? 'Find your next\ncampus moment.'
                        : 'Welcome back,\n${roleName(widget.role)}.',
                    style: const TextStyle(
                      fontSize: 32,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Discover the people, ideas, and events that bring campus to life.',
                    style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 21),
                  _WelcomePanel(eventCount: widget.events.length),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _search = value),
                    decoration: InputDecoration(
                      hintText: 'Search events, hosts, places...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: _muted,
                      ),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 19),
                  SegmentedButton<EventPhase>(
                    segments: [
                      const ButtonSegment(
                        value: EventPhase.upcoming,
                        label: Text('Upcoming'),
                      ),
                      ButtonSegment(
                        value: EventPhase.happeningNow,
                        label: Semantics(
                          label: 'Happening now',
                          child: Tooltip(
                            message: 'Happening now',
                            child: _LiveBadge(
                              key: const ValueKey('happening-now-live-button'),
                            ),
                          ),
                        ),
                      ),
                      const ButtonSegment(
                        value: EventPhase.past,
                        label: Text('Past events'),
                      ),
                    ],
                    selected: {_phase},
                    showSelectedIcon: false,
                    onSelectionChanged: (selected) =>
                        setState(() => _phase = selected.first),
                    style: ButtonStyle(
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? _accent
                            : _surface,
                      ),
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? _background
                            : _text,
                      ),
                      side: WidgetStatePropertyAll(
                        BorderSide(color: Colors.white.withValues(alpha: 0.07)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children:
                          [
                            'All',
                            'Academic',
                            'Cultural',
                            'Technical',
                            'Sports',
                            'Community',
                          ].map((category) {
                            final selected = _category == category;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(category),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _category = category),
                                backgroundColor: _surface,
                                selectedColor: _accent.withValues(alpha: 0.21),
                                side: BorderSide(
                                  color: selected ? _accent : Colors.white12,
                                ),
                                labelStyle: TextStyle(
                                  color: selected ? _accentSoft : _muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                showCheckmark: false,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _phaseLabel(_phase),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${phaseEvents.length} ${phaseEvents.length == 1 ? 'event' : 'events'}',
                            style: const TextStyle(color: _muted, fontSize: 11),
                          ),
                          if (_phase == EventPhase.happeningNow) ...[
                            const SizedBox(width: 10),
                            const _LiveIndicator(size: 20),
                            const SizedBox(width: 3),
                            const Text(
                              'LIVE',
                              style: TextStyle(
                                color: _accent,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (phaseEvents.isEmpty)
                    _EmptyEvents(phase: _phase)
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final featuredEvents = phaseEvents
                            .where((event) => event.isFeatured)
                            .toList();
                        final moreEvents = phaseEvents
                            .where((event) => !event.isFeatured)
                            .toList();
                        final featuredWidth = constraints.maxWidth < 920
                            ? constraints.maxWidth
                            : 920.0;
                        const columns = 2;
                        final gridCardWidth =
                            (constraints.maxWidth - 12 * (columns - 1)) /
                            columns;
                        final cardWidth = _layoutMode == _EventLayoutMode.list
                            ? (constraints.maxWidth < 760
                                  ? constraints.maxWidth
                                  : 760.0)
                            : (gridCardWidth < 320 ? gridCardWidth : 320.0);
                        return Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            if (featuredEvents.isNotEmpty) ...[
                              SizedBox(
                                width: constraints.maxWidth,
                                child: const _SectionTitle(
                                  title: 'Featured event',
                                ),
                              ),
                              SizedBox(
                                width: constraints.maxWidth,
                                child: Center(
                                  child: SizedBox(
                                    key: ValueKey(
                                      'event-card-${featuredEvents.first.id}',
                                    ),
                                    width: featuredWidth,
                                    child: _ScrollReveal(
                                      key: ValueKey(
                                        'event-reveal-${featuredEvents.first.id}',
                                      ),
                                      child: _FeaturedEventCard(
                                        event: featuredEvents.first,
                                        onTap: () => widget.onEventTap(
                                          featuredEvents.first,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (moreEvents.isNotEmpty) ...[
                              SizedBox(
                                width: constraints.maxWidth,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _SectionTitle(
                                        title: featuredEvents.isEmpty
                                            ? 'Events'
                                            : 'More events',
                                      ),
                                    ),
                                    SegmentedButton<_EventLayoutMode>(
                                      segments: const [
                                        ButtonSegment(
                                          value: _EventLayoutMode.list,
                                          label: Tooltip(
                                            message: 'List view',
                                            child: Icon(
                                              Icons.view_list_rounded,
                                            ),
                                          ),
                                        ),
                                        ButtonSegment(
                                          value: _EventLayoutMode.grid,
                                          label: Tooltip(
                                            message: 'Grid view',
                                            child: Icon(
                                              Icons.grid_view_rounded,
                                            ),
                                          ),
                                        ),
                                      ],
                                      selected: {_layoutMode},
                                      showSelectedIcon: true,
                                      onSelectionChanged: (selection) =>
                                          setState(
                                            () => _layoutMode = selection.first,
                                          ),
                                      style: ButtonStyle(
                                        visualDensity: VisualDensity.compact,
                                        padding: const WidgetStatePropertyAll(
                                          EdgeInsets.all(7),
                                        ),
                                        backgroundColor:
                                            WidgetStateProperty.resolveWith(
                                              (states) =>
                                                  states.contains(
                                                    WidgetState.selected,
                                                  )
                                                  ? _accent.withValues(
                                                      alpha: 0.17,
                                                    )
                                                  : _surface,
                                            ),
                                        foregroundColor:
                                            WidgetStateProperty.resolveWith(
                                              (states) =>
                                                  states.contains(
                                                    WidgetState.selected,
                                                  )
                                                  ? _accentSoft
                                                  : _muted,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ...moreEvents.map(
                                (event) => SizedBox(
                                  key: ValueKey('event-card-${event.id}'),
                                  width: cardWidth,
                                  child: _ScrollReveal(
                                    key: ValueKey('event-reveal-${event.id}'),
                                    child: _PublicEventCard(
                                      event: event,
                                      onTap: () => widget.onEventTap(event),
                                      listLayout:
                                          _layoutMode == _EventLayoutMode.list,
                                      isSaved: widget.savedEvents.contains(
                                        event.id,
                                      ),
                                      onSave: () => widget.onToggleSaved(event),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  const SizedBox(height: 19),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScrollReveal extends StatefulWidget {
  const _ScrollReveal({required this.child, super.key});

  final Widget child;

  @override
  State<_ScrollReveal> createState() => _ScrollRevealState();
}

class _ScrollRevealState extends State<_ScrollReveal> {
  ScrollPosition? _position;
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position == _position) return;
    _position?.removeListener(_revealWhenVisible);
    _position = position;
    _position?.addListener(_revealWhenVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealWhenVisible());
  }

  void _revealWhenVisible() {
    if (_visible || !mounted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final position = _position;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (position == null || viewport == null) return;
    final top =
        viewport.getOffsetToReveal(renderObject, 0).offset - position.pixels;
    final bottom = top + renderObject.size.height;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    if (top < viewportHeight * 0.92 && bottom > 0) {
      setState(() => _visible = true);
      _position?.removeListener(_revealWhenVisible);
      _position = null;
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_revealWhenVisible);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.045),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class _LiveIndicator extends StatefulWidget {
  const _LiveIndicator({this.size = 18});

  final double size;

  @override
  State<_LiveIndicator> createState() => _LiveIndicatorState();
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.82, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment.centerLeft,
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: _accent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: [
            BoxShadow(
              color: _accent.withValues(alpha: 0.25),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_tethering_rounded, size: 12, color: _background),
            SizedBox(width: 4),
            Text(
              'LIVE',
              style: TextStyle(
                color: _background,
                fontSize: 8,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveIndicatorState extends State<_LiveIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) =>
            CustomPaint(painter: _LiveWavePainter(_controller.value)),
      ),
    );
  }
}

class _LiveWavePainter extends CustomPainter {
  const _LiveWavePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final shortestSide = size.shortestSide;
    for (var wave = 0; wave < 2; wave++) {
      final phase = (progress + wave * 0.5) % 1;
      final paint = Paint()
        ..color = _accent.withValues(alpha: (1 - phase) * 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, shortestSide * (0.14 + phase * 0.34), paint);
    }
    canvas.drawCircle(center, shortestSide * 0.13, Paint()..color = _accent);
  }

  @override
  bool shouldRepaint(covariant _LiveWavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.role,
    required this.onLogin,
    required this.onLogout,
  });

  final CampusRole role;
  final VoidCallback onLogin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/tcl_logo.png',
            width: 112,
            height: 58,
            fit: BoxFit.cover,
            semanticLabel: 'TKMCE Central Library logo',
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CAMPUS EVENTS',
                style: TextStyle(
                  color: _text,
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        _RoleMenu(role: role, onLogin: onLogin, onLogout: onLogout),
      ],
    );
  }
}

class _RoleMenu extends StatelessWidget {
  const _RoleMenu({
    required this.role,
    required this.onLogin,
    required this.onLogout,
  });

  final CampusRole role;
  final VoidCallback onLogin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: role == CampusRole.visitor ? 'Staff login' : 'Account options',
      onSelected: (action) {
        if (action == 'login') {
          onLogin();
        } else {
          onLogout();
        }
      },
      color: _raised,
      itemBuilder: (context) => role == CampusRole.visitor
          ? [const PopupMenuItem(value: 'login', child: Text('Staff login'))]
          : [
              PopupMenuItem<String>(
                enabled: false,
                child: Text(roleName(role)),
              ),
              const PopupMenuItem(value: 'logout', child: Text('Log out')),
            ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              role == CampusRole.visitor
                  ? Icons.login_rounded
                  : Icons.person_outline_rounded,
              color: _accentSoft,
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              role == CampusRole.visitor ? 'Staff login' : roleName(role),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.expand_more_rounded, color: _muted, size: 17),
          ],
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({required this.eventCount});

  final int eventCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF34280F), Color(0xFF202426)],
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _accent.withValues(alpha: 0.13)),
      ),
      child: Row(
        children: [
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.auto_awesome, color: _accentSoft, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$eventCount reasons to get out there',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Talks, meetups, music & more',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_rounded, color: _accentSoft, size: 17),
        ],
      ),
    );
  }
}

class _PublicEventCard extends StatelessWidget {
  const _PublicEventCard({
    required this.event,
    required this.onTap,
    this.listLayout = false,
    this.isSaved = false,
    this.onSave,
    this.featured = false,
  });

  final CampusEvent event;
  final VoidCallback onTap;
  final bool listLayout;
  final bool isSaved;
  final VoidCallback? onSave;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final showArrow = MediaQuery.sizeOf(context).width >= 900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (event.phase == EventPhase.happeningNow) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Align(alignment: Alignment.centerLeft, child: _LiveBadge()),
          ),
        ],
        if (listLayout)
          _EventListCard(
            event: event,
            onTap: onTap,
            isSaved: isSaved,
            onSave: onSave,
            showArrow: showArrow,
          )
        else ...[
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: _EventPoster(
                key: ValueKey('event-poster-${event.id}'),
                event: event,
                featured: featured,
                aspectRatio: 0.72,
              ),
            ),
          ),
          if (showArrow)
            SizedBox(
              height: 30,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'View event details',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onPressed: onTap,
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    color: _accentSoft,
                    size: 16,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _EventListCard extends StatelessWidget {
  const _EventListCard({
    required this.event,
    required this.onTap,
    required this.isSaved,
    required this.onSave,
    required this.showArrow,
  });

  final CampusEvent event;
  final VoidCallback onTap;
  final bool isSaved;
  final VoidCallback? onSave;
  final bool showArrow;

  static final RegExp _driveIdRegex = RegExp(r'(?:/d/|id=)([a-zA-Z0-9_-]{10,})');



String? _resolvePosterUrl(String? rawUrl) {
  if (rawUrl == null || rawUrl.trim().isEmpty) return null;
  final url = rawUrl.trim();
  if (url.contains('drive.google.com')) {
    final match = _driveIdRegex.firstMatch(url);
    if (match != null) {
      final fileId = match.group(1)!;
      return Uri.https(
        'lh3.googleusercontent.com',
        '/d/$fileId=w800',
      ).toString();
    }
  }
  return url;
}



  @override
  Widget build(BuildContext context) {
    final String? resolvedUrl = _resolvePosterUrl(event.posterUrl);
    final ImageProvider<Object>? image = resolvedUrl != null
        ? NetworkImage(resolvedUrl)
        : event.posterAsset != null
        ? AssetImage(event.posterAsset!)
        : null;

    return Material(
      color: _surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                key: ValueKey('event-poster-${event.id}'),
                width: 68,
                height: 78,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: image == null
                      ? _EventThumbnailFallback(event: event)
                      : Image(
                          image: image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _EventThumbnailFallback(event: event),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        event.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _accentSoft,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            event.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (onSave != null)
                          SizedBox(
                            width: 28,
                            height: 24,
                            child: IconButton(
                              tooltip: isSaved ? 'Unsave event' : 'Save event',
                              padding: EdgeInsets.zero,
                              onPressed: onSave,
                              icon: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 17,
                                color: isSaved ? _accentSoft : _muted,
                              ),
                            ),
                          ),
                        if (showArrow)
                          SizedBox(
                            width: 28,
                            height: 24,
                            child: IconButton(
                              tooltip: 'View event details',
                              padding: EdgeInsets.zero,
                              onPressed: onTap,
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: _accentSoft,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: _muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _timeRange(context, event.startsAt, event.endsAt),
                          style: const TextStyle(color: _muted, fontSize: 9),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: _muted,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            event.venue,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 9),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventThumbnailFallback extends StatelessWidget {
  const _EventThumbnailFallback({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: event.color.withValues(alpha: 0.2),
      child: Center(child: Icon(event.icon, color: _accentSoft, size: 25)),
    );
  }
}

final RegExp _drivePosterIdRegex = RegExp(r'(?:/d/|/file/d/|id=)([a-zA-Z0-9_-]{10,})');

String? _resolvePosterUrlForView(CampusEvent event, {required bool featured}) {
  final raw = (featured
          ? (event.posterFullUrl ?? event.posterUrl)
          : (event.posterPreviewUrl ?? event.posterUrl))
      ?.trim();
  if (raw == null || raw.isEmpty) return null;

  if (raw.contains('lh3.googleusercontent.com/d/')) {
    return raw;
  }

  final uri = Uri.tryParse(raw);
  final host = uri?.host.toLowerCase() ?? '';
  final isDriveHost = host == 'drive.google.com' ||
      host == 'docs.google.com' ||
      (host.endsWith('.google.com') && host.contains('drive'));

  if (isDriveHost) {
    final match = _drivePosterIdRegex.firstMatch(raw);
    final fileId = match?.group(1) ?? uri?.queryParameters['id'];
    if (fileId != null && fileId.length >= 10) {
      final size = featured ? 'w1200' : 'w400';
      return 'https://lh3.googleusercontent.com/d/$fileId=$size';
    }
  }

  return raw;
}

class _EventPoster extends StatefulWidget {
  const _EventPoster({
    required this.event,
    this.featured = false,
    this.aspectRatio,
    super.key,
  });

  final CampusEvent event;
  final bool featured;
  final double? aspectRatio;

  @override
  State<_EventPoster> createState() => _EventPosterState();
}

class _EventPosterState extends State<_EventPoster> {
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;
  ImageProvider<Object>? _provider;
  String? _imageSource;
  double? _aspectRatio;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant _EventPoster oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.featured != widget.featured ||
        oldWidget.event.posterUrl != widget.event.posterUrl ||
        oldWidget.event.posterPreviewUrl != widget.event.posterPreviewUrl ||
        oldWidget.event.posterFullUrl != widget.event.posterFullUrl ||
        oldWidget.event.posterAsset != widget.event.posterAsset) {
      _resolveImage();
    }
  }

  void _detachListener() {
    if (_imageStream != null && _imageListener != null) {
      try {
        _imageStream!.removeListener(_imageListener!);
      } catch (_) {}
    }
    _imageStream = null;
    _imageListener = null;
  }

  void _resolveImage() {
    final url = _resolvePosterUrlForView(widget.event, featured: widget.featured);
    final asset = widget.event.posterAsset?.trim();
    final source = url != null
        ? 'url:$url'
        : (asset != null && asset.isNotEmpty)
            ? 'asset:$asset'
            : null;

    if (source == _imageSource && _provider != null) return;

    _detachListener();
    _imageSource = source;
    _aspectRatio = null;
    _failed = false;
    _provider = url != null
        ? NetworkImage(url)
        : (asset != null && asset.isNotEmpty)
            ? AssetImage(asset)
            : null;

    if (_provider == null) return;

    final stream = _provider!.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (imageInfo, _) {
        final h = imageInfo.image.height;
        if (h == 0) return;
        final ratio = (imageInfo.image.width / h).clamp(0.45, 1.5);
        if (mounted && ratio != _aspectRatio) {
          setState(() => _aspectRatio = ratio);
        }
      },
      onError: (_, _) {
        if (mounted && !_failed) {
          setState(() => _failed = true);
        }
      },
    );
    _imageStream = stream;
    _imageListener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    _detachListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallbackAspectRatio = widget.featured ? 0.72 : 0.68;
    final Widget child = (_provider == null || _failed)
        ? _PosterArtwork(event: widget.event, featured: widget.featured)
        : Image(
            image: _provider!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                _PosterArtwork(event: widget.event, featured: widget.featured),
          );

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      child: AspectRatio(
        aspectRatio: widget.aspectRatio ?? _aspectRatio ?? fallbackAspectRatio,
        child: child,
      ),
    );
  }
}

class _FeaturedEventCard extends StatelessWidget {
  const _FeaturedEventCard({required this.event, required this.onTap});

  final CampusEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return _PublicEventCard(event: event, featured: true, onTap: onTap);
        }

        return Container(
          height: 420,
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 300,
                      maxHeight: 390,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onTap,
                        child: _EventPoster(
                          key: ValueKey('event-poster-${event.id}'),
                          event: event,
                          featured: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 26, 30, 26),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Tag(label: 'FEATURED', color: _accentSoft),
                      const SizedBox(height: 18),
                      Icon(event.icon, size: 43, color: _accent),
                      const SizedBox(height: 15),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'The complete poster has event information and registration details.',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('View event'),
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: _background,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PosterArtwork extends StatelessWidget {
  const _PosterArtwork({required this.event, this.featured = false});

  final CampusEvent event;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = featured ? 28.0 : 14.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_accentDeep, const Color(0xFF34280F), _background],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -20,
            child: Icon(
              event.icon,
              size: featured ? 190 : 120,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(horizontalPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.category.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _accentSoft,
                    fontSize: featured ? 11 : 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                Icon(
                  event.icon,
                  size: featured ? 66 : 37,
                  color: Colors.white.withValues(alpha: 0.76),
                ),
                SizedBox(height: featured ? 16 : 9),
                Text(
                  event.title,
                  maxLines: featured ? 3 : 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _text,
                    fontSize: featured ? 28 : 15,
                    height: 1.08,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: featured ? 12 : 8),
                Text(
                  '${_shortDate(event.startsAt)} · ${_timeRange(context, event.startsAt, event.endsAt)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _text.withValues(alpha: 0.82),
                    fontSize: featured ? 12 : 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${event.host} · ${event.venue}',
                  maxLines: featured ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: featured ? 11 : 8,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _EmptyEvents extends StatelessWidget {
  const _EmptyEvents({required this.phase});

  final EventPhase phase;

  @override
  Widget build(BuildContext context) {
    final message = switch (phase) {
      EventPhase.upcoming => 'No upcoming events match those filters.',
      EventPhase.happeningNow => 'Nothing is happening right now.',
      EventPhase.past => 'No past events match those filters.',
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 12),
      ),
    );
  }
}

class SchedulePage extends StatefulWidget {
  const SchedulePage({
    required this.events,
    required this.onEventTap,
    required this.savedEvents,
    required this.onToggleSaved,
    super.key,
  });

  final List<CampusEvent> events;
  final ValueChanged<CampusEvent> onEventTap;
  final Set<int> savedEvents;
  final ValueChanged<CampusEvent> onToggleSaved;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    final dates = List.generate(
      7,
      (index) => _selectedDay.add(Duration(days: index - 2)),
    );
    final dayEvents =
        widget.events
            .where((event) => _sameDay(event.startsAt, _selectedDay))
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return LayoutBuilder(
      builder: (context, viewportConstraints) {
        final horizontalInset = viewportConstraints.maxWidth > 1080
            ? (viewportConstraints.maxWidth - 1040) / 2
            : 20.0;
        return CustomScrollView(
          key: const PageStorageKey('schedule'),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalInset,
                20,
                horizontalInset,
                30,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const Text(
                    'YOUR CAMPUS',
                    style: TextStyle(
                      color: _accentSoft,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your schedule',
                    style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Pick a day and see what’s happening.',
                    style: TextStyle(color: _muted, fontSize: 13),
                  ),
                  const SizedBox(height: 23),
                  SizedBox(
                    height: 78,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: dates.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final date = dates[index];
                        final selected = _sameDay(date, _selectedDay);
                        final hasEvents = widget.events.any(
                          (event) => _sameDay(event.startsAt, date),
                        );
                        return InkWell(
                          onTap: () => setState(() => _selectedDay = date),
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 58,
                            decoration: BoxDecoration(
                              color: selected ? _accent : _surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? _accent
                                    : Colors.white.withValues(alpha: 0.07),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${date.day}',
                                  style: TextStyle(
                                    color: selected ? _background : _muted,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _weekdayShort(date.weekday),
                                  style: TextStyle(
                                    color: selected ? _background : _text,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (hasEvents)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Icon(
                                      Icons.circle,
                                      size: 4,
                                      color: selected
                                          ? _background
                                          : _accentSoft,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 25),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _longDate(_selectedDay),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${dayEvents.length} events',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  if (dayEvents.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'No events planned for this day. Try another date.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    )
                  else
                    ...dayEvents.map(
                      (event) => _ScheduleTimelineEntry(
                        key: ValueKey('schedule-entry-${event.id}'),
                        event: event,
                        isSaved: widget.savedEvents.contains(event.id),
                        onSave: () => widget.onToggleSaved(event),
                        onTap: () => widget.onEventTap(event),
                        cardKey: ValueKey('schedule-card-${event.id}'),
                      ),
                    ),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScheduleTimelineEntry extends StatelessWidget {
  const _ScheduleTimelineEntry({
    required this.event,
    required this.isSaved,
    required this.onSave,
    required this.onTap,
    required this.cardKey,
    super.key,
  });

  final CampusEvent event;
  final bool isSaved;
  final VoidCallback onSave;
  final VoidCallback onTap;
  final Key cardKey;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(event.startsAt)
        .format(context)
        .split(' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    time.first,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (time.length > 1)
                    Text(
                      time[1].toLowerCase(),
                      style: const TextStyle(color: _muted, fontSize: 9),
                    ),
                  if (event.phase == EventPhase.happeningNow)
                    const Padding(
                      padding: EdgeInsets.only(top: 7),
                      child: _Tag(label: 'NOW', color: _accentSoft),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 12,
              child: Column(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: _accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(child: Container(width: 1, color: _raised)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  key: cardKey,
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: _PublicEventCard(
                    event: event,
                    listLayout: true,
                    isSaved: isSaved,
                    onSave: onSave,
                    onTap: onTap,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StaffDashboard extends StatelessWidget {
  const StaffDashboard({
    required this.role,
    required this.currentUserId,
    required this.events,
    required this.accounts,
    required this.accessLog,
    required this.chapters,
    required this.requireFinalApproval,
    required this.allowFastTrack,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onReview,
    required this.onPublish,
    required this.onFeature,
    required this.onSettingsChanged,
    required this.onAddAccount,
    super.key,
  });

  final CampusRole role;
  final int? currentUserId;
  final List<CampusEvent> events;
  final List<JsonMap> accounts;
  final List<AccessRecord> accessLog;
  final List<JsonMap> chapters;
  final bool requireFinalApproval;
  final bool allowFastTrack;
  final VoidCallback onCreate;
  final ValueChanged<CampusEvent> onEdit;
  final ValueChanged<CampusEvent> onDelete;
  final Future<void> Function(CampusEvent, ReviewDecision) onReview;
  final Future<void> Function(CampusEvent, {required bool fastTrack}) onPublish;
  final Future<void> Function(CampusEvent, bool featured) onFeature;
  final Future<void> Function(bool, bool) onSettingsChanged;
  final Future<void> Function(JsonMap) onAddAccount;

  @override
  Widget build(BuildContext context) {
    return switch (role) {
      CampusRole.chapterHead => _OrganizerDashboard(
        events: events,
        currentUserId: currentUserId,
        onCreate: onCreate,
        onEdit: onEdit,
        onDelete: onDelete,
      ),
      CampusRole.reviewer => _ReviewerDashboard(
        events: events,
        onReview: onReview,
      ),
      CampusRole.finalApprover => _FinalApproverDashboard(
        events: events,
        allowFastTrack: allowFastTrack,
        onPublish: onPublish,
      ),
      CampusRole.principal || CampusRole.administrator => _PrincipalDashboard(
        role: role,
        events: events,
        accounts: accounts,
        accessLog: accessLog,
        chapters: chapters,
        requireFinalApproval: requireFinalApproval,
        allowFastTrack: allowFastTrack,
        onPublish: onPublish,
        onFeature: onFeature,
        onSettingsChanged: onSettingsChanged,
        onAddAccount: onAddAccount,
      ),
      CampusRole.visitor => const SizedBox.shrink(),
    };
  }
}

class _OrganizerDashboard extends StatelessWidget {
  const _OrganizerDashboard({
    required this.events,
    required this.currentUserId,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
  });

  final List<CampusEvent> events;
  final int? currentUserId;
  final VoidCallback onCreate;
  final ValueChanged<CampusEvent> onEdit;
  final ValueChanged<CampusEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    final ownEvents = events
        .where((event) => event.createdById == currentUserId)
        .toList();
    return _StaffScaffold(
      eyebrow: 'EVENT ORGANIZER',
      title: 'Your events',
      subtitle: 'Create events and follow each review step.',
      children: [
        _InfoBanner(
          icon: Icons.tips_and_updates_outlined,
          text:
              'Submitted events stay in draft review until they are approved.',
        ),
        const SizedBox(height: 15),
        FilledButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Create an event'),
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: _background,
          ),
        ),
        const SizedBox(height: 22),
        const _SectionTitle(title: 'Your submissions'),
        const SizedBox(height: 11),
        ...ownEvents.map(
          (event) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _WorkflowEventCard(
              event: event,
              actionLabel: 'Edit',
              actionIcon: Icons.edit_outlined,
              onAction: () => onEdit(event),
              onDelete: () => onDelete(event),
            ),
          ),
        ),
        if (ownEvents.isEmpty)
          const _EmptyStaffState(
            message: 'You haven’t submitted any events yet.',
          ),
      ],
    );
  }
}

class _ReviewerDashboard extends StatelessWidget {
  const _ReviewerDashboard({required this.events, required this.onReview});

  final List<CampusEvent> events;
  final Future<void> Function(CampusEvent, ReviewDecision) onReview;

  @override
  Widget build(BuildContext context) {
    final queue = events
        .where((event) => event.state == ApprovalState.pending)
        .toList();
    return _StaffScaffold(
      eyebrow: 'REVIEW QUEUE',
      title: 'First review',
      subtitle: 'Review submissions and leave a note for the organizer.',
      children: [
        _QueueSummary(
          count: queue.length,
          label: 'waiting for review',
          color: _accentSoft,
        ),
        const SizedBox(height: 19),
        if (queue.isEmpty)
          const _EmptyStaffState(message: 'The review queue is clear.')
        else
          ...queue.map(
            (event) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _WorkflowEventCard(
                event: event,
                footer: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            onReview(event, ReviewDecision.returnForChanges),
                        child: const Text('Return with memo'),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => onReview(event, ReviewDecision.reject),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFE58989),
                          side: const BorderSide(color: Color(0xFF8B4141)),
                        ),
                        child: const Text('Reject'),
                      ),
                    ),
                  ],
                ),
                extraFooter: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => onReview(event, ReviewDecision.approve),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF47765F),
                    ),
                    child: const Text('Approve'),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        _InfoBanner(
          icon: Icons.chat_bubble_outline_rounded,
          text: 'Returning an event requires a memo so the organizer knows what to fix.',
        ),
      ],
    );
  }
}

class _FinalApproverDashboard extends StatelessWidget {
  const _FinalApproverDashboard({
    required this.events,
    required this.allowFastTrack,
    required this.onPublish,
  });

  final List<CampusEvent> events;
  final bool allowFastTrack;
  final Future<void> Function(CampusEvent, {required bool fastTrack}) onPublish;

  @override
  Widget build(BuildContext context) {
    final queue = events
        .where((event) => event.state == ApprovalState.approved)
        .toList();
    return _StaffScaffold(
      eyebrow: 'PUBLISHING',
      title: 'Final approval',
      subtitle: 'Approved events are ready for a final decision.',
      children: [
        _QueueSummary(
          count: queue.length,
          label: 'ready to publish',
          color: _accent,
        ),
        const SizedBox(height: 19),
        if (queue.isEmpty)
          const _EmptyStaffState(
            message: 'No events are waiting for final approval.',
          )
        else
          ...queue.map(
            (event) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _WorkflowEventCard(
                event: event,
                footer: Row(
                  children: [
                    if (allowFastTrack) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => onPublish(event, fastTrack: true),
                          icon: const Icon(Icons.bolt_rounded, size: 16),
                          label: const Text('Fast-track'),
                        ),
                      ),
                      const SizedBox(width: 9),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onPublish(event, fastTrack: false),
                        icon: const Icon(Icons.public_rounded, size: 16),
                        label: const Text('Publish'),
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: _background,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PrincipalDashboard extends StatefulWidget {
  const _PrincipalDashboard({
    required this.role,
    required this.events,
    required this.accounts,
    required this.accessLog,
    required this.chapters,
    required this.requireFinalApproval,
    required this.allowFastTrack,
    required this.onPublish,
    required this.onFeature,
    required this.onSettingsChanged,
    required this.onAddAccount,
  });

  final CampusRole role;
  final List<CampusEvent> events;
  final List<JsonMap> accounts;
  final List<AccessRecord> accessLog;
  final List<JsonMap> chapters;
  final bool requireFinalApproval;
  final bool allowFastTrack;
  final Future<void> Function(CampusEvent, {required bool fastTrack}) onPublish;
  final Future<void> Function(CampusEvent, bool featured) onFeature;
  final Future<void> Function(bool, bool) onSettingsChanged;
  final Future<void> Function(JsonMap) onAddAccount;

  @override
  State<_PrincipalDashboard> createState() => _PrincipalDashboardState();
}

class _PrincipalDashboardState extends State<_PrincipalDashboard> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final pendingCount = widget.events
        .where(
          (event) =>
              event.state == ApprovalState.pending ||
              event.state == ApprovalState.approved,
        )
        .length;
    return _StaffScaffold(
      eyebrow: 'ADMINISTRATOR CONSOLE',
      title: 'System administration',
      subtitle:
          'Manage staff, approval workflow, publication, and access logs.',
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                value: '${widget.accounts.length}',
                label: 'Accounts',
                icon: Icons.manage_accounts_outlined,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _MetricCard(
                value: '$pendingCount',
                label: 'In workflow',
                icon: Icons.rule_folder_outlined,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _MetricCard(
                value: '${widget.accessLog.length}',
                label: 'Log entries',
                icon: Icons.receipt_long_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 19),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Accounts')),
            ButtonSegment(value: 1, label: Text('Workflow')),
            ButtonSegment(value: 2, label: Text('Logs')),
            ButtonSegment(value: 3, label: Text('Events')),
          ],
          selected: {_section},
          showSelectedIcon: false,
          onSelectionChanged: (value) => setState(() => _section = value.first),
          style: const ButtonStyle(
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 10)),
          ),
        ),
        const SizedBox(height: 18),
        if (_section == 0) _accountsSection(context),
        if (_section == 1) _workflowSection(),
        if (_section == 2) _accessLogSection(),
        if (_section == 3) _eventsSection(),
        const SizedBox(height: 15),
      ],
    );
  }

  Widget _accountsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: _SectionTitle(title: 'Managed accounts')),
            TextButton.icon(
              onPressed: () async {
                final result = await showDialog<JsonMap>(
                  context: context,
                  builder: (context) =>
                      _AddAccountDialog(chapters: widget.chapters),
                );
                if (result != null) {
                  await widget.onAddAccount(result);
                }
              },
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add'),
            ),
          ],
        ),
        ...widget.accounts.map((account) {
          final chapterId = account['chapter'] as int?;
          final chapterNames = widget.chapters
              .where((item) => item['chapter_id'] == chapterId)
              .map((item) => item['chapter_name'] as String)
              .toList();
          final chapter = chapterNames.isEmpty ? null : chapterNames.first;
          return _AdminListTile(
            icon: Icons.account_circle_outlined,
            title: account['name'] as String? ?? 'Staff account',
            subtitle: [
              account['email'] as String? ?? '',
              account['role'] as String? ?? '',
              ?chapter,
            ].where((value) => value.isNotEmpty).join(' · '),
            trailing: const Icon(
              Icons.verified_user_outlined,
              color: _accentSoft,
              size: 17,
            ),
          );
        }),
      ],
    );
  }

  Widget _workflowSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(title: 'Approval workflow'),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          value: widget.requireFinalApproval,
          activeThumbColor: _accent,
          title: const Text(
            'Require final approval',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Reviewer approval is followed by a publishing decision.',
            style: TextStyle(color: _muted, fontSize: 10),
          ),
          onChanged: (value) =>
              widget.onSettingsChanged(value, widget.allowFastTrack),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          value: widget.allowFastTrack,
          activeThumbColor: _accent,
          title: const Text(
            'Allow fast-track publishing',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Let administrators publish eligible submissions without review.',
            style: TextStyle(color: _muted, fontSize: 10),
          ),
          onChanged: (value) =>
              widget.onSettingsChanged(widget.requireFinalApproval, value),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _accessLogSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(title: 'Security audit log'),
        const SizedBox(height: 9),
        ...widget.accessLog.map(
          (entry) => _AdminListTile(
            icon: entry.action == 'Logged in'
                ? Icons.login_rounded
                : entry.action == 'Logged out'
                ? Icons.logout_rounded
                : Icons.history_rounded,
            title: '${entry.actor} · ${entry.action}',
            subtitle: '${_formatDateTime(entry.at)} · IP ${entry.ipAddress}',
            trailing: const Icon(
              Icons.receipt_long_outlined,
              color: _muted,
              size: 17,
            ),
          ),
        ),
        if (widget.accessLog.isEmpty)
          const _EmptyStaffState(
            message: 'No access activity is recorded yet.',
          ),
      ],
    );
  }

  Widget _eventsSection() {
    final queue = widget.events
        .where(
          (event) =>
              event.state == ApprovalState.approved ||
              (widget.allowFastTrack &&
                  (event.state == ApprovalState.pending ||
                      event.state == ApprovalState.returned)),
        )
        .toList();
    final published = widget.events
        .where((event) => event.state == ApprovalState.published)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(title: 'Ready to publish'),
        const SizedBox(height: 9),
        if (queue.isEmpty)
          const _EmptyStaffState(message: 'No events are waiting to publish.')
        else
          ...queue.map(
            (event) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _WorkflowEventCard(
                event: event,
                footer: Row(
                  children: [
                    if (widget.allowFastTrack &&
                        event.state != ApprovalState.approved) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              widget.onPublish(event, fastTrack: true),
                          icon: const Icon(Icons.bolt_rounded, size: 16),
                          label: const Text('Fast-track'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (event.state == ApprovalState.approved)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              widget.onPublish(event, fastTrack: false),
                          icon: const Icon(Icons.public_rounded, size: 16),
                          label: const Text('Publish'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const _SectionTitle(title: 'Published events'),
        const SizedBox(height: 9),
        if (published.isEmpty)
          const _EmptyStaffState(message: 'No events have been published.')
        else
          ...published.map(
            (event) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _WorkflowEventCard(
                event: event,
                actionLabel: event.isFeatured ? 'Unfeature' : 'Feature',
                actionIcon: event.isFeatured
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                onAction: () => widget.onFeature(event, !event.isFeatured),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReviewMemoDialog extends StatefulWidget {
  const _ReviewMemoDialog({required this.decision});

  final ReviewDecision decision;

  @override
  State<_ReviewMemoDialog> createState() => _ReviewMemoDialogState();
}

class _ReviewMemoDialogState extends State<_ReviewMemoDialog> {
  final TextEditingController _memo = TextEditingController();

  @override
  void dispose() {
    _memo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approving = widget.decision == ReviewDecision.approve;
    final rejecting = widget.decision == ReviewDecision.reject;
    final actionLabel = rejecting ? 'Reject event' : 'Return event';
    return AlertDialog(
      backgroundColor: _surface,
      title: Text(
        approving
            ? 'Approve event'
            : rejecting
            ? 'Reject event'
            : 'Return with feedback',
      ),
      content: TextField(
        controller: _memo,
        autofocus: true,
        maxLines: 4,
        decoration: InputDecoration(
          hintText: approving
              ? 'Add an optional review memo'
              : rejecting
              ? 'Explain why this event is rejected'
              : 'Explain what needs to change',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!approving && _memo.text.trim().isEmpty) return;
            Navigator.pop(context, _memo.text.trim());
          },
          child: Text(approving ? 'Approve' : actionLabel),
        ),
      ],
    );
  }
}

class _StaffLoginDialog extends StatefulWidget {
  const _StaffLoginDialog();

  @override
  State<_StaffLoginDialog> createState() => _StaffLoginDialogState();
}

class _StaffLoginDialogState extends State<_StaffLoginDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      title: const Text('Staff sign in'),
      content: SizedBox(
        width: 390,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) => value == null || !value.contains('@')
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your password.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'email': _email.text.trim(),
              'password': _password.text,
            });
          },
          child: const Text('Sign in'),
        ),
      ],
    );
  }
}

class _AddAccountDialog extends StatefulWidget {
  const _AddAccountDialog({required this.chapters});

  final List<JsonMap> chapters;

  @override
  State<_AddAccountDialog> createState() => _AddAccountDialogState();
}

class _AddAccountDialogState extends State<_AddAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _contact = TextEditingController();
  String _role = 'CHAPTER_HEAD';
  int? _chapterId;

  @override
  void initState() {
    super.initState();
    if (widget.chapters.isNotEmpty) {
      _chapterId = widget.chapters.first['chapter_id'] as int;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _contact.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      title: const Text('Add staff account'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _accountInput(_name, 'Name'),
                const SizedBox(height: 10),
                _accountInput(
                  _email,
                  'Email',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) => value == null || !value.contains('@')
                      ? 'Enter a valid email address.'
                      : null,
                ),
                const SizedBox(height: 10),
                _accountInput(
                  _password,
                  'Temporary password',
                  obscureText: true,
                  validator: (value) => value == null || value.length < 8
                      ? 'Use at least 8 characters.'
                      : null,
                ),
                const SizedBox(height: 10),
                _accountInput(
                  _contact,
                  'Contact number (optional)',
                  requiredField: false,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(
                      value: 'CHAPTER_HEAD',
                      child: Text('Chapter head'),
                    ),
                    DropdownMenuItem(
                      value: 'APPROVER',
                      child: Text('Approver'),
                    ),
                    DropdownMenuItem(
                      value: 'ADMIN',
                      child: Text('Administrator'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _role = value);
                  },
                ),
                if (_role == 'CHAPTER_HEAD') ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _chapterId,
                    decoration: const InputDecoration(labelText: 'Chapter'),
                    items: widget.chapters
                        .map(
                          (chapter) => DropdownMenuItem<int>(
                            value: chapter['chapter_id'] as int,
                            child: Text(chapter['chapter_name'] as String),
                          ),
                        )
                        .toList(),
                    validator: (value) => value == null
                        ? 'Choose a chapter for this chapter head.'
                        : null,
                    onChanged: (value) => setState(() => _chapterId = value),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'password': _password.text,
              'contact_number': _contact.text.trim(),
              'role': _role,
              'chapter': _role == 'CHAPTER_HEAD' ? _chapterId : null,
            });
          },
          child: const Text('Add account'),
        ),
      ],
    );
  }

  Widget _accountInput(
    TextEditingController controller,
    String label, {
    bool obscureText = false,
    bool requiredField = true,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      autofocus: label == 'Name',
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label),
      validator:
          validator ??
          (value) => requiredField && (value == null || value.trim().isEmpty)
              ? 'Enter $label.'
              : null,
    );
  }
}

class _WorkflowEventCard extends StatelessWidget {
  const _WorkflowEventCard({
    required this.event,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.onDelete,
    this.footer,
    this.extraFooter,
  });

  final CampusEvent event;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onDelete;
  final Widget? footer;
  final Widget? extraFooter;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('workflow-event-card-${event.id}'),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 45,
                width: 45,
                decoration: BoxDecoration(
                  color: event.color.withValues(alpha: 0.34),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(event.icon, color: _text, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Tag(
                      label: stateName(event.state).toUpperCase(),
                      color: stateColor(event.state),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      event.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${event.host} · ${_shortDate(event.startsAt)} · ${event.venue}',
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              if (actionLabel != null || onDelete != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (actionLabel != null)
                      IconButton(
                        tooltip: actionLabel,
                        onPressed: onAction,
                        icon: Icon(actionIcon, color: _accentSoft, size: 19),
                      ),
                    if (onDelete != null)
                      IconButton(
                        tooltip: 'Delete event',
                        onPressed: onDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFE58989),
                          size: 19,
                        ),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            event.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
          _ApprovalHistory(entries: event.approvalHistory, compact: true),
          if (footer != null) ...[const SizedBox(height: 14), footer!],
          if (extraFooter != null) ...[const SizedBox(height: 9), extraFooter!],
        ],
      ),
    );
  }
}

class _StaffScaffold extends StatelessWidget {
  const _StaffScaffold({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: PageStorageKey(title),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text(
                eyebrow,
                style: const TextStyle(
                  color: _accentSoft,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              ...children,
            ]),
          ),
        ),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _accent.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: _accentSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: _text, fontSize: 10, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueSummary extends StatelessWidget {
  const _QueueSummary({
    required this.count,
    required this.label,
    required this.color,
  });

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
  );
}

class _EmptyStaffState extends StatelessWidget {
  const _EmptyStaffState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 12),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 13, 8, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accentSoft, size: 17),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
        ],
      ),
    );
  }
}

class _AdminListTile extends StatelessWidget {
  const _AdminListTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: _accentSoft, size: 18),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EventDetailsSheet extends StatelessWidget {
  const EventDetailsSheet({
    required this.event,
    required this.isSaved,
    required this.onClose,
    required this.onSave,
    required this.onRegister,
    super.key,
  });

  final CampusEvent event;
  final bool isSaved;
  final VoidCallback onClose;
  final VoidCallback onSave;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final info = _EventDetailsContent(
          event: event,
          isSaved: isSaved,
          onSave: onSave,
          onRegister: onRegister,
        );
        if (constraints.maxWidth < 800) {
          return SafeArea(
            top: false,
            child: Column(
              children: [
                SizedBox(
                  height: 54,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to events',
                        onPressed: onClose,
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          size: 19,
                          color: _accentSoft,
                        ),
                      ),
                      const Text(
                        'Event details',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _EventPoster(
                          key: ValueKey('event-details-poster-${event.id}'),
                          event: event,
                          featured: true,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 17, 20, 23),
                          child: info,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 360,
                      maxHeight: 640,
                    ),
                    child: _EventPoster(
                      key: ValueKey('event-details-poster-${event.id}'),
                      event: event,
                      featured: true,
                      aspectRatio: 0.72,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back to events',
                          onPressed: onClose,
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            size: 19,
                            color: _accentSoft,
                          ),
                        ),
                        const Text(
                          'Event details',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: info,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EventDetailsContent extends StatelessWidget {
  const _EventDetailsContent({
    required this.event,
    required this.isSaved,
    required this.onSave,
    required this.onRegister,
  });

  final CampusEvent event;
  final bool isSaved;
  final VoidCallback onSave;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Tag(label: event.category.toUpperCase(), color: _accentSoft),
            const Spacer(),
            _Tag(
              label: stateName(event.state).toUpperCase(),
              color: stateColor(event.state),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: isSaved ? 'Unsave event' : 'Save event',
              onPressed: onSave,
              icon: Icon(
                isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: isSaved ? _accentSoft : _muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          event.title,
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Hosted by ${event.host}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 17),
        Text(
          event.description,
          style: const TextStyle(color: _muted, height: 1.5, fontSize: 12),
        ),
        const SizedBox(height: 18),
        _DetailLine(
          icon: Icons.calendar_month_outlined,
          title: _longDate(event.startsAt),
          subtitle: _timeRange(context, event.startsAt, event.endsAt),
        ),
        const SizedBox(height: 11),
        _DetailLine(
          icon: Icons.location_on_outlined,
          title: event.venue,
          subtitle: 'TKM College of Engineering',
        ),
        const SizedBox(height: 11),
        _DetailLine(
          icon: Icons.groups_2_outlined,
          title: event.chapter,
          subtitle: 'Organizing chapter / host',
        ),
        const SizedBox(height: 19),
        if (event.registrationUrl.isNotEmpty) ...[
          const _SectionTitle(title: 'Registration'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: _raised,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                const Icon(Icons.link_rounded, size: 17, color: _accentSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    event.registrationUrl,
                    style: const TextStyle(color: _text, fontSize: 10),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy registration URL',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: event.registrationUrl),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Registration link copied.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16, color: _muted),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const _SectionTitle(title: 'Approval history'),
        const SizedBox(height: 11),
        _ApprovalHistory(entries: event.approvalHistory),
        const SizedBox(height: 19),
        if (event.registrationUrl.isNotEmpty)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: event.phase == EventPhase.past ? null : onRegister,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _background,
              ),
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(
                event.phase == EventPhase.past
                    ? 'Registration closed'
                    : 'Open registration',
              ),
            ),
          ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 37,
          width: 37,
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _accentSoft, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApprovalHistory extends StatelessWidget {
  const _ApprovalHistory({required this.entries, this.compact = false});

  final List<ApprovalEntry> entries;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Text(
        'No approval activity has been recorded.',
        style: TextStyle(color: _muted, fontSize: 10),
      );
    }
    final shownEntries = !compact || entries.length <= 2
        ? entries
        : [entries.first, entries.last];
    return Column(
      children: [
        for (var index = 0; index < shownEntries.length; index++)
          Padding(
            padding: EdgeInsets.only(
              bottom: index == shownEntries.length - 1 ? 0 : 10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  height: 8,
                  width: 8,
                  decoration: BoxDecoration(
                    color: _historyColor(shownEntries[index].action),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shownEntries[index].action,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'by ${shownEntries[index].actor} · ${_formatDateTime(shownEntries[index].at)}',
                        style: const TextStyle(color: _muted, fontSize: 9),
                      ),
                      if (shownEntries[index].memo != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          '“${shownEntries[index].memo}”',
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 9,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class EventEditorDialog extends StatefulWidget {
  const EventEditorDialog({
    required this.categories,
    required this.venues,
    required this.chapterName,
    this.event,
    super.key,
  });

  final List<JsonMap> categories;
  final List<JsonMap> venues;
  final String chapterName;
  final CampusEvent? event;

  @override
  State<EventEditorDialog> createState() => _EventEditorDialogState();
}

class _EventEditorDialogState extends State<EventEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _registrationUrl;
  late final TextEditingController _posterUrl;
  late DateTime _startsAt;
  late DateTime _endsAt;
  int? _categoryId;
  int? _venueId;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    _title = TextEditingController(text: event?.title);
    _description = TextEditingController(text: event?.description);
    _registrationUrl = TextEditingController(text: event?.registrationUrl);
    _posterUrl = TextEditingController(text: event?.posterUrl);
    final now = DateTime.now();
    _startsAt = event?.startsAt ?? now.add(const Duration(days: 2));
    _endsAt = event?.endsAt ?? now.add(const Duration(days: 2, hours: 2));
    _categoryId =
        event?.categoryId ??
        (widget.categories.isEmpty
            ? null
            : widget.categories.first['category_id'] as int);
    _venueId =
        event?.venueId ??
        (widget.venues.isEmpty ? null : widget.venues.first['venue_id'] as int);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _registrationUrl.dispose();
    _posterUrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: _startsAt,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (value == null || !mounted) return;
    setState(() {
      _startsAt = DateTime(
        value.year,
        value.month,
        value.day,
        _startsAt.hour,
        _startsAt.minute,
      );
      _endsAt = DateTime(
        value.year,
        value.month,
        value.day,
        _endsAt.hour,
        _endsAt.minute,
      );
    });
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _startsAt : _endsAt;
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (value == null || !mounted) return;
    setState(() {
      final target = DateTime(
        current.year,
        current.month,
        current.day,
        value.hour,
        value.minute,
      );
      if (start) {
        _startsAt = target;
      } else {
        _endsAt = target;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _venueId == null) return;
    if (!_endsAt.isAfter(_startsAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after the start time.')),
      );
      return;
    }
    final existing = widget.event;
    final category =
        widget.categories.firstWhere(
              (item) => item['category_id'] == _categoryId,
            )['category_name']
            as String;
    final venue =
        widget.venues.firstWhere(
              (item) => item['venue_id'] == _venueId,
            )['venue_name']
            as String;
    Navigator.pop(
      context,
      CampusEvent(
        id: existing?.id ?? 0,
        title: _title.text.trim(),
        category: category,
        startsAt: _startsAt,
        endsAt: _endsAt,
        venue: venue,
        host: widget.chapterName,
        description: _description.text.trim(),
        registrationUrl: _registrationUrl.text.trim(),
        posterUrl: _posterUrl.text.trim().isEmpty
            ? null
            : _posterUrl.text.trim(),
        posterAsset: existing?.posterAsset,
        state: existing == null ? ApprovalState.pending : existing.state,
        icon: _categoryIcon(category),
        color: _categoryColor(category),
        approvalHistory: existing?.approvalHistory ?? const [],
        chapter: widget.chapterName,
        categoryId: _categoryId,
        venueId: _venueId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: Text(widget.event == null ? 'Create an event' : 'Edit event'),
      content: SizedBox(
        width: 490,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _input(_title, 'Event name'),
                const SizedBox(height: 11),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Event type'),
                  items: widget.categories
                      .map(
                        (item) => DropdownMenuItem<int>(
                          value: item['category_id'] as int,
                          child: Text(item['category_name'] as String),
                        ),
                      )
                      .toList(),
                  validator: (value) =>
                      value == null ? 'Select an event category.' : null,
                  onChanged: (value) {
                    setState(() => _categoryId = value);
                  },
                ),
                const SizedBox(height: 11),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Organizing chapter',
                  ),
                  child: Text(
                    widget.chapterName.isEmpty
                        ? 'Assigned by your staff account'
                        : widget.chapterName,
                  ),
                ),
                const SizedBox(height: 11),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _venueId,
                  decoration: const InputDecoration(labelText: 'Location'),
                  items: widget.venues
                      .map(
                        (item) => DropdownMenuItem<int>(
                          value: item['venue_id'] as int,
                          child: Text(item['venue_name'] as String),
                        ),
                      )
                      .toList(),
                  validator: (value) =>
                      value == null ? 'Select an event location.' : null,
                  onChanged: (value) => setState(() => _venueId = value),
                ),
                const SizedBox(height: 11),
                _input(_description, 'Description', maxLines: 3),
                const SizedBox(height: 11),
                _input(
                  _registrationUrl,
                  'Registration link (optional)',
                  requiredField: false,
                ),
                const SizedBox(height: 11),
                _input(
                  _posterUrl,
                  'Portrait poster image URL (optional)',
                  helperText: 'Use the complete media-team poster; event details are not repeated on the card.',
                  requiredField: false,
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                        ),
                        label: Text(_shortDate(_startsAt)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(true),
                        child: Text('Start ${_clockTime(context, _startsAt)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(false),
                        child: Text('End ${_clockTime(context, _endsAt)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: _background,
          ),
          child: Text(
            widget.event == null ? 'Submit for review' : 'Save changes',
          ),
        ),
      ],
    );
  }

  Widget _input(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    String? helperText,
    bool requiredField = true,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(labelText: label, helperText: helperText),
      validator: (value) =>
          requiredField && (value == null || value.trim().isEmpty)
          ? 'Please enter $label.'
          : null,
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    required this.role,
    required this.profile,
    required this.savedCount,
    required this.onLogin,
    required this.onLogout,
    super.key,
  });

  final CampusRole role;
  final JsonMap? profile;
  final int savedCount;
  final VoidCallback onLogin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: const PageStorageKey('profile'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'YOUR SPACE',
                      style: TextStyle(
                        color: _accentSoft,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  _RoleMenu(role: role, onLogin: onLogin, onLogout: onLogout),
                ],
              ),
              const SizedBox(height: 9),
              const Text(
                'Profile',
                style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF34280F), _surface],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: _accent.withValues(alpha: 0.13)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 27,
                      backgroundColor: Color(0xFF34280F),
                      child: Icon(Icons.person_rounded, color: _accentSoft),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            role == CampusRole.visitor
                                ? 'Campus explorer'
                                : profile?['name'] as String? ?? roleName(role),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            role == CampusRole.visitor
                                ? 'TKM College of Engineering'
                                : profile?['email'] as String? ??
                                      roleName(role),
                            style: const TextStyle(color: _muted, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _ProfileStat(
                value: '$savedCount',
                label: 'Saved events',
                icon: Icons.bookmark_border_rounded,
              ),
              const SizedBox(height: 24),
              const _SectionTitle(title: 'Preferences'),
              const SizedBox(height: 11),
              const _AdminListTile(
                icon: Icons.notifications_none_rounded,
                title: 'Event reminders',
                subtitle: 'A heads-up before your plans',
              ),
              const _AdminListTile(
                icon: Icons.tune_rounded,
                title: 'Interests',
                subtitle: 'Choose what you want to discover',
              ),
              const _AdminListTile(
                icon: Icons.help_outline_rounded,
                title: 'Help & feedback',
                subtitle: 'We’d love to hear from you',
              ),
              const SizedBox(height: 15),
            ]),
          ),
        ),
      ],
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: _accentSoft),
          const SizedBox(width: 9),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
            ],
          ),
        ],
      ),
    );
  }
}

String _phaseLabel(EventPhase phase) => switch (phase) {
  EventPhase.upcoming => 'Upcoming events',
  EventPhase.happeningNow => 'Happening now',
  EventPhase.past => 'Past events',
};

Color _historyColor(String action) {
  if (action.contains('Return')) return const Color(0xFFF0C879);
  if (action.contains('Publish')) return const Color(0xFF8BC5A7);
  if (action.contains('Approve')) return _accent;
  return _accentSoft;
}

IconData _categoryIcon(String category) => switch (category) {
  'Academic' => Icons.lightbulb_outline_rounded,
  'Cultural' => Icons.music_note_rounded,
  'Technical' => Icons.code_rounded,
  'Sports' => Icons.sports_basketball_rounded,
  _ => Icons.groups_2_outlined,
};

Color _categoryColor(String category) => switch (category) {
  'Academic' => const Color(0xFF675447),
  'Cultural' => const Color(0xFF9B4C35),
  'Technical' => const Color(0xFF365F60),
  'Sports' => const Color(0xFF76562E),
  _ => const Color(0xFF3D624E),
};

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'GOOD MORNING';
  if (hour < 17) return 'GOOD AFTERNOON';
  return 'GOOD EVENING';
}

bool _sameDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

String _monthShort(int month) => const [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
][month - 1];

String _weekdayShort(int weekday) =>
    const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

String _weekdayLong(int weekday) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][weekday - 1];

String _shortDate(DateTime date) =>
    '${_weekdayShort(date.weekday)}, ${_monthShort(date.month)} ${date.day}';

String _longDate(DateTime date) =>
    '${_weekdayLong(date.weekday)}, ${_monthShort(date.month)} ${date.day}';

String _formatDateTime(DateTime date) =>
    '${_shortDate(date)} · ${_formatClock(date)}';

String _clockTime(BuildContext context, DateTime date) =>
    TimeOfDay.fromDateTime(date).format(context);

String _formatClock(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period';
}

String _timeRange(BuildContext context, DateTime start, DateTime end) =>
    '${TimeOfDay.fromDateTime(start).format(context)} – ${TimeOfDay.fromDateTime(end).format(context)}';
