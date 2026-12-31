abstract final class ApiEndPoints {
  // --- Configuration -------------------------------------------------------

  static const String appConfig = '/app/config';
  static const String condoConfig = '/condo/config';

  // --- Session -------------------------------------------------------------

  static const String login = '/auth/login';

  static const String logout = '/auth/logout';

  /// The signed-in resident. GET loads the profile; PATCH updates name, phone
  /// and email.
  static const String me = '/me';

  /// The signed-in resident's appearance and notification preferences.
  ///
  /// A partial update: each request carries only the field being changed.
  static const String preferences = '$me/preferences';

  static const String avatar = '$me/avatar';

  static const String refreshToken = '/auth/refresh';

  static const String changePassword = '/auth/change-password';

  // --- Resident unit -------------------------------------------------------

  static const String units = '/api/units';
  static const String unitOccupants = '/api/units/occupants';

  /// One unit by id.
  static String unit(int id) => '/api/units/$id';

  // --- Payments ------------------------------------------------------------

  /// The resident's invoice list, newest first.
  static const String invoices = '/payments/invoices';

  /// One invoice with its unit and line items.
  static String invoiceDetail(int id) => '$invoices/$id';

  static const String payments = '/payments';

  /// Submits a payment for one or more selected invoice lines.
  static const String payment = '/payment';

  /// Prices the selected invoice lines before the payment is submitted.
  static const String paymentQuote = '$payments/quote';

  static String paymentDetail(int id) => '$payments/$id';

  /// The resident's payment dashboard: balance, fee breakdown, invoice counts
  /// and recent activity.
  static const String paymentDashboard = '/payments/dashboard';

  /// The payment methods residents can choose from.
  static const String paymentMethods = '/payments/methods';

  /// One invoice, with its line items.
  static String invoice(Object reference) => '$invoices/$reference';

  // --- Maintenance ---------------------------------------------------------

  static const String maintenanceRequests = '/maintenance/requests';
  static const String maintenanceCategories = '/maintenance/categories';

  static String maintenanceRequest(Object id) => '/maintenance/requests/$id';

  static String maintenancePhotos(Object id) =>
      '/maintenance/requests/$id/photos';

  static const String maintenanceSummary = '/maintenance/summary';

  static String maintenanceCancel(Object id) =>
      '/maintenance/requests/$id/cancel';

  // --- Facilities ----------------------------------------------------------

  /// `GET /api/v1/facilities/{facility_id}/availability`.
  ///
  /// The base URL already ends with `/api/v1`, so the path starts at
  /// `/facilities`.
  static String facilityAvailability(String facilityId) =>
      '/facilities/${Uri.encodeComponent(facilityId)}/availability';

  /// `POST /api/v1/facility-reservations`.
  static const String facilityReservations = '/facility-reservations';

  /// `GET /api/v1/facility-reservations/{reservation_id}`.
  static String facilityReservation(Object id) =>
      '/facility-reservations/${Uri.encodeComponent('$id')}';

  /// `POST /api/v1/facility-reservations/{reservation_id}/cancel`.
  static String facilityReservationCancel(Object id) =>
      '${facilityReservation(id)}/cancel';

  static const String facilities = '/facilities';

  static String facility(String id) => '/facilities/${Uri.encodeComponent(id)}';

  // --- Parking -------------------------------------------------------------

  /// The signed-in resident's unit parking allocations.
  ///
  /// Resolves to `GET {baseUrl}/parking/my` (the base URL already carries
  /// `/api/v1`), so the path must not repeat the version prefix.
  static const String parkingMy = '/parking/my';

  static const String parkingSpaces = '/api/parking/spaces';
  static const String parkingMySpace = '/api/parking/my-space';

  /// Guest parking requests for the resident's unit.
  ///
  /// Paths are relative to the base URL, which already ends with `/api/v1`.
  static const String parkingRequests = '/parking/requests';

  static String parkingRequest(int id) => '/parking/requests/$id';

  /// Visitor-owned endpoints.
  ///
  /// The backend groups them under parking, but the resident feature lives in
  /// `lib/features/visitors/`: the API URL grouping never decides the mobile
  /// feature architecture.
  ///
  /// Registers a visitor (and, with a vehicle, an unassigned parking request).
  static const String parkingVisitors = '/parking/visitors';

  /// Cancel/pass take a Visitor ID, never a Request ID.
  static String parkingVisitor(int id) => '/parking/visitors/$id';

  static String parkingVisitorCancel(int id) => '/parking/visitors/$id/cancel';

  static String parkingVisitorPass(int id) => '/parking/visitors/$id/pass';

  /// Free visitor slots for the caller's pending request.
  static const String parkingAvailableSlots = '/parking/available-slots';

  /// Selects or changes a slot for a pending request.
  static const String parkingSlot = '/parking/slot';

  static String parkingRequestReceipt(int id) =>
      '/parking/requests/$id/receipt';

  static String parkingRequestCancel(int id) => '/parking/requests/$id/cancel';

  static String parkingSpaceEvents(int spaceId) =>
      '/api/parking/spaces/$spaceId/events';

  static String parkingSlotRentals = '/parking/rentals';
  static String rentals = '/rentals';

  // --- Complaints ----------------------------------------------------------

  /// Backend-managed active complaint category catalog (relative to `/api/v1`).
  static const String complaintCategories = '/complaints/categories';

  static const String complaints = '/complaints';

  static String complaint(int id) => '$complaints/$id';

  static String complaintWithdraw(int id) => '${complaint(id)}/withdraw';

  static String complaintComments(int id) => '${complaint(id)}/comments';

  /// Photos attached to a complaint.
  static String complaintPhotos(int id) => '${complaint(id)}/photos';

  // --- Announcements and notifications -------------------------------------

  static const String announcements = '/api/announcements';
  static const String notifications = '/api/notifications';

  static String announcement(int id) => '/api/announcements/$id';

  static String notificationRead(String id) => '/api/notifications/$id/read';

  /// How many notifications the resident has not read.
  ///
  /// Separate from the list so the bell can be correct without downloading the
  /// whole history on every app resume.
  static const String notificationUnreadCount =
      '/api/notifications/unread-count';

  /// Marks every unread notification as read in one call.
  static const String notificationReadAll = '/api/notifications/read-all';

  static const String notificationDevices = '/api/notifications/devices';

  static String notificationDevice(String token) =>
      '/api/notifications/devices/${Uri.encodeComponent(token)}';

  // --- Lease ---------------------------------------------------------------

  static const String lease = '/lease';
  static const String leaseRenewals = '/lease/renewals';

  static String leaseRenewal(Object id) =>
      '/lease/renewals/${Uri.encodeComponent('$id')}';

  // --- Convenience store ---------------------------------------------------

  static const String storeProducts = '/api/store/products';
  static const String storeOrders = '/api/store/orders';

  static String storeOrder(String reference) => '/api/store/orders/$reference';

  // --- Resident profile ----------------------------------------------------

  static const String profile = '/api/profile';

  // --- Condo services -----------------------------------------------------

  static const String services = '/services';

  static String service(int id) => '/services/$id';

  /// `GET /services/{id}/unavailable-periods` — API-driven booking availability.
  static String serviceUnavailablePeriods(String id) =>
      '/services/$id/unavailable-periods';

  static const String serviceRequests = '/service-requests';

  static String serviceRequestCancel(Object id) =>
      '/service-requests/${Uri.encodeComponent('$id')}/cancel';

  static const String appearance = '/api/profile/appearance';

  // --- My Unit -------------------------------------------------------------

  static const String myUnit = '/my-unit';
}
