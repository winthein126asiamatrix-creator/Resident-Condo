import 'package:get/get.dart';

import '../../../../core/network/dio_api_service.dart';
import '../../../session/presentation/controllers/session_controller.dart';
import '../../data/datasources/parking_visitor_remote_data_source.dart';
import '../../data/datasources/visitor_local_data_source.dart';
import '../../data/repositories/parking_visitor_repository_impl.dart';
import '../../data/repositories/visitor_repository_impl.dart';
import '../../domain/repositories/parking_visitor_repository.dart';
import '../../domain/repositories/visitor_repository.dart';
import '../../domain/usecases/parking_visitor_usecases.dart';
import '../../domain/usecases/visitor_usecases.dart';
import '../controllers/parking_visitor_controller.dart';
import '../controllers/visitor_controller.dart';

class VisitorBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<VisitorRepository>(
      VisitorRepositoryImpl(VisitorLocalDataSource()),
      permanent: true,
    );
    Get.put<VisitorUseCases>(
      VisitorUseCases(Get.find<VisitorRepository>()),
      permanent: true,
    );
    Get.put<VisitorController>(
      VisitorController(Get.find<VisitorUseCases>()),
      permanent: true,
    );

    // Parking-visitor records. This binding only needs the shared HTTP client,
    // never the Parking feature's binding or controller.
    if (!Get.isRegistered<ParkingVisitorRemoteDataSource>()) {
      Get.put<ParkingVisitorRemoteDataSource>(
        ApiParkingVisitorRemoteDataSource(Get.find<DioApiService>()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<ParkingVisitorRepository>()) {
      Get.put<ParkingVisitorRepository>(
        ParkingVisitorRepositoryImpl(Get.find<ParkingVisitorRemoteDataSource>()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<ParkingVisitorUseCases>()) {
      Get.put<ParkingVisitorUseCases>(
        ParkingVisitorUseCases(Get.find<ParkingVisitorRepository>()),
        permanent: true,
      );
    }
    if (!Get.isRegistered<ParkingVisitorController>()) {
      Get.put<ParkingVisitorController>(
        ParkingVisitorController(
          Get.find<ParkingVisitorUseCases>(),
          sessionController: Get.isRegistered<SessionController>()
              ? Get.find<SessionController>()
              : null,
        ),
        permanent: true,
      );
    }
  }
}
