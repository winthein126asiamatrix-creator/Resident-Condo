import 'guest_parking_request.dart';
import 'my_parking.dart';
import 'parking.dart';

/// Compact overview of the resident's parking situation.
///
/// The values are derived from data that is already loaded by the Parking
/// controller; no extra API call is made. [isDemoData] marks the metrics that
/// still come from the local/demo parking data source (additional slot
/// requests) while assigned spaces and guest requests come from the backend.
class ParkingSummary {
  const ParkingSummary({
    required this.assignedSpaces,
    required this.slotRequests,
    required this.pendingSlotRequests,
    required this.guestReservations,
    required this.activeGuestReservations,
    this.isDemoData = true,
  });

  /// Number of parking spaces allocated to the resident, from
  /// `MyParkingResponse.allocations.length`.
  final int assignedSpaces;

  final int slotRequests;
  final int pendingSlotRequests;
  final int guestReservations;
  final int activeGuestReservations;

  /// True while slot requests come from the local demo data source rather
  /// than a backend.
  final bool isDemoData;

  /// Maps already-loaded sources to the summary.
  ///
  /// [allocations] is `MyParkingResponse.allocations`, the authoritative
  /// assigned-space source. [guestRequestsTotal] is the server total for guest
  /// requests, so the count stays right when only the first page is loaded.
  /// Slot requests and guest requests are separate workflows and are only
  /// counted here, never merged.
  factory ParkingSummary.fromSources({
    required List<MyParkingAllocation> allocations,
    required List<ParkingSlotRequest> slotRequests,
    required List<GuestParkingRequestSummary> guestRequests,
    int? guestRequestsTotal,
    bool isDemoData = true,
  }) {
    return ParkingSummary(
      assignedSpaces: allocations.length,
      slotRequests: slotRequests.length,
      pendingSlotRequests: slotRequests
          .where(
            (request) => request.status == ParkingSlotRequestStatus.pending,
          )
          .length,
      guestReservations: guestRequestsTotal ?? guestRequests.length,
      activeGuestReservations: guestRequests
          .where((request) => request.state.isActive)
          .length,
      isDemoData: isDemoData,
    );
  }
}
