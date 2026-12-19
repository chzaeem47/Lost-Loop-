import '../listing_model.dart';
import '../listing_service.dart';

class MyListingsActions {
  final ListingService _service = ListingService();
  Stream<List<ListingModel>> getMyListings() => _service.getMyListings();
  Future<void> deleteListing(String id) => _service.deleteListing(id);
  Future<void> markAsResolved(String id) => _service.markAsResolved(id);
  Future<void> reopenListing(String id) => _service.reopenListing(id);
  List<ListingModel> filter(List<ListingModel> listings, String filter) =>
      filter == 'all' ? listings : listings.where((item) => item.type == filter).toList();
}
