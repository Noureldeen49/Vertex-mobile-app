import 'package:vertex/models/vertex_models.dart';

const demoPassword = 'VertexDemo2026';
const demoEmails = {
  Role.player: 'player@vertex.example',
  Role.owner: 'owner@vertex.example',
  Role.admin: 'admin@vertex.example',
};

const demoAccounts = [
  Account(
    id: 'p1',
    name: 'Omar Hassan',
    email: 'player@vertex.example',
    role: Role.player,
    phone: '010 555 0123',
    verified: true,
  ),
  Account(
    id: 'o1',
    name: 'Mariam Saleh',
    email: 'owner@vertex.example',
    role: Role.owner,
    phone: '010 555 0456',
    verified: true,
  ),
  Account(
    id: 'a1',
    name: 'Vertex Operations',
    email: 'admin@vertex.example',
    role: Role.admin,
    verified: true,
  ),
  Account(
    id: 'p2',
    name: 'Nour Ali',
    email: 'nour@vertex.example',
    role: Role.player,
    phone: '010 555 0789',
    verified: true,
  ),
];

List<Facility> demoFacilities() => [
  Facility(
    id: 'venue1',
    ownerId: 'o1',
    name: 'District Sports Club',
    governorate: 'Cairo',
    district: 'New Cairo',
    address: 'North 90 Street, Fifth Settlement',
    latitude: 30.0205,
    longitude: 31.4673,
    sports: {Sport.football, Sport.padel},
    amenities: ['Floodlights', 'Changing rooms', 'Parking'],
  ),
  Facility(
    id: 'venue2',
    ownerId: 'o1',
    name: 'Westside Sports Club',
    governorate: 'Giza',
    district: 'Sheikh Zayed',
    address: '26th of July Corridor, Sheikh Zayed',
    latitude: 30.0496,
    longitude: 30.9799,
    sports: {Sport.football, Sport.padel},
    amenities: ['Parking', 'Café', 'Equipment rental'],
  ),
];

List<SportsField> demoFields() {
  final schedule = Schedule({
    for (var day = 1; day <= 7; day++) day: const DailyHours(540, 1380),
  }, 60);
  return [
    SportsField(
      id: 'f1',
      facilityId: 'venue1',
      name: 'District 5 Arena',
      sport: Sport.football,
      format: 5,
      price: 450,
      schedule: schedule,
      photos: const [
        FieldPhoto.asset('assets/venues/district.jpg'),
        FieldPhoto.asset('assets/venues/westside.jpg'),
      ],
      rules: 'Turf boots only. Arrive 10 minutes before kickoff.',
    ),
    SportsField(
      id: 'f2',
      facilityId: 'venue1',
      name: 'The Glass Court',
      sport: Sport.padel,
      price: 620,
      schedule: schedule,
      photos: const [FieldPhoto.asset('assets/venues/glass.jpg')],
      rules: 'Non-marking court shoes required.',
      deposit: const Deposit(
        150,
        '010 555 0456',
        'Contact the venue to arrange the deposit.',
        Duration(hours: 2),
      ),
    ),
    SportsField(
      id: 'f3',
      facilityId: 'venue2',
      name: 'Westside Football Club',
      sport: Sport.football,
      format: 7,
      price: 560,
      schedule: schedule,
      photos: const [FieldPhoto.asset('assets/venues/westside.jpg')],
      rules: 'Please use the main reception entrance.',
    ),
    SportsField(
      id: 'f4',
      facilityId: 'venue2',
      name: 'Baseline Indoor Padel',
      sport: Sport.padel,
      price: 540,
      schedule: schedule,
      photos: const [FieldPhoto.asset('assets/venues/baseline.jpg')],
    ),
  ];
}
