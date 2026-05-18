import 'package:card_sync_ai/constants/field_const.dart';
import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/models/visiting_card_data.dart';
import 'package:card_sync_ai/utils/company_name_resolver.dart';
import 'package:uuid/uuid.dart';

class BusinessCardModel {
  String id;
  String? image;
  String? title;
  String? firstName;
  String? middleName;
  String? lastName;
  List<String> coOwners;
  String? primaryPhone;
  String? mobilePhone;
  String? officePhone;
  String? email;
  String? companyName;
  String? position;
  String? description;
  String? website;
  String? industry;
  String? street;
  String? city;
  String? state;
  String? postalCode;
  String? country;
  String? notes;
  String? leadId;
  bool savedToDraft;
  bool savedToContact;
  bool savedToOdoo;
  bool isBothSideIncluded;
  DateTime createdAt;
  String? activityType;
  DateTime? dueDate;
  String? summary;
  String? assignedTo;
  String? assignedToId;
  String? note;
  CardSource source;

  /// Get the source as a string for backward compatibility
  String? get sourceString => source.toStorageString();

  /// Check if the card source is QR Code
  bool get isFromQrCode => source.isQrCode;

  /// Check if the card source is image (camera or gallery)
  bool get isFromImage =>
      source == CardSource.camera || source == CardSource.gallery;

  /// Check if the card source supports back side scanning
  bool get supportsBackSideScanning => source.supportsBackSideScanning;

  String? get fullName {
    String name = [title, firstName, middleName, lastName]
        .where((e) => e?.trim().isNotEmpty == true)
        .map((e) => e!.trim())
        .join(' ')
        .trim();

    if (name.isEmpty) return null;
    return name;
  }

  BusinessCardModel({
    String? id,
    this.image,
    this.title,
    this.firstName,
    this.middleName,
    this.lastName,
    List<String>? coOwners,
    this.primaryPhone,
    this.mobilePhone,
    this.officePhone,
    this.email,
    this.companyName,
    this.position,
    this.description,
    this.website,
    this.industry,
    this.street,
    this.city,
    this.state,
    this.postalCode,
    this.country,
    this.notes,
    this.leadId,
    this.savedToDraft = false,
    this.savedToContact = false,
    this.savedToOdoo = false,
    this.isBothSideIncluded = false,
    DateTime? createdAt,
    this.activityType,
    this.dueDate,
    this.summary,
    this.assignedTo,
    this.assignedToId,
    this.note,
    this.source = CardSource.unknown,
  })  : coOwners = coOwners ?? const [],
        id = id ?? Uuid().v1(),
        createdAt = createdAt ?? DateTime.now();

