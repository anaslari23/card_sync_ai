import 'dart:io';

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:logger/logger.dart';
import 'package:oktoast/oktoast.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/business_card_model.dart';

final _logger = Logger();

/// Exception thrown when contact saving fails
class ContactSaveException implements Exception {
  final String message;
  final Object? originalError;

  ContactSaveException(this.message, {this.originalError});

  @override
  String toString() =>
      'ContactSaveException: $message${originalError != null ? ' ($originalError)' : ''}';
}

/// Result of saving a contact
class ContactSaveResult {
  final bool success;
  final String? contactId;
  final String? errorMessage;
  final Object? error;

  ContactSaveResult.success(this.contactId)
      : success = true,
        errorMessage = null,
        error = null;

  ContactSaveResult.failure(this.errorMessage, {this.error})
      : success = false,
        contactId = null;

  @override
  String toString() {
    return success
        ? 'ContactSaveResult: Success (ID: $contactId)'
        : 'ContactSaveResult: Failure ($errorMessage)';
  }
}

/// Sanitizes a string by trimming and checking for emptiness
String? _sanitizeString(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Validates and formats a phone number
String? _sanitizePhoneNumber(String? number) {
  if (number == null) return null;

  // Remove all non-digit characters except + (which is only valid at the start)
  final sanitized = number
      .trim()
      .replaceAll(RegExp(r'[^\d+]'), '')
      .replaceAll(
          RegExp(r'^\++'), '+') // Replace multiple leading + with a single one
      .replaceAll(
          RegExp(r'(?<=.)\+'), ''); // Remove any + that isn't at the start

  return sanitized.isEmpty ? null : sanitized;
}

/// Creates a list of phone numbers from the business card
List<Phone> _createPhoneList(BusinessCardModel card) {
  final phones = <Phone>[];

  void addPhone(String? number, PhoneLabel label, {bool isPrimary = false}) {
    final sanitized = _sanitizePhoneNumber(number);
    if (sanitized != null) {
      phones.add(Phone(
        sanitized,
        label: label,
        customLabel: isPrimary ? 'Primary' : "",
      ));
    }
  }

  // Order matters - primary phone first
  addPhone(card.primaryPhone, PhoneLabel.main, isPrimary: true);
  addPhone(card.mobilePhone, PhoneLabel.mobile);
  addPhone(card.officePhone, PhoneLabel.work);
  // Add fax if available in the model
  // addPhone(card.fax, PhoneLabel.fax);

  return phones;
}

/// Validates an email address
bool _isValidEmail(String email) {
  final emailRegex =
      RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
  return emailRegex.hasMatch(email);
}

/// Creates a list of email addresses from the business card
List<Email> _createEmailList(BusinessCardModel card) {
  final emails = <Email>[];

  void addEmail(String? email, EmailLabel label) {
    final sanitized = _sanitizeString(email);
    if (sanitized != null && _isValidEmail(sanitized)) {
      emails.add(Email(sanitized.toLowerCase(), label: label));
    }
  }

  addEmail(card.email, EmailLabel.work);
  // Add alternative email if available in the model
  // addEmail(card.alternativeEmail, EmailLabel.other);

  return emails;
}

/// Creates an address object from the business card
Address? _createAddress(BusinessCardModel card) {
  final components = [
    card.street,
    card.city,
    card.state,
    card.postalCode,
    card.country,
  ].map(_sanitizeString).toList();

  // Check if at least one component is present
  if (components.every((element) => element == null)) return null;

  // Create a formatted address string for better display
  final formattedAddress = [
    components[0],
    components[1],
    components[2] != null || components[3] != null
        ? [components[2], components[3]].whereType<String>().join(' ')
        : null,
    components[4],
  ].whereType<String>().join(', ');

  return Address(
    'Business',
    street: components[0] ?? '',
    city: components[1] ?? '',
    state: components[2] ?? '',
    postalCode: components[3] ?? '',
    country: components[4] ?? '',
    label: AddressLabel.work,
    // formattedAddress: formattedAddress.isEmpty ? null : formattedAddress,
  );
}

/// Creates an organization object from the business card
Organization? _createOrganization(BusinessCardModel card) {
  final company = _sanitizeString(card.companyName);
  final title = _sanitizeString(card.position);

  // If both company and title are null, don't create an organization
  if (company == null && title == null) return null;

  return Organization(
    company: company ?? '',
    title: title ?? '',
    // department: _sanitizeString(card.department) ?? '',
    jobDescription: _sanitizeString(card.description) ?? '',
  );
}

/// Saves a business card as a contact on the device
///
/// Returns a [ContactSaveResult] with the status and ID of the saved contact
Future<ContactSaveResult> saveContactToDevice({
  required BusinessCardModel businessCard,
}) async {
  try {
    final permissionStatus = await _requestContactPermission();
    switch (permissionStatus) {
      case PermissionStatus.denied:
        return ContactSaveResult.failure('Contact permission denied');
      case PermissionStatus.permanentlyDenied:
        return ContactSaveResult.failure(
            'Contact permission permanently denied. Please enable it in settings.');
      case PermissionStatus.restricted:
        return ContactSaveResult.failure('Contact access is restricted');
      case PermissionStatus.limited:
        _logger.w(
            'Limited contact permission granted - some features may not work');
        break;
      case PermissionStatus.provisional:
      case PermissionStatus.granted:
        // Continue with contact creation
        break;
    }

    final organization = _createOrganization(businessCard);
    final address = _createAddress(businessCard);
    final website = _sanitizeString(businessCard.website);

    final newContact = Contact()
      ..name.prefix = _sanitizeString(businessCard.title) ?? ''
      ..name.first = _sanitizeString(businessCard.firstName) ?? ''
      ..name.middle = _sanitizeString(businessCard.middleName) ?? ''
      ..name.last = _sanitizeString(businessCard.lastName) ?? ''
      // ..name.suffix = _sanitizeString(businessCard.suffix) ?? ''
      ..phones = _createPhoneList(businessCard)
      ..emails = _createEmailList(businessCard);

    // Only add non-null fields to avoid empty entries
    if (organization != null) {
      newContact.organizations = [organization];
    }

    if (address != null) {
      newContact.addresses = [address];
    }

    if (website != null) {
      newContact.websites = [Website(website, label: WebsiteLabel.work)];
    }

    final notes = _sanitizeString(businessCard.notes);
    if (notes != null) {
      newContact.notes = [Note(notes)];
    }

    final savedContact = await newContact.insert();
    if (savedContact.id.isEmpty) {
      return ContactSaveResult.failure(
          'Failed to save contact: No ID returned');
    }

    _logger.i('Contact saved successfully: ${savedContact.displayName}');
    showToast("Contact saved successfully: ${savedContact.displayName}");
    return ContactSaveResult.success(savedContact.id);
  } catch (e, stackTrace) {
    _logger.e('Error saving contact', error: e, stackTrace: stackTrace);
    showToast("Failed to save contact: ${e.toString()}");
    return ContactSaveResult.failure('Failed to save contact: ${e.toString()}',
        error: e);
  }
}

/// Opens a contact in the system's contact app
///
/// Returns true if the contact app was opened successfully, false otherwise
Future<bool> openContact(String contactId) async {
  if (contactId.isEmpty) {
    _logger.w('Cannot open contact with empty ID');
    return false;
  }

  try {
    if (Platform.isAndroid) {
      final intent =
          Uri.parse('content://com.android.contacts/contacts/$contactId');
      return await launchUrl(intent, mode: LaunchMode.externalApplication);
    } else if (Platform.isIOS) {
      final uri = Uri.parse('contacts://$contactId');
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _logger.w('Opening contacts not supported on this platform');
      return false;
    }
  } catch (e, stackTrace) {
    _logger.w('Could not open contact', error: e, stackTrace: stackTrace);
    return false;
  }
}

/// Requests contact permission and returns the status
Future<PermissionStatus> _requestContactPermission() async {
  final status = await Permission.contacts.status;

  if (status.isDenied) {
    return await Permission.contacts.request();
  }

  return status;
}
