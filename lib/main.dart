
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'social_features.dart';

final db = FirebaseFirestore.instance;
final storage = FirebaseStorage.instanceFor(
  bucket: 'gs://gav-rental.firebasestorage.app',
);
final picker = ImagePicker();
final googleSignIn = GoogleSignIn();

void msg(BuildContext context, String value) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(value)),
  );
}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const GanvRentalApp());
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF176B3A),
          brightness: Brightness.light,
        ).copyWith(
          secondary: const Color(0xFFF4A340),
          tertiary: const Color(0xFF4169B2),
          surface: const Color(0xFFF7FAF6),
        ),
        scaffoldBackgroundColor: const Color(0xFFEFF5EF),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFE2F0E6),
          foregroundColor: Color(0xFF173D28),
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1.5,
          margin: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF176B3A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF4169B2),
            side: const BorderSide(color: Color(0xFF4169B2)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF8B4AB0),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFFF4A340),
          foregroundColor: Color(0xFF30220B),
        ),
      ),
      builder: (context, child) => Listener(
        onPointerDown: (_) {
          Feedback.forTap(context);
          SystemSound.play(SystemSoundType.click);
        },
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AuthGate(),
    );
  }
}

// AUTH GATE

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

        final authenticated = snapshot.data != null;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 520),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(animation), child: child),
          ),
          child: authenticated
              ? const HomePage(key: ValueKey('signed-in-home'))
              : const LoginPage(key: ValueKey('signed-out-login')),
        );
      },
    );
  }
}

