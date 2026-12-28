import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

final db = FirebaseFirestore.instance;
final storage = FirebaseStorage.instance;
final picker = ImagePicker();

void msg(BuildContext context, String value) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(value)),
  );
}
class AddListingPage extends StatefulWidget {
  const AddListingPage({super.key});

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage> {
  final title = TextEditingController();
  final description = TextEditingController();
  final location = TextEditingController();
  final rent = TextEditingController();

  String category = 'Makan';
  String period = 'Mahina';

  File? selectedImage;
  bool loading = false;
  double progress = 0;

  Future<void> choosePhoto() async {
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1200,
    );

    if (picked != null && mounted) {
      setState(() => selectedImage = File(picked.path));
    }
  }

  Future<String?> uploadPhoto(String uid) async {
    if (selectedImage == null) return null;

    final ref = storage.ref(
      'listings/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    final task = ref.putFile(
      selectedImage!,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    task.snapshotEvents.listen((snapshot) {
      if (mounted && snapshot.totalBytes > 0) {
        setState(() {
          progress = snapshot.bytesTransferred / snapshot.totalBytes;
        });
      }
    });

    final result = await task;
    return result.ref.getDownloadURL();
  }

  Future<void> saveListing() async {
    if (loading) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      msg(context, 'Pehle login karein');
      return;
    }

    final t = title.text.trim();
    final d = description.text.trim();
    final l = location.text.trim();
    final r = num.tryParse(rent.text.trim());

    if (t.isEmpty || d.isEmpty || l.isEmpty ||
        r == null || r <= 0) {
      msg(context, 'Sabhi details sahi se bharo');
      return;
    }

    if (selectedImage == null) {
      msg(context, 'Saman ki photo upload karo');
      return;
    }

    setState(() {
      loading = true;
      progress = 0;
    });

    try {
      final imageUrl = await uploadPhoto(user.uid);

      if (imageUrl == null) {
        throw Exception('Photo upload nahi ho payi');
      }

      await db.collection('listings').add({
        'title': t,
        'description': d,
        'location': l,
        'rent': r,
        'rentPeriod': period,
        'category': category,
        'imageUrl': imageUrl,
        'ownerId': user.uid,
        'ownerName': user.displayName ?? user.email ?? 'User',
        'available': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      msg(context, 'Listing successfully publish ho gayi');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      msg(context, 'Error: $e');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saman Rent Par Dalo'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: loading ? null : choosePhoto,
              child: Container(
                height: 190,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey),
                ),
                child: selectedImage == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo, size: 45),
                          SizedBox(height: 8),
                          Text('Saman ki photo upload karo'),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.file(
                          selectedImage!,
                          fit: BoxFit.cover,
                        ),
                      ),
              ),
            ),

            if (loading) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 5),
              Text(
                'Photo upload: ${(progress * 100).toInt()}%',
                textAlign: TextAlign.center,
              ),
            ],

            const SizedBox(height: 16),

            TextField(
              controller: title,
              decoration: const InputDecoration(
                labelText: 'Saman ka naam',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: location,
              decoration: const InputDecoration(
                labelText: 'Location / Gaon',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: rent,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Kiraya (₹)',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: period,
              decoration: const InputDecoration(
                labelText: 'Kiraye ki avadhi',
                border: OutlineInputBorder(),
              ),
              items: const [
                'Din',
                'Mahina',
                'Saal',
              ].map((item) {
                return DropdownMenuItem(
                  value: item,
                  child: Text(item),
                );
              }).toList(),
              onChanged: loading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => period = value);
                      }
                    },
            ),

            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: const [
                'Makan',
                'Kamra',
                'Dukaan',
                'Gaadi',
                'Kheti Upkaran',
                'Jameen',
              ].map((item) {
                return DropdownMenuItem(
                  value: item,
                  child: Text(item),
                );
              }).toList(),
              onChanged: loading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => category = value);
                      }
                    },
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: loading ? null : saveListing,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('Listing Publish Karo'),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfilePhotoPicker extends StatefulWidget {
  const ProfilePhotoPicker({super.key});

  @override
  State<ProfilePhotoPicker> createState() =>
      _ProfilePhotoPickerState();
}

class _ProfilePhotoPickerState
    extends State<ProfilePhotoPicker> {
  File? selectedImage;
  bool loading = false;
  String? photoUrl;

  @override
  void initState() {
    super.initState();
    photoUrl =
        FirebaseAuth.instance.currentUser?.photoURL;
  }

  Future<void> choosePhoto() async {
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1000,
    );

    if (picked != null && mounted) {
      setState(() {
        selectedImage = File(picked.path);
      });
    }
  }

  Future<void> uploadPhoto() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || selectedImage == null) {
      return;
    }

    setState(() => loading = true);

    try {
      final ref = storage.ref(
        'profiles/${user.uid}/profile.jpg',
      );

      await ref.putFile(
        selectedImage!,
        SettableMetadata(
          contentType: 'image/jpeg',
        ),
      );

      final url = await ref.getDownloadURL();

      await user.updatePhotoURL(url);

      await db.collection('users').doc(user.uid).set({
        'photoUrl': url,
      }, SetOptions(merge: true));

      if (!mounted) return;

      setState(() {
        photoUrl = url;
        selectedImage = null;
      });

      msg(context, 'Profile photo update ho gayi');
    } catch (e) {
      if (mounted) {
        msg(context, 'Upload error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundImage: selectedImage != null
              ? FileImage(selectedImage!)
              : photoUrl != null
                  ? NetworkImage(photoUrl!)
                  : null,
          child: selectedImage == null &&
                  photoUrl == null
              ? const Icon(Icons.person, size: 55)
              : null,
        ),

        const SizedBox(height: 12),

        ElevatedButton(
          onPressed: loading ? null : choosePhoto,
          child: const Text('Profile Photo Chune'),
        ),

        ElevatedButton(
          onPressed:
              loading || selectedImage == null
                  ? null
                  : uploadPhoto,
          child: loading
              ? const CircularProgressIndicator()
              : const Text('Photo Upload Karo'),
        ),
      ],
    );
  }
}
