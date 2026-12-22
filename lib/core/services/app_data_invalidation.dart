import 'package:get/get.dart';

/// Minimal revision counters for invalidating in-memory feature data.
///
/// Features never import each other to coordinate a refresh. A mutation bumps
/// the other feature's revision, and that feature's controller subscribes and
/// refreshes its own data.
class AppDataInvalidation extends GetxService {
  final parkingRevision = 0.obs;
  final visitorsRevision = 0.obs;

  void invalidateParking() => parkingRevision.value++;

  void invalidateVisitors() => visitorsRevision.value++;
}