// LOGIN AND REGISTRATION

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nameController = TextEditingController();

  bool isRegister = false;
  bool loading = false;

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final name = nameController.text.trim();

    if (email.isEmpty ||
        password.isEmpty ||
        (isRegister && name.isEmpty)) {
      showMessage('Sabhi zaroori details bharo.');
      return;
    }

    if (password.length < 6) {
      showMessage('Password kam se kam 6 characters ka hona chahiye.');
      return;
    }

    setState(() => loading = true);

    try {
      if (isRegister) {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        await result.user!.updateDisplayName(name);

        await FirebaseFirestore.instance
            .collection('users')
            .doc(result.user!.uid)
            .set({
          'name': name,
          'email': email,
          'role': 'user',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(e.message ?? 'Authentication error.');
    } catch (e) {
      if (mounted) showMessage('Error: $e');
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  Future<void> signInWithGoogle() async {
    setState(() => loading = true);
    try {
      final account = await googleSignIn.signIn();
      if (account == null) return;
      final auth = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      final result = await FirebaseAuth.instance.signInWithCredential(credential);
      final user = result.user;
      if (user != null) {
        await db.collection('users').doc(user.uid).set({
          'name': user.displayName ?? 'User',
          'email': user.email ?? '',
          'photoUrl': user.photoURL,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(e.message ?? 'Google login fail ho gaya.');
    } catch (e) {
      if (mounted) showMessage('Google login error: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.home_work_rounded,
                  size: 76,
                  color: Colors.green,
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
                const Text(
                  'Gaon mein kiraye ki suvidha',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (isRegister)
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Poora naam',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                  ),
                if (isRegister) const SizedBox(height: 14),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: loading ? null : submit,
                  child: loading
                      ? const CircularProgressIndicator()
                      : Text(isRegister ? 'Account banao' : 'Login'),
                ),
                OutlinedButton.icon(
                  onPressed: loading ? null : signInWithGoogle,
                  icon: const Icon(Icons.g_mobiledata, size: 28),
                  label: const Text('Google se Login'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: loading
                      ? null
                      : () => setState(() => isRegister = !isRegister),
                  child: Text(
                    isRegister
                        ? 'Pehle se account hai? Login'
                        : 'Naya account banao',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// MAIN HOME PAGE

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  final pages = const [
    ListingsPage(),
    MyBookingsPage(),
    AdminDashboardPage(),
    MessagesPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    SystemSound.play(SystemSoundType.alert);
  }

  void addListing() {
    Feedback.forTap(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddListingPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          const ['Ganv Rental', 'Meri Bookings', 'Mera Saman', 'Messages', 'Profile'][selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.025, 0), end: Offset.zero).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(selectedIndex),
          child: pages[selectedIndex],
        ),
      ),
      floatingActionButton: selectedIndex == 0 || selectedIndex == 2
          ? FloatingActionButton.extended(
              heroTag: 'ganv-rental-add-listing',
              onPressed: addListing,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Saman Jodo', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFFDCEBE0),
        indicatorColor: const Color(0xFFB8DCC3),
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          Feedback.forTap(context);
          setState(() => selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Mera Saman',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Messages',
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

// RENTAL LISTINGS

class ListingsPage extends StatefulWidget {
  const ListingsPage({super.key});

  @override
  State<ListingsPage> createState() => _ListingsPageState();
}

class _ListingsPageState extends State<ListingsPage> {
  String selectedCategory = 'Sabhi';
  String searchText = '';
  String sortBy = 'Latest';

  final categories = [
    'Sabhi',
    'Makan',
    'Kamra',
    'Dukaan',
    'Gaadi',
    'Kheti Upkaran',
    'Jameen',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            onChanged: (value) {
              setState(() => searchText = value.toLowerCase());
            },
            decoration: InputDecoration(
              hintText: 'Kya kiraye par chahiye?',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(category),
                  selected: selectedCategory == category,
                  onSelected: (_) {
                    setState(() => selectedCategory = category);
                  },
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              const Text('Sort by:'),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: sortBy,
                items: const [
                  DropdownMenuItem(value: 'Latest', child: Text('Latest')),
                  DropdownMenuItem(value: 'Low rent', child: Text('Low rent first')),
                  DropdownMenuItem(value: 'High rent', child: Text('High rent first')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => sortBy = value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('listings')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text('Listings load nahi ho pa rahi hain.'),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data?.docs ?? [];

              final filtered = docs.where((doc) {
                final data = doc.data();
                final category = data['category'] ?? '';
                final title =
                    (data['title'] ?? '').toString().toLowerCase();
                final location =
                    (data['location'] ?? '').toString().toLowerCase();

                final categoryMatch = selectedCategory == 'Sabhi' ||
                    category == selectedCategory;

                final searchMatch = searchText.isEmpty ||
                    title.contains(searchText) ||
                    location.contains(searchText);

                return categoryMatch &&
                    searchMatch &&
                    data['available'] != false;
              }).toList();

              if (sortBy == 'Low rent') {
                filtered.sort((a, b) =>
                    ((a.data()['rent'] as num?) ?? 0).compareTo((b.data()['rent'] as num?) ?? 0));
              } else if (sortBy == 'High rent') {
                filtered.sort((a, b) =>
                    ((b.data()['rent'] as num?) ?? 0).compareTo((a.data()['rent'] as num?) ?? 0));
              }

              if (filtered.isEmpty) {
                return const Center(
                  child: Text(
                    'Abhi koi listing nahi mili.\n'
                    'Aap pehli listing jod sakte hain.',
                    textAlign: TextAlign.center,
                  ),
                );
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
            },
          ),
        ),
      ],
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
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          radius: 30,
          backgroundColor: Colors.green.shade50,
          backgroundImage: (data['imageUrl'] is String && (data['imageUrl'] as String).isNotEmpty)
              ? NetworkImage(data['imageUrl'] as String)
              : null,
          child: (data['imageUrl'] is String && (data['imageUrl'] as String).isNotEmpty)
              ? null
              : const Icon(Icons.home_work, color: Colors.green),
        ),
        title: Text(
          data['title'] ?? 'Rental listing',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${data['category'] ?? ''}\n'
            '${data['location'] ?? ''}\n'
            '₹${data['rent'] ?? 0} / ${data['rentPeriod'] ?? 'Mahina'}',
          ),
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ListingDetailPage(
                id: id,
                data: data,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ADD A NEW RENTAL LISTING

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
    // Confirm the uploaded object exists before saving its public download URL.
    await result.ref.getMetadata();
    return await result.ref.getDownloadURL();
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
  void dispose() {
    title.dispose();
    description.dispose();
    location.dispose();
    rent.dispose();
    super.dispose();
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

// LISTING DETAILS AND BOOKING

class ListingDetailPage extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;

  const ListingDetailPage({
    super.key,
    required this.id,
    required this.data,
  });

  Future<String?> askBookingLocation(BuildContext context) async {
    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
    
          title: const Text('Aap kis gaon se hain?'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Gaon / location',
              hintText: 'Apna gaon likhein',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final location = controller.text.trim();

                if (location.isEmpty) return;

                Navigator.pop(dialogContext, location);
              },
              child: const Text('Aage badhein'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    return result;
  }

  Future<void> requestBooking(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    if (data['ownerId'] == user.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aap apni hi listing book nahi kar sakte.'),
        ),
      );
      return;
    }

    final renterLocation = await askBookingLocation(context);

    if (renterLocation == null || renterLocation.isEmpty) return;

    try {
      await FirebaseFirestore.instance.collection('bookings').add({
        'listingId': id,
        'listingTitle': data['title'] ?? '',
        'ownerId': data['ownerId'],
        'ownerName': data['ownerName'] ?? '',
        'renterId': user.uid,
        'renterName': user.displayName ?? '',
        'renterEmail': user.email ?? '',
        'renterLocation': renterLocation,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking request bhej di gayi.')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rent = data['rent'] ?? 0;
    final period = data['rentPeriod'] ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Listing Details')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (data['imageUrl'] is String && (data['imageUrl'] as String).isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                data['imageUrl'] as String,
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 160,
                  color: Colors.grey.shade200,
                  child: const Icon(Icons.image_not_supported_outlined, size: 42),
                ),
              ),
            ),
          const SizedBox(height: 14),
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
          Text('Rent: ₹$rent / $period'),
          const SizedBox(height: 12),
          Text(data['description']?.toString() ?? 'No description'),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => openListingChat(context, listingId: id, listing: data),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Owner se Chat Karein'),
          ),
          const SizedBox(height: 18),
          ListingCommentsSection(listingId: id),
          const SizedBox(height: 24),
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

// MY BOOKINGS

class MyBookingsPage extends StatelessWidget {
  const MyBookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Login zaroori hai.'));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Customer Dashboard')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('renterId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          final pending = docs.where((d) => d.data()['status'] == 'pending').length;
          final accepted = docs.where((d) => d.data()['status'] == 'accepted').length;
          final rejected = docs.where((d) => d.data()['status'] == 'rejected').length;

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Text('Aapki Rental Activity', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _dashboardCount('Total', docs.length, Icons.event_note),
                  _dashboardCount('Pending', pending, Icons.pending_actions),
                  _dashboardCount('Accepted', accepted, Icons.check_circle_outline),
                  _dashboardCount('Rejected', rejected, Icons.cancel_outlined),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Meri Bookings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if (docs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text('Abhi koi booking nahi hai.', textAlign: TextAlign.center),
                ),
              ...docs.map((doc) {
                final booking = doc.data();
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_note),
                    title: Text(booking['listingTitle']?.toString() ?? 'Rental'),
                    subtitle: Text(
                      'Status: ${booking['status'] ?? 'pending'}\n'
                      'Location: ${booking['renterLocation'] ?? 'Purani booking'}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Owner se chat',
                      icon: const Icon(Icons.chat_outlined),
                      onPressed: () => openBookingChat(context, bookingId: doc.id, booking: booking),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

Widget _dashboardCount(String label, int count, IconData icon) {
  return SizedBox(
    width: 150,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.green),
            const SizedBox(height: 6),
            Text('$count', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            Text(label),
          ],
        ),
      ),
    ),
  );
}

// ADMIN DASHBOARD

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Login zaroori hai.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mera Saman Dashboard'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('listings')
            .where('ownerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, listingSnapshot) {
          if (listingSnapshot.hasError) {
            return Center(
              child: Text('Listing error: ${listingSnapshot.error}'),
            );
          }

          if (!listingSnapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final listings = listingSnapshot.data!.docs;

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('bookings')
                .where('ownerId', isEqualTo: user.uid)
                .snapshots(),
            builder: (context, bookingSnapshot) {
              if (bookingSnapshot.hasError) {
                return Center(
                  child: Text('Booking error: ${bookingSnapshot.error}'),
                );
              }

              if (!bookingSnapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final bookings = bookingSnapshot.data!.docs;

              final pendingBookings = bookings.where(
                (booking) => booking.data()['status'] == 'pending',
              ).length;
              final acceptedBookings = bookings.where(
                (booking) => booking.data()['status'] == 'accepted',
              ).length;
              final rejectedBookings = bookings.where(
                (booking) => booking.data()['status'] == 'rejected',
              ).length;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.inventory,
                        color: Colors.green,
                      ),
                      title: const Text('Meri Kul Listings'),
                      trailing: Text(
                        '${listings.length}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.event_available,
                        color: Colors.blue,
                      ),
                      title: const Text('Kul Bookings'),
                      trailing: Text(
                        '${bookings.length}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.pending_actions, color: Colors.orange),
                      title: const Text('Pending Bookings'),
                      trailing: Text('$pendingBookings', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.check_circle_outline, color: Colors.green),
                      title: const Text('Accepted Bookings'),
                      trailing: Text('$acceptedBookings', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.cancel_outlined, color: Colors.red),
                      title: const Text('Rejected Bookings'),
                      trailing: Text('$rejectedBookings', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Mere Saman Aur Unki Bookings',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...listings.map((listing) {
                    final data = listing.data();

                    final itemBookings = bookings.where(
                      (booking) =>
                          booking.data()['listingId'] == listing.id,
                    ).length;

                    return Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.home_work,
                          color: Colors.green,
                        ),
                        title: Text(data['title'] ?? 'Saman'),
                        subtitle: Text(
                          'Listing Location: ${data['location'] ?? '-'}\n'
                          'Kiraya: ₹${data['rent'] ?? 0}\n'
                          'Kul Bookings: $itemBookings',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminListingBookingsPage(
                                listingId: listing.id,
                                listingTitle: data['title'] ?? 'Saman',
                                ownerId: user.uid,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> updateBookingStatus(BuildContext context, String bookingId, String status) async {
  try {
    await FirebaseFirestore.instance.collection('bookings').doc(bookingId).update({
      'status': status,
    });
    if (context.mounted) {
      msg(context, status == 'accepted' ? 'Booking accept ho gayi.' : 'Booking reject kar di gayi.');
    }
  } catch (e) {
    if (context.mounted) msg(context, 'Booking update nahi hui: $e');
  }
}

// ADMIN - INDIVIDUAL LISTING BOOKINGS

class AdminListingBookingsPage extends StatelessWidget {
  final String listingId;
  final String listingTitle;
  final String ownerId;

  const AdminListingBookingsPage({
    super.key,
    required this.listingId,
    required this.listingTitle,
    required this.ownerId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(listingTitle),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('ownerId', isEqualTo: ownerId)
            .where('listingId', isEqualTo: listingId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Booking load error: ${snapshot.error}'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final bookings = snapshot.data!.docs;

          if (bookings.isEmpty) {
            return const Center(
              child: Text('Is saman par abhi booking nahi aayi.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final data = bookings[index].data();

              final bookingId = bookings[index].id;
              final status = (data['status'] ?? 'pending').toString();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person, color: Colors.green),
                        title: Text(data['renterName'] ?? 'Customer'),
                        subtitle: Text(
                          'Email: ${data['renterEmail'] ?? '-'}\n'
                          'Customer Location: ${data['renterLocation'] ?? 'Purani booking'}\n'
                          'Status: $status',
                        ),
                        isThreeLine: true,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => openBookingChat(context, bookingId: bookingId, booking: data),
                            icon: const Icon(Icons.chat),
                            label: const Text('Chat'),
                          ),
                          if (status == 'pending') ...[
                            FilledButton.tonal(
                              onPressed: () => updateBookingStatus(context, bookingId, 'accepted'),
                              child: const Text('Accept'),
                            ),
                            TextButton(
                              onPressed: () => updateBookingStatus(context, bookingId, 'rejected'),
                              child: const Text('Reject'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// PROFILE

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: ProfilePhotoPicker()),
          const SizedBox(height: 18),
          Center(child: Text(user?.displayName ?? 'User',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          Center(child: Text(user?.email ?? '')),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              await googleSignIn.signOut();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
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
              ? FileImage(selectedImage!) as ImageProvider<Object>
              : photoUrl != null
                  ? NetworkImage(photoUrl!) as ImageProvider<Object>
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
