/// Orders competing sounds and invalidates work that is still awaiting I/O.
class AudioArbiter {
  int _serial = 0;
  final _leases = <String, ({int ticket, int priority, DateTime until})>{};

  int? acquire(String channel, int priority, DateTime now, Duration hold) {
    final old = _leases[channel];
    if (old != null && now.isBefore(old.until) && priority < old.priority) return null;
    final ticket = ++_serial;
    _leases[channel] = (ticket: ticket, priority: priority, until: now.add(hold));
    return ticket;
  }

  bool isCurrent(String channel, int ticket) => _leases[channel]?.ticket == ticket;
  void invalidateAll() => _leases.clear();
  void invalidate(String channel) => _leases.remove(channel);
}
