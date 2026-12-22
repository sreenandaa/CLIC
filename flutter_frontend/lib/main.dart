import 'package:flutter/material.dart';

void main() {
  runApp(const CampusApp());
}

const Color bg = Color(0xFF080D20);
const Color cardColor = Color(0xFF151D3B);
const Color purple = Color(0xFF6547F5);
const Color muted = Color(0xFF929BB8);

class CampusApp extends StatelessWidget {
  const CampusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Campus Updates',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          brightness: Brightness.dark,
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class CampusEvent {
  final String title;
  final String category;
  final String date;
  final String time;
  final String venue;
  final String description;
  final IconData icon;
  final Color color;

  const CampusEvent({
    required this.title,
    required this.category,
    required this.date,
    required this.time,
    required this.venue,
    required this.description,
    required this.icon,
    required this.color,
  });
}

const List<CampusEvent> events = [
  CampusEvent(
    title: 'Research Seminar',
    category: 'ACADEMIC',
    date: 'Today, Dec 20',
    time: '10:00 AM',
    venue: 'Main Auditorium',
    description: 'An interactive research seminar featuring discussions on emerging technologies and innovation.',
    icon: Icons.school,
    color: Color(0xFF5145C8),
  ),
  CampusEvent(
    title: 'Open Mic Night',
    category: 'CULTURAL',
    date: 'Dec 22, 2026',
    time: '5:00 PM',
    venue: 'College Open Stage',
    description: 'An evening of music, poetry, stand-up comedy and creative performances.',
    icon: Icons.mic,
    color: Color(0xFF087D91),
  ),
  CampusEvent(
    title: 'Coding Contest',
    category: 'TECHNICAL',
    date: 'Dec 24, 2026',
    time: '9:30 AM',
    venue: 'Computer Lab',
    description: 'Put your programming skills to the test in an exciting campus coding competition.',
    icon: Icons.code,
    color: Color(0xFFAD653C),
  ),
  CampusEvent(
    title: 'Sports Meet',
    category: 'SPORTS',
    date: 'Dec 27, 2026',
    time: '8:00 AM',
    venue: 'College Ground',
    description: 'A campus-wide celebration of sports and teamwork.',
    icon: Icons.sports_basketball,
    color: Color(0xFF277B57),
  ),
];

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int selectedPage = 0;
  String selectedFilter = 'Today';

  void openEvent(CampusEvent event) {
    showModalBottomSheet(
      context: context,
      backgroundColor: cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => EventDetails(event: event),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        filter: selectedFilter,
        onFilterChanged: (value) {
          setState(() => selectedFilter = value);
        },
        onEventTap: openEvent,
      ),
      CalendarPage(onEventTap: openEvent),
      ProfilePage(),
    ];

    return Scaffold(
      body: SafeArea(child: pages[selectedPage]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF111831),
        indicatorColor: purple.withOpacity(0.25),
        selectedIndex: selectedPage,
        onDestinationSelected: (index) {
          setState(() => selectedPage = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: purple),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month, color: purple),
            label: 'Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: purple),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ---------------- HOME PAGE ----------------

class HomePage extends StatelessWidget {
  final String filter;
  final Function(String) onFilterChanged;
  final Function(CampusEvent) onEventTap;

  const HomePage({
    super.key,
    required this.filter,
    required this.onFilterChanged,
    required this.onEventTap,
  });

  @override
  Widget build(BuildContext context) {
    List<CampusEvent> filteredEvents;

    if (filter == 'Today') {
      filteredEvents = events.take(1).toList();
    } else if (filter == 'This Week') {
      filteredEvents = events;
    } else {
      filteredEvents = events;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),

          const Text(
            'TKM College of Engineering',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 5),

          const Text(
            'Your campus, all in one place.',
            style: TextStyle(color: muted, fontSize: 13),
          ),

          const SizedBox(height: 25),

          // Featured event

          // Featured Events - Portrait Poster Carousel
          SizedBox(
            height: 285,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];

                return GestureDetector(
                  onTap: () => onEventTap(event),
                  child: Container(
                    width: 205,
                    margin: const EdgeInsets.only(right: 14),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Poster placeholder
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [event.color, bg],
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              event.icon,
                              size: 85,
                              color: Colors.white.withOpacity(0.25),
                            ),
                          ),
                        ),

                        // Bottom event information
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.95),
                                ],
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  event.category,
                                  style: const TextStyle(
                                    color: Color(0xFFB9A9FF),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  event.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_today,
                                      size: 12,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        event.date,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Featured badge
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: purple,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'FEATURED',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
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

          const SizedBox(height: 28),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Campus Updates',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              TextButton(
                onPressed: () => onFilterChanged('This Week'),
                child: const Text('See all', style: TextStyle(color: purple)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Filter buttons
          Row(
            children: ['Today', 'This Week', 'Calendar'].map((item) {
              final active = filter == item;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    onFilterChanged(item);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 7),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: active ? purple : cardColor,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Center(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          if (filter == 'Calendar')
            const Text(
              'Open the Events tab to explore the full calendar.',
              style: TextStyle(color: muted),
            ),

          ...filteredEvents.map(
            (event) => EventCard(event: event, onTap: () => onEventTap(event)),
          ),
        ],
      ),
    );
  }
}

// ---------------- EVENT CARD ----------------

class EventCard extends StatelessWidget {
  final CampusEvent event;
  final VoidCallback onTap;

