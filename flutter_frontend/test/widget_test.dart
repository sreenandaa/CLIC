import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_frontend/api_client.dart';
import 'package:flutter_frontend/main.dart';

class FakeCampusApi implements CampusApiClient {
  FakeCampusApi()
    : events = demoEventsForTesting().map(_eventToJson).toList(),
      categories = const [
        {'category_id': 1, 'category_name': 'Academic'},
        {'category_id': 2, 'category_name': 'Cultural'},
        {'category_id': 3, 'category_name': 'Technical'},
        {'category_id': 4, 'category_name': 'Sports'},
        {'category_id': 5, 'category_name': 'Community'},
      ],
      venues = const [
        {'venue_id': 1, 'venue_name': 'Main Auditorium'},
        {'venue_id': 2, 'venue_name': 'Innovation Lab'},
        {'venue_id': 3, 'venue_name': 'Seminar Hall A'},
        {'venue_id': 4, 'venue_name': 'College Ground'},
        {'venue_id': 5, 'venue_name': 'College Open Stage'},
        {'venue_id': 6, 'venue_name': 'Seminar Hall B'},
        {'venue_id': 7, 'venue_name': 'East Gate Lawn'},
        {'venue_id': 8, 'venue_name': 'Central Courtyard'},
      ],
      chapters = const [
        {'chapter_id': 1, 'chapter_name': 'Design Society'},
        {'chapter_id': 2, 'chapter_name': 'Eco Club'},
      ];

  final List<JsonMap> events;
  final List<JsonMap> categories;
  final List<JsonMap> venues;
  final List<JsonMap> chapters;
  final List<JsonMap> accounts = [];
  final List<JsonMap> logs = [];
  JsonMap? profile;
  bool requireFinalApproval = true;
  bool allowFastTrack = true;
  int nextId = 10;

  @override
  Future<JsonMap> login(String email, String password) async {
    final role = switch (email) {
      'head@example.com' => 'CHAPTER_HEAD',
      'approver@example.com' => 'APPROVER',
      'admin@example.com' => 'ADMIN',
      _ => throw const CampusApiException(401, 'Invalid staff credentials.'),
    };
    profile = {
      'user_id': switch (role) {
        'CHAPTER_HEAD' => 101,
        'APPROVER' => 102,
        _ => 103,
      },
      'name': switch (role) {
        'CHAPTER_HEAD' => 'Mira Thomas',
        'APPROVER' => 'Arun Nair',
        _ => 'Campus Administrator',
      },
      'email': email,
      'role': role,
      'chapter_id': role == 'CHAPTER_HEAD' ? 1 : null,
      'chapter_name': role == 'CHAPTER_HEAD' ? 'Design Society' : null,
    };
    _recordLog('Logged in');
    return profile!;
  }

  @override
  Future<JsonMap?> restoreSession() async => profile;

  @override
  Future<void> logout() async {
    _recordLog('Logged out');
    profile = null;
  }

  @override
  Future<List<JsonMap>> listEvents() async {
    final role = profile?['role'];
    final currentUserId = profile?['user_id'];
    return events.where((event) {
      if (role == 'APPROVER' || role == 'ADMIN') return true;
      return event['status'] == 'PUBLISHED' ||
          (role == 'CHAPTER_HEAD' && event['created_by_id'] == currentUserId);
    }).toList();
  }

  @override
  Future<List<JsonMap>> listCategories() async => categories;

  @override
  Future<List<JsonMap>> listVenues() async => venues;

  @override
  Future<List<JsonMap>> listChapters() async => chapters;

  @override
  Future<JsonMap> createEvent(JsonMap payload) async {
    final event = _eventFromPayload(nextId++, payload);
    events.add(event);
    return event;
  }

  @override
  Future<JsonMap> updateEvent(int id, JsonMap payload) async {
    final event = events.firstWhere((item) => item['id'] == id);
    final resubmitting =
        event['status'] == 'RETURNED' || event['status'] == 'REJECTED';
    event.addAll(payload);
    if (resubmitting) {
      event['status'] = 'PENDING';
      event['review_memo'] = '';
    }
    _appendHistory(event, resubmitting ? 'Resubmitted event' : 'Event updated');
    return event;
  }

  @override
  Future<void> deleteEvent(int id) async {
    events.removeWhere((event) => event['id'] == id);
  }

  @override
  Future<JsonMap> reviewEvent(
    int id,
    EventReviewAction action, {
    String memo = '',
  }) async {
    final event = events.firstWhere((item) => item['id'] == id);
    final status = switch (action) {
      EventReviewAction.approve =>
        requireFinalApproval ? 'APPROVED' : 'PUBLISHED',
      EventReviewAction.returnForChanges => 'RETURNED',
      EventReviewAction.reject => 'REJECTED',
    };
    event['status'] = status;
    event['review_memo'] = memo;
    final actionName = switch (action) {
      EventReviewAction.approve =>
        requireFinalApproval
            ? 'Approved event'
            : 'Approved and published event',
      EventReviewAction.returnForChanges => 'Returned for changes',
      EventReviewAction.reject => 'Rejected event',
    };
    _appendHistory(event, actionName, memo: memo);
    return event;
  }

