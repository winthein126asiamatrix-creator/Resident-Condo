/// Normalizes the cancellation aliases the backend may use.
///
/// The Parking parser already recognises `cancelled`, while some screens
/// compared against `cancel`. All three spellings mean the same terminal state.
bool isCancelledState(Object? value) {
  final normalized = '$value'.trim().toLowerCase();
  return normalized == 'cancel' ||
      normalized == 'cancelled' ||
      normalized == 'canceled';
}
