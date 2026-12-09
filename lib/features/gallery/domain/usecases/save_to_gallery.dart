import '../../../../core/result/result.dart';
import '../repositories/gallery_repository.dart';

class SaveToGallery {
  const SaveToGallery(this._gallery);
  final DeviceGalleryRepository _gallery;

  Future<Result<void>> call(String path) => _gallery.save(path);
}
