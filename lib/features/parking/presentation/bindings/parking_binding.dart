import 'package:get/get.dart';

import '../../../../core/cache/api_cache_store.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../data/datasources/my_parking_local_data_source.dart';
import '../../data/datasources/parking_local_data_source.dart';
import '../../data/datasources/parking_remote_data_source.dart';
import '../../data/repositories/parking_repository_impl.dart';
import '../../domain/repositories/parking_repository.dart';
import '../../domain/usecases/parking_usecases.dart';
import '../controllers/parking_controller.dart';

class ParkingBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ParkingRemoteDataSource>()) {
      Get.put<ParkingRemoteDataSource>(
        ApiParkingRemoteDataSource(Get.find()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<MyParkingLocalDataSource>()) {
      Get.put<MyParkingLocalDataSource>(
        MyParkingLocalDataSource(
          cache: Get.isRegistered<ApiCacheStore>()
              ? Get.find<ApiCacheStore>()
              : null,
          accountKey: () => Get.isRegistered<SessionController>()
              ? Get.find<SessionController>().currentUser?.id.toString()
              : null,
        ),
        permanent: true,
      );
    }
    Get.put<ParkingRepository>(
      ParkingRepositoryImpl(
        ParkingLocalDataSource(),
        Get.find<ParkingRemoteDataSource>(),
      ),
      permanent: true,
    );
    Get.put<ParkingUseCases>(
      ParkingUseCases(Get.find<ParkingRepository>()),
      permanent: true,
    );
    Get.put<ParkingController>(
      ParkingController(
        Get.find<ParkingUseCases>(),
        myParkingCache: Get.find<MyParkingLocalDataSource>(),
        sessionController: Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null,
      ),
      permanent: true,
    );
  }
}