  @override
  Future<JsonMap> publishEvent(int id, {required bool fastTrack}) async {
    final event = events.firstWhere((item) => item['id'] == id);
    event['status'] = 'PUBLISHED';
    event['is_approved_tick'] = true;
    _appendHistory(
      event,
      fastTrack ? 'Fast-tracked and published' : 'Published event',
    );
    return event;
  }

  @override
  Future<JsonMap> setFeatured(int id, bool featured) async {
    for (final event in events) {
      event['is_featured'] = event['id'] == id && featured;
    }
    final event = events.firstWhere((item) => item['id'] == id);
    _appendHistory(event, featured ? 'Featured event' : 'Unfeatured event');
    return event;
  }

  @override
  Future<List<JsonMap>> listAccounts() async => accounts;

  @override
  Future<JsonMap> createAccount(JsonMap payload) async {
    final account = Map<String, dynamic>.from(payload)
      ..remove('password')
      ..['user_id'] = 200 + accounts.length;
    accounts.add(account);
    return account;
  }

  @override
  Future<List<JsonMap>> listAccessLogs() async => logs;

  @override
  Future<JsonMap> getWorkflowSettings() async => {
    'require_final_approval': requireFinalApproval,
    'allow_fast_track': allowFastTrack,
  };

  @override
  Future<JsonMap> updateWorkflowSettings(JsonMap payload) async {
    requireFinalApproval =
        payload['require_final_approval'] as bool? ?? requireFinalApproval;
    allowFastTrack = payload['allow_fast_track'] as bool? ?? allowFastTrack;
    return getWorkflowSettings();
  }

  void _recordLog(String action) {
    logs.insert(0, {
      'actor': profile?['name'] ?? 'Staff',
      'action': action,
      'at': DateTime.now().toIso8601String(),
      'ip_address': '127.0.0.1',
    });
  }

  JsonMap _eventFromPayload(int id, JsonMap payload) {
    final categoryId = payload['category_id'] as int;
    final venueId = payload['venue_id'] as int;
    return {
      'id': id,
      ...payload,
      'status': 'PENDING',
      'is_approved_tick': false,
      'is_featured': false,
      'chapter_id': 1,
      'chapter_name': profile?['chapter_name'] ?? 'Design Society',
      'host': profile?['chapter_name'] ?? 'Design Society',
      'created_by_id': profile?['user_id'],
      'created_by_name': profile?['name'],
      'approved_by_id': null,
      'approved_by_name': null,
      'category_name': categories.firstWhere(
        (item) => item['category_id'] == categoryId,
      )['category_name'],
      'venue_name': venues.firstWhere(
        (item) => item['venue_id'] == venueId,
      )['venue_name'],
      'review_memo': '',
      'created_at': DateTime.now().toIso8601String(),
      'approved_at': null,
      'approval_history': [_historyEntry('Event created')],
    };
  }

  void _appendHistory(JsonMap event, String action, {String memo = ''}) {
    event['approval_history'] = [
      ...event['approval_history'] as List<dynamic>,
      _historyEntry(action, memo: memo),
    ];
  }

  JsonMap _historyEntry(String action, {String memo = ''}) => {
    'actor': profile?['name'] ?? 'Staff',
    'action': action,
    'at': DateTime.now().toIso8601String(),
    'memo': memo,
  };
}

JsonMap _eventToJson(CampusEvent event) {
  final categoryIds = {
    'Academic': 1,
    'Cultural': 2,
    'Technical': 3,
    'Sports': 4,
    'Community': 5,
  };
  final venueIds = {
    'Main Auditorium': 1,
    'Innovation Lab': 2,
    'Seminar Hall A': 3,
    'College Ground': 4,
    'College Open Stage': 5,
    'Seminar Hall B': 6,
    'East Gate Lawn': 7,
    'Central Courtyard': 8,
  };
  return {
    'id': event.id,
    'title': event.title,
    'description': event.description,
    'starts_at': event.startsAt.toIso8601String(),
    'ends_at': event.endsAt.toIso8601String(),
    'poster_url': event.posterUrl ?? '',
    'registration_url': event.registrationUrl,
    'status': event.state.name.toUpperCase(),
    'is_approved_tick': event.state == ApprovalState.approved,
    'is_featured': event.isFeatured,
    'chapter_id': 1,
    'chapter_name': event.chapter,
    'created_by_id': event.id == 6 ? 101 : null,
    'created_by_name': event.id == 6 ? 'Mira Thomas' : event.host,
    'approved_by_id': null,
    'approved_by_name': null,
    'category_id': categoryIds[event.category],
    'category_name': event.category,
    'venue_id': venueIds[event.venue],
    'venue_name': event.venue,
    'host': event.host,
    'review_memo':
        event.approvalHistory
            .where((entry) => entry.memo != null)
            .lastOrNull
            ?.memo ??
        '',
    'created_at': DateTime.now().toIso8601String(),
    'approved_at': null,
    'approval_history': event.approvalHistory
        .map(
          (entry) => {
            'actor': entry.actor,
            'action': entry.action,
            'at': entry.at.toIso8601String(),
            'memo': entry.memo,
          },
        )
        .toList(),
  };
}

