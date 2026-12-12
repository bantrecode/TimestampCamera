import '../../../location/domain/entities/location_info.dart';

/// Produces the small map image that can be stamped in a photo corner.
abstract class MinimapRepository {
  /// Renders the map for [location] to a PNG and returns its path. Uses only
  /// tiles already cached on the device (never touches the network), and falls
  /// back to a plain locator grid, so it is safe to call while capturing.
  Future<String?> render(LocationInfo location);

  /// Downloads the tiles around [location] into the cache. Called in the
  /// background while the preview is open, and only if the user enabled it.
  Future<void> prefetch(LocationInfo location);
}
