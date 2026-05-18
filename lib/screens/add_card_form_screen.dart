import 'dart:convert';
import 'dart:typed_data';

import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/managers/loading_manager.dart';
import 'package:card_sync_ai/screens/home_screen.dart';
import 'package:card_sync_ai/utils/extract_card_details.dart';
import 'package:card_sync_ai/utils/marge_image_side_by_side.dart';
import 'package:card_sync_ai/utils/save_contact.dart';
import 'package:card_sync_ai/utils/save_to_odoo.dart';
import 'package:card_sync_ai/widgets/custom_button.dart';
import 'package:card_sync_ai/widgets/custom_form_field.dart';
import 'package:card_sync_ai/widgets/my_scaffold.dart'; // Add this import
import 'package:form_validator/form_validator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:oktoast/oktoast.dart';

/// Enum representing different save destinations for a business card
enum SaveType { contact, draft, odoo }

class AddCardFormScreen extends StatefulWidget {
  static const String routeName = '/add-card';
  const AddCardFormScreen({super.key});

  @override
  State<AddCardFormScreen> createState() => _AddCardFormScreenState();
}

class _AddCardFormScreenState extends State<AddCardFormScreen> {
  final _formKey = GlobalKey<FormState>();
  BusinessCardModel? _card;
  String? _image;

