import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rideflow/data/models/ride_model.dart';
import 'package:rideflow/data/repositories/ride_repository.dart';

void main() {
  test('publishes ride to Firestore and filters by city, seats, and max price', () async {
    final fakeDb = FakeFirebaseFirestore();
    final repo = RideRepository(firestore: fakeDb);

    final departure = DateTime.now().add(const Duration(days: 1));
    final ride = RideModel(
      id: '',
      driverId: 'driver_1',
      driverName: 'Arjun Reddy',
      driverRating: 4.9,
      driverVerified: true,
      origin: const GeoPointPlace(
        name: 'Silk Board',
        city: 'Bengaluru',
        address: 'Silk Board, Bengaluru, India',
        lat: 12.9177,
        lng: 77.6238,
      ),
      destination: const GeoPointPlace(
        name: 'Mysuru Palace',
        city: 'Mysuru',
        address: 'Mysuru, India',
        lat: 12.3052,
        lng: 76.6552,
      ),
      stops: const [
        GeoPointPlace(
          name: 'Mandya',
          city: 'Mandya',
          address: 'Mandya, India',
          lat: 12.5218,
          lng: 76.8951,
        ),
      ],
      departureTime: departure,
      estimatedArrivalTime: departure.add(const Duration(hours: 3)),
      estimatedDurationMinutes: 180,
      distanceKm: 145,
      pricePerSeat: 320,
      totalSeats: 3,
      availableSeats: 2,
      vehicleId: 'veh_1',
      vehicleModel: 'Hyundai i20',
      vehicleRegistrationMasked: 'KA01 •••• 1234',
      instantBooking: true,
    );

    final id = await repo.publishRide(ride);
    expect(id, isNotEmpty);

    // Search Bengaluru -> Mandya (intermediate stop matching)
    final results = await repo.searchRides(
      RideSearchFilter(
        fromCity: 'Bengaluru',
        toCity: 'Mandya',
        passengers: 2,
        maxPrice: 400,
        instantBookingOnly: true,
      ),
    );

    expect(results.length, 1);
    expect(results.first.driverName, 'Arjun Reddy');
  });
}
