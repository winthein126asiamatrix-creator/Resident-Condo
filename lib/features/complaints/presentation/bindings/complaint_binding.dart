import 'package:get/get.dart';

import '../../../../core/cache/api_cache_store.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../data/datasources/complaint_local_data_source.dart';
import '../../data/datasources/complaint_remote_data_source.dart';
import '../../data/repositories/complaint_repository_impl.dart';
import '../../domain/repositories/complaint_repository.dart';
import '../../domain/usecases/complaint_usecases.dart';
import '../controllers/complaint_controller.dart';

class ComplaintBinding extends Bindings {
  @override
  void dependencies() {
    if (Get.isRegistered<ComplaintController>()) return;

    if (!Get.isRegistered<ComplaintLocalDataSource>()) {
      Get.put<ComplaintLocalDataSource>(
        ComplaintLocalDataSource(Get.find<ApiCacheStore>()),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ComplaintRemoteDataSource>()) {
      Get.put<ComplaintRemoteDataSource>(
        ComplaintRemoteDataSource(Get.find<DioApiService>()),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ComplaintRepository>()) {
      Get.put<ComplaintRepository>(
        ComplaintRepositoryImpl(
          Get.find<ComplaintRemoteDataSource>(),
          Get.find<ComplaintLocalDataSource>(),
        ),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ComplaintUseCases>()) {
      Get.put<ComplaintUseCases>(
        ComplaintUseCases(Get.find<ComplaintRepository>()),
        permanent: true,
      );
    }

    Get.put<ComplaintController>(
      ComplaintController(Get.find<ComplaintUseCases>()),
      permanent: true,
    );
  }
}
