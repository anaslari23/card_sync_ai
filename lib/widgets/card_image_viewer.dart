import 'dart:convert';
import 'dart:typed_data';

import 'package:card_sync_ai/models/business_card_model.dart';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

class CardImageViewer extends StatefulWidget {
  final BusinessCardModel card;
  final int initialIndex;

  const CardImageViewer({
    super.key,
    required this.card,
    this.initialIndex = 0,
  });

  @override
  State<CardImageViewer> createState() => _CardImageViewerState();
}

class _CardImageViewerState extends State<CardImageViewer> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<Uint8List?> _getCardImages() {
    final List<Uint8List?> images = [];

    // Front image
    if (widget.card.image != null) {
      try {
        images.add(base64Decode(widget.card.image!));
      } catch (e) {
        debugPrint('Error decoding front image: $e');
        images.add(null);
      }
    }

    // Back image - check if card has both sides
    if (widget.card.isBothSideIncluded == true) {
      // For a two-sided card, we'll add the same image again to represent the back
      // In a real implementation, you'd have separate front and back images
      images.add(images.first);
    }

    return images;
  }

  @override
  Widget build(BuildContext context) {
    final images = _getCardImages();
    final bool hasBothSides = images.length > 1;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(
          hasBothSides
              ? _currentIndex == 0
                  ? 'Front Side'
                  : 'Back Side'
              : 'Business Card',
          style: const TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          // Main photo viewer with enhanced zoom
          PhotoViewGallery.builder(
            scrollPhysics: const BouncingScrollPhysics(),
            pageController: _pageController,
            itemCount: images.length,
            builder: (context, index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: MemoryImage(images[index]!),
                initialScale: PhotoViewComputedScale.contained,
                minScale: PhotoViewComputedScale.contained * 0.8,
                maxScale:
                    PhotoViewComputedScale.covered * 3.0, // Allow deeper zoom
                heroAttributes: PhotoViewHeroAttributes(
                    tag: 'card_image_${widget.card.id}_$index'),
                // Handle tap gesture for quick zoom in/out
                scaleStateCycle: (state) => state == PhotoViewScaleState.initial
                    ? PhotoViewScaleState.zoomedIn
                    : PhotoViewScaleState.initial,
              );
            },
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            backgroundDecoration: const BoxDecoration(color: Colors.black),
          ),

          // Flip button - only show if we have both sides
          if (hasBothSides)
            Positioned(
              bottom: 20,
              right: 20,
              child: FloatingActionButton(
                heroTag: 'flipButton',
                backgroundColor: Theme.of(context).colorScheme.primary,
                child: const Icon(Icons.flip, color: Colors.white),
                onPressed: () {
                  final nextPage = _currentIndex == 0 ? 1 : 0;
                  _pageController.animateToPage(
                    nextPage,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                  );
                },
              ),
            ),

          // Page indicator dots - simple visual indicator of which side we're viewing
          if (hasBothSides)
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (index) => Container(
                    width: _currentIndex == index ? 16 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color:
                          _currentIndex == index ? Colors.white : Colors.grey,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
