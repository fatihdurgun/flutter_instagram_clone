import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // Yeni eklendi
import 'firebase_options.dart'; // flutterfire configure ile gelen dosya
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

// şimdilik arama sekmesi telefon rehberi gibi ve interactible diil tıklıyınca kişinin profili görünmeli ve takip et butonu çıkmalı
//adam@gmail.com
//eve@gmail.com
//sad@gmail.com
void main() async {
  // 1. Flutter'ın başlangıç ayarlarını yap
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Firebase'i başlat (Bu satır çok önemli!)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: AnaSayfa()),
  );
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  // --- DURUM DEĞİŞKENLERİ ---
  bool menuAcikMi = false;
  bool girisEkraniAcikMi = false;
  String secilenSayfa = "Ana Sayfa";
  String aramaMetni = "";
  Map<String, dynamic>? secilenKullaniciVerisi;
  String? secilenKullaniciId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. ANA İÇERİK (Arka Plan)
          Row(
            children: [
              // YAN MENÜ
              MouseRegion(
                onEnter: (_) => setState(() => menuAcikMi = true),
                onExit: (_) => setState(() => menuAcikMi = false),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: menuAcikMi ? 200 : 70,
                  color: Colors.blueGrey[900],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 50),
                      menuButonu(Icons.home, "Ana Sayfa"),
                      menuButonu(Icons.person, "Profilim"),
                      menuButonu(Icons.search, "Arama"),
                      const Spacer(),
                      const Divider(),
                      if (FirebaseAuth.instance.currentUser != null)
                        ListTile(
                          leading: const Icon(Icons.logout, color: Colors.red),
                          title: menuAcikMi
                              ? const Text(
                                  "Çıkış Yap",
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,

                          onTap: () async {
                            await FirebaseAuth.instance.signOut();
                            setState(() {
                              secilenSayfa = "Ana Sayfa";
                            });
                          },
                        )
                      else
                        ListTile(
                          leading: const Icon(Icons.login, color: Colors.blue),
                          title: menuAcikMi
                              ? const Text(
                                  "Giriş Yap",
                                  style: TextStyle(color: Colors.blue),
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              girisEkraniAcikMi = true;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ),
              // SAĞ İÇERİK
              Expanded(child: sayfaIcerigiGetir(secilenSayfa)),
            ],
          ),

          // 2. SAĞ ÜST GİRİŞ BUTONU
          if (FirebaseAuth.instance.currentUser ==
              null) // Eğer giriş yapmış kullanıcı YOKSA
            Positioned(
              top: 70,
              right: 10,
              child: ElevatedButton(
                onPressed: () => setState(() => girisEkraniAcikMi = true),
                child: const Text("Giriş Yap"),
              ),
            ),

          // 3. GİRİŞ PENCERESİ (Overlay Katmanı)
          if (girisEkraniAcikMi)
            Container(
              color: Colors.black54,
              child: Center(
                child: GirisKutusu(
                  kapat: () => setState(() => girisEkraniAcikMi = false),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --- YARDIMCI WIDGETLAR ---
  Widget menuButonu(IconData icon, String metin) {
    return InkWell(
      onTap: () => setState(() => secilenSayfa = metin),
      child: Padding(
        padding: const EdgeInsets.all(15.0),
        child: Row(
          children: [
            Icon(icon, color: Colors.white),
            if (menuAcikMi) ...[
              const SizedBox(width: 20),
              Text(metin, style: const TextStyle(color: Colors.white)),
            ],
          ],
        ),
      ),
    );
  }

  void profilDuzenlePenceresi(
    BuildContext context,
    String mevcutAd,
    String mevcutBio,
  ) {
    TextEditingController adContoller = TextEditingController(text: mevcutAd);
    TextEditingController bioContoller = TextEditingController(text: mevcutBio);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Profili Düzenle"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: adContoller,
              decoration: const InputDecoration(labelText: "İsim"),
            ),
            TextField(
              controller: bioContoller,
              decoration: const InputDecoration(labelText: "Biyografi"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              String uid = FirebaseAuth.instance.currentUser!.uid;
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .update({'ad': adContoller.text, 'bio': bioContoller.text});
              Navigator.pop(context);
            },
            child: const Text("kaydet"),
          ),
        ],
      ),
    );
  }

  Future<void> profilResmiDegistir() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      File file = File(image.path);
      String uid = FirebaseAuth.instance.currentUser!.uid;

      try {
        UploadTask uploadTask = FirebaseStorage.instance
            .ref()
            .child('profil_resimleri')
            .child('$uid.jpg')
            .putFile(file);

        TaskSnapshot snapshot = await uploadTask;

        String downloadUrl = await snapshot.ref.getDownloadURL();

        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'profilResmi': downloadUrl,
        });
        print("Pofil resmi başarıyla güncellendi");
      } catch (e) {
        print("Yükleme hatası: $e");
      }
    }
  }

  Future<void> takipEtmeyiTetikle(
    bool takipEdiliyorMu,
    String suankiUid,
    String hedefUid,
  ) async {
    var batch = FirebaseFirestore.instance.batch();

    // 1. Benim takip ettiklerim listesi referansı
    var takipEdilenRef = FirebaseFirestore.instance
        .collection('takipedilenler')
        .doc(suankiUid)
        .collection('kullanicininTakipEtikleri')
        .doc(hedefUid);

    // 2. Karşı tarafın takipçileri listesi referansı
    var takipciRef = FirebaseFirestore.instance
        .collection('takipciler')
        .doc(hedefUid)
        .collection('kullanicininTakipcileri')
        .doc(suankiUid);

    // 3. İstatistikleri (sayaçları) güncellemek için kullanıcı referansları
    var suankiKullaniciRef = FirebaseFirestore.instance
        .collection('users')
        .doc(suankiUid);
    var hedefKullaniciRef = FirebaseFirestore.instance
        .collection('users')
        .doc(hedefUid);

    if (takipEdiliyorMu) {
      // TAKİBİ BIRAK işlemleri
      batch.delete(takipEdilenRef);
      batch.delete(takipciRef);
      batch.update(suankiKullaniciRef, {'takip': FieldValue.increment(-1)});
      batch.update(hedefKullaniciRef, {'takipci': FieldValue.increment(-1)});
    } else {
      // TAKİP ET işlemleri
      batch.set(takipEdilenRef, {'takipZamani': DateTime.now()});
      batch.set(takipciRef, {'takipZamani': DateTime.now()});
      batch.update(suankiKullaniciRef, {'takip': FieldValue.increment(1)});
      batch.update(hedefKullaniciRef, {'takipci': FieldValue.increment(1)});
    }

    try {
      await batch.commit(); // Tüm işlemleri tek seferde yap
      print("Takip işlemi başarıyla tamamlandı");
    } catch (e) {
      print("Takip hatası: $e");
    }
  }

  Widget sayfaIcerigiGetir(String sayfaAdi) {
    // sayfaIcerigiGetir fonksiyonunun içine ekle:

    // 1. ARAMA SAYFASI
    if (sayfaAdi == "Arama") {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(15.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Kullanıcı ara...",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.grey[200],
              ),
              onChanged: (val) {
                setState(() {
                  aramaMetni = val.toLowerCase();
                });
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('ad', isGreaterThanOrEqualTo: aramaMetni)
                  .where('ad', isLessThanOrEqualTo: aramaMetni + '\uf8ff')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                var docs = snapshot.data!.docs;
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    var data = docs[index].data() as Map<String, dynamic>;
                    if (docs[index].id ==
                        FirebaseAuth.instance.currentUser?.uid)
                      return const SizedBox();

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage:
                            (data['profilResmi'] != null &&
                                data['profilResmi'] != "")
                            ? NetworkImage(data['profilResmi'])
                            : null,
                        child:
                            (data['profilResmi'] == null ||
                                data['profilResmi'] == "")
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(data['ad'] ?? "İsimsiz"),
                      onTap: () {
                        setState(() {
                          secilenKullaniciVerisi = data;
                          secilenKullaniciId = docs[index].id;
                          secilenSayfa =
                              "kullanıcı profili "; // Buradaki boşluğa dikkat!
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
    }

    // 2. BAŞKASININ PROFİLİ SAYFASI (Eklenecek Kısım)
    if (sayfaAdi == "kullanıcı profili " && secilenKullaniciVerisi != null) {
      final String suankiUid = FirebaseAuth.instance.currentUser?.uid ?? "";

      return ListView(
        children: [
          // Geri Dön Butonu
          Align(
            alignment: Alignment.topLeft,
            child: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() => secilenSayfa = "Arama"),
            ),
          ),
          // Profil Bilgileri
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundImage:
                      (secilenKullaniciVerisi!['profilResmi'] != null &&
                          secilenKullaniciVerisi!['profilResmi'] != "")
                      ? NetworkImage(secilenKullaniciVerisi!['profilResmi'])
                      : null,
                  child:
                      (secilenKullaniciVerisi!['profilResmi'] == null ||
                          secilenKullaniciVerisi!['profilResmi'] == "")
                      ? const Icon(Icons.person, size: 40)
                      : null,
                ),
                const SizedBox(width: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      secilenKullaniciVerisi!['ad'] ?? "",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(secilenKullaniciVerisi!['bio'] ?? "Biyografi yok"),
                  ],
                ),
              ],
            ),
          ),

          // TAKİP ET / TAKİBİ BIRAK BUTONU
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('takipedilenler')
                  .doc(suankiUid)
                  .collection('kullanicininTakipEtikleri')
                  .doc(secilenKullaniciId)
                  .snapshots(),
              builder: (context, takipSnapshot) {
                bool takipEdiliyorMu =
                    takipSnapshot.hasData && takipSnapshot.data!.exists;

                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: takipEdiliyorMu
                        ? Colors.grey[300]
                        : Colors.blue,
                    foregroundColor: takipEdiliyorMu
                        ? Colors.black
                        : Colors.white,
                  ),
                  onPressed: () => takipEtmeyiTetikle(
                    takipEdiliyorMu,
                    suankiUid,
                    secilenKullaniciId!,
                  ),
                  child: Text(takipEdiliyorMu ? "Takibi Bırak" : "Takip Et"),
                );
              },
            ),
          ),
        ],
      );
    }
    if (sayfaAdi == "Profilim") {
      // Mevcut oturum açmış kullanıcıyı al
      final user = FirebaseAuth.instance.currentUser;

      // 1. DURUM: Kullanıcı hiç giriş yapmamışsa (Kırmızı ekranı önler)
      if (user == null) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_person_outlined,
                size: 80,
                color: Colors.blueGrey,
              ),
              const SizedBox(height: 20),
              const Text(
                "Profilinizi görmek için giriş yapmalısınız.",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueGrey[900],
                ),
                onPressed: () => setState(() => girisEkraniAcikMi = true),
                child: const Text(
                  "Giriş Yap / Kayıt Ol",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      }

      final String uid = user.uid;

      return StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, snapshot) {
          // Bağlantı bekleniyor mu?
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // 2. DURUM: Giriş yapmış ama veritabanında dökümanı yoksa
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.no_accounts_outlined,
                    size: 80,
                    color: Colors.orange,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "Henüz bir profiliniz bulunmuyor.",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(uid)
                          .set({
                            'ad': 'Yeni Kullanıcı',
                            'bio': 'Flutter ile dünyayı değiştiriyorum!',
                            'gonderiSayisi': 0,
                            'takipci': 0,
                            'takip': 0,
                            'kayitTarihi': DateTime.now(),
                            'profilResmi': null, // Başlangıçta boş
                          });
                    },
                    child: const Text("Şimdi Profil Oluştur"),
                  ),
                ],
              ),
            );
          }

          // 3. DURUM: Veri geldi, profil sayfasını göster
          var userData = snapshot.data!.data() as Map<String, dynamic>;

          return ListView(
            children: [
              const SizedBox(height: 20),
              // Üst Bölüm (Resim ve İstatistikler)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: profilResmiDegistir,
                      child: CircleAvatar(
                        radius: 45,
                        backgroundColor: Colors.grey[300],
                        backgroundImage:
                            (userData['profilResmi'] != null &&
                                userData['profilResmi'] != "")
                            ? NetworkImage(userData['profilResmi'])
                            : null,
                        child:
                            (userData['profilResmi'] == null ||
                                userData['profilResmi'] == "")
                            ? const Icon(
                                Icons.add_a_photo,
                                size: 30,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),

                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          istatistikElemani(
                            userData['gonderiSayisi']?.toString() ?? "0",
                            "Gönderi",
                          ),
                          istatistikElemani(
                            userData['takipci']?.toString() ?? "0",
                            "Takipçi",
                          ),
                          istatistikElemani(
                            userData['takip']?.toString() ?? "0",
                            "Takip",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // İsim ve Bio Bölümü
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userData['ad'] ?? "İsimsiz",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(userData['bio'] ?? "Biyografi Henüz Yok"),
                  ],
                ),
              ),
              // Düzenleme Butonu
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: OutlinedButton(
                  onPressed: () {
                    profilDuzenlePenceresi(
                      context,
                      userData['ad'] ?? "isimsiz",
                      userData['bio'] ?? "",
                    );
                  },
                  child: const Text(
                    "Profili Düzenle",
                    style: TextStyle(color: Colors.black),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }
    if (sayfaAdi == "Ana Sayfa") {
      final user = FirebaseAuth.instance.currentUser;
      return Column(
        children: [
          if (user != null)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Colors.grey[300]!, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Resim Yükleyin",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Yüklenen görsel burada gösterilecektir",
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.add_box_outlined,
                      size: 30,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.photo_library_outlined,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    "Başkalarının yükledikleri bu alanda gözükür",
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 16,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Takip ettiğiniz kişilerin paylaşımları için bekleyin.",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Center(child: Text("$sayfaAdi Sayfası"));
  }
}

class GirisKutusu extends StatefulWidget {
  final VoidCallback kapat;
  const GirisKutusu({super.key, required this.kapat});

  @override
  State<GirisKutusu> createState() => _GirisKutusuState();
}

class _GirisKutusuState extends State<GirisKutusu> {
  bool kayitOlModu = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _sifreController = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              onPressed: widget.kapat,
              icon: const Icon(Icons.close),
            ),
          ),
          Text(
            kayitOlModu ? "hesap oluştur" : "Giriş Yap",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 20),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(labelText: "E-posta"),
          ),
          TextField(
            controller: _sifreController,
            decoration: const InputDecoration(labelText: "Şifre"),
            obscureText: true,
          ),

          const SizedBox(height: 20),

          ElevatedButton(
            onPressed: () async {
              final auth = FirebaseAuth.instance;
              final firestore = FirebaseFirestore.instance;
              try {
                if (kayitOlModu) {
                  UserCredential userCredential = await auth
                      .createUserWithEmailAndPassword(
                        email: _emailController.text.trim(),
                        password: _sifreController.text,
                      );

                  await firestore
                      .collection('users')
                      .doc(userCredential.user!.uid)
                      .set({
                        'ad':
                            'Yeni Kullanıcı', // Buraya istersen isim inputu da ekleyebiliriz
                        'bio': 'Henüz bir biyografi eklenmedi.',
                        'gonderiSayisi': 0,
                        'takipci': 0,
                        'takip': 0,
                        'kayitTarihi': DateTime.now(),
                      });

                  print("hesap oluşturuldu firestore'a kydedildi");
                } else {
                  await auth.signInWithEmailAndPassword(
                    email: _emailController.text,
                    password: _sifreController.text,
                  );
                }
                widget.kapat();
              } catch (e) {
                print("hata oluştu : $e");
              }

              print("E-posta: ${_emailController.text}ile işlem yapılıyor...");
            },
            child: Text(kayitOlModu ? "Kayıt Ol" : "Giriş Yap"),
          ),

          TextButton(
            onPressed: () => setState(() => kayitOlModu = !kayitOlModu),
            child: Text(
              kayitOlModu
                  ? "zaten hesabın var mı? Giriş Yap"
                  : "Hesabın yokmu? kayıt ol",
            ),
          ),
        ],
      ),
    );
  }
}

Widget istatistikElemani(String sayi, String baslik) {
  return Column(
    children: [
      Text(
        sayi,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      Text(baslik, style: const TextStyle(fontSize: 13)),
    ],
  );
}

Widget bilgiSatiri(IconData icon, String baslik, String icerik) {
  return Padding(
    padding: const EdgeInsetsGeometry.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, color: Colors.blue),
        const SizedBox(width: 20),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              baslik,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            Text(
              icerik,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ],
    ),
  );
}
