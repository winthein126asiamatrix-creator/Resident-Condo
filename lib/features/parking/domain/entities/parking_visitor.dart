/// Visitor models consumed by the Parking feature.
///
/// Visitor records, registration bodies and registration responses live in the
/// Visitor feature. Parking only re-exports them for its guest-parking flow.
/// The dependency is one-way: Parking imports Visitors, never the other way
/// round.
///
/// [VisitorSummary.id] is the **Visitor ID** used by the visitor detail,
/// cancel and pass endpoints; it is never the parking Request ID.
/// [VisitorSummary.parkingRequestId] links to the latest parking request when
/// a vehicle was registered, but the two ids stay separate.
library;

export '../../../visitors/domain/entities/parking_visitor.dart'
    show VisitorSummary, VisitorDetail, VisitorListResponse;
export '../../../visitors/domain/entities/visitor_parking_request.dart'
    show VisitorParkingRequest;
export '../../../visitors/domain/entities/visitor_registration.dart'
    show VisitorRegistrationRequest, VisitorRegistrationResponse;
