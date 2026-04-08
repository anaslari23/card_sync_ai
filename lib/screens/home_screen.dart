import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/services/auth_service.dart';
import 'package:card_sync_ai/utils/confirmation_alert.dart';
import 'package:card_sync_ai/utils/extract_card_details.dart';
import 'package:card_sync_ai/utils/qr_scanner.dart';
import 'package:card_sync_ai/widgets/my_drawer.dart';
import 'package:card_sync_ai/widgets/my_scaffold.dart';
import 'package:card_sync_ai/widgets/speech_to_text_ui.dart';
import 'package:oktoast/oktoast.dart';

class HomeScreen extends StatefulWidget {
  static const String routeName = '/';
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Filter options
  FilterOption _selectedFilter = FilterOption.all;

  @override
  void initState() {
    super.initState();
  }

  void _onFilterChanged(FilterOption filter) {
    setState(() {
      // If the currently selected filter is clicked again, switch to "all"
      if (_selectedFilter == filter) {
        _selectedFilter = FilterOption.all;
      } else {
        _selectedFilter = filter;
      }
    });

    // Apply filter to card service
    final cardService = Get.find<BusinessCardService>();
    cardService.applyFilter(_selectedFilter);
  }

  @override
  Widget build(BuildContext context) {
    return MyScaffold(
      drawer: MyDrawer(),
      appBar: AppBar(
        elevation: 0,
        // centerTitle: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GetX<BusinessCardService>(builder: (cardService) {
              final items = cardService.businessCardList;
              return Text(
                'CardSync AI (${items.length} Cards)',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              );
            }),
          ],
        ),
        actions: [
          // IconButton(
          //   onPressed: () async {
          //     Get.to(SpeechToTextUI());
          //   },
          //   icon: const Icon(Icons.spellcheck_sharp),
          // ),
          IconButton(
            onPressed: () async {
              final result = await confirmationAlert(
                content:
                    "Are you sure you want to sign out and clear saved business card?",
              );
              if (result) {
                Get.find<AuthService>().signOut();
              }
            },
            icon: const Icon(Icons.exit_to_app),
          ),
          SizedBox(width: 15),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(width: double.infinity),
                _buildFilterOptions(),
                const SizedBox(height: 12),
                Expanded(
                  child: CardList(), // Remove the filterOption parameter
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildCaptureUploadSection(context),
    );
  }

  Widget _buildFilterOptions() {
    return SizedBox(
      height: 36, // Even more compact height
      child: GetX<BusinessCardService>(builder: (cardService) {
        final allCount = cardService.businessCardList.length;
        final draftsCount = cardService.businessCardList
            .where((card) => !card.savedToOdoo)
            .length;
        final syncedCount = cardService.businessCardList
            .where((card) => card.savedToOdoo)
            .length;
        final recentCount = cardService.businessCardList
            .where((card) => card.createdAt
                .isAfter(DateTime.now().subtract(const Duration(days: 7))))
            .length;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip(
                  FilterOption.all, 'All', Icons.credit_card, allCount),
              _buildFilterChip(
                  FilterOption.drafts, 'Drafts', Icons.edit_note, draftsCount),
              _buildFilterChip(
                  FilterOption.synced, 'Synced', Icons.sync, syncedCount),
              _buildFilterChip(
                FilterOption.recent,
                'Recent',
                Icons.history,
                recentCount,
                showCount: false,
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildFilterChip(
    FilterOption option,
    String label,
    IconData icon,
    int count, {
    bool showCount = true,
  }) {
    final isSelected = _selectedFilter == option;
    return Padding(
      padding: const EdgeInsets.only(right: 6.0), // Reduced padding
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onFilterChanged(option),
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            decoration: BoxDecoration(
              color: isSelected
                  ? Theme.of(context).primaryColor
                  : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Theme.of(context).primaryColor.withOpacity(0.3),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      )
                    ]
                  : null,
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).primaryColor
                    : Theme.of(context).dividerColor.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 13, // Smaller icon
                    color: isSelected
                        ? Colors.white
                        : Theme.of(context).primaryColor,
                  ),
                  const SizedBox(width: 3), // Minimum spacing
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12, // Smaller text
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(width: 3), // Minimum spacing
                  if (showCount)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withOpacity(0.25)
                            : Theme.of(context).primaryColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        count.toString(),
                        style: TextStyle(
                          fontSize: 10, // Smaller text
                          fontWeight: FontWeight.bold,
                          color: isSelected
                              ? Colors.white
                              : Theme.of(context).primaryColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCaptureUploadSection(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildActionCard(
              context,
              'Capture',
              Icons.camera_alt,
              onTap: () async {
                final card = await captureAndExtractCardDetailsUnified();
                if (card == null) {
                  showToast("No card captured");
                  return;
                }
                await Get.toNamed(AddCardFormScreen.routeName, arguments: card);
              },
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: Theme.of(context).dividerColor.withOpacity(0.2),
          ),
          Expanded(
            child: _buildActionCard(
              context,
              'Upload',
              Icons.upload_file,
              onTap: () async {
                final card = await captureAndExtractCardDetailsUnified();
                if (card == null) {
                  showToast("No card uploaded");
                  return;
                }
                await Get.toNamed(AddCardFormScreen.routeName, arguments: card);
              },
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: Theme.of(context).dividerColor.withOpacity(0.2),
          ),
          Expanded(
            child: _buildActionCard(
              context,
              'QR Code',
              Icons.qr_code_scanner,
              onTap: () async {
                try {
                  final card = await scanQRCodeAndExtractCardDetails();
                  if (card == null) {
                    showToast("No QR code scanned or extraction failed");
                    return;
                  }

                  print(
                      'QR card extracted: ${card.firstName} ${card.lastName} from ${card.companyName}');
                  await Get.toNamed(AddCardFormScreen.routeName,
                      arguments: card);
                } catch (e) {
                  print('Error in QR code workflow: $e');
                  showToast("Failed to process QR code");
                }
              },
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: Theme.of(context).dividerColor.withOpacity(0.2),
          ),
          Expanded(
            child: _buildActionCard(
              context,
              'MICK',
              Icons.mic,
              onTap: () async {
                try {
                  // Navigate to SpeechToTextUI and get the recognized text
                  final resultText =
                      await Get.to<String>(() => const SpeechToTextUI(
                            title: 'Voice To Text',
                            hintText:
                                'Speak clearly about the card details (Name, Company, Phone, etc.)',
                          ));

                  if (resultText != null && resultText.isNotEmpty) {
                    print('Voice text recognized: $resultText');

                    // Extract card details from the voice text using AI
                    final card =
                        await captureAndExtractCardDetailsFromText(resultText);

                    if (card == null) {
                      showToast("Extraction failed from voice text");
                      return;
                    }

                    print(
                        'Extracted from voice: ${card.firstName} ${card.lastName} from ${card.companyName}');
                    await Get.toNamed(AddCardFormScreen.routeName,
                        arguments: card);
                  } else {
                    showToast("No text recognized");
                  }
                } catch (e) {
                  print('Error in voice extraction: $e');
                  showToast("Failed to process voice data");
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, String title, IconData icon,
      {required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 24,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(height: 6),
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 0.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).primaryColor.withOpacity(0.9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Filter options enum
enum FilterOption { all, drafts, synced, recent }