void main() {
  Future<void> setPhoneViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> setWideViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<FakeCampusApi> launchApp(WidgetTester tester) async {
    final api = FakeCampusApi();
    await tester.pumpWidget(CampusApp(apiClient: api));
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> loginAs(WidgetTester tester, String role) async {
    final credentials = switch (role) {
      'Chapter head' => ('head@example.com', 'CHAPTER_HEAD'),
      'Approver' || 'Reviewer' => ('approver@example.com', 'APPROVER'),
      'Administrator' => ('admin@example.com', 'ADMIN'),
      _ => throw ArgumentError.value(role, 'role'),
    };
    final tooltip = find.byTooltip(
      role == 'Chapter head' || role == 'Approver' || role == 'Reviewer'
          ? 'Staff login'
          : 'Staff login',
    );
    await tester.tap(tooltip.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Staff login').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), credentials.$1);
    await tester.enterText(find.byType(TextFormField).at(1), 'test-password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    if (credentials.$2 == 'ADMIN') {
      await tester.tap(find.text('Staff'));
      await tester.pumpAndSettle();
      expect(find.text('System administration'), findsOneWidget);
    }
  }

  Future<void> logout(WidgetTester tester) async {
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
  }

  testWidgets('public feed loads API events and filters by name and phase', (
    tester,
  ) async {
    await setPhoneViewport(tester);
    await launchApp(tester);

    expect(find.text('Find your next\ncampus moment.'), findsOneWidget);
    expect(find.text('Upcoming events'), findsOneWidget);
    expect(find.bySemanticsLabel('TKMCE Central Library logo'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);

    await tester.tap(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'open mic');
    await tester.pumpAndSettle();
    expect(find.text('Open Mic Night'), findsOneWidget);
    expect(find.text('Ideas in Motion'), findsNothing);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Past events'));
    await tester.tap(find.text('Past events'));
    await tester.pumpAndSettle();
    expect(find.text('New Semester Welcome'), findsOneWidget);
  });

  testWidgets(
    'event details show server approval history and registration URL',
    (tester) async {
      await setPhoneViewport(tester);
      await launchApp(tester);
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -850),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Mic Night').first);
      await tester.pumpAndSettle();

      expect(find.text('Approval history'), findsOneWidget);
      expect(
        find.text('https://campus.example/events/open-mic'),
        findsOneWidget,
      );
      expect(find.text('Published event'), findsOneWidget);
      expect(find.textContaining('Event created'), findsOneWidget);
      expect(find.text('Open registration'), findsOneWidget);
    },
  );

  testWidgets('chapter head creates an event through the API client', (
    tester,
  ) async {
    await setPhoneViewport(tester);
    final api = await launchApp(tester);
    await loginAs(tester, 'Chapter head');
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an event'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'New Prototype Event',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'A test event for the campus.',
    );
    await tester.ensureVisible(find.text('Submit for review'));
    await tester.tap(find.text('Submit for review'));
    await tester.pumpAndSettle();

    expect(
      api.events.any((event) => event['title'] == 'New Prototype Event'),
      isTrue,
    );
    expect(find.text('New Prototype Event'), findsOneWidget);
    expect(find.text('PENDING REVIEW'), findsWidgets);
  });

  testWidgets('approver return memo is shown and head resubmits then deletes', (
    tester,
  ) async {
    await setPhoneViewport(tester);
    final api = await launchApp(tester);
    await loginAs(tester, 'Approver');
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Return with memo').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Please confirm the room booking.',
    );
    await tester.tap(find.text('Return event'));
    await tester.pumpAndSettle();
    expect(
      api.events.firstWhere((event) => event['id'] == 6)['review_memo'],
      'Please confirm the room booking.',
    );
    final history =
        api.events.firstWhere((event) => event['id'] == 6)['approval_history']
            as List<dynamic>;
    expect(history.last['memo'], 'Please confirm the room booking.');
    expect(
      CampusEvent.fromJson(api.events.firstWhere((event) => event['id'] == 6))
          .approvalHistory
          .last
          .memo,
      'Please confirm the room booking.',
    );
    await logout(tester);
    await loginAs(tester, 'Chapter head');
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Designing for Everyone'));
    expect(
      find.textContaining('Please confirm the room booking'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byTooltip('Edit').first);
    await tester.tap(find.byTooltip('Edit').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Updated Design Workshop',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final updated = api.events.firstWhere(
      (event) => event['title'] == 'Updated Design Workshop',
    );
    expect(updated['status'], 'PENDING');
    expect(updated['review_memo'], '');
    expect(find.text('PENDING REVIEW'), findsWidgets);
    await tester.ensureVisible(find.byTooltip('Delete event').first);
    await tester.tap(find.byTooltip('Delete event').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete event'));
    await tester.pumpAndSettle();
    expect(api.events.any((event) => event['id'] == updated['id']), isFalse);
  });

  testWidgets(
    'admin can manage workflow, publish, feature, and view audit logs',
    (tester) async {
      await setPhoneViewport(tester);
      final api = await launchApp(tester);
      await loginAs(tester, 'Approver');
      await tester.tap(find.text('Staff'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Approve').first);
      await tester.tap(find.text('Approve').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve').last);
      await tester.pumpAndSettle();
      expect(
        api.events.firstWhere((event) => event['id'] == 6)['status'],
        'APPROVED',
      );
      await logout(tester);
      await loginAs(tester, 'Administrator');
      await tester.tap(find.text('Workflow'));
      await tester.pumpAndSettle();

      expect(find.text('Require final approval'), findsOneWidget);
      await tester.tap(find.text('Require final approval'));
      await tester.pumpAndSettle();
      expect(api.requireFinalApproval, isFalse);

      await tester.tap(find.text('Events'));
      await tester.pumpAndSettle();
      expect(find.text('Designing for Everyone'), findsOneWidget);
      expect(find.text('APPROVED'), findsOneWidget);
      await tester.ensureVisible(find.text('Publish'));
      await tester.tap(find.text('Publish').first);
      await tester.pumpAndSettle();
      expect(
        api.events.firstWhere((event) => event['id'] == 6)['status'],
        'PUBLISHED',
      );

      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -1600),
      );
      await tester.pumpAndSettle();
      final publishedEventCard = find.byKey(
        const ValueKey('workflow-event-card-6'),
      );
      await tester.ensureVisible(publishedEventCard);
      await tester.tap(
        find.descendant(
          of: publishedEventCard,
          matching: find.byTooltip('Feature'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        api.events.firstWhere((event) => event['id'] == 6)['is_featured'],
        isTrue,
      );
    },
  );

  testWidgets('admin can add staff and inspect real access audit records', (
    tester,
  ) async {
    await setPhoneViewport(tester);
    final api = await launchApp(tester);
    await loginAs(tester, 'Administrator');

    await tester.tap(find.text('Logs'));
    await tester.pumpAndSettle();
    expect(find.text('Security audit log'), findsOneWidget);
    expect(find.textContaining('Logged in'), findsWidgets);
    expect(find.textContaining('IP 127.0.0.1'), findsWidgets);

    await tester.tap(find.text('Accounts').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Demo Staff');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'staff@example.com',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Temporary-password-123!',
    );
    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();

    expect(api.accounts.single['name'], 'Demo Staff');
    expect(find.text('Demo Staff'), findsOneWidget);
  });

  testWidgets('event cards retain responsive list and grid layouts', (
    tester,
  ) async {
    await setPhoneViewport(tester);
    await launchApp(tester);

    final listCard = tester.getSize(find.byKey(const ValueKey('event-card-3')));
    final listPoster = tester.getSize(
      find.byKey(const ValueKey('event-poster-3')),
    );
    expect(listCard.width, greaterThan(listCard.height));
    expect(listPoster.width, 68);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -850),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Grid view'));
    await tester.pumpAndSettle();
    final gridPoster = tester.getSize(
      find.byKey(const ValueKey('event-poster-3')),
    );
    expect(gridPoster.width, greaterThan(listPoster.width));
    expect(gridPoster.height, closeTo(gridPoster.width / 0.72, 1));
  });

  testWidgets('desktop schedule opens a compact two-column event dialog', (
    tester,
  ) async {
    await setWideViewport(tester);
    await launchApp(tester);
    await tester.tap(find.text('Schedule').last);
    await tester.pumpAndSettle();

    final scheduleCard = find.byKey(const ValueKey('schedule-card-2'));
    expect(scheduleCard, findsOneWidget);
    expect(tester.getSize(scheduleCard).width, lessThanOrEqualTo(760));
    await tester.tap(
      find.descendant(
        of: scheduleCard,
        matching: find.byTooltip('View event details'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(
      tester.getSize(find.byType(EventDetailsSheet)).width,
      lessThan(1440),
    );
    await tester.tap(find.byTooltip('Back to events'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });
}
