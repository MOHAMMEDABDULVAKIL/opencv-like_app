import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';


void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter OpenCV-like App',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  File? image;
  File? processedImage;
  final ImagePicker picker = ImagePicker();
  bool processing = false;

  // Pick image from gallery
  Future<void> pickImage() async {
    final XFile? pickedFile =
    await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        image = File(pickedFile.path);
        processedImage = null;
      });
    }
  }

  // Take photo using camera
  Future<void> takePhoto() async {
    final XFile? capturedFile =
    await picker.pickImage(source: ImageSource.camera);

    if (capturedFile != null) {
      setState(() {
        image = File(capturedFile.path);
        processedImage = null;
      });
    }
  }


  // Process image in background
  Future<void> processImage(String operation) async {
    if (image == null) return;

    setState(() => processing = true);

    try {
      final bytes = await image!.readAsBytes();

      // Run image processing in a background isolate
      final resultBytes = await compute(applyOperation, {
        'bytes': bytes,
        'operation': operation,
      });

      // Save processed image to temp folder
      final tempDir = await getTemporaryDirectory();
      final file = File(
          '${tempDir.path}/processed_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(resultBytes);

      setState(() {
        processedImage = file;
      });
    } catch (e) {
      debugPrint('Error processing image: $e');
    } finally {
      setState(() => processing = false);
    }
  }

  // Reset images
  void resetImage() {
    setState(() {
      image = null;
      processedImage = null;
    });
  }

  // Operation buttons
  Widget operationButton(String title, String opKey, String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ElevatedButton(
          onPressed: processing ? null : () => processImage(opKey),
          child: Text(title),
        ),
        const SizedBox(height: 2),
        Text(description,
            style: TextStyle(fontSize: 12, color: Colors.grey[700])),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OpenCV-like Flutter App')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: pickImage,
                  child: const Text('Pick Image'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: takePhoto,
                  child: const Text('Take Photo'),
                ),
              ],
            ),

            const SizedBox(height: 10),
            if (image != null)
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const Text('Original Image'),
                      const SizedBox(height: 5),
                      Image.file(image!),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          operationButton(
                              'Grayscale', 'grayscale', 'Convert image to shades of gray'),
                          operationButton('Invert', 'invert', 'Invert colors of the image'),
                          operationButton('Blur', 'blur', 'Smooth image and reduce noise'),
                          operationButton('Threshold', 'threshold', 'Convert image to black & white'),
                          operationButton('Edge Detection', 'edge', 'Detect edges using Sobel filter'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (processing) const CircularProgressIndicator(),
                      if (processedImage != null) ...[
                        const SizedBox(height: 20),
                        const Text('Processed Image'),
                        const SizedBox(height: 5),
                        Image.file(processedImage!),
                      ],
                      const SizedBox(height: 10),
                      ElevatedButton(onPressed: resetImage, child: const Text('Reset Image')),
                    ],
                  ),
                ),
              ),
            if (image == null)
              const Expanded(
                  child: Center(
                      child: Text('No image selected',
                          style: TextStyle(fontSize: 16, color: Colors.grey))))
          ],
        ),
      ),
    );
  }
}

// Background isolate function
Uint8List applyOperation(Map<String, dynamic> params) {
  final bytes = params['bytes'] as Uint8List;
  final operation = params['operation'] as String;

  img.Image? ori = img.decodeImage(bytes);
  if (ori == null || ori.width == 0 || ori.height == 0) return bytes;

  // Resize large images to prevent crashes
  final int maxWidth = 1080;
  final int maxHeight = (ori.height * maxWidth / ori.width).round();
  img.Image edited = img.copyResize(ori, width: maxWidth, height: maxHeight);

  switch (operation) {
    case 'grayscale':
      edited = img.grayscale(edited);
      break;
    case 'invert':
      edited = img.invert(edited);
      break;
    case 'blur':
      edited = img.gaussianBlur(edited, radius: 5);
      break;
    case 'threshold':
      edited = img.grayscale(edited);
      for (int y = 0; y < edited.height; y++) {
        for (int x = 0; x < edited.width; x++) {
          final pixel = edited.getPixelSafe(x, y);
          final l = pixel.r;
          final value = l > 128 ? 255 : 0;
          pixel
            ..r = value
            ..g = value
            ..b = value
            ..a = 255;
        }
      }
      break;
    case 'edge':
      edited = img.grayscale(edited);
      edited = img.sobel(edited);
      break;
    default:
      return bytes;
  }

  return Uint8List.fromList(img.encodePng(edited));
}