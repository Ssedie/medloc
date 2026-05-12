class Facility {
  int? id;
  String name;
  String type;
  String address;
  String phone;
  String services;
  double latitude;
  double longitude;

  Facility({
    this.id,
    required this.name,
    required this.type,
    required this.address,
    required this.phone,
    required this.services,
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'address': address,
      'phone': phone,
      'services': services,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory Facility.fromMap(Map<String, dynamic> map) {
    return Facility(
      id: map['id'],
      name: map['name'],
      type: map['type'],
      address: map['address'],
      phone: map['phone'],
      services: map['services'],
      latitude: map['latitude'],
      longitude: map['longitude'],
    );
  }
}