/// Parking slot models now live in core so both Parking and Visitors can use
/// them without a feature-to-feature dependency.
///
/// This file is kept as the Parking import path for compatibility.
library;

export '../../../../core/models/visitor_parking_slot.dart';