  factory BusinessCardModel.fromJson(
    Map<String, dynamic> json, {
    String? image,
  }) {
    String? stringValue(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value == null) continue;
        final text = value.toString().trim();
        if (text.isNotEmpty) return text;
      }
      return null;
    }

    List<String> stringListValue(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value == null) continue;
        if (value is List) {
          return value
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList();
        }
        final text = value.toString().trim();
        if (text.isEmpty) continue;
        return text
            .split(RegExp(r'[\n,;]+'))
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList();
      }
      return const [];
    }

    final fullName = stringValue([FieldConst.name, 'full_name', 'fullName']);
    final firstName = stringValue([FieldConst.firstName, 'firstName']) ??
        _firstName(fullName);
    final middleName = stringValue([FieldConst.middleName, 'middleName']);
    final lastName =
        stringValue([FieldConst.lastName, 'lastName']) ?? _lastName(fullName);
    final street = stringValue([
      FieldConst.street,
      FieldConst.address,
      'street_address',
      'streetAddress',
    ]);
    final position = stringValue([
      FieldConst.position,
      'designation',
      'job_title',
      'jobTitle',
    ]);
    var companyName =
        stringValue([FieldConst.companyName, 'company', 'companyName']);
    var notes = stringValue([FieldConst.notes]);
    final displayName = [firstName, middleName, lastName]
        .where((part) => part?.trim().isNotEmpty == true)
        .join(' ');
    if (companyName == null && notes != null) {
      companyName = CompanyNameResolver.resolveBestCandidate(
        notes.split(RegExp(r'\r?\n')),
        existingName: displayName.isEmpty ? fullName : displayName,
        designation: position,
      );
    }
    notes = CompanyNameResolver.removeLineFromNotes(notes, companyName);

    return BusinessCardModel(
      id: json[FieldConst.uniqueId],
      image: image ?? json[FieldConst.image],
      title: stringValue([FieldConst.title]),
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      coOwners: stringListValue([
        FieldConst.coOwners,
        'coOwners',
        'co_owner',
        'coOwner',
        'owners',
        'partners',
      ]),
      primaryPhone: stringValue([
        FieldConst.primaryPhone,
        FieldConst.phone,
        'phone_number',
        'phoneNumber',
      ]),
      mobilePhone:
          stringValue([FieldConst.mobilePhone, 'mobile', 'mobilePhone']),
      officePhone:
          stringValue([FieldConst.officePhone, 'office', 'officePhone']),
      email: stringValue([FieldConst.email]),
      companyName: companyName,
      position: position,
      description: stringValue([FieldConst.description]),
      website: stringValue([FieldConst.website, 'url']),
      industry: stringValue([FieldConst.industry]),
      street: street,
      city: stringValue([FieldConst.city]),
      state: stringValue([FieldConst.state]),
      postalCode: stringValue([FieldConst.postalCode, 'zip', 'zipcode']),
      country: stringValue([FieldConst.country]),
      notes: notes,
      leadId: stringValue([FieldConst.leadId, 'leadId']),
      savedToDraft: json[FieldConst.savedToDraft] ?? false,
      savedToContact: json[FieldConst.savedToContact] ?? false,
      savedToOdoo: json[FieldConst.savedToOdoo] ?? false,
      isBothSideIncluded: json[FieldConst.isBothSideIncluded] ?? false,
      createdAt: json[FieldConst.createdAt] != null
          ? DateTime.parse(json[FieldConst.createdAt])
          : null,
      activityType: json[FieldConst.activityName],
      dueDate: json[FieldConst.dueDate] != null
          ? DateTime.parse(json[FieldConst.dueDate])
          : null,
      summary: json[FieldConst.summary],
      assignedTo: json[FieldConst.assignTo],
      assignedToId: json[FieldConst.assignToId],
      note: json[FieldConst.note],
      source: CardSource.fromString(json[FieldConst.sourceName]),
    );
  }

  static List<String> _nameParts(String? fullName) {
    if (fullName == null) return const [];
    return fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
  }

  static String? _firstName(String? fullName) {
    final parts = _nameParts(fullName);
    return parts.isEmpty ? null : parts.first;
  }

  static String? _lastName(String? fullName) {
    final parts = _nameParts(fullName);
    return parts.length < 2 ? null : parts.sublist(1).join(' ');
  }

  factory BusinessCardModel.fromVisitingCardData(
    VisitingCardData data, {
    String? image,
  }) {
    return BusinessCardModel(
      image: image,
      firstName: data.name,
      coOwners: _coOwnersFromNotes(data.rawText),
      primaryPhone: data.phone,
      email: data.email,
      companyName: data.company,
      position: data.designation,
      website: data.website,
      street: data.address,
      source: CardSource.camera,
    );
  }

  Map<String, dynamic> toJson() => {
        FieldConst.uniqueId: id,
        FieldConst.image: image,
        FieldConst.title: title,
        FieldConst.firstName: firstName,
        FieldConst.middleName: middleName,
        FieldConst.lastName: lastName,
        FieldConst.coOwners: coOwners,
        FieldConst.primaryPhone: primaryPhone,
        FieldConst.mobilePhone: mobilePhone,
        FieldConst.officePhone: officePhone,
        FieldConst.email: email,
        FieldConst.companyName: companyName,
        FieldConst.position: position,
        FieldConst.description: description,
        FieldConst.website: website,
        FieldConst.industry: industry,
        FieldConst.street: street,
        FieldConst.city: city,
        FieldConst.state: state,
        FieldConst.postalCode: postalCode,
        FieldConst.country: country,
        FieldConst.notes: notes,
        FieldConst.leadId: leadId,
        FieldConst.savedToDraft: savedToDraft,
        FieldConst.savedToContact: savedToContact,
        FieldConst.savedToOdoo: savedToOdoo,
        FieldConst.isBothSideIncluded: isBothSideIncluded,
        FieldConst.createdAt: createdAt.toIso8601String(),
        FieldConst.activityName: activityType,
        FieldConst.dueDate: dueDate?.toIso8601String(),
        FieldConst.summary: summary,
        FieldConst.assignTo: assignedTo,
        FieldConst.assignToId: assignedToId,
        FieldConst.note: note,
        FieldConst.sourceName: source.toStorageString(),
      };

  BusinessCardModel copyWith({
    String? image,
    String? title,
    String? firstName,
    String? middleName,
    String? lastName,
    List<String>? coOwners,
    String? primaryPhone,
    String? mobilePhone,
    String? officePhone,
    String? email,
    String? companyName,
    String? position,
    String? description,
    String? website,
    String? industry,
    String? street,
    String? city,
    String? state,
    String? postalCode,
    String? country,
    String? notes,
    String? leadId,
    bool? savedToDraft,
    bool? savedToContact,
    bool? savedToOdoo,
    bool? isBothSideIncluded,
    DateTime? createdAt,
    String? activityType,
    DateTime? dueDate,
    String? summary,
    String? assignedTo,
    String? assignedToId,
    String? note,
    CardSource? source,
  }) {
    return BusinessCardModel(
      id: id,
      image: image ?? this.image,
      title: title ?? this.title,
      firstName: firstName ?? this.firstName,
      middleName: middleName ?? this.middleName,
      lastName: lastName ?? this.lastName,
      coOwners: coOwners ?? this.coOwners,
      primaryPhone: primaryPhone ?? this.primaryPhone,
      mobilePhone: mobilePhone ?? this.mobilePhone,
      officePhone: officePhone ?? this.officePhone,
      email: email ?? this.email,
      companyName: companyName ?? this.companyName,
      position: position ?? this.position,
      description: description ?? this.description,
      website: website ?? this.website,
      industry: industry ?? this.industry,
      street: street ?? this.street,
      city: city ?? this.city,
      state: state ?? this.state,
      postalCode: postalCode ?? this.postalCode,
      country: country ?? this.country,
      notes: notes ?? this.notes,
      leadId: leadId ?? this.leadId,
      savedToDraft: savedToDraft ?? this.savedToDraft,
      savedToContact: savedToContact ?? this.savedToContact,
      savedToOdoo: savedToOdoo ?? this.savedToOdoo,
      isBothSideIncluded: isBothSideIncluded ?? this.isBothSideIncluded,
      createdAt: createdAt ?? this.createdAt,
      activityType: activityType ?? this.activityType,
      dueDate: dueDate ?? this.dueDate,
      summary: summary ?? this.summary,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToId: assignedToId ?? this.assignedToId,
      note: note ?? this.note,
      source: source ?? this.source,
    );
  }

  static List<String> _coOwnersFromNotes(String? rawText) {
    if (rawText == null) return const [];
    final coOwnerMatch = RegExp(r'co-?owners?\s*:\s*(.+)', caseSensitive: false)
        .firstMatch(rawText);
    if (coOwnerMatch == null) return const [];
    return coOwnerMatch
        .group(1)!
        .split(RegExp(r'[,;]+'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }
}
