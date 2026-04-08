import 'package:card_sync_ai/constants/field_const.dart';
import 'package:card_sync_ai/models/card_source.dart';
import 'package:card_sync_ai/models/visiting_card_data.dart';
import 'package:uuid/uuid.dart';

class BusinessCardModel {
  String id;
  String? image;
  String? title;
  String? firstName;
  String? middleName;
  String? lastName;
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
  })  : id = id ?? Uuid().v1(),
        createdAt = createdAt ?? DateTime.now();

  factory BusinessCardModel.fromJson(
    Map<String, dynamic> json, {
    String? image,
  }) {
    return BusinessCardModel(
      id: json[FieldConst.uniqueId],
      image: image ?? json[FieldConst.image],
      title: json[FieldConst.title],
      firstName: json[FieldConst.firstName],
      middleName: json[FieldConst.middleName],
      lastName: json[FieldConst.lastName],
      primaryPhone: json[FieldConst.primaryPhone],
      mobilePhone: json[FieldConst.mobilePhone],
      email: json[FieldConst.email],
      companyName: json[FieldConst.companyName],
      position: json[FieldConst.position],
      description: json[FieldConst.description],
      website: json[FieldConst.website],
      industry: json[FieldConst.industry],
      street: json[FieldConst.street],
      city: json[FieldConst.city],
      state: json[FieldConst.state],
      postalCode: json[FieldConst.postalCode],
      country: json[FieldConst.country],
      notes: json[FieldConst.notes],
      leadId: json[FieldConst.leadId],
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

  factory BusinessCardModel.fromVisitingCardData(
    VisitingCardData data, {
    String? image,
  }) {
    return BusinessCardModel(
      image: image,
      firstName: data.name,
      primaryPhone: data.phone,
      email: data.email,
      companyName: data.company,
      position: data.designation,
      website: data.website,
      street: data.address,
      notes: data.rawText,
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
        FieldConst.primaryPhone: primaryPhone,
        FieldConst.mobilePhone: mobilePhone,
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
}
