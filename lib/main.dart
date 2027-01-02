
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'services/cloudinary_upload_service.dart';

// Lightweight system UI sounds; no extra audio package or downloaded assets.
void playAppSound({bool alert = false}) {
  unawaited(
    SystemSound.play(
      alert ? SystemSoundType.alert : SystemSoundType.click,
    ).catchError((Object _) {
      // Sound must never interrupt a booking, chat, or other app action.
    }),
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
        colorSchemeSeed: Colors.green,
        scaffoldBackgroundColor: const Color(0xFFF6F8F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          centerTitle: false,
        ),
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

        if (snapshot.data == null) {
          return const LoginPage();
        }

        return GanvRentalEntryScreen(
          key: ValueKey(snapshot.data!.uid),
        );
      },
    );
  }
}

// GANV RENTAL - APP ENTRY ANIMATION
class GanvRentalEntryScreen extends StatefulWidget {
  const GanvRentalEntryScreen({super.key});

  @override
  State<GanvRentalEntryScreen> createState() => _GanvRentalEntryScreenState();
}

class _GanvRentalEntryScreenState extends State<GanvRentalEntryScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final Animation<double> fadeAnimation;
  late final Animation<double> scaleAnimation;
  late final Animation<Offset> slideAnimation;
  bool animationFinished = false;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    fadeAnimation = CurvedAnimation(
      parent: controller,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
    );
    scaleAnimation = Tween<double>(begin: 0.55, end: 1).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.0, 0.75, curve: Curves.elasticOut),
      ),
    );
    slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.2, 0.9, curve: Curves.easeOutCubic),
      ),
    );

    controller.forward().whenComplete(() {
      if (mounted) {
        setState(() => animationFinished = true);
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (animationFinished) return const HomePage();

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF123D2B),
              Color(0xFF176B43),
              Color(0xFF0D3024),
            ],
          ),
        ),
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            return Opacity(
              opacity: fadeAnimation.value,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: scaleAnimation.value,
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 28,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.home_work_rounded,
                          size: 76,
                          color: Color(0xFF176B43),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    SlideTransition(
                      position: slideAnimation,
                      child: Column(
                        children: [
                          const Text(
                            'Ganv Rental',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            'Gaon ki zaroorat, ab aasani se kiraye par',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.88),
                              fontSize: 14,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 28),
                          SizedBox(
                            width: 34,
                            height: 3,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: const LinearProgressIndicator(
                                backgroundColor: Color(0x557FFFFFFF),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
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
  bool googleSignInInitialized = false;

  Future<void> signInWithGoogle() async {
    setState(() => loading = true);

    try {
      if (!googleSignInInitialized) {
        await GoogleSignIn.instance.initialize();
        googleSignInInitialized = true;
      }

      final googleUser = await GoogleSignIn.instance.authenticate();
      final googleAuth = googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final result = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final signedInUser = result.user;

      if (signedInUser != null) {
        final userRef = FirebaseFirestore.instance
            .collection('users')
            .doc(signedInUser.uid);
        final existingProfile = await userRef.get();

        final profileData = <String, dynamic>{
          'name': signedInUser.displayName ?? googleUser.displayName,
          'email': signedInUser.email ?? googleUser.email,
          'photoUrl': signedInUser.photoURL,
          'role': 'user',
        };

        if (!existingProfile.exists) {
          profileData['createdAt'] = FieldValue.serverTimestamp();
        }

        await userRef.set(profileData, SetOptions(merge: true));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(e.message ?? 'Google login fail ho gaya.');
    } catch (e) {
      if (mounted) {
        showMessage('Google login nahi ho paya. Firebase Google setup check karein: $e');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      showMessage('Password reset ke liye pehle email bharo.');
      return;
    }

    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        showMessage('Password reset link email par bhej diya gaya hai.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(e.message ?? 'Reset email nahi bheja ja saka.');
    } catch (e) {
      if (mounted) showMessage('Error: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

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
                if (!isRegister)
                  TextButton(
                    onPressed: loading ? null : resetPassword,
                    child: const Text('Password bhool gaye?'),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: loading ? null : signInWithGoogle,
                  icon: const Icon(Icons.g_mobiledata, size: 28),
                  label: const Text('Google se Login karein'),
                ),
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
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Nayi listing',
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
      body: pages[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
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
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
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
                leading: (data['photoUrl'] != null &&
                data['photoUrl'].toString().isNotEmpty)
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  data['photoUrl'].toString(),
                  width: 65,
                  height: 65,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(Icons.home_work, color: Colors.green);
                  },
                ),
              )
            : CircleAvatar(
                radius: 27,
                backgroundColor: Colors.green.shade50,
                child: const Icon(Icons.home_work, color: Colors.green),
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
    XFile? selectedImage;
  final ImagePicker imagePicker = ImagePicker();

  Future<void> pickListingImage() async {
    try {
      final image = await imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );

      if (image != null && mounted) {
        setState(() => selectedImage = image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo select nahi hui: $e')),
      );
    }
  }
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();
  final rentController = TextEditingController();

  String category = 'Makan';
  String rentPeriod = 'Mahina';
  bool loading = false;

  Future<void> saveListing() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final location = locationController.text.trim();
    final rent = num.tryParse(rentController.text.trim());

    if (title.isEmpty ||
        description.isEmpty ||
        location.isEmpty ||
        rent == null ||
        rent <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sahi details bharo.')),
      );
      return;
    }

    setState(() => loading = true);

    try {
            String photoUrl = '';

      if (selectedImage != null) {
        photoUrl = await CloudinaryUploadService.uploadListingPhoto(
          selectedImage!,
        );
      }
      await FirebaseFirestore.instance.collection('listings').add({
        'title': title,
        'description': description,
        'location': location,
        'rent': rent,
        'rentPeriod': rentPeriod,
        'category': category,
        'ownerId': user.uid,
        'ownerName': user.displayName ?? 'Owner',
                'photoUrl': photoUrl,
        'available': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      playAppSound(alert: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing publish ho gayi.')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Listing save nahi hui: $e')),
      );
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    rentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nayi Rental Listing')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Saman ki Photo',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: selectedImage == null
                      ? Container(
                          height: 170,
                          color: Colors.green.shade50,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                size: 42,
                                color: Colors.green,
                              ),
                              SizedBox(height: 8),
                              Text('Abhi koi photo select nahi ki'),
                            ],
                          ),
                        )
                      : Image.file(
                          File(selectedImage!.path),
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: loading ? null : pickListingImage,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    selectedImage == null
                        ? 'Gallery se Photo Chune'
                        : 'Photo Badlein',
                  ),
                ),
                if (selectedImage != null)
                  TextButton.icon(
                    onPressed: loading
                        ? null
                        : () => setState(() => selectedImage = null),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Photo Hatayein'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: titleController,
            decoration: const InputDecoration(
              labelText: 'Listing ka naam',
              hintText: 'Jaise: 2 kamre ka makan',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: category,
            decoration: const InputDecoration(
              labelText: 'Category',
              border: OutlineInputBorder(),
            ),
            items: [
              'Makan',
              'Kamra',
              'Dukaan',
              'Gaadi',
              'Kheti Upkaran',
              'Jameen',
            ].map((value) {
              return DropdownMenuItem(
                value: value,
                child: Text(value),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => category = value);
              }
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: locationController,
            decoration: const InputDecoration(
              labelText: 'Gaon / jagah ka naam',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: rentController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Kiraya (₹)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: rentPeriod,
            decoration: const InputDecoration(
              labelText: 'Kiraye ki avadhi',
              border: OutlineInputBorder(),
            ),
            items: ['Din', 'Hafte', 'Mahina', 'Saal'].map((value) {
              return DropdownMenuItem(
                value: value,
                child: Text(value),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => rentPeriod = value);
              }
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: descriptionController,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Puri jankari',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: loading ? null : saveListing,
            icon: const Icon(Icons.publish),
            label: Text(
              loading ? 'Saving...' : 'Listing Publish Karo',
            ),
          ),
        ],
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
      final listingSnapshot = await FirebaseFirestore.instance
          .collection('listings')
          .doc(id)
          .get();
      final currentListing = listingSnapshot.data();

      if (!listingSnapshot.exists ||
          currentListing == null ||
          currentListing['available'] == false) {
        throw Exception('Yeh saman ab booking ke liye available nahi hai.');
      }

      final currentOwnerId = currentListing['ownerId']?.toString() ?? '';
      if (currentOwnerId.isEmpty || currentOwnerId == user.uid) {
        throw Exception('Is listing par booking nahi ki ja sakti.');
      }

      final myBookings = await FirebaseFirestore.instance
          .collection('bookings')
          .where('renterId', isEqualTo: user.uid)
          .get();

      final alreadyPending = myBookings.docs.any((booking) {
        final bookingData = booking.data();
        return bookingData['listingId'] == id &&
            bookingData['status'] == 'pending';
      });

      if (alreadyPending) {
        throw Exception('Aapki is saman par booking pehle se pending hai.');
      }

      await FirebaseFirestore.instance.collection('bookings').add({
        'listingId': id,
        'listingTitle': currentListing['title'] ?? '',
        'ownerId': currentOwnerId,
        'ownerName': currentListing['ownerName'] ?? '',
        'renterId': user.uid,
        'renterName': user.displayName ?? '',
        'renterEmail': user.email ?? '',
        'renterLocation': renterLocation,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      playAppSound(alert: true);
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
                    if (data['photoUrl'] != null &&
              data['photoUrl'].toString().isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                data['photoUrl'].toString(),
                width: double.infinity,
                height: 230,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.home_work,
                    size: 80,
                    color: Colors.green,
                  );
                },
              ),
            ),
          const SizedBox(height: 18),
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
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => requestBooking(context),
            icon: const Icon(Icons.event_available),
            label: const Text('Booking Request Bheje'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;
              final ownerId = data['ownerId']?.toString() ?? '';
              if (user == null || ownerId.isEmpty) return;
              if (user.uid == ownerId) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Aap apni listing par customer chat nahi khol sakte.'),
                  ),
                );
                return;
              }
              final chatId = '${id}_${user.uid}';
              final chatRef =
                  FirebaseFirestore.instance.collection('chats').doc(chatId);
              try {
                final existingChat = await chatRef.get();
                if (!existingChat.exists) {
                  await chatRef.set({
                    'listingId': id,
                    'listingTitle': data['title']?.toString() ?? 'Saman',
                    'ownerId': ownerId,
                    'customerId': user.uid,
                    'ownerName': data['ownerName']?.toString() ?? 'Owner',
                    'customerName': user.displayName ?? 'Customer',
                    'participantIds': [ownerId, user.uid],
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                }
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatPage(
                      chatId: chatId,
                      listingId: id,
                      listingTitle: data['title']?.toString() ?? 'Saman',
                      ownerId: ownerId,
                      customerId: user.uid,
                      otherPersonName: data['ownerName']?.toString() ?? 'Owner',
                      ownerName: data['ownerName']?.toString() ?? 'Owner',
                      isOwner: false,
                    ),
                  ),
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Chat open nahi hui: $e')),
                );
              }
            },
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Owner se Chat Karein'),
          ),
          const SizedBox(height: 20),
          ListingCommentsSection(
            listingId: id,
            ownerId: data['ownerId']?.toString() ?? '',
          ),
        ],
      ),
    );
  }
}

