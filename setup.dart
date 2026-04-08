#!/usr/bin/env dart

import 'dart:convert';
import 'dart:io';

/// Model class representing an app from the JSON file
class AppInfoModel {
  final String appName;
  final String appBundleId;
  final String urlScheme;
  final String hostname;
  final String version;

  AppInfoModel({
    required this.appName,
    required this.appBundleId,
    required this.urlScheme,
    required this.hostname,
    required this.version,
  });

  factory AppInfoModel.fromJson(Map<String, dynamic> json) {
    return AppInfoModel(
      appName: json['appName'] ?? '',
      appBundleId: json['appBundleId'] ?? '',
      urlScheme: json['urlScheme'] ?? '',
      hostname: json['hostname'] ?? '',
      version: json['version'] ?? '1.0.0+1',
    );
  }
}

/// Read and parse the app_info_list.json file
Future<List<AppInfoModel>> readAppInfoList() async {
  try {
    final file = File('app_info_list.json');
    if (!await file.exists()) {
      throw FileSystemException('app_info_list.json not found');
    }

    final jsonString = await file.readAsString();
    final jsonData = jsonDecode(jsonString) as List;
    return jsonData.map((app) => AppInfoModel.fromJson(app)).toList();
  } catch (e) {
    if (e is FormatException) {
      throw FormatException('Invalid JSON format in app_info_list.json');
    }
    rethrow;
  }
}

/// Display a CLI interface to select an app
Future<AppInfoModel> selectApp(List<AppInfoModel> apps) async {
  print('Available apps:');
  for (int i = 0; i < apps.length; i++) {
    print('${i + 1}. ${apps[i].appName}');
  }

  while (true) {
    stdout.write('Select an app (1-${apps.length}): ');
    final input = stdin.readLineSync();

    try {
      final selection = int.parse(input ?? '');
      if (selection >= 1 && selection <= apps.length) {
        return apps[selection - 1];
      } else {
        print('Invalid selection. Please try again.');
      }
    } catch (e) {
      print('Please enter a valid number.');
    }
  }
}

/// Create app_info.dart file with selected app info under lib folder
Future<void> createAppInfoFile(AppInfoModel app) async {
  // Ensure lib directory exists
  final libDir = Directory('lib');
  if (!await libDir.exists()) {
    await libDir.create();
    print('Created lib directory');
  }

  final file = File('lib/app_info.dart');
  final content = '''
class AppInfo {
  static const String appName = "${app.appName}";
  static const String appBundleId = "${app.appBundleId}";
  static const String urlScheme = "${app.urlScheme}";
  static const String hostname = "${app.hostname}";
  static const String version = "${app.version}";
}
''';
  await file.writeAsString(content);
  print('Created lib/app_info.dart with selected app information.');
}

/// Update pubspec.yaml with the correct version
Future<void> updatePubspecVersion(String version) async {
  try {
    final pubspecFile = File('pubspec.yaml');
    if (!await pubspecFile.exists()) {
      print('Warning: pubspec.yaml not found. Version not updated.');
      return;
    }

    final content = await pubspecFile.readAsString();

    // Use regular expression to find and replace the version line
    // This handles both formats: "version: 1.0.0+1" and "version: 1.0.0"
    final versionPattern = RegExp(r'version:\s*[^\s]+');
    final updatedContent =
        content.replaceFirst(versionPattern, 'version: $version');

    if (content == updatedContent) {
      print('Warning: Could not locate version pattern in pubspec.yaml');
    } else {
      await pubspecFile.writeAsString(updatedContent);
      print('Updated pubspec.yaml version to $version');
    }
  } catch (e) {
    print('Error updating pubspec.yaml: $e');
  }
}

/// Run rename commands
Future<void> runRenameCommands(AppInfoModel app) async {
  final commands = [
    'rename setAppName --targets ios,android --value "${app.appName}"',
    'rename setBundleId --targets ios,android --value "${app.appBundleId}"',
  ];

  for (final command in commands) {
    print('Running: $command');
    final process = await Process.start('sh', ['-c', command]);

    // Display output in real-time
    process.stdout.transform(utf8.decoder).listen((data) {
      stdout.write(data);
    });

    process.stderr.transform(utf8.decoder).listen((data) {
      stderr.write(data);
    });

    final exitCode = await process.exitCode;

    if (exitCode != 0) {
      print('Warning: Command failed with exit code $exitCode');
    }
  }
}

/// Display build options to the user
Future<int> showBuildOptions() async {
  print('\nBuild Options:');
  print('1. Build APK');
  print('2. Build App Bundle');
  print('3. Build iOS');
  print('4. Flutter Run');
  print('5. Exit');

  while (true) {
    stdout.write('Select an option (1-5): ');
    final input = stdin.readLineSync();

    try {
      final selection = int.parse(input ?? '');
      if (selection >= 1 && selection <= 5) {
        return selection;
      } else {
        print('Invalid selection. Please try again.');
      }
    } catch (e) {
      print('Please enter a valid number.');
    }
  }
}

/// Execute the selected build command
Future<void> executeBuildCommand(int choice) async {
  String command;
  switch (choice) {
    case 1:
      command =
          'rm -rf build ; flutter clean ; flutter pub get ; flutter build apk --release ; open ./build';
      print('Building APK...');
      break;
    case 2:
      command =
          'rm -rf build ; flutter clean ; flutter pub get ; flutter build appbundle --release ; open ./build';
      print('Building App Bundle...');
      break;
    case 3:
      command =
          'rm -rf build ; flutter clean ; flutter pub get ; flutter build ios --release ; open ./build';
      print('Building iOS...');
      break;
    case 4:
      command = 'flutter clean ; flutter pub get ; flutter run';
      print('Running Flutter app...');
      break;
    case 5:
      print('Exiting...');
      return;
    default:
      return;
  }

  final process = await Process.start('sh', ['-c', command]);

  // Display output in real-time
  process.stdout.transform(utf8.decoder).listen((data) {
    stdout.write(data);
  });

  process.stderr.transform(utf8.decoder).listen((data) {
    stderr.write(data);
  });

  final exitCode = await process.exitCode;

  if (exitCode != 0) {
    print('Warning: Build command failed with exit code $exitCode');
  } else {
    print('Build completed successfully!');
  }
}

Future<void> main() async {
  try {
    print('Reading app_info_list.json...');
    final apps = await readAppInfoList();

    if (apps.isEmpty) {
      print('No apps found in app_info_list.json');
      exit(1);
    }

    final selectedApp = await selectApp(apps);

    print('Selected: ${selectedApp.appName}');

    await createAppInfoFile(selectedApp);
    await updatePubspecVersion(selectedApp.version);
    await runRenameCommands(selectedApp);

    print('Setup completed successfully!');

    // Show build options after setup is complete
    final buildChoice = await showBuildOptions();
    await executeBuildCommand(buildChoice);
  } catch (e) {
    print('Error: $e');
    exit(1);
  }
}
