import 'package:get/get.dart';

import '../../../../core/network/dio_api_service.dart';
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
          FacilityLocalDataSource(),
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
}
