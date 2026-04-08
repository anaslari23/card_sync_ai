// import 'package:card_sync_ai/screens/home_screen.dart';

// import '../exports.dart';

// /// Sort a list of business cards based on the selected sort option
// List<BusinessCardModel> sortCards(
//     List<BusinessCardModel> cards, SortOption sortOption) {
//   final List<BusinessCardModel> sortedCards = List.from(cards);

//   switch (sortOption) {
//     case SortOption.recent:
//       // Sort by created date descending (newest first)
//       sortedCards.sort((a, b) => (b.createdAt ?? DateTime.now())
//           .compareTo(a.createdAt ?? DateTime.now()));
//       break;

//     case SortOption.companyAsc:
//       // Sort by company name ascending (A-Z)
//       sortedCards.sort((a, b) => (a.companyName ?? '')
//           .toLowerCase()
//           .compareTo((b.companyName ?? '').toLowerCase()));
//       break;

//     case SortOption.companyDesc:
//       // Sort by company name descending (Z-A)
//       sortedCards.sort((a, b) => (b.companyName ?? '')
//           .toLowerCase()
//           .compareTo((a.companyName ?? '').toLowerCase()));
//       break;

//     case SortOption.nameAsc:
//       // Sort by person name ascending (A-Z)
//       sortedCards.sort((a, b) {
//         final aName =
//             '${a.firstName ?? ''} ${a.lastName ?? ''}'.trim().toLowerCase();
//         final bName =
//             '${b.firstName ?? ''} ${b.lastName ?? ''}'.trim().toLowerCase();
//         return aName.compareTo(bName);
//       });
//       break;

//     case SortOption.nameDesc:
//       // Sort by person name descending (Z-A)
//       sortedCards.sort((a, b) {
//         final aName =
//             '${a.firstName ?? ''} ${a.lastName ?? ''}'.trim().toLowerCase();
//         final bName =
//             '${b.firstName ?? ''} ${b.lastName ?? ''}'.trim().toLowerCase();
//         return bName.compareTo(aName);
//       });
//       break;
//   }

//   return sortedCards;
// }
