import '../entities/location_info.dart';
import '../repositories/location_repository.dart';

class GetCurrentLocation {
  const GetCurrentLocation(this._repo);
  final LocationRepository _repo;

  Future<LocationResult> call({Duration timeout = const Duration(seconds: 3)}) => _repo.current(timeout: timeout);
}
