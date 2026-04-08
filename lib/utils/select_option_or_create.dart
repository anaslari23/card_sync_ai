import 'package:flutter/material.dart';

/// Displays a dialog where the user can select from existing options or create a new one
///
/// [context] - BuildContext for showing the dialog
/// [items] - List of String options to choose from
/// [title] - Dialog title (optional)
/// [hintText] - Hint text for the text field (optional)
/// [buttonText] - Text for the create button (optional)
///
/// Returns the selected or created string, or null if the dialog was dismissed
Future<String?> selectOptionOrCreate({
  required BuildContext context,
  required List<String> items,
  String title = 'Select or Create',
  String hintText = 'Search or type to create new',
  String buttonText = 'Create New',
}) async {
  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocus = FocusNode();
  String? result;
  List<String> filteredItems = List.from(items);
  bool itemExists = false;

  // Sort items alphabetically for better user experience
  filteredItems.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  await showDialog(
    context: context,
    builder: (BuildContext context) {
      // Calculate available height considering keyboard
      final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
      final screenHeight = MediaQuery.of(context).size.height;
      final availableHeight =
          screenHeight - keyboardHeight - 80; // 80px for dialog margins

      return StatefulBuilder(
        builder: (context, setState) {
          // Function to filter items based on search query
          void filterItems(String query) {
            setState(() {
              if (query.isEmpty) {
                filteredItems = List.from(items);
                filteredItems
                    .sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
                itemExists = false;
              } else {
                // Check if the exact item already exists
                itemExists = items
                    .any((item) => item.toLowerCase() == query.toLowerCase());

                // Split query into words for more flexible searching
                final queryWords = query
                    .toLowerCase()
                    .split(' ')
                    .where((word) => word.isNotEmpty)
                    .toList();

                filteredItems = items.where((item) {
                  final itemLower = item.toLowerCase();
                  return queryWords.every((word) => itemLower.contains(word));
                }).toList();

                // Sort results by relevance
                filteredItems.sort((a, b) {
                  final aLower = a.toLowerCase();
                  final bLower = b.toLowerCase();

                  // Exact match gets priority
                  if (aLower == query.toLowerCase()) return -1;
                  if (bLower == query.toLowerCase()) return 1;

                  // Starts with query gets next priority
                  final aStartsWith = aLower.startsWith(query.toLowerCase());
                  final bStartsWith = bLower.startsWith(query.toLowerCase());
                  if (aStartsWith && !bStartsWith) return -1;
                  if (!aStartsWith && bStartsWith) return 1;

                  // Otherwise sort alphabetically
                  return aLower.compareTo(bLower);
                });
              }
            });
          }

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
            // Make dialog scrollable when needed
            child: SingleChildScrollView(
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxHeight: availableHeight,
                ),
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10.0,
                      offset: const Offset(0.0, 10.0),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Close',
                          splashRadius: 20,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          iconSize: 22,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Combined search/create field with action button
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: searchFocus.hasFocus
                                    ? Theme.of(context)
                                        .primaryColor
                                        .withOpacity(0.5)
                                    : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: TextField(
                              controller: searchController,
                              focusNode: searchFocus,
                              autofocus: true,
                              decoration: InputDecoration(
                                prefixIcon: Icon(
                                  Icons.search,
                                  color: Theme.of(context)
                                      .primaryColor
                                      .withOpacity(0.7),
                                  size: 20,
                                ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                hintText: hintText,
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 4,
                                ),
                                suffixIcon: searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          searchController.clear();
                                          filterItems('');
                                        },
                                        splashRadius: 16,
                                        tooltip: 'Clear',
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                      )
                                    : null,
                              ),
                              onChanged: filterItems,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (value) {
                                if (value.isNotEmpty) {
                                  if (filteredItems.isNotEmpty &&
                                      filteredItems[0].toLowerCase() ==
                                          value.toLowerCase()) {
                                    // If exact match, select the existing item
                                    result = filteredItems[0];
                                    Navigator.of(context).pop();
                                  } else if (!itemExists) {
                                    // If no existing item matches exactly, create new
                                    result = value;
                                    Navigator.of(context).pop();
                                  }
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed:
                              searchController.text.isNotEmpty && !itemExists
                                  ? () {
                                      result = searchController.text;
                                      Navigator.of(context).pop();
                                    }
                                  : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 12,
                            ),
                            minimumSize: const Size(80, 0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                            disabledBackgroundColor: Colors.grey.shade300,
                            disabledForegroundColor: Colors.grey.shade600,
                          ),
                          child: Text(buttonText),
                        ),
                      ],
                    ),

                    // Status indicator
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 2,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              searchController.text.isEmpty
                                  ? '${filteredItems.length} ${filteredItems.length == 1 ? 'option' : 'options'} available'
                                  : itemExists
                                      ? 'This item already exists in the list'
                                      : filteredItems.isEmpty
                                          ? 'No matching items - create new with the button'
                                          : '${filteredItems.length} ${filteredItems.length == 1 ? 'option' : 'options'} found',
                              style: TextStyle(
                                fontSize: 12,
                                color: itemExists
                                    ? Theme.of(context).colorScheme.error
                                    : Colors.grey.shade600,
                                fontWeight: itemExists ? FontWeight.bold : null,
                              ),
                            ),
                          ),
                          if (searchController.text.isNotEmpty && !itemExists)
                            Tooltip(
                              message: 'Create a new item',
                              child: Icon(
                                Icons.add_circle_outline,
                                size: 16,
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Options list - make it flexible with available space
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // Calculate options list height based on available space
                          // but ensure it's not too small or too large
                          final maxListHeight = constraints.maxHeight > 0
                              ? constraints.maxHeight -
                                  120 // Leave room for other widgets
                              : availableHeight > 400
                                  ? 300.0 // Default for larger screens
                                  : availableHeight *
                                      0.5; // 50% of available for smaller screens

                          return Container(
                            constraints: BoxConstraints(
                              maxHeight: maxListHeight,
                              minHeight: 80,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade200,
                                width: 1,
                              ),
                            ),
                            child: filteredItems.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.search_off,
                                          size: 28,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'No matching items found',
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                        if (searchController.text.isNotEmpty &&
                                            !itemExists)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                              left: 16,
                                              right: 16,
                                            ),
                                            child: Text(
                                              'Press "$buttonText" to add it',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Theme.of(context)
                                                    .primaryColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  )
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: ListView.separated(
                                      shrinkWrap: true,
                                      itemCount: filteredItems.length,
                                      separatorBuilder: (context, index) =>
                                          Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: Colors.grey.shade200,
                                      ),
                                      itemBuilder: (context, index) {
                                        final item = filteredItems[index];
                                        final isExactMatch =
                                            searchController.text.isNotEmpty &&
                                                item.toLowerCase() ==
                                                    searchController.text
                                                        .toLowerCase();

                                        return Material(
                                          color: isExactMatch
                                              ? Colors.blue.shade50
                                              : Colors.transparent,
                                          child: InkWell(
                                            onTap: () {
                                              result = item;
                                              Navigator.of(context).pop();
                                            },
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 12,
                                                horizontal: 16,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      item,
                                                      style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight: isExactMatch
                                                            ? FontWeight.bold
                                                            : null,
                                                      ),
                                                    ),
                                                  ),
                                                  Icon(
                                                    isExactMatch
                                                        ? Icons.check
                                                        : Icons.chevron_right,
                                                    size: 18,
                                                    color: isExactMatch
                                                        ? Theme.of(context)
                                                            .primaryColor
                                                        : Colors.grey.shade400,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Cancel button
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  return result;
}
