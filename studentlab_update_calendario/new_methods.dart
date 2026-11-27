  // v50: calendario didattico e festività direttamente sui giorni.
  bool get _isUnict =>
      _university == null ||
      (_university ?? '').toLowerCase().contains('catania') ||
      (_university ?? '').toLowerCase() == 'unict';

  /// Eventi del server più i periodi del calendario didattico (solo UniCT),
  /// senza doppioni (stesso titolo e stesso inizio).
  List<Map<String, dynamic>> _monthEvents() {
    final List<Map<String, dynamic>> all = List<Map<String, dynamic>>.of(_events);
    if (_isUnict) {
      final Set<String> seen = {
        for (final e in _events) '${'${e['title']}'.toLowerCase()}|${'${e['starts_at']}'.split('T').first}',
      };
      for (final e in academicPeriodEvents()) {
        final String key = '${'${e['title']}'.toLowerCase()}|${'${e['starts_at']}'.split('T').first}';
        if (!seen.contains(key)) all.add(e);
      }
    }
    return all.where((e) => _kind == null || e['kind'] == _kind || e['synthetic'] == true).toList();
  }

  Future<void> _openCalendarDay(DateTime day, List<Map<String, dynamic>> events, String? holiday) async {
    setState(() => _selectedDay = day);
    final p = context.palette;
    final periods = events.where((e) => e['synthetic'] == true).toList();
    final real = events.where((e) => e['synthetic'] != true).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.eleganceDeepNavy,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.78,
        child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 18, 8, 12),
            child: Row(children: [
              Expanded(child: Text(calendarLong(day), style: TextStyle(
                color: p.pureWhite, fontSize: 18, fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Chiudi', icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(sheetContext)),
            ])),
          Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            if (holiday != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Icon(Icons.celebration_rounded, color: SlTone.danger.resolve(p), size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Festività · $holiday',
                      style: TextStyle(color: SlTone.danger.resolve(p), fontWeight: FontWeight.w700))),
                ]),
              ),
            for (final e in periods)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(
                    color: (calendarKinds[e['kind']]?.$3 ?? SlTone.neutral).resolve(p), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${e['title']} · ${calendarWhen(e)}',
                      style: TextStyle(color: p.pureWhite.withValues(alpha: 0.85), fontSize: 13))),
                ]),
              ),
            if (holiday != null || periods.isNotEmpty) const SizedBox(height: 8),
            if (real.isEmpty && holiday == null && periods.isEmpty)
              const SlEmptyState(icon: Icons.event_busy_outlined,
                  title: 'Nessun evento', message: 'Non ci sono eventi per questo giorno.'),
            for (final event in real)
              CalendarEventCard(event: event, onTap: () {
                Navigator.pop(sheetContext);
                _open(event);
              }),
          ])),
        ]),
      )),
    );
  }

  Widget _monthGrid() {
    final p = context.palette;
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final offset = first.weekday - 1;
    final holidays = holidaysOfMonth(_month.year, _month.month, catania: _isUnict);
    final Color holidayColor = SlTone.danger.resolve(p);
    final Map<int, List<Map<String, dynamic>>> byDay = {};
    for (final e in _monthEvents()) {
      final start = calendarDate(e['starts_at']);
      final end = calendarDate(e['ends_at']) ?? start;
      if (start == null || end == null) continue;
      for (var d = 1; d <= days; d++) {
        final day = DateTime(_month.year, _month.month, d);
        if (!day.isBefore(DateTime(start.year, start.month, start.day)) &&
            !day.isAfter(DateTime(end.year, end.month, end.day))) {
          byDay.putIfAbsent(d, () => []).add(e);
        }
      }
    }
    final selected = _selectedDay;
    final now = DateTime.now();
    bool isToday(int d) => now.day == d && now.month == _month.month && now.year == _month.year;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text('${calendarMonths[_month.month - 1][0].toUpperCase()}${calendarMonths[_month.month - 1].substring(1)} ${_month.year}',
              style: TextStyle(color: p.pureWhite, fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () {
            setState(() {
              _month = DateTime(now.year, now.month);
              _selectedDay = null;
            });
            _load();
          },
          child: const Text('Oggi'),
        ),
        IconButton(
          tooltip: 'Mese precedente',
          onPressed: () {
            setState(() {
              _month = DateTime(_month.year, _month.month - 1);
              _selectedDay = null;
            });
            _load();
          },
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        IconButton(
          tooltip: 'Mese successivo',
          onPressed: () {
            setState(() {
              _month = DateTime(_month.year, _month.month + 1);
              _selectedDay = null;
            });
            _load();
          },
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(child: Center(child: Text(const ['L', 'M', 'M', 'G', 'V', 'S', 'D'][i],
              style: SlText.mono(p, size: 11, color: i == 6 ? holidayColor : null)))),
      ]),
      const SizedBox(height: 4),
      LayoutBuilder(builder: (context, constraints) {
        final bool wide = constraints.maxWidth / 7 >= 92;
        return GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
          childAspectRatio: wide ? 1.05 : 0.78,
          children: [
            for (var i = 0; i < offset; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++) _dayCell(
              d: d,
              events: byDay[d] ?? const <Map<String, dynamic>>[],
              holiday: holidays[d],
              sunday: DateTime(_month.year, _month.month, d).weekday == DateTime.sunday,
              today: isToday(d),
              selected: selected?.day == d && selected?.month == _month.month,
              wide: wide,
              holidayColor: holidayColor,
            ),
          ],
        );
      }),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 6, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.celebration_rounded, size: 11, color: holidayColor),
          const SizedBox(width: 5),
          Text('Festività', style: SlText.muted(p).copyWith(fontSize: 11)),
        ]),
        for (final k in calendarKinds.entries)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: k.value.$3.resolve(p), shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text(k.value.$1, style: SlText.muted(p).copyWith(fontSize: 11)),
          ]),
      ]),
    ]);
  }

  /// Un giorno del mese: numero (rosso nelle festività e la domenica), bande
  /// colorate dei periodi (lezioni, sessioni, pause…), pallini degli eventi e,
  /// su schermi larghi, il nome della festività o del primo evento.
  Widget _dayCell({
    required int d,
    required List<Map<String, dynamic>> events,
    required String? holiday,
    required bool sunday,
    required bool today,
    required bool selected,
    required bool wide,
    required Color holidayColor,
  }) {
    final p = context.palette;
    final periods = events.where((e) => e['synthetic'] == true || e['all_day'] == true).toList();
    final points = events.where((e) => e['synthetic'] != true).map((e) => '${e['kind']}').toSet().take(4).toList();
    final List<Color> bands = periods
        .map((e) => (calendarKinds[e['kind']]?.$3 ?? SlTone.neutral).resolve(p))
        .toSet()
        .take(3)
        .toList();
    final String? label = holiday ??
        (events.isEmpty ? null : '${(events.firstWhere((e) => e['synthetic'] != true, orElse: () => events.first))['title']}');
    final Color base = holiday != null
        ? holidayColor.withValues(alpha: 0.12)
        : bands.isNotEmpty
            ? bands.first.withValues(alpha: 0.07)
            : Colors.transparent;
    return Material(
      color: selected ? p.skyBlue.withValues(alpha: 0.18) : base,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected
              ? p.skyBlue.withValues(alpha: 0.6)
              : today
                  ? p.skyBlue.withValues(alpha: 0.9)
                  : Colors.transparent,
          width: today ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openCalendarDay(DateTime(_month.year, _month.month, d), events, holiday),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text('$d',
                  style: TextStyle(
                    color: holiday != null || sunday ? holidayColor : p.pureWhite,
                    fontSize: 13,
                    fontWeight: today || holiday != null ? FontWeight.w800 : FontWeight.w500,
                  )),
              const Spacer(),
              if (holiday != null) Icon(Icons.celebration_rounded, size: 11, color: holidayColor),
            ]),
            if (wide && label != null) ...[
              const SizedBox(height: 2),
              Expanded(
                child: Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: holiday != null ? holidayColor : p.pureWhite.withValues(alpha: 0.78),
                      fontSize: 10,
                      height: 1.15,
                      fontWeight: holiday != null ? FontWeight.w700 : FontWeight.w500,
                    )),
              ),
            ] else
              const Spacer(),
            if (points.isNotEmpty)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final k in points)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: (calendarKinds[k]?.$3 ?? SlTone.neutral).resolve(p),
                      shape: BoxShape.circle,
                    ),
                  ),
              ]),
            const SizedBox(height: 3),
            Row(children: [
              for (final c in bands)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
