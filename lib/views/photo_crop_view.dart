import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:simrs_mobile/widgets/ios_back_button.dart';

class PhotoCropView extends StatefulWidget {
  const PhotoCropView({super.key, required this.image});

  final Uint8List image;

  @override
  State<PhotoCropView> createState() => _PhotoCropViewState();
}

class _PhotoCropViewState extends State<PhotoCropView> {
  final CropController _controller = CropController();
  bool _ready = false;
  bool _cropping = false;

  void _usePhoto() {
    if (!_ready || _cropping) {
      return;
    }
    setState(() => _cropping = true);
    _controller.cropCircle();
  }

  void _onCropped(CropResult result) {
    if (!mounted) {
      return;
    }
    switch (result) {
      case CropSuccess(:final croppedImage):
        Navigator.of(context).pop(croppedImage);
      case CropFailure():
        setState(() => _cropping = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Could not crop the photo')),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101413),
      body: Stack(
        children: [
          Crop(
            image: widget.image,
            controller: _controller,
            withCircleUi: true,
            interactive: true,
            fixCropRect: true,
            aspectRatio: 1,
            baseColor: const Color(0xFF101413),
            maskColor: const Color(0xB3101413),
            initialRectBuilder: InitialRectBuilder.withSizeAndRatio(
              size: 0.82,
              aspectRatio: 1,
            ),
            cornerDotBuilder: (size, edgeAlignment) => const SizedBox.shrink(),
            progressIndicator: const CircularProgressIndicator(),
            overlayBuilder: (context, rect) {
              return const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(
                    BorderSide(color: Colors.white, width: 2),
                  ),
                ),
              );
            },
            onStatusChanged: (status) {
              if (!mounted) {
                return;
              }
              setState(() => _ready = status == CropStatus.ready);
            },
            onCropped: _onCropped,
          ),
          SafeArea(
            child: Column(
              children: [
                ColoredBox(
                  color: const Color(0x66101413),
                  child: Row(
                    children: [
                      Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: Theme.of(context).colorScheme
                              .copyWith(primary: Colors.white),
                        ),
                        child: const IosBackButton(),
                      ),
                      const Spacer(),
                      TextButton(
                        key: const Key('use-photo'),
                        onPressed: _ready && !_cropping ? _usePhoto : null,
                        child: _cropping
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Use photo',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const Expanded(child: IgnorePointer(child: SizedBox.expand())),
                const ColoredBox(
                  color: Color(0x66101413),
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, 14, 24, 18),
                      child: Text(
                        'Drag to move the photo. Pinch to zoom.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
