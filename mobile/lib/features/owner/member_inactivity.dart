/// A previous visitor is flagged after 14 full days; a member with no visit
/// is flagged once their registration has reached 14 full days.
bool isMemberInactive({
  required DateTime now,
  required DateTime? lastVisit,
  required DateTime? registeredAt,
}) {
  const threshold = Duration(days: 14);
  if (lastVisit != null) return now.difference(lastVisit) > threshold;
  return registeredAt != null && now.difference(registeredAt) >= threshold;
}