  const EventCard({super.key, required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(
          children: [
            Container(
              height: 82,
              width: 82,
              decoration: BoxDecoration(
                color: event.color.withOpacity(0.25),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(event.icon, size: 37, color: Colors.white70),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.category,
                    style: const TextStyle(
                      color: Color(0xFFAC9BFF),
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    event.date,
                    style: const TextStyle(fontSize: 11, color: muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${event.time} • ${event.venue}',
                    style: const TextStyle(fontSize: 10, color: muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.bookmark_border, color: muted, size: 20),
          ],
        ),
      ),
    );
  }
}

// ---------------- EVENT DETAILS ----------------

class EventDetails extends StatelessWidget {
  final CampusEvent event;

  const EventDetails({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 25,
        bottom: MediaQuery.of(context).viewInsets.bottom + 30,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              height: 4,
              width: 42,
              decoration: BoxDecoration(
                color: muted,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 25),
          Icon(event.icon, size: 50, color: event.color),
          const SizedBox(height: 17),
          Text(
            event.category,
            style: const TextStyle(color: purple, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            event.title,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 17),
          Text(
            event.description,
            style: const TextStyle(color: muted, height: 1.6),
          ),
          const SizedBox(height: 20),
          DetailRow(icon: Icons.calendar_month, text: event.date),
          DetailRow(icon: Icons.access_time, text: event.time),
          DetailRow(icon: Icons.location_on, text: event.venue),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                padding: const EdgeInsets.all(15),
              ),
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    );
  }
}

class DetailRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const DetailRow({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, color: purple, size: 19),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(color: muted)),
        ],
      ),
    );
  }
}

// ---------------- CALENDAR PAGE ----------------

class CalendarPage extends StatefulWidget {
  final Function(CampusEvent) onEventTap;

  const CalendarPage({super.key, required this.onEventTap});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime currentMonth = DateTime(2026, 12);
  int selectedDay = 20;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(
      currentMonth.year,
      currentMonth.month + 1,
      0,
    ).day;

    final firstWeekday = DateTime(
      currentMonth.year,
      currentMonth.month,
      1,
    ).weekday;

    final monthName = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][currentMonth.month - 1];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            'Events Calendar',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 7),
          const Text(
            'Stay updated with campus activities.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 25),

          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          currentMonth = DateTime(
                            currentMonth.year,
                            currentMonth.month - 1,
                          );
                          selectedDay = 1;
                        });
                      },
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      '$monthName ${currentMonth.year}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          currentMonth = DateTime(
                            currentMonth.year,
                            currentMonth.month + 1,
                          );
                          selectedDay = 1;
                        });
                      },
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                      .map(
                        (day) => Expanded(
                          child: Center(
                            child: Text(
                              day,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),

                const SizedBox(height: 12),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: ((firstWeekday - 1 + daysInMonth + 6) ~/ 7) * 7,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 9,
                    crossAxisSpacing: 5,
                  ),
                  itemBuilder: (context, index) {
                    final day = index - firstWeekday + 2;

                    if (day < 1 || day > daysInMonth) {
                      return const SizedBox();
                    }

                    final selected = selectedDay == day;

                    // Sample event dates
                    final hasEvent =
                        currentMonth.month == 12 &&
                        [20, 22, 24, 27].contains(day);

                    return GestureDetector(
                      onTap: () {
                        setState(() => selectedDay = day);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected ? purple : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (hasEvent)
                              Container(
                                height: 4,
                                width: 4,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFFAD9AFF),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Text(
            'Events on $monthName $selectedDay',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 16),

          ...events
              .where((event) {
                if (currentMonth.month != 12 || currentMonth.year != 2026) {
                  return false;
                }
                return event.date.contains('Dec $selectedDay') ||
                    (selectedDay == 20 && event.date.contains('Today'));
              })
              .map(
                (event) => EventCard(
                  event: event,
                  onTap: () => widget.onEventTap(event),
                ),
              ),

          if (currentMonth.month != 12 ||
              ![20, 22, 24, 27].contains(selectedDay))
            const Text(
              'No events scheduled for this date.',
              style: TextStyle(color: muted),
            ),
        ],
      ),
    );
  }
}

// ---------------- PROFILE PAGE ----------------

class ProfilePage extends StatelessWidget {
  ProfilePage({super.key});

  Widget profileOption(IconData icon, String title) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: purple),
          const SizedBox(width: 15),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          const Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 15),
          const Text(
            'Your Profile',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 28),

          Center(
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 43,
                  backgroundColor: purple,
                  child: Icon(Icons.person, size: 45, color: Colors.white),
                ),
                const SizedBox(height: 13),
                const Text(
                  'Student Name',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                const Text(
                  'student@tkmce.ac.in',
                  style: TextStyle(color: muted),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          const Text(
            'Your details',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),

          profileOption(Icons.school_outlined, 'Department'),
          profileOption(Icons.badge_outlined, 'Year of Study'),
          profileOption(Icons.notifications_outlined, 'Notifications'),
          profileOption(Icons.settings_outlined, 'Settings'),
          profileOption(Icons.help_outline, 'Help & Support'),
          profileOption(Icons.logout, 'Log Out'),
        ],
      ),
    );
  }
}