// PUBLIC LISTING COMMENTS

class ListingCommentsSection extends StatefulWidget {
  final String listingId;
  final String ownerId;

  const ListingCommentsSection({
    super.key,
    required this.listingId,
    required this.ownerId,
  });

  @override
  State<ListingCommentsSection> createState() =>
      _ListingCommentsSectionState();
}

class _ListingCommentsSectionState extends State<ListingCommentsSection> {
  final commentController = TextEditingController();
  bool sending = false;

  Future<void> postComment() async {
    final user = FirebaseAuth.instance.currentUser;
    final text = commentController.text.trim();
    if (user == null || text.isEmpty || sending) return;

    setState(() => sending = true);
    try {
      await FirebaseFirestore.instance
          .collection('listings')
          .doc(widget.listingId)
          .collection('comments')
          .add({
        'authorId': user.uid,
        'authorName': user.displayName ?? 'User',
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        commentController.clear();
        playAppSound();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Comment post nahi hua: $e')),
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> replyToComment(
    QueryDocumentSnapshot<Map<String, dynamic>> comment,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != widget.ownerId) return;

    final controller = TextEditingController(
      text: comment.data()['ownerReply']?.toString() ?? '',
    );
    final reply = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Owner ka Reply'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Apna jawab likhein',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text.trim(),
            ),
            child: const Text('Reply Save Karein'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (reply == null || reply.isEmpty) return;
    try {
      await comment.reference.update({
        'ownerReply': reply,
        'ownerReplyById': user.uid,
        'ownerReplyAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reply save nahi hua: $e')),
      );
    }
  }

  @override
  void dispose() {
    commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Comments',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: commentController,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Is saman ke baare mein comment karein...',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              onPressed: sending ? null : postComment,
              icon: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ),
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('listings')
              .doc(widget.listingId)
              .collection('comments')
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Comments load nahi ho paaye.'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final comments = snapshot.data!.docs;
            if (comments.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Abhi koi comment nahi hai.'),
              );
            }
            return Column(
              children: comments.map((comment) {
                final data = comment.data();
                final isOwner = user?.uid == widget.ownerId;
                final reply = data['ownerReply']?.toString() ?? '';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['authorName']?.toString() ?? 'User',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(data['text']?.toString() ?? ''),
                        if (reply.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('Owner ka jawab: $reply'),
                          ),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (data['authorId'] == user?.uid)
                              IconButton(
                                tooltip: 'Apna comment delete karein',
                                onPressed: () async {
                                  try {
                                    await comment.reference.delete();
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Comment delete nahi hua: $e')),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                              ),
                            if (isOwner)
                              TextButton.icon(
                                onPressed: () => replyToComment(comment),
                                icon: const Icon(Icons.reply, size: 18),
                                label: Text(reply.isEmpty ? 'Reply' : 'Reply Badlein'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

// PRIVATE CHAT

class ChatPage extends StatefulWidget {
  final String chatId;
  final String listingId;
  final String listingTitle;
  final String ownerId;
  final String customerId;
  final String otherPersonName;
  final String ownerName;
  final bool isOwner;

  const ChatPage({
    super.key,
    required this.chatId,
    required this.listingId,
    required this.listingTitle,
    required this.ownerId,
    required this.customerId,
    required this.otherPersonName,
    required this.ownerName,
    required this.isOwner,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final messageController = TextEditingController();
  bool sending = false;

  Future<void> sendMessage() async {
    final user = FirebaseAuth.instance.currentUser;
    final message = messageController.text.trim();
    if (user == null || message.isEmpty || sending) return;

    setState(() => sending = true);
    final chatRef =
        FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

    try {
      final chatSnapshot = await chatRef.get();
      if (!chatSnapshot.exists) {
        if (widget.isOwner) {
          throw Exception('Customer ne abhi chat shuru nahi ki hai.');
        }
        await chatRef.set({
          'listingId': widget.listingId,
          'listingTitle': widget.listingTitle,
          'ownerId': widget.ownerId,
          'customerId': widget.customerId,
          'ownerName': widget.ownerName,
          'customerName': user.displayName ?? 'Customer',
          'participantIds': [widget.ownerId, widget.customerId],
          'createdAt': FieldValue.serverTimestamp(),
          'lastMessage': message,
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastSenderId': user.uid,
        });
      } else {
        await chatRef.update({
          'lastMessage': message,
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastSenderId': user.uid,
        });
      }

      await chatRef.collection('messages').add({
        'senderId': user.uid,
        'senderName': user.displayName ?? 'User',
        'text': message,
        'sentAt': FieldValue.serverTimestamp(),
      });
      messageController.clear();
      playAppSound();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message send nahi hua: $e')),
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Login zaroori hai.')),
      );
    }

    final chatRef =
        FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.otherPersonName, style: const TextStyle(fontSize: 17)),
            Text(
              widget.listingTitle,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: chatRef
                  .collection('messages')
                  .orderBy('sentAt')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Chat load nahi ho paayi.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data!.docs;
                if (messages.isEmpty) {
                  return const Center(
                    child: Text('Chat shuru karein. Pehla message bhejein.'),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final data = messages[index].data();
                    final mine = data['senderId'] == user.uid;
                    final sentAt = data['sentAt'];
                    final time = sentAt is Timestamp
                        ? TimeOfDay.fromDateTime(sentAt.toDate()).format(context)
                        : '';
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: mine ? Colors.green.shade100 : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(data['text']?.toString() ?? ''),
                            if (time.isNotEmpty)
                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: messageController,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        hintText: 'Message likhein...',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: sending ? null : sendMessage,
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// OWNER CHAT INBOX

class OwnerChatInboxPage extends StatelessWidget {
  const OwnerChatInboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Login zaroori hai.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Customer Chats')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('ownerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Chats load error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final chats = [...snapshot.data!.docs];
          chats.sort((a, b) {
            final aTime = a.data()['lastMessageAt'];
            final bTime = b.data()['lastMessageAt'];
            final at = aTime is Timestamp ? aTime.millisecondsSinceEpoch : 0;
            final bt = bTime is Timestamp ? bTime.millisecondsSinceEpoch : 0;
            return bt.compareTo(at);
          });
          if (chats.isEmpty) {
            return const Center(child: Text('Abhi koi customer chat nahi hai.'));
          }
          return ListView.builder(
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final doc = chats[index];
              final data = doc.data();
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(data['customerName']?.toString() ?? 'Customer'),
                  subtitle: Text(
                    '${data['listingTitle'] ?? 'Saman'}\n'
                    '${data['lastMessage'] ?? 'Naya chat'}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatPage(
                          chatId: doc.id,
                          listingId: data['listingId']?.toString() ?? '',
                          listingTitle: data['listingTitle']?.toString() ?? 'Saman',
                          ownerId: user.uid,
                          customerId: data['customerId']?.toString() ?? '',
                          otherPersonName:
                              data['customerName']?.toString() ?? 'Customer',
                          ownerName: data['ownerName']?.toString() ?? user.displayName ?? 'Owner',
                          isOwner: true,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// MY BOOKINGS


String bookingStatusLabel(dynamic status) {
  switch (status?.toString() ?? 'pending') {
    case 'pending':
      return 'Booking Pending';
    case 'approved':
      return 'Booking Accepted';
    case 'rejected':
      return 'Booking Rejected';
    case 'listing_deleted':
      return 'Listing Owner ने Delete की';
    case 'completed':
      return 'Booking Completed';
    default:
      return status?.toString() ?? 'Unknown Status';
  }
}

String customerBookingStatusLabel(dynamic status) {
  switch (status?.toString() ?? 'pending') {
    case 'approved':
      return 'Accept';
    case 'rejected':
      return 'Rejected';
    case 'pending':
      return 'Pending';
    default:
      return bookingStatusLabel(status);
  }
}

Color customerBookingStatusColor(dynamic status) {
  switch (status?.toString() ?? 'pending') {
    case 'approved':
      return Colors.green;
    case 'rejected':
      return Colors.red;
    case 'pending':
      return Colors.amber;
    default:
      return Colors.grey;
  }
}



class _BookingSummaryCard extends StatelessWidget {
  final String title;
  final int count;
  final Color color;

  const _BookingSummaryCard({
    required this.title,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 145,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: color)),
              const SizedBox(height: 4),
              Text(
                count.toString(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MyBookingsPage extends StatelessWidget {
  const MyBookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Login zaroori hai.'));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Meri Bookings')),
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

          final docs = [...snapshot.data!.docs];
          docs.sort((a, b) {
            final aCreatedAt = a.data()['createdAt'];
            final bCreatedAt = b.data()['createdAt'];
            final aTime = aCreatedAt is Timestamp
                ? aCreatedAt.millisecondsSinceEpoch
                : 0;
            final bTime = bCreatedAt is Timestamp
                ? bCreatedAt.millisecondsSinceEpoch
                : 0;
            return bTime.compareTo(aTime);
          });

          if (docs.isEmpty) {
            return const Center(
              child: Text('Abhi koi booking nahi hai.'),
            );
          }

          final pendingCount = docs.where(
            (doc) => doc.data()['status'] == 'pending',
          ).length;
          final acceptedCount = docs.where(
            (doc) => doc.data()['status'] == 'approved',
          ).length;
          final rejectedCount = docs.where(
            (doc) => doc.data()['status'] == 'rejected',
          ).length;

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Text(
                'Mera Booking Dashboard',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _BookingSummaryCard(
                    title: 'Total',
                    count: docs.length,
                    color: Colors.blue,
                  ),
                  _BookingSummaryCard(
                    title: 'Pending',
                    count: pendingCount,
                    color: Colors.orange,
                  ),
                  _BookingSummaryCard(
                    title: 'Accepted',
                    count: acceptedCount,
                    color: Colors.green,
                  ),
                  _BookingSummaryCard(
                    title: 'Rejected',
                    count: rejectedCount,
                    color: Colors.red,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...docs.map((doc) {
                final booking = doc.data();
                final notificationMessage =
                    booking['notificationMessage']?.toString() ?? '';

                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_note),
                    title: Text(
                      booking['listingTitle']?.toString() ?? 'Rental',
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Booking Status:'),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: customerBookingStatusColor(
                              booking['status'],
                            ).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            customerBookingStatusLabel(booking['status']),
                            style: TextStyle(
                              color: customerBookingStatusColor(
                                booking['status'],
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Owner: ${booking['ownerName'] ?? '-'}',
                        ),
                        Text(
                          'Location: ${booking['renterLocation'] ?? 'Purani booking'}',
                        ),
                        if (notificationMessage.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            notificationMessage,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    isThreeLine: true,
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

// ADMIN DASHBOARD

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});
  Future<void> deleteListing(
    BuildContext context,
    String listingId,
    String title,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Listing Delete Karein?'),
        content: Text(
          '"$title" ko delete karne par booking karne '
          'wale logon ko bhi message diya jayega.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final listingRef = FirebaseFirestore.instance
          .collection('listings')
          .doc(listingId);

      final listingDoc = await listingRef.get();

      if (!listingDoc.exists ||
          listingDoc.data()?['ownerId'] != user.uid) {
        throw Exception('Aap is listing ke owner nahi hain.');
      }

final bookingSnapshot = await FirebaseFirestore.instance
    .collection('bookings')
    .where('listingId', isEqualTo: listingId)
    .where('ownerId', isEqualTo: user.uid)
    .get();

      final message =
          'Aapne "$title" ki booking ki thi. '
          'Listing ke owner ne yah saman delete kar diya hai. '
          'Kripya owner se sampark karein.';

      final bookingDocs = bookingSnapshot.docs;

      for (var start = 0; start < bookingDocs.length; start += 450) {
        final end = start + 450 < bookingDocs.length
            ? start + 450
            : bookingDocs.length;

        final batch = FirebaseFirestore.instance.batch();

        for (var i = start; i < end; i++) {
          batch.update(bookingDocs[i].reference, {
            'status': 'listing_deleted',
            'notificationMessage': message,
            'listingDeletedAt': FieldValue.serverTimestamp(),
          });
        }

        await batch.commit();
      }

      await listingRef.delete();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Listing delete ho gayi aur customers ko message save ho gaya.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete error: $e')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
  return const Center(
    child: Text('Login zaroori hai.'),
  );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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
                (booking) =>
                    booking.data()['status'] == 'pending',
              ).length;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Business Overview',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const OwnerChatInboxPage(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.chat_bubble_outline),
                            label: const Text('Chats'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminBookingHistoryPage(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.history),
                            label: const Text('Booking History'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                      leading: const Icon(
                        Icons.pending_actions,
                        color: Colors.orange,
                      ),
                      title: const Text('Pending Bookings'),
                      trailing: Text(
                        '$pendingBookings',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Listing Delete Karein',
                              icon: const Icon(
                                Icons.delete,
                                color: Colors.red,
                              ),
                              onPressed: () {
                                deleteListing(
                                  context,
                                  listing.id,
                                  data['title'] ?? 'Saman',
                                );
                              },
                            ),
                            const Icon(Icons.arrow_forward_ios),
                          ],
                        ),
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
    );
  }
}

// ADMIN - COMPLETE BOOKING HISTORY

class AdminBookingHistoryPage extends StatelessWidget {
  const AdminBookingHistoryPage({super.key});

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
        title: const Text('Booking History'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('ownerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Booking history load error: ${snapshot.error}'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final bookings = [...snapshot.data!.docs];
          bookings.sort((a, b) {
            final aCreatedAt = a.data()['createdAt'];
            final bCreatedAt = b.data()['createdAt'];
            final aTime = aCreatedAt is Timestamp
                ? aCreatedAt.millisecondsSinceEpoch
                : 0;
            final bTime = bCreatedAt is Timestamp
                ? bCreatedAt.millisecondsSinceEpoch
                : 0;
            return bTime.compareTo(aTime);
          });

          if (bookings.isEmpty) {
            return const Center(
              child: Text('Abhi tak koi booking history nahi hai.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final data = bookings[index].data();
              final status = data['status'] ?? 'pending';
              final createdAt = data['createdAt'];
              final bookingDate = createdAt is Timestamp
                  ? createdAt.toDate().toLocal().toString().split('.').first
                  : 'Date unavailable';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.event_note,
                          color: Colors.green,
                        ),
                        title: Text(
                          data['listingTitle']?.toString() ?? 'Saman',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Customer: ${data['renterName'] ?? 'Customer'}\n'
                          'Email: ${data['renterEmail'] ?? '-'}\n'
                          'Location: ${data['renterLocation'] ?? '-'}',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: customerBookingStatusColor(status)
                                  .withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              bookingStatusLabel(status),
                              style: TextStyle(
                                color: customerBookingStatusColor(status),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              bookingDate,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ),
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

  Future<void> updateBookingStatus(
    BuildContext context,
    String bookingId,
    String newStatus,
  ) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || user.uid != ownerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sirf listing owner hi faisla kar sakta hai.'),
        ),
      );
      return;
    }

    try {
      final bookingRef = FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId);

      final bookingDoc = await bookingRef.get();

      if (!bookingDoc.exists ||
          bookingDoc.data()?['ownerId'] != user.uid) {
        throw Exception('Booking par aapka adhikar nahi hai.');
      }

      if (bookingDoc.data()?['status'] != 'pending') {
        throw Exception(
          'Is booking par pehle hi faisla ho chuka hai.',
        );
      }

      await bookingRef.update({
        'status': newStatus,
        'decisionAt': FieldValue.serverTimestamp(),
      });

      if (!context.mounted) return;

      playAppSound(alert: true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'approved'
                ? 'Booking accept ho gayi!'
                : 'Booking reject ho gayi!',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking update error: $e')),
      );
    }
  }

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
              final bookingDoc = bookings[index];
              final data = bookingDoc.data();
              final status = data['status'] ?? 'pending';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.person,
                          color: Colors.green,
                        ),
                        title: Text(
                          data['renterName'] ?? 'Customer',
                        ),
                        subtitle: Text(
                          'Email: ${data['renterEmail'] ?? '-'}\n'
                          'Customer Location: '
                          '${data['renterLocation'] ?? 'Purani booking'}\n'
                          'Status: ${bookingStatusLabel(status)}',
                        ),
                      ),
                      if (status == 'pending')
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  updateBookingStatus(
                                    context,
                                    bookingDoc.id,
                                    'approved',
                                  );
                                },
                                icon: const Icon(Icons.check),
                                label: const Text('Accept'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.green,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  updateBookingStatus(
                                    context,
                                    bookingDoc.id,
                                    'rejected',
                                  );
                                },
                                icon: const Icon(Icons.close),
                                label: const Text('Reject'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                              ),
                            ),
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

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  XFile? selectedImage;
  bool uploading = false;

  Future<void> pickProfilePhoto() async {
    try {
      final picker = ImagePicker();

      final image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );

      if (image != null && mounted) {
        setState(() => selectedImage = image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile photo select nahi hui: $e')),
      );
    }
  }

  Future<void> uploadProfilePhoto() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || selectedImage == null) return;

    setState(() => uploading = true);

    try {
      final url =
          await CloudinaryUploadService.uploadListingPhoto(
        selectedImage!,
        folder: 'profiles',
      );

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'profilePhotoUrl': url,
      }, SetOptions(merge: true));

      if (!mounted) return;

      setState(() => selectedImage = null);

      playAppSound();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile photo save ho gayi!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo upload error: $e')),
      );
    }

    if (mounted) {
      setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Login zaroori hai.'));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final profileUrl =
            snapshot.data?.data()?['profilePhotoUrl']?.toString();

        return Scaffold(
          appBar: AppBar(title: const Text('Profile')),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Profile Photo',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        CircleAvatar(
                          radius: 65,
                          backgroundColor: Colors.green.shade100,
                          backgroundImage: selectedImage != null
                              ? FileImage(File(selectedImage!.path))
                              : (profileUrl != null && profileUrl.isNotEmpty
                                  ? NetworkImage(profileUrl)
                                  : null) as ImageProvider?,
                          child: selectedImage == null &&
                                  (profileUrl == null || profileUrl.isEmpty)
                              ? const Icon(
                                  Icons.person,
                                  size: 65,
                                  color: Colors.green,
                                )
                              : null,
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: uploading ? null : pickProfilePhoto,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(
                              selectedImage == null
                                  ? 'Gallery se Profile Photo Chune'
                                  : 'Dusri Photo Chune',
                            ),
                          ),
                        ),
                        if (selectedImage != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: uploading ? null : uploadProfilePhoto,
                              icon: uploading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.cloud_upload_outlined),
                              label: Text(
                                uploading
                                    ? 'Photo Upload Ho Rahi Hai...'
                                    : 'Profile Photo Save Karo',
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: uploading
                                ? null
                                : () => setState(() => selectedImage = null),
                            child: const Text('Photo Hatayein'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user.displayName ?? 'User',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(user.email ?? ''),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await FirebaseAuth.instance.signOut();
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
