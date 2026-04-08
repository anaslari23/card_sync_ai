import 'package:card_sync_ai/utils/confirmation_alert.dart';
import 'package:card_sync_ai/widgets/business_card_tile.dart';

import '../exports.dart';

class CardList extends StatelessWidget {
  const CardList({super.key});

  @override
  Widget build(BuildContext context) {
    // Use GetBuilder instead of GetX for more control over rebuilds
    return GetX<BusinessCardService>(
      // init: Get.find<BusinessCardService>(),
      builder: (controller) {
        final cards = controller.businessCardList;

        if (cards.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.credit_card_outlined,
                  size: 70,
                  color: Colors.white,
                ),
                const SizedBox(height: 16),
                Text(
                  'No business cards yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Scan your first business card to get started',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 0),
          itemCount: cards.length,
          itemBuilder: (context, index) {
            final card = cards[index];
            return BusinessCardTile(
              card: card,
              onTap: () {
                Get.toNamed(
                  AddCardFormScreen.routeName,
                  arguments: card,
                );
              },
              onDelete: () async {
                final result = await confirmationAlert(
                  content: "Do you went to remove card?",
                );
                if (!result) return;
                Get.find<BusinessCardService>().removeCard(
                  businessCard: card,
                );
              },
            );
          },
        );
      },
    );
  }
}