  // Form Controllers
  final _titleController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final List<TextEditingController> _coOwnerControllers = [];
  final _primaryPhoneController = TextEditingController();
  final _mobilePhoneController = TextEditingController();
  final _officePhoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _companyNameController = TextEditingController();
  final _positionController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _websiteController = TextEditingController();
  final _industryController = TextEditingController();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _countryController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is BusinessCardModel) {
      _card = args;
      _image = args.image;
      _titleController.text = args.title ?? '';
      _firstNameController.text = args.firstName ?? '';
      _middleNameController.text = args.middleName ?? '';
      _lastNameController.text = args.lastName ?? '';
      _setCoOwnerControllers(args.coOwners);
      _primaryPhoneController.text = args.primaryPhone ?? '';
      _mobilePhoneController.text = args.mobilePhone ?? '';
      _officePhoneController.text = args.officePhone ?? '';
      _emailController.text = args.email ?? '';
      _companyNameController.text = args.companyName ?? '';
      _positionController.text = args.position ?? '';
      _descriptionController.text = args.description ?? '';
      _websiteController.text = args.website ?? '';
      _industryController.text = args.industry ?? '';
      _streetController.text = args.street ?? '';
      _cityController.text = args.city ?? '';
      _stateController.text = args.state ?? '';
      _postalCodeController.text = args.postalCode ?? '';
      _countryController.text = args.country ?? '';
      _notesController.text = args.notes ?? '';
    }
  }

  @override
  void dispose() {
    // Dispose all controllers
    _titleController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    for (final controller in _coOwnerControllers) {
      controller.dispose();
    }
    _primaryPhoneController.dispose();
    _mobilePhoneController.dispose();
    _officePhoneController.dispose();
    _emailController.dispose();
    _companyNameController.dispose();
    _positionController.dispose();
    _descriptionController.dispose();
    _websiteController.dispose();
    _industryController.dispose();
    _streetController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _postalCodeController.dispose();
    _countryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Sets data from a business card model to the form fields
  void _setData({required BusinessCardModel businessCardData}) {
    _card = businessCardData;

    setState(() {
      _image = businessCardData.image;
      // _backImage = businessCardData.backImage;

      // Fill form fields
      _titleController.text = businessCardData.title ?? "";
      _firstNameController.text = businessCardData.firstName ?? "";
      _middleNameController.text = businessCardData.middleName ?? "";
      _lastNameController.text = businessCardData.lastName ?? "";
      _setCoOwnerControllers(businessCardData.coOwners);
      _primaryPhoneController.text = businessCardData.primaryPhone ?? "";
      _mobilePhoneController.text = businessCardData.mobilePhone ?? "";
      _officePhoneController.text = businessCardData.officePhone ?? "";
      _emailController.text = businessCardData.email ?? "";
      _companyNameController.text = businessCardData.companyName ?? "";
      _positionController.text = businessCardData.position ?? "";
      _descriptionController.text = businessCardData.description ?? "";
      _websiteController.text = businessCardData.website ?? "";
      _industryController.text = businessCardData.industry ?? "";
      _streetController.text = businessCardData.street ?? "";
      _cityController.text = businessCardData.city ?? "";
      _stateController.text = businessCardData.state ?? "";
      _postalCodeController.text = businessCardData.postalCode ?? "";
      _countryController.text = businessCardData.country ?? "";
      _notesController.text = businessCardData.notes ?? "";
    });
  }

  void _setCoOwnerControllers(List<String> coOwners) {
    for (final controller in _coOwnerControllers) {
      controller.dispose();
    }
    _coOwnerControllers
      ..clear()
      ..addAll(coOwners
          .where((owner) => owner.trim().isNotEmpty)
          .map((owner) => TextEditingController(text: owner.trim())));
  }

  List<String> _coOwnersFromForm() {
    return _coOwnerControllers
        .map((controller) => controller.text.trim())
        .where((owner) => owner.isNotEmpty)
        .toList();
  }

  void _addCoOwnerField() {
    setState(() {
      _coOwnerControllers.add(TextEditingController());
    });
  }

  void _removeCoOwnerField(int index) {
    setState(() {
      final controller = _coOwnerControllers.removeAt(index);
      controller.dispose();
    });
  }

  /// Creates a BusinessCardModel from the form data
  BusinessCardModel? _getCardDetails() {
    final card = _buildCardFromForm(validateContact: true);
    if (card != null) card.savedToDraft = true;
    return card;
  }

  BusinessCardModel? _buildCardFromForm({required bool validateContact}) {
    // Validate at least one contact method
    final bool hasContactMethod = _primaryPhoneController.text.isNotEmpty ||
        _mobilePhoneController.text.isNotEmpty ||
        _emailController.text.isNotEmpty;

    if (validateContact && !hasContactMethod) {
      showToast('Please provide at least one contact method (phone or email)');
      return null;
    }

    final card = _card!.copyWith(
      title: _titleController.text.isEmpty ? null : _titleController.text,
      firstName:
          _firstNameController.text.isEmpty ? null : _firstNameController.text,
      middleName: _middleNameController.text.isEmpty
          ? null
          : _middleNameController.text,
      lastName:
          _lastNameController.text.isEmpty ? null : _lastNameController.text,
      coOwners: _coOwnersFromForm(),
      primaryPhone: _primaryPhoneController.text.isEmpty
          ? null
          : _primaryPhoneController.text,
      mobilePhone: _mobilePhoneController.text.isEmpty
          ? null
          : _mobilePhoneController.text,
      officePhone: _officePhoneController.text.isEmpty
          ? null
          : _officePhoneController.text,
      email: _emailController.text.isEmpty ? null : _emailController.text,
      companyName: _companyNameController.text.isEmpty
          ? null
          : _companyNameController.text,
      position:
          _positionController.text.isEmpty ? null : _positionController.text,
      description: _descriptionController.text.isEmpty
          ? null
          : _descriptionController.text,
      website: _websiteController.text.isEmpty ? null : _websiteController.text,
      industry:
          _industryController.text.isEmpty ? null : _industryController.text,
      street: _streetController.text.isEmpty ? null : _streetController.text,
      city: _cityController.text.isEmpty ? null : _cityController.text,
      state: _stateController.text.isEmpty ? null : _stateController.text,
      postalCode: _postalCodeController.text.isEmpty
          ? null
          : _postalCodeController.text,
      country: _countryController.text.isEmpty ? null : _countryController.text,
      notes: _notesController.text.isEmpty ? null : _notesController.text,
      image: _image,
      // backImage: _backImage,
    );

    // Update business card list
    // _updateBusinessCardList(card);
    return card;
  }

  /// Handle save actions based on the save type
  Future<void> _handleSave({required SaveType saveType}) async {
    final card = _getCardDetails();
    if (card == null) return;

    switch (saveType) {
      case SaveType.contact:
        saveContactToDevice(businessCard: card);
        break;
      case SaveType.draft:
        card.savedToDraft = true;
        showToast('Saved to draft');
        break;
      case SaveType.odoo:
        await saveToOdoo(card: card);
        break;
    }

    Get.find<BusinessCardService>().addCardIfExitingUpdateCard(newCard: card);

    Get.offAllNamed(HomeScreen.routeName);
  }

  /// Adds and processes the back side of a business card
  Future<void> _addBackSideImage() async {
    // Validate that the card source supports back side scanning
    if (_card?.source == null || !_card!.supportsBackSideScanning) {
      showToast('Back side scanning is not supported for this card source');
      return;
    }

    // Validate front image exists
    if (_card?.image == null) {
      showToast('Front image not available');
      return;
    }

    try {
      // Step 1: Prepare front image
      final frontImage = await _prepareFrontImage();
      if (frontImage == null) return;

      final backImage = await _pickBackSideImage();
      if (backImage == null) {
        showToast('No back image captured or selected');
        return;
      }

      // Step 3: Process and combine images
      // showToast(
      //   'Processing both sides of your card...',
      // );

      LoadingManager.startLoading();

      final combinedImage = await _combineImages(frontImage, backImage);
      if (combinedImage == null) return;

      // Step 4: Extract card details from combined image
      await _extractAndUpdateCardData(backImage, combinedImage);
    } catch (e) {
      debugPrint('Unexpected error in _addBackSideImage: ${e.toString()}');
      showToast('An unexpected error occurred');
    } finally {
      LoadingManager.dismissLoading();
    }
  }

  Future<Uint8List?> _pickBackSideImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Capture back side'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Upload back side'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return null;
    final pickedImage = await ImagePicker().pickImage(source: source);
    return pickedImage?.readAsBytes();
  }

  /// Prepares the front image by decoding it from base64
  Future<Uint8List?> _prepareFrontImage() async {
    try {
      return base64Decode(_card!.image!);
    } catch (e) {
      showToast('Failed to process front image: ${_truncateError(e)}');
      return null;
    }
  }

  /// Combines front and back images side by side
  Future<Uint8List?> _combineImages(
      Uint8List frontImage, Uint8List backImage) async {
    try {
      return await mergeImagesSideBySide(frontImage, backImage);
    } catch (e) {
      showToast('Failed to combine images: ${_truncateError(e)}');
      return null;
    }
  }

  /// Extracts card details from the combined image and updates the form data
  Future<void> _extractAndUpdateCardData(
      Uint8List backImage, Uint8List combinedImage) async {
    try {
      final generatedCard =
          await captureAndExtractCardDetails(providedImage: backImage);

      if (generatedCard == null) {
        throw Exception('Could not extract card details');
      }

      final currentCard = _buildCardFromForm(validateContact: false) ?? _card!;
      final mergedCard = _mergeBackSideData(
        currentCard: currentCard,
        backSideCard: generatedCard,
        combinedImageBase64: base64Encode(combinedImage),
      );

      _setData(businessCardData: mergedCard);

      // final c = _getCardDetails();

      // _handleSave(
      //   saveType: SaveType.draft,
      // );

      showToast('Successfully extracted data from both sides!');
    } catch (e) {
      showToast('Error extracting card details: ${_truncateError(e)}');
    }
  }

  BusinessCardModel _mergeBackSideData({
    required BusinessCardModel currentCard,
    required BusinessCardModel backSideCard,
    required String combinedImageBase64,
  }) {
    final notes = <String>[];

    void addNote(String? value) {
      final text = value?.trim();
      if (text == null || text.isEmpty) return;
      if (!notes.contains(text)) notes.add(text);
    }

    String? keepOrFill(String? current, String? incoming) {
      final currentText = current?.trim();
      final incomingText = incoming?.trim();
      if (currentText == null || currentText.isEmpty) return incomingText;
      return currentText;
    }

    String? keepNamePart(String? current, String? incoming) {
      final currentText = current?.trim();
      if (currentText == null || currentText.isEmpty) return incoming?.trim();
      return currentText;
    }

    final currentPhones = [
      currentCard.primaryPhone,
      currentCard.mobilePhone,
      currentCard.officePhone,
    ];
    final backPhones = [
      backSideCard.primaryPhone,
      backSideCard.mobilePhone,
      backSideCard.officePhone,
    ];
    for (final phone in backPhones) {
      final text = phone?.trim();
      if (text == null || text.isEmpty) continue;
      if (!currentPhones.any((p) => p?.trim() == text)) {
        final emptyIndex =
            currentPhones.indexWhere((p) => p == null || p.trim().isEmpty);
        if (emptyIndex == -1) {
          addNote(text);
        } else {
          currentPhones[emptyIndex] = text;
        }
      }
    }

    addNote(currentCard.notes);
    addNote(backSideCard.notes);

    final hasCurrentAddress = [
      currentCard.street,
      currentCard.city,
      currentCard.state,
      currentCard.postalCode,
      currentCard.country,
    ].any((part) => part?.trim().isNotEmpty == true);
    final backAddress = [
      backSideCard.street,
      backSideCard.city,
      backSideCard.state,
      backSideCard.postalCode,
      backSideCard.country,
    ].where((part) => part?.trim().isNotEmpty == true).join(', ');
    if (hasCurrentAddress) {
      addNote(backAddress);
    }

    final coOwners = <String>[...currentCard.coOwners];
    void addCoOwner(String? owner) {
      final text = owner?.trim();
      if (text == null || text.isEmpty) return;
      final mainName = currentCard.fullName?.trim().toLowerCase();
      if (mainName != null && text.toLowerCase() == mainName) return;
      if (!coOwners
          .any((existing) => existing.toLowerCase() == text.toLowerCase())) {
        coOwners.add(text);
      }
    }

    for (final owner in backSideCard.coOwners) {
      addCoOwner(owner);
    }
    if (currentCard.fullName != null &&
        backSideCard.fullName != null &&
        currentCard.fullName!.trim().toLowerCase() !=
            backSideCard.fullName!.trim().toLowerCase()) {
      addCoOwner(backSideCard.fullName);
    }

    final mergedCard = BusinessCardModel(
      id: currentCard.id,
      image: combinedImageBase64,
      title: keepOrFill(currentCard.title, backSideCard.title),
      firstName: keepNamePart(currentCard.firstName, backSideCard.firstName),
      middleName: keepNamePart(currentCard.middleName, backSideCard.middleName),
      lastName: keepNamePart(currentCard.lastName, backSideCard.lastName),
      coOwners: coOwners,
      primaryPhone: currentPhones[0],
      mobilePhone: currentPhones[1],
      officePhone: currentPhones[2],
      email: keepOrFill(currentCard.email, backSideCard.email),
      companyName:
          keepOrFill(currentCard.companyName, backSideCard.companyName),
      position: keepOrFill(currentCard.position, backSideCard.position),
      description:
          keepOrFill(currentCard.description, backSideCard.description),
      website: keepOrFill(currentCard.website, backSideCard.website),
      industry: keepOrFill(currentCard.industry, backSideCard.industry),
      street: hasCurrentAddress
          ? currentCard.street
          : keepOrFill(currentCard.street, backSideCard.street),
      city: hasCurrentAddress
          ? currentCard.city
          : keepOrFill(currentCard.city, backSideCard.city),
      state: hasCurrentAddress
          ? currentCard.state
          : keepOrFill(currentCard.state, backSideCard.state),
      postalCode: hasCurrentAddress
          ? currentCard.postalCode
          : keepOrFill(currentCard.postalCode, backSideCard.postalCode),
      country: hasCurrentAddress
          ? currentCard.country
          : keepOrFill(currentCard.country, backSideCard.country),
      notes: notes.isEmpty ? null : notes.join('\n'),
      leadId: currentCard.leadId,
      savedToContact: currentCard.savedToContact,
      savedToDraft: currentCard.savedToDraft,
      savedToOdoo: currentCard.savedToOdoo,
      isBothSideIncluded: true,
      createdAt: currentCard.createdAt,
      activityType: currentCard.activityType,
      dueDate: currentCard.dueDate,
      summary: currentCard.summary,
      assignedTo: currentCard.assignedTo,
      assignedToId: currentCard.assignedToId,
      note: currentCard.note,
      source: currentCard.source,
    );

    return mergedCard;
  }

  /// Truncates error messages to avoid overly long toast messages
  String _truncateError(dynamic error) {
    final errorMsg = error.toString();
    return errorMsg.length > 50 ? '${errorMsg.substring(0, 47)}...' : errorMsg;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return MyScaffold(
      appBar: AppBar(
        title: const Text('Scanned Business Card'),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                builder: (context) => Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.save),
                        title: const Text('Save to Draft'),
                        onTap: () {
                          Navigator.pop(context);
                          _handleSave(saveType: SaveType.draft);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.contacts),
                        title: const Text('Save to Contacts'),
                        onTap: () {
                          Navigator.pop(context);
                          _handleSave(saveType: SaveType.contact);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.cloud_upload),
                        title: const Text('Send to Odoo'),
                        onTap: () {
                          Navigator.pop(context);
                          _handleSave(saveType: SaveType.odoo);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card image
              if (_card!.isFromImage) _buildCardImage(),
              if (_card!.isFromImage) const SizedBox(height: 20),
              // Hide "Add card's back side" button for QR scanned cards
              if (_card?.isBothSideIncluded != true && _card!.isFromImage)
                Row(
                  children: [
                    Spacer(),
                    CustomButton(
                      onPressed: _addBackSideImage,
                      text: "Add card's back side",
                    ),
                  ],
                ),
              const SizedBox(height: 20),

              // Form sections
              _buildFormSection("Person Information", [
                CustomFormField(
                  labelSeparate: true,
                  controller: _titleController,
                  label: "Title (Mr./Ms./Dr.)",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _firstNameController,
                  label: "First Name",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _middleNameController,
                  label: "Middle Name",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _lastNameController,
                  label: "Last Name",
                ),
                SizedBox(height: 10),
                _buildCoOwnerFields(),
                SizedBox(height: 10),
              ]),
              _buildFormSection(
                "Contact Information",
                [
                  CustomFormField(
                    labelSeparate: true,
                    controller: _primaryPhoneController,
                    label: "Primary Phone",
                    keyboardType: TextInputType.phone,
                  ),
                  SizedBox(height: 10),
                  CustomFormField(
                    labelSeparate: true,
                    controller: _mobilePhoneController,
                    label: "Mobile Phone",
                    keyboardType: TextInputType.phone,
                  ),
                  SizedBox(height: 10),
                  CustomFormField(
                    labelSeparate: true,
                    controller: _officePhoneController,
                    label: "Office Phone",
                    keyboardType: TextInputType.phone,
                  ),
                  SizedBox(height: 10),
                  CustomFormField(
                    labelSeparate: true,
                    controller: _emailController,
                    label: "Email",
                    keyboardType: TextInputType.emailAddress,
                    validator:
                        ValidationBuilder(optional: true).email().build(),
                  ),
                  SizedBox(height: 10),
                ],
              ),
              _buildFormSection("Business Information", [
                CustomFormField(
                  labelSeparate: true,
                  controller: _companyNameController,
                  label: "Company Name",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _positionController,
                  label: "Position/Title",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _descriptionController,
                  label: "Description",
                  maxLines: 3,
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _websiteController,
                  label: "Website",
                  keyboardType: TextInputType.url,
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _industryController,
                  label: "Industry",
                ),
                SizedBox(height: 10),
              ]),
              _buildFormSection("Address Information", [
                CustomFormField(
                  labelSeparate: true,
                  controller: _streetController,
                  label: "Street Address",
                  maxLines: 2,
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _cityController,
                  label: "City",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _stateController,
                  label: "State/Province",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _postalCodeController,
                  label: "Postal/ZIP Code",
                ),
                SizedBox(height: 10),
                CustomFormField(
                  labelSeparate: true,
                  controller: _countryController,
                  label: "Country",
                ),
                SizedBox(height: 10),
              ]),
              _buildFormSection("Additional Notes", [
                CustomFormField(
                  labelSeparate: true,
                  controller: _notesController,
                  label: "Notes",
                  maxLines: 4,
                ),
                SizedBox(height: 10),
              ]),

              const SizedBox(height: 120), // Increased space for buttons
            ],
          ),
        ),
      ),
      extendBody: true,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: 16.0,
              right: 16.0,
              top: 8.0,
              bottom: bottomPadding > 0 ? bottomPadding : 12.0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Draft button
                if (_card?.savedToDraft != true)
                  _buildActionButton(
                    'Draft',
                    Icons.save_rounded,
                    const Color(0xFF8E354A), // Deep red/maroon
                    () => _handleSave(saveType: SaveType.draft),
                  ),

                // Contact button
                _buildActionButton(
                  'Contact',
                  Icons.contacts_rounded,
                  const Color(0xFF7D6608), // Warm gold
                  () => _handleSave(saveType: SaveType.contact),
                ),

                // Odoo button
                _buildActionButton(
                  _card?.leadId is String ? "Update Odoo" : "Odoo",
                  Icons.cloud_upload_rounded,
                  const Color(0xFF5D4037), // Chocolate brown
                  () => _handleSave(saveType: SaveType.odoo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoOwnerFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Additional Owners',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
            TextButton.icon(
              onPressed: _addCoOwnerField,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Owner'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ],
        ),
        if (_coOwnerControllers.isEmpty)
          Text(
            'No additional owners',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
            ),
          )
        else
          ...List.generate(_coOwnerControllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: CustomFormField(
                labelSeparate: true,
                controller: _coOwnerControllers[index],
                label: 'Owner ${index + 2}',
                prefixIcon: Icons.person_outline_rounded,
                suffixWidget: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: 'Remove owner',
                  onPressed: () => _removeCoOwnerField(index),
                ),
              ),
            );
          }),
      ],
    );
  }

  /// Helper method to build a form section
  Widget _buildFormSection(String title, List<Widget> fields) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ...fields,
      ],
    );
  }

  /// Builds the card image display area
  Widget _buildCardImage() {
    final isBothSideIncluded = _card?.isBothSideIncluded == true;

    return GestureDetector(
      onTap: () {
        if (_image != null) {
          _showZoomableImage(base64Decode(_image!));
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          height: isBothSideIncluded ? 120 : 200,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
              width: 3,
            ),
          ),
          child: Stack(
            fit: StackFit.expand, // ← forces all children to expand fully
            children: [
              // Card image fills entire stack
              if (_image != null)
                Positioned.fill(
                  // ← key fix
                  child: Image.memory(
                    base64Decode(_image!),
                    fit: BoxFit.cover,
                  ),
                ),

              // Only add these elements if both sides are included
              if (isBothSideIncluded) ...[
                // Center divider
                Center(
                  child: Container(
                    width: 2,
                    height: double.infinity,
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.7),
                  ),
                ),

                // Front label
                Positioned(
                  top: 8,
                  left: 8,
                  child: _buildSideLabel('Front'),
                ),

                // Back label
                Positioned(
                  top: 8,
                  right: 8,
                  child: _buildSideLabel('Back'),
                ),
              ],

              // Zoom indicator
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.zoom_in,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shows a fullscreen zoomable view of the image
  void _showZoomableImage(Uint8List imageData) {
    showDialog(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Stack(
          children: [
            // Zoomable image
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: Image.memory(
                  imageData,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            // Close button
            Positioned(
              top: 40,
              right: 16,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Helper method to create consistent label widgets
  Widget _buildSideLabel(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  /// Helper method to build action buttons with gradient colors
  Widget _buildActionButton(
    String label,
    IconData icon,
    Color baseColor,
    VoidCallback onPressed,
  ) {
    // Create a slightly lighter shade for the gradient
    final Color gradientStart = HSLColor.fromColor(baseColor)
        .withLightness(HSLColor.fromColor(baseColor).lightness * 1.15)
        .toColor();

    return Expanded(
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 4.0), // Reduced from 6.0
        child: Container(
          height: 60, // Fixed height for compactness
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.0), // Reduced from 16.0
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [gradientStart, baseColor],
            ),
            boxShadow: [
              BoxShadow(
                color: baseColor.withValues(alpha: 0.4),
                blurRadius: 6, // Reduced from 8
                offset: const Offset(0, 2), // Reduced from Offset(0, 3)
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius:
                  BorderRadius.circular(12.0), // Match container radius
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 8.0), // Reduced from 12.0
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon,
                        color: Colors.white, size: 20), // Reduced from 24
                    const SizedBox(
                        width: 4), // Added spacing between icon and text
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12, // Reduced from 14
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3, // Reduced from 0.5
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
