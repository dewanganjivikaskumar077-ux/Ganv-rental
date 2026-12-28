
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const GanvRentalApp());
}

final db = FirebaseFirestore.instance;
final storage = FirebaseStorage.instance;
final picker = ImagePicker();

const green = Color(0xFF16834A);
const bg = Color(0xFFF5F8F5);

void msg(BuildContext context, String value) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(value),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

Future<String?> pickAndUpload(String folder, String uid) async {
  final picked = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 75,
    maxWidth: 1200,
  );

  if (picked == null) return null;

  final ref = storage.ref(
    '$folder/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg',
  );

  final task = await ref.putFile(
    File(picked.path),
    SettableMetadata(contentType: 'image/jpeg'),
  );

  return task.ref.getDownloadURL();
}

class GanvRentalApp extends StatelessWidget {
  const GanvRentalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ganv Rental',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: green,
        scaffoldBackgroundColor: bg,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data == null
            ? const LoginPage()
            : const HomePage();
      },
    );
  }
}

// LOGIN AND REGISTER

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();

  bool register = false;
  bool loading = false;

  Future<void> submit() async {
    if (loading) return;

    final n = name.text.trim();
    final e = email.text.trim();
    final p = password.text.trim();

    if (e.isEmpty || p.length < 6 || (register && n.isEmpty)) {
      msg(context, 'Sahi details bharo. Password minimum 6 characters.');
      return;
    }

    setState(() => loading = true);

    try {
      if (register) {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: e,
          password: p,
        );

        await result.user!.updateDisplayName(n);

        await db.collection('users').doc(result.user!.uid).set({
          'name': n,
          'email': e,
          'photoUrl': '',
          'role': 'user',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: e,
          password: p,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) msg(context, e.message ?? 'Authentication error');
    } catch (e) {
      if (mounted) msg(context, 'Error: $e');
    }

    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.home_work_rounded,
                color: green,
                size: 75,
              ),
              const SizedBox(height: 12),
              const Text(
                'Ganv Rental',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 25),
              if (register) ...[
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Poora naam',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: loading ? null : submit,
                child: loading
                    ? const CircularProgressIndicator()
                    : Text(register ? 'Account banao' : 'Login'),
              ),
              TextButton(
                onPressed: () => setState(() => register = !register),
                child: Text(
                  register ? 'Login par jao' : 'Naya account banao',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// HOME

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selected = 0;

  final pages = const [
    ListingsPage(),
    MyBookingsPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Ganv Rental',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.dashboard_rounded),
            tooltip: 'Dashboard',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminDashboardPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Nayi Listing',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AddListingPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey(selected),
          child: pages[selected],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) {
          setState(() => selected = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// CATEGORIES AND LISTINGS

const categories = [
  'Sabhi',
  'Makan',
  'Kamra',
  'Dukaan',
  'Gaadi',
  'Kheti Upkaran',
  'Jameen',
];

class ListingsPage extends StatefulWidget {
  const ListingsPage({super.key});

  @override
  State<ListingsPage> createState() => _ListingsPageState();
}

class _ListingsPageState extends State<ListingsPage> {
  String search = '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: categories.length,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              onChanged: (v) {
                setState(() => search = v.trim().toLowerCase());
              },
              decoration: InputDecoration(
                hintText: 'Saman ya gaon search karein...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: green,
            indicatorColor: green,
            tabs: categories.map((c) => Tab(text: c)).toList(),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: db.collection('listings')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;

                return TabBarView(
                  children: categories.map((category) {
                    final filtered = docs.where((doc) {
                      final d = doc.data();
                      final title = (d['title'] ?? '').toString().toLowerCase();
                      final location =
                          (d['location'] ?? '').toString().toLowerCase();
                      final cat = (d['category'] ?? '').toString();

                      final categoryMatch =
                          category == 'Sabhi' || category == cat;

                      final searchMatch = search.isEmpty ||
                          title.contains(search) ||
                          location.contains(search) ||
                          cat.toLowerCase().contains(search);

                      return categoryMatch &&
                          searchMatch &&
                          d['available'] != false;
                    }).toList();

                    if (filtered.isEmpty) {
                      return const Center(child: Text('Koi saman nahi mila.'));
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final doc = filtered[index];
                        return ListingCard(
                          id: doc.id,
                          data: doc.data(),
                        );
                      },
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ListingCard extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;

  const ListingCard({
    super.key,
    required this.id,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final image = data['imageUrl']?.toString() ?? '';

    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ListingDetailPage(id: id, data: data),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (image.isNotEmpty)
              Hero(
                tag: 'listing_$id',
                child: Image.network(
                  image,
                  height: 185,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const SizedBox(height: 100, child: Icon(Icons.image)),
                ),
              )
            else
              Container(
                height: 110,
                color: Colors.green.shade50,
                child: const Center(
                  child: Icon(Icons.home_work, size: 48, color: green),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['title']?.toString() ?? 'Rental Listing',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('${data['category'] ?? ''} • ${data['location'] ?? ''}'),
                  const SizedBox(height: 8),
                  Text(
                    '₹${data['rent'] ?? 0} / ${data['rentPeriod'] ?? 'Mahina'}',
                    style: const TextStyle(
                      color: green,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// LISTING DETAILS AND BOOKING REQUEST

class ListingDetailPage extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;

  const ListingDetailPage({
    super.key,
    required this.id,
    required this.data,
  });

  Future<void> requestBooking(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (data['ownerId'] == user.uid) {
      msg(context, 'Aap apni listing book nahi kar sakte.');
      return;
    }

    final locationController = TextEditingController();

    final location = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aap kis gaon se hain?'),
        content: TextField(
          controller: locationController,
          decoration: const InputDecoration(
            labelText: 'Gaon / Location',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = locationController.text.trim();
              if (value.isNotEmpty) Navigator.pop(ctx, value);
            },
            child: const Text('Aage badhein'),
          ),
        ],
      ),
    );

    locationController.dispose();

    if (location == null || location.isEmpty) return;

    try {
      await db.collection('bookings').add({
        'listingId': id,
        'listingTitle': data['title'] ?? '',
        'ownerId': data['ownerId'],
        'ownerName': data['ownerName'] ?? '',
        'renterId': user.uid,
        'renterName': user.displayName ?? '',
        'renterEmail': user.email ?? '',
        'renterLocation': location,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (context.mounted) msg(context, 'Booking request bhej di gayi.');
    } catch (e) {
      if (context.mounted) msg(context, 'Booking error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = data['imageUrl']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Listing Details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (image.isNotEmpty)
            Hero(
              tag: 'listing_$id',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  image,
                  height: 230,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            data['title']?.toString() ?? 'Rental Listing',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text('Category: ${data['category'] ?? '-'}'),
          Text('Location: ${data['location'] ?? '-'}'),
          Text('Rent: ₹${data['rent'] ?? 0} / ${data['rentPeriod'] ?? ''}'),
          const SizedBox(height: 14),
          Text(data['description']?.toString() ?? ''),
          const SizedBox(height: 25),
          FilledButton.icon(
            onPressed: () => requestBooking(context),
            icon: const Icon(Icons.event_available),
            label: const Text('Booking Request Bheje'),
          ),
        ],
      ),
    );
  }
}

// ADD NEW LISTING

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
    if (user == null) return;

    final t = title.text.trim();
    final d = description.text.trim();
    final l = location.text.trim();
    final r = num.tryParse(price.text.trim());

    if (t.isEmpty || d.isEmpty || l.isEmpty || r == null || r <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sabhi details sahi se bharo')),
      );
      return;
    }

    if (selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saman ki photo upload karo')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      final imageUrl = await uploadImage();

      await FirebaseFirestore.instance.collection('listings').add({
        'title': t,
        'description': d,
        'location': l,
        'price': r,
        'category': category,
        'imageUrl': imageUrl,
        'ownerId': user.uid,
        'ownerName': user.displayName ?? user.email ?? 'User',
        'available': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing successfully publish ho gayi')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    location.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saman Rent Par Dalo')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: pickImage,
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
              controller: price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Kiraya (₹ per day)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: const [
                'Agriculture',
                'Vehicle',
                'Tools',
                'Electronics',
                'Other',
              ].map((item) {
                return DropdownMenuItem(
                  value: item,
                  child: Text(item),
                );
              }).toList(),
              onChanged: (value) {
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
