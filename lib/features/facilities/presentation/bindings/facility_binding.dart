import 'package:get/get.dart';

import '../../../../core/cache/api_cache_store.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../data/datasources/facility_local_data_source.dart';
import '../../data/datasources/facility_remote_data_source.dart';
import '../../data/repositories/facility_repository_impl.dart';
import '../../domain/repositories/facility_repository.dart';
import '../../domain/usecases/facility_usecases.dart';
import '../controllers/facility_controller.dart';

class FacilityBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<FacilityRemoteDataSource>()) {
      Get.put<FacilityRemoteDataSource>(
        FacilityRemoteDataSource(Get.find<DioApiService>()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<FacilityRepository>()) {
      Get.put<FacilityRepository>(
        FacilityRepositoryImpl(
          FacilityLocalDataSource(
            cache: Get.isRegistered<ApiCacheStore>()
                ? Get.find<ApiCacheStore>()
                : null,
            // Facilities and reservations are cached per resident so one
            // account can never read another account's records.
            accountKey: _currentAccountKey,
          ),
          Get.find<FacilityRemoteDataSource>(),
        ),
        permanent: true,
      );
    }
    if (!Get.isRegistered<FacilityUseCases>()) {
      Get.put<FacilityUseCases>(
        FacilityUseCases(Get.find<FacilityRepository>()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<FacilityController>()) {
      Get.put<FacilityController>(
        FacilityController(Get.find<FacilityUseCases>()),
        permanent: true,
      );
    }
  }

  /// The resident whose cached facilities and reservations belong to, or null
  /// when signed out.
  static String? _currentAccountKey() {
    if (!Get.isRegistered<SessionController>()) {
      return null;
    }
    final user = Get.find<SessionController>().currentUser;
    if (user == null) {
      return null;
    }
    if (user.id > 0) return 'user:${user.id}';
    final email = user.email?.trim() ?? '';
    return email.isEmpty ? user.displayName : email;
  }
}
