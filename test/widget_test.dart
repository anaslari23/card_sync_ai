import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:card_sync_ai/utils/smart_card_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SmartCardParser direct field mapping', () {
    test('keeps person name and company name in separate fields', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'John Smith',
        'Acme Technologies Pvt Ltd',
        'Managing Director',
        'Email: john@acme.com',
      ]);

      expect(card.firstName, 'John');
      expect(card.lastName, 'Smith');
      expect(card.companyName, 'Acme Technologies Pvt Ltd');
      expect(card.position, 'Managing Director');
      expect(card.email, 'john@acme.com');
      expect(card.notes, isNull);
    });

    test('strips field labels before filling frontend boxes', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Name: Jane Doe',
        'Company: Northstar Services LLP',
        'Mob: 9876543210',
        'Website: www.northstar.example',
      ]);

      expect(card.firstName, 'Jane');
      expect(card.lastName, 'Doe');
      expect(card.companyName, 'Northstar Services LLP');
      expect(card.mobilePhone, '9876543210');
      expect(card.website, 'www.northstar.example');
      expect(card.notes, isNull);
    });

    test('moves only overflow and unmatched scan text to notes', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'John Smith',
        'Acme Technologies Pvt Ltd',
        'Mob: 9876543210',
        'Office: 022 4444 5555',
        'Tel: 033 2222 3333',
        'Fax: 044 1111 2222',
        'Trusted partner for enterprise teams',
      ]);

      expect(card.primaryPhone, '033 2222 3333');
      expect(card.mobilePhone, '9876543210');
      expect(card.officePhone, '022 4444 5555');
      expect(card.notes, contains('044 1111 2222'));
      expect(card.notes, contains('Trusted partner for enterprise teams'));
      expect(card.notes, isNot(contains('John Smith')));
      expect(card.notes, isNot(contains('Acme Technologies Pvt Ltd')));
    });

    test(
        'keeps only the first address in street and moves branch addresses to notes',
        () {
      final card = SmartCardParser.parseTextLinesForTest([
        'John Smith',
        'Acme Technologies Pvt Ltd',
        'Address: 42 Market Road, Kolkata 700001',
        'Head Office: 12 Corporate Park, Kolkata',
        'Showroom: 8 Mall Road, Howrah',
        'Showroom 2: 9 Lake View Road, Kolkata',
      ]);

      expect(card.street, '42 Market Road, Kolkata 700001');
      expect(card.notes, contains('Head Office: 12 Corporate Park, Kolkata'));
      expect(card.notes, contains('Showroom: 8 Mall Road, Howrah'));
      expect(card.notes, contains('Showroom 2: 9 Lake View Road, Kolkata'));
      expect(card.street, isNot(contains('Head Office')));
      expect(card.street, isNot(contains('Showroom')));
    });

    test('uses branch label context for split address lines', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'John Smith',
        'Acme Technologies Pvt Ltd',
        'Head Office',
        '12 Corporate Park Road, Kolkata',
        'Address: 42 Market Road, Kolkata 700001',
      ]);

      expect(card.street, '42 Market Road, Kolkata 700001');
      expect(card.notes, contains('Head Office'));
      expect(card.notes, contains('12 Corporate Park Road, Kolkata'));
      expect(card.street, isNot(contains('Corporate Park')));
    });

    test('uses standalone labels to classify following lines', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Name',
        'John Smith',
        'Company Name',
        'Acme Technologies Pvt Ltd',
        'Mobile',
        '9876543210',
        'Email',
        'john@acme.com',
        'Website',
        'www.acme.example',
        'Address',
        '42 Market Road, Kolkata 700001',
      ]);

      expect(card.firstName, 'John');
      expect(card.lastName, 'Smith');
      expect(card.companyName, 'Acme Technologies Pvt Ltd');
      expect(card.mobilePhone, '9876543210');
      expect(card.email, 'john@acme.com');
      expect(card.website, 'www.acme.example');
      expect(card.street, '42 Market Road, Kolkata 700001');
      expect(card.notes, isNull);
    });

    test('does not save standalone field labels as notes', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'John Smith',
        'Acme Technologies Pvt Ltd',
        'EMAIL',
        'PHONE',
        'LOCATION',
        'WEBSITE',
        '42 Market Road, Kolkata 700001',
      ]);

      expect(card.notes, isNull);
      expect(card.street, '42 Market Road, Kolkata 700001');
    });

    test('finds company names even without explicit company suffixes', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'PRIMACY',
        'Anas Lari',
        'Founder',
        'anas@primacy.example',
        '42 Market Road, Kolkata 700001',
      ]);

      expect(card.companyName, 'PRIMACY');
      expect(card.firstName, 'Anas');
      expect(card.lastName, 'Lari');
      expect(card.position, 'Founder');
      expect(card.notes, isNull);
    });

    test('uses business category words as company signals', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Royal Jewellers',
        'Priya Shah',
        'Owner',
        'Mob: 9876543210',
      ]);

      expect(card.companyName, 'Royal Jewellers');
      expect(card.firstName, 'Priya');
      expect(card.lastName, 'Shah');
      expect(card.position, 'Owner');
      expect(card.mobilePhone, '9876543210');
    });

    test('does not consume engineering company names as designations', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Acme Engineering',
        'Ravi Kumar',
        'Managing Director',
        'ravi@acme.example',
      ]);

      expect(card.companyName, 'Acme Engineering');
      expect(card.firstName, 'Ravi');
      expect(card.lastName, 'Kumar');
      expect(card.position, 'Managing Director');
      expect(card.notes, isNull);
    });

    test('detects Indian craft company names even with OCR noise', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Dutta Handicrakto',
        'All kinds of Batik and Kantha',
        'Sudip Dutta',
        '9614745963',
        'duttahandicrafts@example.com',
      ]);

      expect(card.companyName, 'Dutta Handicrakto');
      expect(card.firstName, 'Sudip');
      expect(card.lastName, 'Dutta');
      expect(card.primaryPhone, '9614745963');
      expect(card.notes, isNot(contains('Dutta Handicrakto')));
    });

    test('detects common Indian establishment names', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'M/s Shree Ganesh Vastra Bhandar',
        'Amit Agarwal',
        'Proprietor',
        'Mob: 9876543210',
      ]);

      expect(card.companyName, 'M/s Shree Ganesh Vastra Bhandar');
      expect(card.firstName, 'Amit');
      expect(card.lastName, 'Agarwal');
      expect(card.position, 'Proprietor');
      expect(card.mobilePhone, '9876543210');
    });

    test(
        'promotes leftover company candidates instead of leaving them in notes',
        () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Sudip Dutta',
        'Owner',
        'Aaradhya Creations',
        'Mob: 9876543210',
      ]);

      expect(card.companyName, 'Aaradhya Creations');
      expect(card.notes, isNull);
    });

    test('stores secondary person names as co-owners', () {
      final card = SmartCardParser.parseTextLinesForTest([
        'Dutta Handicrafts',
        'Sudip Dutta',
        'Rina Dutta',
        '9614745963',
        '9733839194',
      ]);

      expect(card.firstName, 'Sudip');
      expect(card.lastName, 'Dutta');
      expect(card.coOwners, ['Rina Dutta']);
      expect(card.notes, isNull);
    });

    test('splits same-row owner names into primary name and co-owner', () {
      final card = SmartCardParser.parsePositionedTextLinesForTest([
        (
          text: 'Dutta Handicrafts',
          cx: 0.35,
          cy: 0.18,
          width: 0.50,
          height: 0.12
        ),
        (text: 'Sudip Dutta', cx: 0.30, cy: 0.52, width: 0.24, height: 0.06),
        (text: 'Rina Dutta', cx: 0.58, cy: 0.52, width: 0.22, height: 0.06),
        (text: '9614745963', cx: 0.30, cy: 0.63, width: 0.24, height: 0.06),
      ]);

      expect(card.companyName, 'Dutta Handicrafts');
      expect(card.firstName, 'Sudip');
      expect(card.lastName, 'Dutta');
      expect(card.coOwners, ['Rina Dutta']);
      expect(card.notes, isNull);
    });

    test('uses top prominent text as company when person appears below', () {
      final card = SmartCardParser.parsePositionedTextLinesForTest([
        (
          text: 'Aaradhya Creations',
          cx: 0.42,
          cy: 0.16,
          width: 0.62,
          height: 0.13
        ),
        (text: 'Priya Shah', cx: 0.34, cy: 0.44, width: 0.28, height: 0.055),
        (text: 'Owner', cx: 0.31, cy: 0.52, width: 0.18, height: 0.045),
      ]);

      expect(card.companyName, 'Aaradhya Creations');
      expect(card.firstName, 'Priya');
      expect(card.lastName, 'Shah');
      expect(card.position, 'Owner');
      expect(card.notes, isNull);
    });
  });

  group('BusinessCardModel JSON aliases', () {
    test('maps backend aliases into form model fields', () {
      final card = BusinessCardModel.fromJson({
        'name': 'John Smith',
        'company': 'Acme Technologies Pvt Ltd',
        'designation': 'Managing Director',
        'phone': '9876543210',
        'address': '42 Market Road',
      });

      expect(card.firstName, 'John');
      expect(card.lastName, 'Smith');
      expect(card.companyName, 'Acme Technologies Pvt Ltd');
      expect(card.position, 'Managing Director');
      expect(card.primaryPhone, '9876543210');
      expect(card.street, '42 Market Road');
    });

    test('promotes company from backend notes when company key is empty', () {
      final card = BusinessCardModel.fromJson({
        'name': 'Sudip Dutta',
        'designation': 'Owner',
        'phone': '9614745963',
        'notes': 'Dutta Handicrakto\nAll kinds of Batik and Kantha',
      });

      expect(card.companyName, 'Dutta Handicrakto');
      expect(card.notes, 'All kinds of Batik and Kantha');
    });

    test('maps co-owner aliases from backend JSON', () {
      final card = BusinessCardModel.fromJson({
        'name': 'Sudip Dutta',
        'co_owners': ['Rina Dutta', 'Anita Dutta'],
      });

      expect(card.coOwners, ['Rina Dutta', 'Anita Dutta']);
    });
  });
}
